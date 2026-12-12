import 'package:flutter/services.dart';

import '../domain/comic_source.dart';

class AndroidSourceCredentialStore implements SourceCredentialStore {
  static const _channel = MethodChannel('com.comicshelf/sources');

  @override
  Future<String?> read(String sourceId, String key) =>
      _channel.invokeMethod<String>('readCredential', {
        'sourceId': sourceId,
        'key': key,
      });

  @override
  Future<void> write(String sourceId, String key, String value) async {
    await _channel.invokeMethod<void>('writeCredential', {
      'sourceId': sourceId,
      'key': key,
      'value': value,
    });
  }

  @override
  Future<void> delete(String sourceId, String key) async {
    await _channel.invokeMethod<void>('deleteCredential', {
      'sourceId': sourceId,
      'key': key,
    });
  }
}

class SourceBridgeInfo {
  const SourceBridgeInfo({required this.apiVersion, required this.platform});
  final int apiVersion;
  final String platform;
}

Future<SourceBridgeInfo> getSourceBridgeInfo() async {
  const channel = MethodChannel('com.comicshelf/sources');
  final result = await channel.invokeMapMethod<String, Object?>(
    'getBridgeInfo',
  );
  return SourceBridgeInfo(
    apiVersion: result?['apiVersion'] as int? ?? 0,
    platform: result?['platform'] as String? ?? 'unknown',
  );
}
