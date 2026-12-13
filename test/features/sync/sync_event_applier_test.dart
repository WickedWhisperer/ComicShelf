import 'package:comic_shelf/features/catalogue/domain/catalogue_models.dart';
import 'package:comic_shelf/features/library/data/comic_shelf_database.dart';
import 'package:comic_shelf/features/sync/data/sync_event_applier.dart';
import 'package:comic_shelf/features/sync/domain/sync_event.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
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
    SyncOperation operation = SyncOperation.upsert,
    int schemaVersion = 1,
  }) {
    return SyncEvent(
      eventId: id,
      deviceId: deviceId,
      entityType: type,
      entityId: entityId,
      operation: operation,
      payload: payload,
      createdAt: createdAt ?? DateTime.utc(2026, 12, 12),
      schemaVersion: schemaVersion,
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
    'applies a complete reading-list revision as one ordered snapshot',
    () async {
      await database.customStatement(
        "INSERT INTO reading_list (id, title, list_type, created_at, updated_at) VALUES ('list-1', 'Event', 'event', 1, 1)",
      );
      final first = event(
        id: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
        type: 'reading_list_revision',
        entityId: 'list-1',
        payload: const {
          'revision': 1,
          'items': [
            {
              'id': 'entry-1',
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
            {
              'id': 'entry-2',
              'issueId': null,
              'seriesId': null,
              'seriesTitleSnapshot': 'Batman',
              'displayNumberSnapshot': '2',
              'issueTitleSnapshot': null,
              'role': 'tieIn',
              'isOptional': true,
              'sequenceIndex': 1,
              'notes': null,
            },
          ],
        },
      );
      final reordered = event(
        id: 'cccccccc-cccc-4ccc-8ccc-cccccccccccc',
        type: 'reading_list_revision',
        entityId: 'list-1',
        createdAt: DateTime.utc(2026, 12, 12, 2),
        payload: const {
          'revision': 2,
          'items': [
            {
              'id': 'entry-2',
              'issueId': null,
              'seriesId': null,
              'seriesTitleSnapshot': 'Batman',
              'displayNumberSnapshot': '2',
              'issueTitleSnapshot': null,
              'role': 'tieIn',
              'isOptional': true,
              'sequenceIndex': 0,
              'notes': null,
            },
            {
              'id': 'entry-1',
              'issueId': null,
              'seriesId': null,
              'seriesTitleSnapshot': 'Batman',
              'displayNumberSnapshot': '1',
              'issueTitleSnapshot': null,
              'role': 'main',
              'isOptional': false,
              'sequenceIndex': 1,
              'notes': null,
            },
          ],
        },
      );

      await database.applyRemoteSyncEvent(first);
      await database.applyRemoteSyncEvent(reordered);
      final rows = await database
          .customSelect(
            'SELECT id, sequence_index FROM reading_list_item WHERE reading_list_id = ? ORDER BY sequence_index',
            variables: [Variable.withString('list-1')],
          )
          .get();
      final list = await database
          .customSelect(
            'SELECT revision FROM reading_list WHERE id = ?',
            variables: [Variable.withString('list-1')],
          )
          .getSingle();

      expect(rows.map((row) => row.data['id']).toList(), [
        'entry-2',
        'entry-1',
      ]);
      expect(rows.map((row) => row.data['sequence_index']).toList(), [0, 1]);
      expect(list.data['revision'], 2);
    },
  );

  test(
    'ignores an older reading-list revision without changing the snapshot',
    () async {
      await database.customStatement(
        "INSERT INTO reading_list (id, title, list_type, created_at, updated_at, revision) VALUES ('list-1', 'Event', 'event', 1, 1, 3)",
      );
      await database.customStatement(
        "INSERT INTO reading_list_item (id, reading_list_id, series_title_snapshot, sequence_index) VALUES ('existing', 'list-1', 'Existing', 0)",
      );
      final stale = event(
        id: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
        type: 'reading_list_revision',
        entityId: 'list-1',
        payload: const {'revision': 2, 'items': []},
      );

      final result = await database.applyRemoteSyncEvent(stale);
      final rows = await database
          .customSelect(
            'SELECT id FROM reading_list_item WHERE reading_list_id = ?',
            variables: [Variable.withString('list-1')],
          )
          .get();

      expect(result.reason, 'stale_list_revision_ignored');
      expect(rows.map((row) => row.data['id']).toList(), ['existing']);
    },
  );

  test(
    'equal concurrent revisions converge by event ordering, not arrival order',
    () async {
      final earlier = event(
        id: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
        type: 'reading_list_revision',
        entityId: 'list-1',
        createdAt: DateTime.utc(2026, 12, 12, 1),
        payload: const {
          'revision': 1,
          'items': [
            {
              'id': 'earlier-entry',
              'issueId': null,
              'seriesId': null,
              'seriesTitleSnapshot': 'Earlier',
              'displayNumberSnapshot': '1',
              'issueTitleSnapshot': null,
              'role': 'main',
              'isOptional': false,
              'sequenceIndex': 0,
              'notes': null,
            },
          ],
        },
      );
      final later = event(
        id: 'cccccccc-cccc-4ccc-8ccc-cccccccccccc',
        type: 'reading_list_revision',
        entityId: 'list-1',
        createdAt: DateTime.utc(2026, 12, 12, 2),
        payload: const {
          'revision': 1,
          'items': [
            {
              'id': 'later-entry',
              'issueId': null,
              'seriesId': null,
              'seriesTitleSnapshot': 'Later',
              'displayNumberSnapshot': '2',
              'issueTitleSnapshot': null,
              'role': 'main',
              'isOptional': false,
              'sequenceIndex': 0,
              'notes': null,
            },
          ],
        },
      );

      final middle = event(
        id: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
        type: 'reading_list_revision',
        entityId: 'list-1',
        createdAt: DateTime.utc(2026, 12, 12, 1, 30),
        payload: const {
          'revision': 1,
          'items': [
            {
              'id': 'middle-entry',
              'issueId': null,
              'seriesId': null,
              'seriesTitleSnapshot': 'Middle',
              'displayNumberSnapshot': '1.5',
              'issueTitleSnapshot': null,
              'role': 'main',
              'isOptional': false,
              'sequenceIndex': 0,
              'notes': null,
            },
          ],
        },
      );

      await database.customStatement(
        "INSERT INTO reading_list (id, title, list_type, created_at, updated_at) VALUES ('list-1', 'Event', 'event', 1, 1)",
      );
      await database.applyRemoteSyncEvent(earlier);
      await database.applyRemoteSyncEvent(later);
      final firstOrder = await database
          .customSelect(
            'SELECT id FROM reading_list_item WHERE reading_list_id = ?',
            variables: [Variable.withString('list-1')],
          )
          .get();

      final reverseDatabase = ComicShelfDatabase(NativeDatabase.memory());
      try {
        await reverseDatabase.customStatement(
          "INSERT INTO reading_list (id, title, list_type, created_at, updated_at) VALUES ('list-1', 'Event', 'event', 1, 1)",
        );
        await reverseDatabase.applyRemoteSyncEvent(later);
        await reverseDatabase.applyRemoteSyncEvent(earlier);
        await reverseDatabase.applyRemoteSyncEvent(middle);
        final reverseOrder = await reverseDatabase
            .customSelect(
              'SELECT id FROM reading_list_item WHERE reading_list_id = ?',
              variables: [Variable.withString('list-1')],
            )
            .get();

        expect(firstOrder.single.data['id'], 'later-entry');
        expect(reverseOrder.single.data['id'], 'later-entry');
      } finally {
        await reverseDatabase.close();
      }
    },
  );

  test(
    'missing reading-list item dependency rolls back the whole revision',
    () async {
      await database.customStatement(
        "INSERT INTO reading_list (id, title, list_type, created_at, updated_at, revision) VALUES ('list-1', 'Event', 'event', 1, 1, 1)",
      );
      await database.customStatement(
        "INSERT INTO reading_list_item (id, reading_list_id, series_title_snapshot, sequence_index) VALUES ('existing', 'list-1', 'Existing', 0)",
      );
      final remote = event(
        id: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
        type: 'reading_list_revision',
        entityId: 'list-1',
        payload: const {
          'revision': 2,
          'items': [
            {
              'id': 'missing-issue-entry',
              'issueId': 'issue-not-present',
              'seriesId': null,
              'seriesTitleSnapshot': 'Batman',
              'displayNumberSnapshot': '1',
              'issueTitleSnapshot': null,
              'role': 'main',
              'isOptional': false,
              'sequenceIndex': 0,
              'notes': null,
            },
          ],
        },
      );

      await expectLater(
        database.applyRemoteSyncEvent(remote),
        throwsA(isA<SyncDependencyException>()),
      );
      final rows = await database
          .customSelect(
            'SELECT id FROM reading_list_item WHERE reading_list_id = ?',
            variables: [Variable.withString('list-1')],
          )
          .get();
      final list = await database
          .customSelect(
            'SELECT revision FROM reading_list WHERE id = ?',
            variables: [Variable.withString('list-1')],
          )
          .getSingle();
      final receipt = await database
          .customSelect(
            'SELECT 1 FROM sync_applied_event WHERE event_id = ?',
            variables: [Variable.withString(remote.eventId)],
          )
          .getSingleOrNull();

      expect(rows.map((row) => row.data['id']).toList(), ['existing']);
      expect(list.data['revision'], 1);
      expect(receipt, isNull);
    },
  );

  test(
    'defers legacy reading-list item deletes until a full revision arrives',
    () async {
      await database.customStatement(
        "INSERT INTO reading_list (id, title, list_type, created_at, updated_at) VALUES ('list-1', 'Event', 'event', 1, 1)",
      );
      await database.customStatement(
        "INSERT INTO reading_list_item (id, reading_list_id, series_title_snapshot, sequence_index) VALUES ('entry-1', 'list-1', 'Batman', 0)",
      );
      final remote = event(
        id: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
        type: 'reading_list_item',
        entityId: 'entry-1',
        payload: const {},
        operation: SyncOperation.delete,
      );

      final result = await database.applyRemoteSyncEvent(remote);
      final item = await database
          .customSelect(
            'SELECT id FROM reading_list_item WHERE id = ?',
            variables: [Variable.withString('entry-1')],
          )
          .getSingleOrNull();
      final receipt = await database
          .customSelect(
            'SELECT 1 FROM sync_applied_event WHERE event_id = ?',
            variables: [Variable.withString(remote.eventId)],
          )
          .getSingleOrNull();

      expect(result.status, SyncApplyStatus.deferred);
      expect(result.reason, 'reading_list_revision_required');
      expect(item, isNotNull);
      expect(receipt, isNull);
    },
  );

  test(
    'preserves concurrent v2 text edits in the conflict table atomically',
    () async {
      await database.customStatement(
        "INSERT INTO series (id, title, sort_title, created_at, updated_at) VALUES ('series-1', 'Series', 'Series', 1, 1)",
      );
      await database.customStatement(
        "INSERT INTO issue (id, series_id, display_number, created_at, updated_at) VALUES ('issue-1', 'series-1', '1', 1, 1)",
      );
      await database.customStatement('''
          INSERT INTO user_issue_state (
            issue_id, notes, updated_at
          ) VALUES ('issue-1', 'Local edit', 1796990000000)
        ''');
      await database.customStatement('''
          INSERT INTO sync_field_clock (
            entity_type, entity_id, field_name, base_value, current_value,
            updated_at, device_id, event_id
          ) VALUES (
            'user_issue_state', 'issue-1', 'notes', 'Base note', 'Local edit',
            1796990000000,
            'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
            'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb'
          )
        ''');

      final remote = event(
        id: 'cccccccc-cccc-4ccc-8ccc-cccccccccccc',
        type: 'user_issue_state',
        entityId: 'issue-1',
        createdAt: DateTime.utc(2026, 12, 12, 2),
        schemaVersion: 2,
        payload: const {
          'readStatus': 'unread',
          'currentPage': 0,
          'progress': 0.0,
          'readAt': null,
          'rating': null,
          'notes': 'Remote edit',
          'ownershipStatus': 'notOwned',
          'ownedFormat': null,
          'condition': null,
          'grade': null,
          'purchasePriceMinor': null,
          'purchaseCurrency': null,
          'purchaseStore': null,
          'purchaseDate': null,
          'updatedAt': 1797000000000,
          'readStateIsManual': false,
          'baseValues': {
            'notes': 'Base note',
            'condition': null,
            'grade': null,
            'purchaseStore': null,
          },
        },
      );

      final result = await database.applyRemoteSyncEvent(remote);
      final state = await database
          .customSelect(
            'SELECT notes FROM user_issue_state WHERE issue_id = ?',
            variables: [Variable.withString('issue-1')],
          )
          .getSingle();
      final copy = await database.customSelect('''
              SELECT losing_value, winning_value, source_event_id, status
              FROM sync_conflict_copy
              WHERE entity_type = 'user_issue_state'
                AND entity_id = 'issue-1' AND field_name = 'notes'
            ''').getSingle();
      final clock = await database.customSelect('''
              SELECT current_value, event_id FROM sync_field_clock
              WHERE entity_type = 'user_issue_state'
                AND entity_id = 'issue-1' AND field_name = 'notes'
            ''').getSingle();
      final outbox = await database
          .customSelect('SELECT COUNT(*) AS count FROM sync_outbox')
          .getSingle();
      final otherClocks = await database.customSelect('''
              SELECT COUNT(*) AS count FROM sync_field_clock
              WHERE entity_type = 'user_issue_state' AND entity_id = 'issue-1'
                AND field_name <> 'notes'
            ''').getSingle();

      expect(result.status, SyncApplyStatus.applied);
      expect(state.data['notes'], 'Remote edit');
      expect(copy.data['losing_value'], 'Local edit');
      expect(copy.data['winning_value'], 'Remote edit');
      expect(
        copy.data['source_event_id'],
        'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
      );
      expect(copy.data['status'], 'unresolved');
      expect(clock.data['current_value'], 'Remote edit');
      expect(clock.data['event_id'], remote.eventId);
      expect(otherClocks.data['count'], 0);
      expect(outbox.data['count'], 0);
    },
  );

  test('explicit local read actions persist the manual-state marker', () async {
    await database.customStatement(
      "INSERT INTO series (id, title, sort_title, created_at, updated_at) VALUES ('series-1', 'Series', 'Series', 1, 1)",
    );
    await database.customStatement(
      "INSERT INTO issue (id, series_id, display_number, created_at, updated_at) VALUES ('issue-1', 'series-1', '1', 1, 1)",
    );

    await database.setIssueReadStatus('issue-1', IssueReadingStatus.read);
    final state = await database
        .customSelect(
          'SELECT read_state_is_manual FROM user_issue_state WHERE issue_id = ?',
          variables: [Variable.withString('issue-1')],
        )
        .getSingle();

    expect(state.data['read_state_is_manual'], 1);
  });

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
