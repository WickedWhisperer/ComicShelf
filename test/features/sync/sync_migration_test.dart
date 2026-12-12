import 'dart:io';

import 'package:comic_shelf/features/library/data/comic_shelf_database.dart';
import 'package:comic_shelf/features/sync/data/sync_database_extension.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'upgrades schema v10 to v12 without replacing existing records',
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
            db.execute('PRAGMA user_version = 10');
          },
        ),
      );

      try {
        final version = await database
            .customSelect('PRAGMA user_version')
            .getSingle();
        expect(version.data['user_version'], 12);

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
        expect(
          manualStateColumn.any(
            (row) => row.data['name'] == 'read_state_is_manual',
          ),
          isTrue,
        );

 FLUTTER_ROOT: /opt/hostedtoolcache/flutter/stable-3.50.3-x64/flutter
 PUB_CACHE: /home/runner/.pub-cache
 cupertino_icons 1.0.9 (2.0.0 available)
 material_color_utilities 0.13.0 (0.13.1 available)
 test_api 0.7.14 (0.7.16 available)
 vector_math 2.4.3 (2.4.4 available)
 error • The name 'isNull' is defined in the libraries 'package:drift/src/runtime/query_builder/query_builder.dart (via package:drift/drift.dart)' and 'package:matcher/src/core_matchers.dart (via package:flutter_test/flutter_test.dart)'. Try using 'as prefix' for one of the import directives, or hiding the name from all but one of the imports • test/features/sync/sync_event_applier_test.dart:98:23 • ambiguous_import
 error • The name 'isNull' is defined in the libraries 'package:drift/src/runtime/query_builder/query_builder.dart (via package:drift/drift.dart)' and 'package:matcher/src/core_matchers.dart (via package:flutter_test/flutter_test.dart)'. Try using 'as prefix' for one of the import directives, or hiding the name from all but one of the imports • test/features/sync/sync_event_applier_test.dart:125:21 • ambiguous_import
 error • The name 'isNull' is defined in the libraries 'package:drift/src/runtime/query_builder/query_builder.dart (via package:drift/drift.dart)' and 'package:matcher/src/core_matchers.dart (via package:flutter_test/flutter_test.dart)'. Try using 'as prefix' for one of the import directives, or hiding the name from all but one of the imports • test/features/sync/sync_event_applier_test.dart:159:23 • ambiguous_import
      } finally {
        await database.close();
        await directory.delete(recursive: true);
      }
    },
  );
}
