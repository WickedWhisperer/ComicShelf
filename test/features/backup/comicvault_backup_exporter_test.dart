import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:comic_shelf/features/backup/data/comicvault_backup_exporter.dart';
import 'package:comic_shelf/features/library/data/android_saf_storage.dart';
import 'package:comic_shelf/features/library/data/comic_shelf_database.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late ComicShelfDatabase database;

  setUp(() {
    database = ComicShelfDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await database.close();
  });

  test('exports metadata and excludes comic bytes and private paths', () async {
    await database.customStatement(
      "INSERT INTO publisher (id, name, slug, created_at) VALUES ('pub-1', 'Example Press', 'example-press', 1)",
    );
    await database.customStatement(
      "INSERT INTO series (id, title, sort_title, publisher_id, created_at, updated_at) VALUES ('series-1', 'Example Series', 'example series', 'pub-1', 1, 1)",
    );
    await database.customStatement(
      "INSERT INTO issue (id, series_id, display_number, created_at, updated_at) VALUES ('issue-1', 'series-1', '1A', 1, 1)",
    );
    await database.customStatement(
      "INSERT INTO library_series (id, series_id, added_at) VALUES ('library-series-1', 'series-1', 1)",
    );
    await database.customStatement(
      "INSERT INTO user_issue_state (issue_id, read_status, current_page, progress, ownership_status, updated_at) VALUES ('issue-1', 'read', 12, 1, 'owned', 2)",
    );
    await database.customStatement(
      '''INSERT INTO local_comics
         (id, source_uri, file_name, file_size, imported_at, page_count, cover_path, sha256, series, title)
         VALUES ('local-1', 'content://private/document/secret', 'issue.cbz', 100, 1, 2,
                 '/private/cache/cover.jpg', 'abc123', 'Example Series', 'Issue One')''',
    );
    await database.customStatement(
      "INSERT INTO comic_reader_progress (comic_id, current_page_index, updated_at) VALUES ('local-1', 1, 3)",
    );
    await database.customStatement(
      "INSERT INTO comic_reader_bookmarks (id, comic_id, page_index, label, created_at) VALUES ('bookmark-1', 'local-1', 1, 'Favourite page', 3)",
    );
    await database.customStatement(
      "INSERT INTO comic_pages (id, comic_id, page_index, archive_path, uncompressed_size, compressed_size, crc32) VALUES ('page-1', 'local-1', 0, 'secret/page.jpg', 20, 10, 1)",
    );
    await database.customStatement(
      "INSERT INTO comic_sources (id, name, kind, base_uri, is_enabled, added_at) VALUES ('source-1', 'Example', 'http', 'https://reader:password@example.org/api?token=secret#private', 1, 1)",
    );
    await database.customStatement(
      "INSERT INTO library_preferences (preference_key, preference_value) VALUES ('theme', 'dark')",
    );
    await database.customStatement(
      "INSERT INTO sync_outbox (event_id, device_id, entity_type, entity_id, operation, payload_json, created_at, schema_version, next_attempt_at) VALUES ('event-1', 'device-1', 'library_category', 'cat-1', 'upsert', '{}', 1, 1, 1)",
    );

    final bytes = await ComicVaultBackupExporter(
      database: database,
      clock: () => DateTime.utc(2026, 12, 13),
    ).buildArchive(appVersion: '1.0.0+1');
    final archive = ZipDecoder().decodeBytes(bytes);
    final files = {
      for (final file in archive.files)
        file.name: utf8.decode(file.content as List<int>),
    };

    final manifest =
        jsonDecode(files['manifest.json']!) as Map<String, dynamic>;
    expect(manifest['format'], 'comicvault-backup');
    expect(manifest['formatVersion'], 1);
    expect(manifest['databaseSchemaVersion'], database.schemaVersion);
    final checksums = manifest['checksums'] as Map<String, dynamic>;
    expect(
      checksums['data/series.json'],
      sha256.convert(utf8.encode(files['data/series.json']!)).toString(),
    );
    expect(files['data/series.json'], contains('Example Series'));
    expect(files['data/tracking.json'], contains('owned'));
    expect(files['data/tracking.json'], contains('abc123'));
    expect(files['data/bookmarks.json'], contains('Favourite page'));
    expect(files['data/settings.json'], contains('dark'));
    expect(files.containsKey('data/user_library.json'), isTrue);
    expect(
      files['data/source_repositories.json'],
      contains('https://example.org/api'),
    );
    expect(files['data/source_repositories.json'], isNot(contains('password')));
    expect(
      files['data/source_repositories.json'],
      isNot(contains('token=secret')),
    );

    final allContents = files.values.join('\n');
    expect(allContents, isNot(contains('content://private')));
    expect(allContents, isNot(contains('/private/cache')));
    expect(allContents, isNot(contains('secret/page.jpg')));
    expect(allContents, isNot(contains('event-1')));
    expect(files.containsKey('data/comic_pages.json'), isFalse);
  });

  test(
    'persists last backup time, size, filename and scope after export',
    () async {
      final storage = _FakeAndroidSafStorage();
      final createdAt = DateTime.utc(2026, 12, 13, 10);

      final result = await ComicVaultBackupExporter(
        database: database,
        storage: storage,
        clock: () => createdAt,
      ).exportToUserSelectedFile(appVersion: '1.0.0+1');

      expect(result, isNotNull);
      final exportResult = result!;
      expect(exportResult.createdAt, createdAt);
      expect(exportResult.sizeBytes, storage.savedBytes!.length);
      expect(exportResult.fileName, storage.savedFileName);
      expect(storage.savedFileName, endsWith('.comicvault'));
      expect(
        await database.getLibraryPreference('backup.lastExportAt'),
        createdAt.toIso8601String(),
      );
      expect(
        await database.getLibraryPreference('backup.lastExportSizeBytes'),
        storage.savedBytes!.length.toString(),
      );
      expect(
        await database.getLibraryPreference('backup.lastExportScope'),
        BackupExportResult.defaultScope,
      );
      expect(
        await database.getLibraryPreference('backup.lastExportFileName'),
        storage.savedFileName,
      );
    },
  );

  test(
    'does not record a backup when the user cancels destination selection',
    () async {
      final storage = _FakeAndroidSafStorage(shouldSave: false);

      final result = await ComicVaultBackupExporter(
        database: database,
        storage: storage,
      ).exportToUserSelectedFile(appVersion: '1.0.0+1');

      expect(result, isNull);
      expect(
        await database.getLibraryPreference('backup.lastExportAt'),
        isNull,
      );
    },
  );
}

class _FakeAndroidSafStorage extends AndroidSafStorage {
  _FakeAndroidSafStorage({this.shouldSave = true});

  final bool shouldSave;
  Uint8List? savedBytes;
  String? savedFileName;

  @override
  Future<bool> saveBackup(Uint8List bytes, {required String fileName}) async {
    savedBytes = bytes;
    savedFileName = fileName;
    return shouldSave;
  }
}
