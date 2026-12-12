import 'dart:io';

import 'package:comic_shelf/features/library/data/comic_shelf_database.dart';
import 'package:comic_shelf/features/sync/data/sync_database_extension.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'upgrades schema v10 to v11 without replacing existing records',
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
            db.execute('PRAGMA user_version = 10');
          },
        ),
      );

      try {
        final version = await database
            .customSelect('PRAGMA user_version')
            .getSingle();
        expect(version.data['user_version'], 11);

        final tables = await database
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'table' "
              "AND name IN ('sync_device', 'sync_outbox', 'sync_checkpoint')",
            )
            .get();
        expect(tables, hasLength(3));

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
