import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';

import '../domain/comic_import_candidate.dart';
import '../domain/local_comic.dart';

class ComicShelfDatabase extends GeneratedDatabase {
  ComicShelfDatabase(QueryExecutor executor) : super(executor);

  static Future<ComicShelfDatabase> open() async {
    final directory = await getApplicationSupportDirectory();
    final databaseFile = File('${directory.path}/comic_shelf.sqlite');
    return ComicShelfDatabase(NativeDatabase.createInBackground(databaseFile));
  }

  @override
  int get schemaVersion => 1;

  @override
  Iterable<TableInfo<Table, dynamic>> get allTables => const [];

  @override
  Iterable<DatabaseSchemaEntity> get allSchemaEntities => const [];

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (migrator) async {
          await customStatement('''
            CREATE TABLE local_comics (
              id TEXT PRIMARY KEY NOT NULL,
              source_uri TEXT NOT NULL UNIQUE,
              file_name TEXT NOT NULL,
              file_size INTEGER NOT NULL,
              imported_at INTEGER NOT NULL,
              page_count INTEGER NOT NULL,
              cover_path TEXT NOT NULL,
              sha256 TEXT NOT NULL,
              series TEXT,
              title TEXT,
              issue_number TEXT,
              volume TEXT,
              publisher TEXT,
              summary TEXT,
              year TEXT,
              comicinfo_xml TEXT,
              metadata_warning TEXT
            )
          ''');
          await customStatement('''
            CREATE TABLE comic_pages (
              id TEXT PRIMARY KEY NOT NULL,
              comic_id TEXT NOT NULL REFERENCES local_comics(id) ON DELETE CASCADE,
              page_index INTEGER NOT NULL,
              archive_path TEXT NOT NULL,
              uncompressed_size INTEGER NOT NULL,
              compressed_size INTEGER NOT NULL,
              crc32 INTEGER NOT NULL,
              role TEXT,
              double_page INTEGER NOT NULL DEFAULT 0,
              UNIQUE(comic_id, page_index)
            )
          ''');
          await customStatement(
            'CREATE INDEX comic_pages_comic_order ON comic_pages(comic_id, page_index)',
          );
          await customStatement(
            'CREATE INDEX local_comics_imported_at ON local_comics(imported_at DESC)',
          );
          await customStatement(
            'CREATE INDEX local_comics_sha256 ON local_comics(sha256)',
          );
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
          await customStatement('PRAGMA journal_mode = WAL');
        },
      );

  Future<List<LocalComic>> getLibrary() async {
    final rows = await customSelect(
      'SELECT * FROM local_comics ORDER BY imported_at DESC, file_name COLLATE NOCASE',
    ).get();
    return rows.map((row) {
      final data = row.data;
      return LocalComic(
        id: data['id'] as String,
        sourceUri: data['source_uri'] as String,
        fileName: data['file_name'] as String,
        fileSize: data['file_size'] as int,
        importedAt: DateTime.fromMillisecondsSinceEpoch(
          data['imported_at'] as int,
        ),
        pageCount: data['page_count'] as int,
        coverPath: data['cover_path'] as String,
        sha256: data['sha256'] as String,
        series: data['series'] as String?,
        title: data['title'] as String?,
        issueNumber: data['issue_number'] as String?,
        volume: data['volume'] as String?,
        publisher: data['publisher'] as String?,
        summary: data['summary'] as String?,
        year: data['year'] as String?,
      );
    }).toList(growable: false);
  }

  Future<bool> containsSourceUri(String uri) async {
    final rows = await customSelect(
      'SELECT 1 AS found FROM local_comics WHERE source_uri = ? LIMIT 1',
      variables: [Variable.withString(uri)],
    ).get();
    return rows.isNotEmpty;
  }

  Future<bool> containsHash(String hash) async {
    final rows = await customSelect(
      'SELECT 1 AS found FROM local_comics WHERE sha256 = ? LIMIT 1',
      variables: [Variable.withString(hash)],
    ).get();
    return rows.isNotEmpty;
  }

  Future<void> insertImportedComic(ComicImportCandidate candidate) async {
    await transaction(() async {
      final metadata = candidate.metadata;
      await customInsert(
        '''
          INSERT INTO local_comics (
            id, source_uri, file_name, file_size, imported_at, page_count,
            cover_path, sha256, series, title, issue_number, volume,
            publisher, summary, year, comicinfo_xml, metadata_warning
          ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ''',
        variables: [
          Variable.withString(candidate.id),
          Variable.withString(candidate.sourceUri),
          Variable.withString(candidate.fileName),
          Variable.withInt(candidate.fileSize),
          Variable.withInt(candidate.importedAt.millisecondsSinceEpoch),
          Variable.withInt(candidate.pages.length),
          Variable.withString(candidate.coverPath),
          Variable.withString(candidate.sha256),
          Variable.withString(metadata?.series),
          Variable.withString(metadata?.title),
          Variable.withString(metadata?.issueNumber),
          Variable.withString(metadata?.volume),
          Variable.withString(metadata?.publisher),
          Variable.withString(metadata?.summary),
          Variable.withString(metadata?.year),
          Variable.withString(metadata?.rawXml),
          Variable.withString(candidate.warning),
        ],
      );

      for (final page in candidate.pages) {
        await customInsert(
          '''
            INSERT INTO comic_pages (
              id, comic_id, page_index, archive_path, uncompressed_size,
              compressed_size, crc32, role, double_page
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
          ''',
          variables: [
            Variable.withString(page.stableKey),
            Variable.withString(candidate.id),
            Variable.withInt(page.index),
            Variable.withString(page.archivePath),
            Variable.withInt(page.uncompressedSize),
            Variable.withInt(page.compressedSize),
            Variable.withInt(page.crc32),
            Variable.withString(page.role),
            Variable.withInt(page.doublePage ? 1 : 0),
          ],
        );
      }
    });
  }

  Future<int> countComics() async {
    final row = await customSelect(
      'SELECT COUNT(*) AS total FROM local_comics',
    ).getSingle();
    return row.data['total'] as int;
  }
}
