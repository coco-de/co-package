package dev.cocode.restore

import android.os.Build
import androidx.credentials.*
import androidx.credentials.exceptions.*
import androidx.credentials.exceptions.restorecredential.E2eeUnavailableException
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.*

class RestoreCredentialsPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {
    private lateinit var channel: MethodChannel
    private lateinit var context: android.content.Context
    private lateinit var scope: CoroutineScope

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
        channel = MethodChannel(binding.binaryMessenger, "dev.cocode/restore_credentials")
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        scope.cancel()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method !in setOf("create", "get", "clear")) {
            result.notImplemented()
            return
        }
        if (Build.VERSION.SDK_INT < 28) {
            result.error("unsupported", "Android 9 or higher is required.", null)
            return
        }
        val json = call.arguments as? String
        if (call.method != "clear" && json.isNullOrBlank()) {
            result.error("invalid_request", "WebAuthn request JSON is required.", null)
            return
        }
        scope.launch {
            try {
                val manager = CredentialManager.create(context)
                val response = when (call.method) {
                    "create" -> {
                        suspend fun create(cloud: Boolean) = manager.createCredential(
                            context, CreateRestoreCredentialRequest(requireNotNull(json), cloud)
                        ) as CreateRestoreCredentialResponse
                        val registration = try {
                            create(true)
                        } catch (_: E2eeUnavailableException) {
                            create(false)
                        }
                        registration.responseJson
                    }
                    "get" -> {
                        val options = listOf(GetRestoreCredentialOption(requireNotNull(json)))
                        val credential = manager.getCredential(context, GetCredentialRequest(options)).credential
                        (credential as RestoreCredential).authenticationResponseJson
                    }
                    else -> {
                        manager.clearCredentialState(ClearCredentialStateRequest(
                            ClearCredentialStateRequest.TYPE_CLEAR_RESTORE_CREDENTIAL
                        ))
                        null
                    }
                }
                result.success(response)
            } catch (_: NoCredentialException) {
                result.success(null)
            } catch (cancelled: CancellationException) {
                throw cancelled
            } catch (error: Exception) {
                val code = when (error) {
                    is CreateCredentialProviderConfigurationException,
                    is GetCredentialProviderConfigurationException,
                    is CreateCredentialUnsupportedException,
                    is GetCredentialUnsupportedException -> "unsupported"
                    is IllegalArgumentException -> "invalid_request"
                    else -> "credential_error"
                }
                result.error(code, error.javaClass.simpleName, null)
            }
        }
    }
}
