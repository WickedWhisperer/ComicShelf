import 'dart:io';

import 'package:comic_shelf/features/library/data/comic_shelf_database.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('reader bookmark schema migrations', () {
    test('upgrades a full historical schema v1 fixture through v11', () async {
      final directory = await Directory.systemTemp.createTemp(
        'comic-shelf-schema-v1-',
      );
      final database = ComicShelfDatabase(
        NativeDatabase(
          File('${directory.path}/comic-shelf.sqlite'),
          setup: (database) {
            database.execute('''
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
            database.execute('''
              CREATE TABLE comic_pages (
                id TEXT PRIMARY KEY NOT NULL,
                comic_id TEXT NOT NULL REFERENCES local_comics(id)
                  ON DELETE CASCADE,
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
            database.execute('''
              INSERT INTO local_comics (
                id, source_uri, file_name, file_size, imported_at,
                page_count, cover_path, sha256, series, title,
                issue_number, publisher, year
              ) VALUES (
                'legacy-comic', 'content://legacy/comic', 'legacy.cbz',
                4096, 100, 2, '/covers/legacy.jpg', 'legacy-hash',
                'Batman', 'I Am Gotham', '1', 'DC Comics', '2016'
              )
            ''');
            database.execute('''
              INSERT INTO comic_pages (
                id, comic_id, page_index, archive_path,
                uncompressed_size, compressed_size, crc32, role
              ) VALUES (
                'legacy-page-0', 'legacy-comic', 0, '001.jpg',
                2048, 1024, 12345, 'FrontCover'
              )
            ''');
            database.execute('PRAGMA user_version = 1');
          },
        ),
      );

      try {
        final version = await database
            .customSelect('PRAGMA user_version')
            .getSingle();
        expect(version.data['user_version'], 11);

        final comic = await database
            .customSelect(
              "SELECT file_name, series, title, issue_number, publisher, "
              "year, title_override FROM local_comics "
              "WHERE id = 'legacy-comic'",
            )
            .getSingle();
        expect(comic.data['file_name'], 'legacy.cbz');
        expect(comic.data['series'], 'Batman');
        expect(comic.data['title'], 'I Am Gotham');
        expect(comic.data['issue_number'], '1');
        expect(comic.data['publisher'], 'DC Comics');
        expect(comic.data['year'], '2016');
        expect(comic.data['title_override'], isNull);

        final page = await database
            .customSelect(
              "SELECT archive_path, page_index FROM comic_pages "
              "WHERE id = 'legacy-page-0'",
            )
            .getSingle();
        expect(page.data['archive_path'], '001.jpg');
        expect(page.data['page_index'], 0);

        final expectedTables = {
          'library_categories',
          'comic_reader_progress',
          'comic_reader_bookmarks',
          'publisher',
          'series',
          'issue',
          'metadata_field_provenance',
          'local_file_link',
          'metadata_field_candidate',
          'story_arc',
          'comic_event',
          'story_arc_issue',
          'comic_event_issue',
          'reading_order',
          'reading_order_entry',
          'reading_order_entry_progress',
          'comic_event_issue_progress',
          'story_arc_issue_progress',
        };
        final tables = await database
            .customSelect("SELECT name FROM sqlite_master WHERE type = 'table'")
            .get();
        final names = tables.map((row) => row.data['name']).toSet();
        expect(names, containsAll(expectedTables));
      } finally {
        await database.close();
        await directory.delete(recursive: true);
      }
    });

    test('upgrades a schema v2 database through v11', () async {
      final directory = await Directory.systemTemp.createTemp(
        'comic-shelf-schema-v2-',
      );
      final database = ComicShelfDatabase(
        NativeDatabase(
          File('${directory.path}/comic-shelf.sqlite'),
          setup: (database) {
            database.execute(
              'CREATE TABLE local_comics (id TEXT PRIMARY KEY NOT NULL)',
            );
            database.execute(
              "INSERT INTO local_comics (id) VALUES ('comic-1')",
            );
            database.execute('PRAGMA user_version = 2');
          },
        ),
      );

      try {
        final tables = await database
            .customSelect("SELECT name FROM sqlite_master WHERE type = 'table'")
            .get();
        final names = tables.map((row) => row.data['name']).toSet();

        expect(names, contains('comic_reader_progress'));
        expect(names, contains('comic_reader_bookmarks'));

        final version = await database
            .customSelect('PRAGMA user_version')
            .getSingle();
        expect(version.data['user_version'], 11);

        await database.addReaderBookmark(
          id: 'bookmark-1',
          comicId: 'comic-1',
          pageIndex: 3,
          label: 'Page 4',
        );
        final bookmarks = await database.getReaderBookmarks('comic-1');
        expect(bookmarks, hasLength(1));
        expect(bookmarks.single.pageIndex, 3);
      } finally {
        await database.close();
        await directory.delete(recursive: true);
      }
    });

    test('upgrades schema v3 without losing reader progress', () async {
      final directory = await Directory.systemTemp.createTemp(
        'comic-shelf-schema-v3-',
      );
      final database = ComicShelfDatabase(
        NativeDatabase(
          File('${directory.path}/comic-shelf.sqlite'),
          setup: (database) {
            database.execute(
              'CREATE TABLE local_comics (id TEXT PRIMARY KEY NOT NULL)',
            );
            database.execute(
              "INSERT INTO local_comics (id) VALUES ('comic-1')",
            );
            database.execute('''
              CREATE TABLE comic_reader_progress (
                comic_id TEXT PRIMARY KEY NOT NULL
                  REFERENCES local_comics(id) ON DELETE CASCADE,
                current_page_index INTEGER NOT NULL DEFAULT 0,
                updated_at INTEGER NOT NULL
              )
            ''');
            database.execute(
              "INSERT INTO comic_reader_progress "
              "(comic_id, current_page_index, updated_at) "
              "VALUES ('comic-1', 7, 1234)",
            );
            database.execute('PRAGMA user_version = 3');
          },
        ),
      );

      try {
        final progress = await database
            .customSelect(
              'SELECT current_page_index, updated_at '
              "FROM comic_reader_progress WHERE comic_id = 'comic-1'",
            )
            .getSingle();
        expect(progress.data['current_page_index'], 7);
        expect(progress.data['updated_at'], 1234);

        final bookmarkTables = await database
            .customSelect(
              "SELECT name FROM sqlite_master "
              "WHERE type = 'table' AND name = 'comic_reader_bookmarks'",
            )
            .get();
        expect(bookmarkTables, hasLength(1));

        await database.addReaderBookmark(
          id: 'bookmark-2',
          comicId: 'comic-1',
          pageIndex: 7,
          label: 'Resume point',
        );
        expect(await database.getReaderBookmarks('comic-1'), hasLength(1));
      } finally {
        await database.close();
        await directory.delete(recursive: true);
      }
    });

    test('upgrades schema v10 and creates story arc progress', () async {
      final directory = await Directory.systemTemp.createTemp(
        'comic-shelf-schema-v10-',
      );
      final database = ComicShelfDatabase(
        NativeDatabase(
          File('${directory.path}/comic-shelf.sqlite'),
          setup: (database) {
            database.execute('''
              CREATE TABLE story_arc_issue (
                arc_id TEXT NOT NULL,
                issue_id TEXT NOT NULL,
                position INTEGER NOT NULL,
                notes TEXT,
                PRIMARY KEY(arc_id, issue_id)
              )
            ''');
            database.execute(
              "INSERT INTO story_arc_issue VALUES ('arc-1', 'issue-1', 0, NULL)",
            );
            database.execute('PRAGMA user_version = 10');
          },
        ),
      );

      try {
        final version = await database
            .customSelect('PRAGMA user_version')
            .getSingle();
        expect(version.data['user_version'], 11);

        await database.setStoryArcIssueCompleted(
          arcId: 'arc-1',
          issueId: 'issue-1',
          completed: true,
        );
        expect(await database.getCompletedStoryArcIssueIds('arc-1'), {
          'issue-1',
        });

        await database.customStatement(
          "DELETE FROM story_arc_issue WHERE arc_id = 'arc-1' AND issue_id = 'issue-1'",
        );
        expect(await database.getCompletedStoryArcIssueIds('arc-1'), isEmpty);
      } finally {
        await database.close();
        await directory.delete(recursive: true);
      }
    });
  });
}
