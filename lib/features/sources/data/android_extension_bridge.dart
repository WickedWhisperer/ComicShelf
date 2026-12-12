import 'package:flutter/services.dart';

class AndroidExtensionBridge {
  static const MethodChannel _channel = MethodChannel(
    'com.comicshelf/sources',
  );

  Future<Map<String, Object?>?> inspectApk() async {
    final result = await _channel.invokeMapMethod<String, Object?>(
      'pickExtensionApk',
    );
    return result;
  }

  Future<void> trustSigner(String fingerprint) =>
      _channel.invokeMethod<void>('trustExtensionSigner', {
        'fingerprint': fingerprint,
      });

  Future<void> revokeSigner(String fingerprint) =>
      _channel.invokeMethod<void>('revokeExtensionSigner', {
        'fingerprint': fingerprint,
      });

  Future<List<String>> trustedSigners() async {
    final result = await _channel.invokeListMethod<String>(
      'listTrustedExtensionSigners',
    );
    return result ?? const [];
  }

  Future<Map<String, Object?>> bridgeInfo() async {
    final result = await _channel.invokeMapMethod<String, Object?>(
      'getBridgeInfo',
    );
    return result ?? const {};
  }
}
