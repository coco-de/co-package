import 'package:co_restore_credentials/co_restore_credentials.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('dev.cocode/restore_credentials');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(channel, null);
  });

  test('forwards server options, missing credential and sign-out', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return call.method == 'create' ? 'attestation' : null;
    });
    expect(
      await CoRestoreCredentials.create('creation options'),
      'attestation',
    );
    expect(await CoRestoreCredentials.get('request options'), isNull);
    await CoRestoreCredentials.clear();
    expect(calls.map((call) => call.method), ['create', 'get', 'clear']);
    expect(calls.map((call) => call.arguments), [
      'creation options',
      'request options',
      null,
    ]);
  });

  test('other platforms have no Android restore credential', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(await CoRestoreCredentials.get('{}'), isNull);
    await CoRestoreCredentials.clear();
    await expectLater(
      CoRestoreCredentials.create('{}'),
      throwsUnsupportedError,
    );
  });
}
