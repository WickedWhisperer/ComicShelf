import 'dart:io';

import 'package:comic_shelf/features/catalogue/domain/catalogue_models.dart';
import 'package:comic_shelf/features/library/data/comic_shelf_database.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'upgrades schema v4 to v9 without replacing local comic records',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'comic-shelf-v4-',
      );
      final database = ComicShelfDatabase(
        NativeDatabase(
          File('${directory.path}/comic-shelf.sqlite'),
          setup: (db) {
            db.execute(
              'CREATE TABLE local_comics (id TEXT PRIMARY KEY NOT NULL)',
            );
            db.execute(
              "INSERT INTO local_comics (id) VALUES ('local-comic-1')",
            );
            db.execute('PRAGMA user_version = 4');
          },
        ),
      );

      try {
        final version = await database
            .customSelect('PRAGMA user_version')
            .getSingle();
        expect(version.data['user_version'], 9);

        final candidates = await database
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'metadata_field_candidate'",
            )
            .get();
        expect(candidates, hasLength(1));
        final readingOrders = await database
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'reading_order'",
            )
            .get();
        expect(readingOrders, hasLength(1));
        final progressTable = await database
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'reading_order_entry_progress'",
            )
            .get();
        expect(progressTable, hasLength(1));

        final local = await database
            .customSelect(
              "SELECT id FROM local_comics WHERE id = 'local-comic-1'",
            )
            .getSingle();
        expect(local.data['id'], 'local-comic-1');

        await database.insertSeries(
          const ComicSeries(
            id: 'series-1',
            title: 'Amazing Spider-Man',
            sortTitle: 'Amazing Spider-Man',
            startYear: 1963,
          ),
        );
        await database.insertIssue(
          const ComicIssue(
            id: 'issue-1',
            seriesId: 'series-1',
            displayNumber: '1/2',
          ),
        );
        expect(await database.getIssuesForSeries('series-1'), hasLength(1));
      } finally {
        await database.close();
        await directory.delete(recursive: true);
      }
    },
  );
}
