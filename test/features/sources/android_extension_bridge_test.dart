import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:comic_shelf/features/sources/data/android_extension_bridge.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.comicshelf/sources');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  test('inspects an APK through the versioned Android bridge', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'pickExtensionApk');
      return <String, Object?>{
        'packageName': 'org.example.source',
        'name': 'Example source',
        'apiVersion': 1,
        'compatible': true,
        'signerTrusted': false,
        'runtimeEnabled': false,
      };
    });

    final result = await AndroidExtensionBridge().inspectApk();

    expect(result?['packageName'], 'org.example.source');
    expect(result?['compatible'], isTrue);
    expect(result?['runtimeEnabled'], isFalse);
  });

  test('trust and revoke calls include the exact signer fingerprint', () async {
    const fingerprint =
        '00:11:22:33:44:55:66:77:88:99:AA:BB:CC:DD:EE:FF:'
        '00:11:22:33:44:55:66:77:88:99:AA:BB:CC:DD:EE:FF';
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });

    final bridge = AndroidExtensionBridge();
    await bridge.trustSigner(fingerprint);
    await bridge.revokeSigner(fingerprint);

    expect(calls.map((call) => call.method), [
      'trustExtensionSigner',
      'revokeExtensionSigner',
    ]);
    expect(calls.first.arguments, {'fingerprint': fingerprint});
    expect(calls.last.arguments, {'fingerprint': fingerprint});
  });

  test('trusted signer list defaults to an empty list', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'listTrustedExtensionSigners');
      return null;
    });

    expect(await AndroidExtensionBridge().trustedSigners(), isEmpty);
  });
}
