import 'dart:io';

import 'package:comic_shelf/features/library/data/comic_shelf_database.dart';
import 'package:comic_shelf/features/sync/data/sync_database_extension.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'upgrades schema v10 to v15 without replacing existing records',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'comic-shelf-sync-v10-',
      );
      final database = ComicShelfDatabase(
        NativeDatabase(
          File('${directory.path}/comic-shelf.sqlite'),
          setup: (db) {
            db.execute(
              'CREATE TABLE local_comics (id TEXT PRIMARY KEY NOT NULL)',
            );
            db.execute(
              "INSERT INTO local_comics (id) VALUES ('existing-comic')",
            );
            db.execute(
              'CREATE TABLE user_issue_state (issue_id TEXT PRIMARY KEY NOT NULL)',
            );
            db.execute(
              '''CREATE TABLE reading_list (id TEXT PRIMARY KEY NOT NULL, title TEXT NOT NULL, list_type TEXT NOT NULL DEFAULT 'custom', story_arc_id TEXT, created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL)''',
            );
            db.execute('PRAGMA user_version = 10');
          },
        ),
      );

      try {
        final version = await database
            .customSelect('PRAGMA user_version')
            .getSingle();
        expect(version.data['user_version'], 15);
        final conflictTable = await database
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'sync_conflict_copy'",
            )
            .getSingleOrNull();
        expect(conflictTable, isNotNull);
        final fieldClockTable = await database
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'sync_field_clock'",
            )
            .getSingleOrNull();
        expect(fieldClockTable, isNotNull);

        final tables = await database
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'table' "
              "AND name IN ('sync_device', 'sync_outbox', 'sync_checkpoint', 'sync_applied_event', 'sync_entity_clock')",
            )
            .get();
        expect(tables, hasLength(5));

        final manualStateColumn = await database
            .customSelect('PRAGMA table_info(user_issue_state)')
            .get();
        final readingListColumns = await database
            .customSelect('PRAGMA table_info(reading_list)')
            .get();
        expect(
          readingListColumns.any((row) => row.data['name'] == 'revision'),
          isTrue,
        );

        expect(
          manualStateColumn.any(
            (row) => row.data['name'] == 'read_state_is_manual',
          ),
          isTrue,
        );

        final comic = await database
            .customSelect(
              "SELECT id FROM local_comics WHERE id = 'existing-comic'",
            )
            .getSingle();
        expect(comic.data['id'], 'existing-comic');

        final deviceId = await database.getOrCreateSyncDeviceId();
        expect(deviceId, isNotEmpty);
      } finally {
        await database.close();
        await directory.delete(recursive: true);
      }
    },
  );
}
