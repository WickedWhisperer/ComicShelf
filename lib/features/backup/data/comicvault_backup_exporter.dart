import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';

import '../../library/data/android_saf_storage.dart';
import '../../library/data/comic_shelf_database.dart';

class BackupExportResult {
  const BackupExportResult({
    required this.fileName,
    required this.sizeBytes,
    required this.createdAt,
    required this.scope,
    required this.statusSaved,
  });

  static const defaultScope =
      'Catalogue, library, tracking, bookmarks, reading lists, settings and source repositories';

  final String fileName;
  final int sizeBytes;
  final DateTime createdAt;
  final String scope;
  final bool statusSaved;
}

/// Creates a metadata-only backup. Comic bytes, SAF URIs, file paths,
/// credentials and sync transport state are deliberately excluded.
class ComicVaultBackupExporter {
  ComicVaultBackupExporter({
    required this.database,
    AndroidSafStorage? storage,
    DateTime Function()? clock,
  }) : storage = storage ?? AndroidSafStorage(),
       clock = clock ?? DateTime.now;

  static const formatVersion = 1;
  static const maximumBytes = 64 * 1024 * 1024;
  static const maximumRows = 200000;

  final ComicShelfDatabase database;
  final AndroidSafStorage storage;
  final DateTime Function() clock;

  Future<Uint8List> buildArchive({
    required String appVersion,
    DateTime? createdAt,
  }) async {
    final datasets = <String, Object?>{};

    Future<void> add(String path, String sql) async {
      final result = await database
          .customSelect('$sql LIMIT ${maximumRows + 1}')
          .get();
      if (result.length > maximumRows) {
        throw const FormatException('Backup dataset exceeds the row limit.');
      }
      datasets[path] = result
          .map((row) => Map<String, Object?>.from(row.data))
          .toList(growable: false);
    }

    // Read every dataset in one SQLite snapshot so concurrent mutations
    // cannot produce a backup containing mixed database states.
    await database.transaction(() async {
      await add('data/publishers.json', 'SELECT * FROM publisher ORDER BY id');
      await add('data/imprints.json', 'SELECT * FROM imprint ORDER BY id');
      await add('data/creators.json', 'SELECT * FROM creator ORDER BY id');
      await add('data/series.json', 'SELECT * FROM series ORDER BY id');
      await add('data/issues.json', 'SELECT * FROM issue ORDER BY id');
      await add(
        'data/issue_variants.json',
        'SELECT * FROM issue_variant ORDER BY id',
      );
      await add('data/editions.json', 'SELECT * FROM edition ORDER BY id');
      await add(
        'data/edition_issues.json',
        'SELECT * FROM edition_issue ORDER BY edition_id, issue_id',
      );
      await add(
        'data/issue_credits.json',
        'SELECT * FROM issue_credit ORDER BY issue_id, display_order',
      );
      await add(
        'data/external_identifiers.json',
        'SELECT * FROM external_identifier ORDER BY id',
      );
      await add('data/story_arcs.json', 'SELECT * FROM story_arc ORDER BY id');
      await add(
        'data/story_arc_issues.json',
        'SELECT * FROM story_arc_issue ORDER BY story_arc_id, sequence_index',
      );

      await add(
        'data/categories.json',
        'SELECT id, name, position, is_hidden, created_at FROM library_categories ORDER BY position, id',
      );
      await add(
        'data/library_series.json',
        'SELECT * FROM library_series ORDER BY id',
      );
      await add(
        'data/library_issues.json',
        'SELECT * FROM library_issue ORDER BY id',
      );
      await add(
        'data/local_library.json',
        '''SELECT sha256 AS contentSha256, file_name AS fileName,
                  file_size AS fileSize, imported_at AS importedAt,
                  page_count AS pageCount, series, title, issue_number AS issueNumber,
                  volume, publisher, summary, year,
                  title_override AS titleOverride, series_override AS seriesOverride,
                  issue_number_override AS issueNumberOverride,
                  volume_override AS volumeOverride,
                  publisher_override AS publisherOverride,
                  summary_override AS summaryOverride, year_override AS yearOverride
           FROM local_comics WHERE sha256 IS NOT NULL AND sha256 <> '' ORDER BY sha256''',
      );
      await add(
        'data/local_category_assignments.json',
        '''SELECT c.sha256 AS contentSha256, a.category_id AS categoryId
           FROM comic_category_assignments a
           JOIN local_comics c ON c.id = a.comic_id
           WHERE c.sha256 IS NOT NULL AND c.sha256 <> ''
           ORDER BY c.sha256, a.category_id''',
      );
      await add(
        'data/local_file_links.json',
        '''SELECT c.sha256 AS contentSha256, l.target_type AS targetType,
                  l.target_id AS targetId, l.match_confidence AS matchConfidence,
                  l.match_source AS matchSource, l.linked_at AS linkedAt
           FROM local_file_link l
           JOIN local_comics c ON c.id = l.local_comic_id
           WHERE c.sha256 IS NOT NULL AND c.sha256 <> ''
           ORDER BY c.sha256, l.target_type, l.target_id''',
      );
      await add(
        'data/tracking.json',
        'SELECT * FROM user_series_state ORDER BY series_id',
      );
      await add(
        'data/issue_tracking.json',
        'SELECT * FROM user_issue_state ORDER BY issue_id',
      );
      await add(
        'data/read_sessions.json',
        'SELECT * FROM read_session ORDER BY id',
      );
      await add('data/lists.json', 'SELECT * FROM reading_list ORDER BY id');
      await add(
        'data/list_items.json',
        'SELECT * FROM reading_list_item ORDER BY reading_list_id, sequence_index',
      );
      await add(
        'data/bookmarks.json',
        '''SELECT c.sha256 AS contentSha256, b.page_index AS pageIndex,
                  b.label, b.created_at AS createdAt
           FROM comic_reader_bookmarks b
           JOIN local_comics c ON c.id = b.comic_id
           WHERE c.sha256 IS NOT NULL AND c.sha256 <> ''
           ORDER BY c.sha256, b.page_index''',
      );
      await add(
        'data/local_reading_progress.json',
        '''SELECT c.sha256 AS contentSha256,
                  p.current_page_index AS currentPageIndex,
                  p.updated_at AS updatedAt
           FROM comic_reader_progress p
           JOIN local_comics c ON c.id = p.comic_id
           WHERE c.sha256 IS NOT NULL AND c.sha256 <> ''
           ORDER BY c.sha256''',
      );
      await add(
        'data/settings.json',
        'SELECT preference_key AS key, preference_value AS value FROM library_preferences ORDER BY preference_key',
      );
      await add(
        'data/source_repositories.json',
        'SELECT id, name, kind, base_uri AS baseUri, is_enabled AS isEnabled, added_at AS addedAt FROM comic_sources ORDER BY id',
      );
      await add(
        'data/saved_source_searches.json',
        'SELECT id, source_id AS sourceId, query, created_at AS createdAt FROM source_saved_searches ORDER BY id',
      );
      await add(
        'data/metadata_providers.json',
        'SELECT id, display_name AS displayName, is_enabled AS isEnabled, configured_at AS configuredAt FROM metadata_provider_config ORDER BY id',
      );
    });

    final sourceRepositories =
        datasets['data/source_repositories.json']!
            as List<Map<String, Object?>>;
    datasets['data/source_repositories.json'] = sourceRepositories
        .map((row) {
          final raw = row['baseUri'];
          if (raw is! String) return row;
          final uri = Uri.tryParse(raw);
          if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
            return {...row, 'baseUri': null};
          }
          return {
            ...row,
            'baseUri': Uri(
              scheme: uri.scheme,
              host: uri.host,
              port: uri.hasPort ? uri.port : null,
              path: uri.path,
            ).toString(),
          };
        })
        .toList(growable: false);

    final userLibrary = <String, Object?>{
      'categories': datasets.remove('data/categories.json'),
      'series': datasets.remove('data/library_series.json'),
      'issues': datasets.remove('data/library_issues.json'),
      'localComics': datasets.remove('data/local_library.json'),
      'localCategoryAssignments': datasets.remove(
        'data/local_category_assignments.json',
      ),
      'localFileLinks': datasets.remove('data/local_file_links.json'),
    };
    final tracking = <String, Object?>{
      'series': datasets.remove('data/tracking.json'),
      'issues': datasets.remove('data/issue_tracking.json'),
      'localReadingProgress': datasets.remove(
        'data/local_reading_progress.json',
      ),
    };
    final lists = <String, Object?>{
      'lists': datasets.remove('data/lists.json'),
      'items': datasets.remove('data/list_items.json'),
    };
    final settings = <String, Object?>{
      'preferences': datasets.remove('data/settings.json'),
      'metadataProviders': datasets.remove('data/metadata_providers.json'),
      'savedSourceSearches': datasets.remove('data/saved_source_searches.json'),
    };
    datasets['data/user_library.json'] = userLibrary;
    datasets['data/tracking.json'] = tracking;
    datasets['data/lists.json'] = lists;
    datasets['data/settings.json'] = settings;

    final datasetBytes = <String, List<int>>{};
    final checksums = <String, String>{};
    var totalBytes = 0;
    for (final entry in datasets.entries) {
      final bytes = utf8.encode(jsonEncode(entry.value));
      totalBytes += bytes.length;
      if (totalBytes > maximumBytes) {
        throw const FormatException(
          'Backup exceeds the 64 MiB uncompressed size limit.',
        );
      }
      datasetBytes[entry.key] = bytes;
      checksums[entry.key] = sha256.convert(bytes).toString();
    }

    final manifestBytes = utf8.encode(
      jsonEncode({
        'format': 'comicvault-backup',
        'formatVersion': formatVersion,
        'createdAt': (createdAt ?? clock()).toUtc().toIso8601String(),
        'appVersion': appVersion,
        'databaseSchemaVersion': database.schemaVersion,
        'includes': [
          'catalogue',
          'library',
          'tracking',
          'bookmarks',
          'lists',
          'settings',
          'sourceRepositories',
          'localReadingProgress',
        ],
        'excludes': [
          'comicFiles',
          'comicPageBytes',
          'absolutePaths',
          'safUris',
          'coverCachePaths',
          'sourceCredentials',
          'oauthTokens',
          'syncTokens',
          'syncOutbox',
          'syncCheckpoints',
        ],
        'checksums': checksums,
      }),
    );
    totalBytes += manifestBytes.length;
    if (totalBytes > maximumBytes) {
      throw const FormatException(
        'Backup exceeds the 64 MiB uncompressed size limit.',
      );
    }

    final archive = Archive()
      ..addFile(ArchiveFile.bytes('manifest.json', manifestBytes));
    for (final entry in datasetBytes.entries) {
      archive.addFile(ArchiveFile.bytes(entry.key, entry.value));
    }

    final encoded = ZipEncoder().encode(archive);
    if (encoded.length > maximumBytes) {
      throw const FormatException(
        'Backup exceeds the 64 MiB archive size limit.',
      );
    }
    return Uint8List.fromList(encoded);
  }

  Future<BackupExportResult?> exportToUserSelectedFile({
    required String appVersion,
  }) async {
    final createdAt = clock().toUtc();
    final bytes = await buildArchive(
      appVersion: appVersion,
      createdAt: createdAt,
    );
    final timestamp = createdAt.toIso8601String().replaceAll(':', '-');
    final fileName = 'ComicShelf-$timestamp.comicvault';
    final saved = await storage.saveBackup(bytes, fileName: fileName);
    if (!saved) return null;

    var statusSaved = true;
    try {
      await database.transaction(() async {
        await database.saveLibraryPreference(
          'backup.lastExportAt',
          createdAt.toIso8601String(),
        );
        await database.saveLibraryPreference(
          'backup.lastExportSizeBytes',
          bytes.length.toString(),
        );
        await database.saveLibraryPreference(
          'backup.lastExportScope',
          BackupExportResult.defaultScope,
        );
        await database.saveLibraryPreference(
          'backup.lastExportFileName',
          fileName,
        );
      });
    } catch (_) {
      statusSaved = false;
    }

    return BackupExportResult(
      fileName: fileName,
      sizeBytes: bytes.length,
      createdAt: createdAt,
      scope: BackupExportResult.defaultScope,
      statusSaved: statusSaved,
    );
  }
}
