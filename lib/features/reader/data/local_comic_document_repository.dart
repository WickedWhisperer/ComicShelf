import 'dart:io';

import 'package:crypto/crypto.dart' as crypto;

import '../../library/data/android_saf_storage.dart';
import '../../library/data/comic_shelf_database.dart';
import '../domain/comic_document.dart';
import 'cbz_comic_document.dart';

class LocalComicDocumentRepository implements ComicDocumentRepository {
  LocalComicDocumentRepository({
    required this.databaseProvider,
    required this.storage,
  });

  final Future<ComicShelfDatabase> Function() databaseProvider;
  final AndroidSafStorage storage;

  @override
  Future<ComicDocument> open(String comicId) async {
    final database = await databaseProvider();
    final comic = await database.getComicById(comicId);
    if (comic == null) {
      throw StateError('This comic is no longer in the library.');
    }
    final pageEntries = await database.getComicPages(comicId);
    if (pageEntries.isEmpty || pageEntries.length != comic.pageCount) {
      throw const FormatException(
        'The saved page index is incomplete. Re-import this comic to rebuild it.',
      );
    }
    final cached = await storage.copyToCache(
      SafDocument(
        uri: comic.sourceUri,
        name: comic.fileName,
        size: comic.fileSize,
        lastModified: null,
        persisted: true,
      ),
    );
    try {
      final expectedHash = comic.sha256;
      if (expectedHash == null ||
          expectedHash.isEmpty ||
          cached.size != comic.fileSize) {
        throw const FormatException(
          'The original archive no longer matches its imported file record.',
        );
      }
      final digest = await crypto.sha256
          .bind(File(cached.path).openRead())
          .first;
      if (digest.toString() != expectedHash) {
        throw const FormatException(
          'The original archive has changed since import. Re-import the comic to refresh its page index.',
        );
      }
      return CbzComicDocument(
        documentId: comic.id,
        displayName: comic.displayTitle,
        archivePath: cached.path,
        deleteArchiveOnClose: true,
        pages: pageEntries
            .map(
              (page) => ComicPageDescriptor(
                pageIndex: page.index,
                stableId: page.stableKey,
                archivePath: page.archivePath,
                uncompressedSize: page.uncompressedSize,
                crc32: page.crc32,
                role: page.role,
                doublePage: page.doublePage,
              ),
            )
            .toList(growable: false),
      );
    } catch (_) {
      await _deleteCachedFile(cached.path);
      rethrow;
    }
  }

  Future<void> _deleteCachedFile(String path) async {
    try {
      await storage.deleteCachedFile(path);
    } catch (_) {
      final file = File(path);
      if (await file.exists()) await file.delete();
    }
  }

  @override
  Future<void> relink(String comicId) async {
    final database = await databaseProvider();
    final comic = await database.getComicById(comicId);
    if (comic == null) {
      throw StateError('This comic is no longer in the library.');
    }
    final expectedHash = comic.sha256;
    if (expectedHash == null || expectedHash.isEmpty) {
      throw const FormatException(
        'This comic has no saved checksum. Remove and import it again.',
      );
    }
    final selected = await storage.pickComicFiles();
    for (final document in selected) {
      var cachedPath = '';
      try {
        final cached = await storage.copyToCache(document);
        cachedPath = cached.path;
        final digest = await crypto.sha256
            .bind(File(cached.path).openRead())
            .first;
        if (digest.toString() == expectedHash) {
          await database.updateComicSourceUri(comicId, document.uri);
          return;
        }
      } catch (_) {
        // One unavailable provider item must not block the remaining choices.
      } finally {
        if (cachedPath.isNotEmpty) {
          await _deleteCachedFile(cachedPath);
        }
      }
    }
    throw const FormatException(
      'None of the selected files matched the original comic. The library entry was not changed.',
    );
  }
}
