import 'dart:io';

import 'package:comic_shelf/features/library/data/comic_shelf_database.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('reader bookmark schema migrations', () {
    test('upgrades a schema v2 database through v3 to v4', () async {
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
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'table'",
            )
            .get();
        final names = tables.map((row) => row.data['name']).toSet();

        expect(names, contains('comic_reader_progress'));
        expect(names, contains('comic_reader_bookmarks'));

        final version = await database
            .customSelect('PRAGMA user_version')
            .getSingle();
        expect(version.data['user_version'], 4);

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
  });
}
