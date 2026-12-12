import 'package:comic_shelf/features/library/data/comic_shelf_database.dart';
import 'package:comic_shelf/features/sync/data/sync_event_applier.dart';
import 'package:comic_shelf/features/sync/domain/sync_event.dart';
import 'package:drift/drift.dart' hide isNull;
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

  SyncEvent event({
    required String id,
    required String type,
    required String entityId,
    required Map<String, Object?> payload,
    DateTime? createdAt,
    String deviceId = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
  }) {
    return SyncEvent(
      eventId: id,
      deviceId: deviceId,
      entityType: type,
      entityId: entityId,
      operation: SyncOperation.upsert,
      payload: payload,
      createdAt: createdAt ?? DateTime.utc(2026, 12, 12),
      schemaVersion: 1,
    );
  }

  test(
    'applies remote categories once without creating local outbox events',
    () async {
      final remote = event(
        id: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
        type: 'library_category',
        entityId: 'category-1',
        payload: const {
          'name': 'Reading',
          'position': 0,
          'isHidden': false,
          'createdAt': 1797000000000,
        },
      );

      final first = await database.applyRemoteSyncEvent(remote);
      final duplicate = await database.applyRemoteSyncEvent(remote);
      final categories = await database
          .customSelect('SELECT id, name FROM library_categories')
          .get();
      final outbox = await database
          .customSelect('SELECT COUNT(*) AS count FROM sync_outbox')
          .getSingle();

      expect(first.status, SyncApplyStatus.applied);
      expect(duplicate.status, SyncApplyStatus.duplicate);
      expect(categories, hasLength(1));
      expect(categories.single.data['id'], 'category-1');
      expect(outbox.data['count'], 0);
    },
  );

  test(
    'missing catalogue dependency fails atomically and remains retryable',
    () async {
      final remote = event(
        id: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
        type: 'library_series',
        entityId: 'library-series-1',
        payload: const {
          'seriesId': 'series-missing',
          'categoryId': null,
          'addedAt': 1797000000000,
          'sortOrder': 0,
          'pinned': false,
        },
      );

      await expectLater(
        database.applyRemoteSyncEvent(remote),
        throwsA(isA<SyncDependencyException>()),
      );
      final receipt = await database
          .customSelect(
            'SELECT 1 FROM sync_applied_event WHERE event_id = ?',
            variables: [Variable.withString(remote.eventId)],
          )
          .getSingleOrNull();

      expect(receipt, isNull);
    },
  );

  test('bookmark waits for matching local content fingerprint', () async {
    final remote = event(
      id: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
      type: 'comic_bookmark',
      entityId: 'bookmark-1',
      payload: {
        'contentSha256': List.filled(64, 'a').join(),
        'pageIndex': 4,
        'label': 'First appearance',
        'createdAt': 1797000000000,
      },
    );

    await expectLater(
      database.applyRemoteSyncEvent(remote),
      throwsA(isA<SyncDependencyException>()),
    );
    final receipt = await database
        .customSelect(
          'SELECT 1 FROM sync_applied_event WHERE event_id = ?',
          variables: [Variable.withString(remote.eventId)],
        )
        .getSingleOrNull();
    expect(receipt, isNull);
  });

  test(
    'defers reading-list item events until list revision metadata exists',
    () async {
      final remote = event(
        id: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
        type: 'reading_list_item',
        entityId: 'list-item-1',
        payload: const {
          'readingListId': 'list-1',
          'issueId': null,
          'seriesId': null,
          'seriesTitleSnapshot': 'Batman',
          'displayNumberSnapshot': '1',
          'issueTitleSnapshot': null,
          'role': 'main',
          'isOptional': false,
          'sequenceIndex': 0,
          'notes': null,
        },
      );

      final result = await database.applyRemoteSyncEvent(remote);
      final receipt = await database
          .customSelect(
            'SELECT 1 FROM sync_applied_event WHERE event_id = ?',
            variables: [Variable.withString(remote.eventId)],
          )
          .getSingleOrNull();

      expect(result.status, SyncApplyStatus.deferred);
      expect(result.reason, 'reading_list_revision_required');
      expect(receipt, isNull);
    },
  );

  test(
    'manual read state is not overwritten by later automatic progress',
    () async {
      await database.customStatement(
        "INSERT INTO series (id, title, sort_title, created_at, updated_at) VALUES ('series-1', 'Series', 'Series', 1, 1)",
      );
      await database.customStatement(
        "INSERT INTO issue (id, series_id, display_number, created_at, updated_at) VALUES ('issue-1', 'series-1', '1', 1, 1)",
      );

      final manual = event(
        id: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
        type: 'user_issue_state',
        entityId: 'issue-1',
        createdAt: DateTime.utc(2026, 12, 12, 1),
        payload: const {
          'readStatus': 'read',
          'currentPage': 20,
          'progress': 1.0,
          'readAt': 1797000000000,
          'rating': null,
          'notes': null,
          'ownershipStatus': 'notOwned',
          'ownedFormat': null,
          'condition': null,
          'grade': null,
          'purchasePriceMinor': null,
          'purchaseCurrency': null,
          'purchaseStore': null,
          'purchaseDate': null,
          'updatedAt': 1797000000000,
          'readStateIsManual': true,
        },
      );
      final automatic = event(
        id: 'cccccccc-cccc-4ccc-8ccc-cccccccccccc',
        type: 'user_issue_state',
        entityId: 'issue-1',
        createdAt: DateTime.utc(2026, 12, 12, 2),
        payload: const {
          'readStatus': 'inProgress',
          'currentPage': 5,
          'progress': 0.25,
          'readAt': null,
          'rating': null,
          'notes': 'automatic update',
          'ownershipStatus': 'notOwned',
          'ownedFormat': null,
          'condition': null,
          'grade': null,
          'purchasePriceMinor': null,
          'purchaseCurrency': null,
          'purchaseStore': null,
          'purchaseDate': null,
          'updatedAt': 1797000001000,
          'readStateIsManual': false,
        },
      );

      await database.applyRemoteSyncEvent(manual);
      await database.applyRemoteSyncEvent(automatic);
      final state = await database
          .customSelect(
            'SELECT read_status, current_page, progress, notes, read_state_is_manual FROM user_issue_state WHERE issue_id = ?',
            variables: [Variable.withString('issue-1')],
          )
          .getSingle();

      expect(state.data['read_status'], 'read');
      expect(state.data['current_page'], 20);
      expect(state.data['progress'], 1.0);
      expect(state.data['notes'], 'automatic update');
      expect(state.data['read_state_is_manual'], 1);
    },
  );
}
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