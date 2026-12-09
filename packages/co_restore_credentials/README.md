# co_restore_credentials

Flutter bridge to AndroidX Restore Credentials for Android 9+ with Google Play services.
Use server-generated WebAuthn request JSON. Pass the output of
`CoRestoreCredentials.create(options)` to the authenticated registration endpoint.
On a new device, pass the output of `CoRestoreCredentials.get(options)` to the
server for verification and session issuance. A null result means no key was found.
On logout, revoke the server credential and call `CoRestoreCredentials.clear()`.
The plugin retries registration without cloud backup when end-to-end encryption
is unavailable. Handle platform errors by retaining the ordinary sign-in flow.
The host app is responsible for startup integration, server challenges and account lifecycle.
