import 'dart:io';

import 'package:comic_shelf/features/catalogue/domain/catalogue_models.dart';
import 'package:comic_shelf/features/library/data/comic_shelf_database.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'upgrades schema v4 to v10 without replacing local comic records',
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
        expect(version.data['user_version'], 10);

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
              "SELECT name FROM sqlite_master WHERE type = 'table' "
              "AND name = 'reading_order_entry_progress'",
            )
            .get();
        expect(progressTable, hasLength(1));

        final eventProgressTable = await database
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'table' "
              "AND name = 'comic_event_issue_progress'",
            )
            .get();
        expect(eventProgressTable, hasLength(1));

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

  test(
    'upgrades schema v8 while preserving existing reading-order entries',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'comic-shelf-schema-v8-',
      );
      final database = ComicShelfDatabase(
        NativeDatabase(
          File('${directory.path}/comic-shelf.sqlite'),
          setup: (db) {
            db.execute('''
              CREATE TABLE reading_order_entry (
                id TEXT PRIMARY KEY NOT NULL,
                reading_order_id TEXT NOT NULL,
                issue_id TEXT,
                position INTEGER NOT NULL,
                role TEXT NOT NULL,
                display_label TEXT NOT NULL,
                notes TEXT
              )
            ''');
            db.execute('''
              INSERT INTO reading_order_entry (
                id, reading_order_id, issue_id, position, role, display_label
              ) VALUES (
                'entry-v8', 'order-v8', NULL, 0, 'tieIn', 'Unavailable issue'
              )
            ''');
            db.execute('PRAGMA user_version = 8');
          },
        ),
      );

      try {
        final version = await database
            .customSelect('PRAGMA user_version')
            .getSingle();
        expect(version.data['user_version'], 10);

        final entry = await database
            .customSelect(
              "SELECT id, display_label FROM reading_order_entry "
              "WHERE id = 'entry-v8'",
            )
            .getSingle();
        expect(entry.data['display_label'], 'Unavailable issue');

        final progressTable = await database
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'table' "
              "AND name = 'reading_order_entry_progress'",
            )
            .get();
        expect(progressTable, hasLength(1));

        final eventProgressTable = await database
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'table' "
              "AND name = 'comic_event_issue_progress'",
            )
            .get();
        expect(eventProgressTable, hasLength(1));
      } finally {
        await database.close();
        await directory.delete(recursive: true);
      }
    },
  );

  test('upgrades schema v9 with event-membership progress', () async {
    final directory = await Directory.systemTemp.createTemp(
      'comic-shelf-schema-v9-',
    );
    final database = ComicShelfDatabase(
      NativeDatabase(
        File('${directory.path}/comic-shelf.sqlite'),
        setup: (db) {
          db.execute('''
            CREATE TABLE comic_event (
              id TEXT PRIMARY KEY NOT NULL,
              title TEXT NOT NULL
            )
          ''');
          db.execute('''
            CREATE TABLE comic_event_issue (
              event_id TEXT NOT NULL,
              issue_id TEXT NOT NULL,
              position INTEGER NOT NULL,
              role TEXT NOT NULL,
              notes TEXT,
              PRIMARY KEY(event_id, issue_id)
            )
          ''');
          db.execute(
            "INSERT INTO comic_event (id, title) VALUES ('event-v9', 'Event')",
          );
          db.execute('''
            INSERT INTO comic_event_issue (
              event_id, issue_id, position, role
            ) VALUES ('event-v9', 'issue-v9', 0, 'main')
          ''');
          db.execute('PRAGMA user_version = 9');
        },
      ),
    );

    try {
      final version = await database
          .customSelect('PRAGMA user_version')
          .getSingle();
      expect(version.data['user_version'], 10);

      await database.setComicEventIssueCompleted(
        eventId: 'event-v9',
        issueId: 'issue-v9',
        completed: true,
      );
      expect(
        await database.getCompletedComicEventIssueIds('event-v9'),
        {'issue-v9'},
      );

      await database.customStatement(
        "DELETE FROM comic_event_issue WHERE event_id = 'event-v9' AND issue_id = 'issue-v9'",
      );
      expect(
        await database.getCompletedComicEventIssueIds('event-v9'),
        isEmpty,
      );
    } finally {
      await database.close();
      await directory.delete(recursive: true);
    }
  });

}
