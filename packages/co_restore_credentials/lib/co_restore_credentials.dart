import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Device-side bridge for server-issued WebAuthn options on Android.
class CoRestoreCredentials {
  static const _channel = MethodChannel('dev.cocode/restore_credentials');

  static bool get _android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Returns registration JSON for the server to verify and store.
  static Future<String> create(String requestJson) async {
    if (!_android) throw UnsupportedError('Android is required.');
    final response = await _channel.invokeMethod<String>('create', requestJson);
    if (response == null) throw StateError('Missing registration response.');
    return response;
  }

  /// Returns authentication JSON for server verification, or null without a key.
  static Future<String?> get(String requestJson) async {
    if (!_android) return null;
    return _channel.invokeMethod<String>('get', requestJson);
  }

  /// Removes the Android restore credential after sign-out.
  static Future<void> clear() async {
    if (_android) await _channel.invokeMethod<void>('clear');
  }
}
