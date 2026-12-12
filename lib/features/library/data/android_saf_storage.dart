import 'package:flutter/services.dart';

class SafDocument {
  const SafDocument({
    required this.uri,
    required this.name,
    required this.size,
    required this.lastModified,
    required this.persisted,
  });

  final String uri;
  final String name;
  final int? size;
  final int? lastModified;
  final bool persisted;

  factory SafDocument.fromMap(Map<Object?, Object?> map) {
    return SafDocument(
      uri: map['uri']! as String,
      name: map['name']! as String,
      size: map['size'] as int?,
      lastModified: map['lastModified'] as int?,
      persisted: map['persisted'] as bool? ?? false,
    );
  }
}

class CachedSafDocument {
  const CachedSafDocument({
    required this.path,
    required this.name,
    required this.size,
  });

  final String path;
  final String name;
  final int size;

  factory CachedSafDocument.fromMap(Map<Object?, Object?> map) {
    return CachedSafDocument(
      path: map['path']! as String,
      name: map['name']! as String,
      size: map['size']! as int,
    );
  }
}

class AndroidSafStorage {
  static const MethodChannel _channel = MethodChannel(
    'com.comicshelf/storage',
  );

  Future<List<SafDocument>> pickComicFiles() async {
    final result = await _channel.invokeListMethod<Object?>('pickComicFiles');
    return _documentsFrom(result);
  }

  Future<List<SafDocument>> pickComicFolder() async {
    final result = await _channel.invokeListMethod<Object?>('pickComicFolder');
    return _documentsFrom(result);
  }

  List<SafDocument> _documentsFrom(List<Object?>? result) {
    if (result == null) return const [];
    return result
        .whereType<Map<Object?, Object?>>()
        .map(SafDocument.fromMap)
        .toList(growable: false);
  }

  Future<CachedSafDocument> copyToCache(
    SafDocument document, {
    int maximumBytes = 512 * 1024 * 1024,
  }) async {
    final result = await _channel.invokeMapMethod<Object?, Object?>(
      'copyUriToCache',
      {
        'uri': document.uri,
        'maximumBytes': maximumBytes,
      },
    );
    if (result == null) {
      throw const PlatformException(
        code: 'copy_failed',
        message: 'The selected document could not be opened.',
      );
    }
    return CachedSafDocument.fromMap(result);
  }

  Future<void> deleteCachedFile(String path) async {
    await _channel.invokeMethod<void>('deleteCachedFile', {'path': path});
  }
}
