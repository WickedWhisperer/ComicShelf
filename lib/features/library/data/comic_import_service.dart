import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'package:crypto/crypto.dart' as crypto;
import 'package:path_provider/path_provider.dart';

import '../domain/comic_import_candidate.dart';
import 'android_saf_storage.dart';
import 'cbz_archive_indexer.dart';
import 'comic_shelf_database.dart';

class ComicImportService {
  ComicImportService({required this.storage, required this.database});

  static const int maximumArchiveBytes = 512 * 1024 * 1024;

  final AndroidSafStorage storage;
  final ComicShelfDatabase database;

  Future<ComicImportScanResult> scanDocuments(
    List<SafDocument> documents, {
    void Function(int completed, int total)? onProgress,
    bool Function()? shouldCancel,
  }) async {
    final candidates = <ComicImportCandidate>[];
    final failures = <ComicImportFailure>[];
    final seenUris = <String>{};
    final seenHashes = <String>{};
    final supportDirectory = await getApplicationSupportDirectory();
    final coverDirectory = Directory('${supportDirectory.path}/comic_covers');

    // Scan sequentially. A large import batch must not create an unbounded
    // number of archive decoders or decompression tasks.
    var completed = 0;
    var cancelled = false;
    for (final document in documents) {
      if (shouldCancel?.call() ?? false) {
        cancelled = true;
        break;
      }
      CachedSafDocument? cached;
      String? generatedCover;
      try {
        if (!seenUris.add(document.uri)) {
          candidates.add(
            _duplicateCandidate(
              document,
              'This document was selected more than once.',
            ),
          );
          continue;
        }
        final lowerName = document.name.toLowerCase();
        if (!lowerName.endsWith('.cbz') && !lowerName.endsWith('.zip')) {
          throw const FormatException(
            'Only CBZ and ZIP archives are supported in this import step.',
          );
        }
        if (document.size != null && document.size! > maximumArchiveBytes) {
          throw const FormatException(
            'The selected archive exceeds the 512 MiB import limit.',
          );
        }

        if (await database.containsSourceUri(document.uri)) {
          candidates.add(
            _duplicateCandidate(
              document,
              'This exact document is already in your library.',
            ),
          );
          continue;
        }

        cached = await storage.copyToCache(
          document,
          maximumBytes: maximumArchiveBytes,
        );
        final archiveFile = File(cached.path);
        final digest = await crypto.sha256.bind(archiveFile.openRead()).first;
        final hash = digest.toString();

        if (seenHashes.contains(hash) || await database.containsHash(hash)) {
          candidates.add(
            ComicImportCandidate(
              id: _newId(),
              sourceUri: document.uri,
              fileName: cached.name,
              fileSize: cached.size,
              importedAt: DateTime.now(),
              sha256: hash,
              pages: const [],
              coverPath: '',
              duplicate: true,
              warning: 'An identical archive is already in your library.',
            ),
          );
          continue;
        }

        final id = _newId();
        final index = await compute(
          _indexArchiveInWorker,
          _ArchiveIndexRequest(
            archivePath: cached.path,
            comicId: id,
            coverDirectoryPath: coverDirectory.path,
          ),
          debugLabel: 'ComicShelf CBZ archive indexing',
        );
        generatedCover = index.coverPath;
        seenHashes.add(hash);
        var warning = index.warning;
        if (!document.persisted) {
          final grantWarning =
              'Android did not confirm a persistent access grant. If the file becomes unavailable, select it again.';
          warning = warning == null ? grantWarning : '$warning $grantWarning';
        }

        candidates.add(
          ComicImportCandidate(
            id: id,
            sourceUri: document.uri,
            fileName: cached.name,
            fileSize: cached.size,
            importedAt: DateTime.now(),
            sha256: hash,
            pages: index.pages,
            coverPath: index.coverPath,
            metadata: index.metadata,
            warning: warning,
          ),
        );
      } catch (error) {
        if (generatedCover != null) {
          await _deleteFile(generatedCover);
        }
        failures.add(
          ComicImportFailure(
            fileName: document.name,
            message: _friendlyError(error),
          ),
        );
      } finally {
        if (cached != null) {
          try {
            await storage.deleteCachedFile(cached.path);
          } catch (_) {
            final temporaryFile = File(cached.path);
            if (await temporaryFile.exists()) await temporaryFile.delete();
          }
        }
        completed++;
        onProgress?.call(completed, documents.length);
      }
    }

    return ComicImportScanResult(
      candidates: List.unmodifiable(candidates),
      failures: List.unmodifiable(failures),
      cancelled: cancelled,
    );
  }

  Future<int> importCandidates(List<ComicImportCandidate> candidates) async {
    var imported = 0;
    for (var index = 0; index < candidates.length; index++) {
      final candidate = candidates[index];
      if (candidate.duplicate) continue;
      try {
        await database.insertImportedComic(candidate);
        imported++;
      } catch (_) {
        try {
          await discardCandidates(candidates.skip(index).toList());
        } catch (_) {
          // Preserve the database error; orphaned thumbnails can be pruned later.
        }
        rethrow;
      }
    }
    return imported;
  }

  Future<void> discardCandidates(List<ComicImportCandidate> candidates) async {
    for (final candidate in candidates) {
      if (candidate.coverPath.isNotEmpty && !candidate.duplicate) {
        await _deleteFile(candidate.coverPath);
      }
    }
  }

  ComicImportCandidate _duplicateCandidate(
    SafDocument document,
    String warning,
  ) {
    return ComicImportCandidate(
      id: _newId(),
      sourceUri: document.uri,
      fileName: document.name,
      fileSize: document.size ?? 0,
      importedAt: DateTime.now(),
      sha256: '',
      pages: const [],
      coverPath: '',
      duplicate: true,
      warning: warning,
    );
  }

  Future<void> _deleteFile(String path) async {
    final file = File(path);
    if (await file.exists()) await file.delete();
  }

  String _friendlyError(Object error) {
    if (error is FormatException) return error.message;
    if (error is PlatformException) {
      return error.message ?? 'Android could not read the selected document.';
    }
    if (error is FileSystemException) {
      return 'The selected document could not be read. Its permission may have been revoked.';
    }
    return 'The archive could not be imported. It may be damaged, encrypted or unsupported.';
  }

  String _newId() {
    final random = Random.secure();
    final suffix = List<int>.generate(
      16,
      (_) => random.nextInt(256),
    ).map((value) => value.toRadixString(16).padLeft(2, '0')).join();
    return '${DateTime.now().microsecondsSinceEpoch}-$suffix';
  }
}

class _ArchiveIndexRequest {
  const _ArchiveIndexRequest({
    required this.archivePath,
    required this.comicId,
    required this.coverDirectoryPath,
  });

  final String archivePath;
  final String comicId;
  final String coverDirectoryPath;
}

Future<ComicArchiveIndex> _indexArchiveInWorker(_ArchiveIndexRequest request) {
  return ComicArchiveIndexer(
    coverDirectory: Directory(request.coverDirectoryPath),
  ).index(archivePath: request.archivePath, comicId: request.comicId);
}
