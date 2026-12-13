import 'package:comic_shelf/features/catalogue/domain/catalogue_models.dart';
import 'package:comic_shelf/features/library/data/comic_shelf_database.dart';
import 'package:comic_shelf/features/sync/data/sync_database_extension.dart';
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
    String id = '11111111-1111-4111-8111-111111111111',
    DateTime? createdAt,
  }) => SyncEvent(
    eventId: id,
    deviceId: '22222222-2222-4222-8222-222222222222',
    entityType: 'bookmark',
    entityId: 'bookmark-1',
    operation: SyncOperation.upsert,
    payload: const {'pageIndex': 4, 'label': 'Resume here'},
    createdAt: createdAt ?? DateTime.utc(2026, 12, 12, 10),
    schemaVersion: 1,
  );

  test('creates and persists one installation device identity', () async {
    final first = await database.getOrCreateSyncDeviceId();
    final second = await database.getOrCreateSyncDeviceId();

    expect(
      first,
      matches(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        ),
      ),
    );
    expect(second, first);
  });

  test(
    'outbox events are idempotent and acknowledged events leave the queue',
    () async {
      await database.enqueueSyncEvent(event());
      await database.enqueueSyncEvent(event());

      var pending = await database.getPendingSyncEvents(
        now: DateTime.utc(2026, 12, 13),
      );
      expect(pending, hasLength(1));
      expect(pending.single.event.payload['pageIndex'], 4);

      await database.acknowledgeSyncEvents([
        '11111111-1111-4111-8111-111111111111',
      ]);
      pending = await database.getPendingSyncEvents(
        now: DateTime.utc(2026, 12, 13),
      );
      expect(pending, isEmpty);
    },
  );

  test(
    'commitWithSyncEvent records v2 text field bases in the same transaction',
    () async {
      await database.customStatement(
        "INSERT INTO series (id, title, sort_title, created_at, updated_at) VALUES ('series-1', 'Series', 'Series', 1, 1)",
      );
      await database.customStatement('''
          INSERT INTO user_series_state (
            series_id, reading_status, notes, updated_at
          ) VALUES ('series-1', 'reading', 'Before', 1797000000000)
        ''');
      final textEvent = SyncEvent(
        eventId: '33333333-3333-4333-8333-333333333333',
        deviceId: '44444444-4444-4444-8444-444444444444',
        entityType: 'user_series_state',
        entityId: 'series-1',
        operation: SyncOperation.upsert,
        payload: const {
          'readingStatus': 'reading',
          'startedAt': null,
          'completedAt': null,
          'rating': null,
          'notes': 'After',
          'updatedAt': 1797000001000,
          'baseValues': {'notes': 'Before'},
        },
        createdAt: DateTime.utc(2026, 12, 12, 1),
        schemaVersion: 2,
      );

      await database.commitWithSyncEvent<void>(
        event: textEvent,
        mutation: () async {
          await database.customStatement(
            "UPDATE user_series_state SET notes = 'After', updated_at = 1797000001000 WHERE series_id = 'series-1'",
          );
        },
      );

      final clock = await database.customSelect('''
              SELECT base_value, current_value, device_id, event_id
              FROM sync_field_clock
              WHERE entity_type = 'user_series_state'
                AND entity_id = 'series-1' AND field_name = 'notes'
            ''').getSingle();
      expect(clock.data['base_value'], 'Before');
      expect(clock.data['current_value'], 'After');
      expect(clock.data['device_id'], textEvent.deviceId);
      expect(clock.data['event_id'], textEvent.eventId);
      expect(
        await database.getPendingSyncEvents(now: DateTime.utc(2026, 12, 13)),
        hasLength(1),
      );
    },
  );

  test('series tracking writes a v2 event with its previous notes', () async {
    await database.customStatement(
      "INSERT INTO series (id, title, sort_title, created_at, updated_at) VALUES ('series-sync', 'Series', 'Series', 1, 1)",
    );
    await database.customStatement('''
      INSERT INTO user_series_state (
        series_id, reading_status, notes, updated_at
      ) VALUES ('series-sync', 'reading', 'Before', 1)
    ''');

    await database.saveSeriesTrackingState(
      const SeriesTrackingState(
        seriesId: 'series-sync',
        status: SeriesReadingStatus.completed,
        notes: 'After',
      ),
    );

    final pending = await database.getPendingSyncEvents(
      now: DateTime.utc(2027, 1, 1),
    );
    final event = pending.single.event;
    expect(event.entityType, 'user_series_state');
    expect(event.schemaVersion, 2);
    expect(event.payload['notes'], 'After');
    expect(event.payload['baseValues'], {'notes': 'Before'});
    expect(event.payload['readingStatus'], 'completed');
  });

  test('tracking status setters emit v2 snapshots', () async {
    await database.customStatement(
      "INSERT INTO series (id, title, sort_title, created_at, updated_at) VALUES ('series-setter', 'Series', 'Series', 1, 1)",
    );
    await database.customStatement('''
      INSERT INTO issue (
        id, series_id, display_number, created_at, updated_at
      ) VALUES ('issue-setter', 'series-setter', '1', 1, 1)
    ''');
    await database.customStatement('''
      INSERT INTO user_series_state (
        series_id, reading_status, started_at, rating, notes, updated_at
      ) VALUES ('series-setter', 'planned', 100, 8, 'Series note', 1)
    ''');
    await database.customStatement('''
      INSERT INTO user_issue_state (
        issue_id, read_status, current_page, progress, rating, notes,
        ownership_status, owned_format, condition, grade, purchase_price_minor,
        purchase_currency, purchase_store, purchase_date, updated_at,
        read_state_is_manual
      ) VALUES (
        'issue-setter', 'unread', 4, 0.2, 8, 'Issue note', 'owned',
        'digitalFile', 'Very Fine', '9.0', 1000, 'USD', 'Old Store',
        '2026-12-01', 1, 0
      )
    ''');

    await database.setSeriesReadingStatus(
      'series-setter',
      SeriesReadingStatus.completed,
    );
    await database.setIssueReadStatus('issue-setter', IssueReadingStatus.read);
    await database.setIssueOwnershipStatus(
      'issue-setter',
      IssueOwnershipStatus.borrowed,
    );

    final pending = await database.getPendingSyncEvents(
      now: DateTime.utc(2027, 1, 1),
    );
    expect(pending, hasLength(3));
    expect(pending.every((item) => item.event.schemaVersion == 2), isTrue);

    final seriesEvent = pending
        .map((item) => item.event)
        .singleWhere((event) => event.entityType == 'user_series_state');
    expect(seriesEvent.payload['readingStatus'], 'completed');
    expect(seriesEvent.payload['startedAt'], 100);
    expect(seriesEvent.payload['notes'], 'Series note');
    expect(seriesEvent.payload['baseValues'], {'notes': 'Series note'});

    final issueEvents = pending
        .map((item) => item.event)
        .where((event) => event.entityType == 'user_issue_state')
        .toList();
    final readEvent = issueEvents.singleWhere(
      (event) => event.payload['ownershipStatus'] == 'owned',
    );
    final ownershipEvent = issueEvents.singleWhere(
      (event) => event.payload['ownershipStatus'] == 'borrowed',
    );
    expect(readEvent.payload['readStateIsManual'], isTrue);
    expect(ownershipEvent.payload['readStateIsManual'], isTrue);
    expect(ownershipEvent.payload['notes'], 'Issue note');
    expect(ownershipEvent.payload['baseValues'], {
      'notes': 'Issue note',
      'condition': 'Very Fine',
      'grade': '9.0',
      'purchaseStore': 'Old Store',
    });
  });

  test(
    'status-only tracking writes do not advance text field clocks',
    () async {
      await database.customStatement(
        "INSERT INTO series (id, title, sort_title, created_at, updated_at) VALUES ('series-no-text', 'Series', 'Series', 1, 1)",
      );
      await database.customStatement('''
        INSERT INTO user_series_state (
          series_id, reading_status, notes, updated_at
        ) VALUES ('series-no-text', 'planned', 'Unchanged', 1)
      ''');

      await database.saveSeriesTrackingState(
        const SeriesTrackingState(
          seriesId: 'series-no-text',
          status: SeriesReadingStatus.reading,
          notes: 'Unchanged',
        ),
      );

      final clocks = await database.customSelect('''
        SELECT COUNT(*) AS count FROM sync_field_clock
        WHERE entity_type = 'user_series_state' AND entity_id = 'series-no-text'
      ''').getSingle();
      expect(clocks.data['count'], 0);
    },
  );

  test(
    'issue tracking writes v2 field bases and preserves manual read state',
    () async {
      await database.customStatement(
        "INSERT INTO series (id, title, sort_title, created_at, updated_at) VALUES ('series-issue-sync', 'Series', 'Series', 1, 1)",
      );
      await database.customStatement('''
        INSERT INTO issue (
          id, series_id, display_number, created_at, updated_at
        ) VALUES ('issue-sync', 'series-issue-sync', '1', 1, 1)
      ''');
      await database.customStatement('''
        INSERT INTO user_issue_state (
          issue_id, read_status, current_page, progress, notes,
          ownership_status, condition, grade, purchase_store, updated_at
        ) VALUES (
          'issue-sync', 'unread', 0, 0, 'Old note',
          'owned', 'Very Fine', '9.0', 'Old Store', 1
        )
      ''');

      await database.saveIssueTrackingState(
        const IssueTrackingState(
          issueId: 'issue-sync',
          readStatus: IssueReadingStatus.read,
          progress: 1,
          notes: 'New note',
          ownershipStatus: IssueOwnershipStatus.owned,
          condition: 'Near Mint',
          grade: '9.4',
          purchaseStore: 'New Store',
          readStateIsManual: true,
        ),
      );

      final pending = await database.getPendingSyncEvents(
        now: DateTime.utc(2027, 1, 1),
      );
      final event = pending.single.event;
      expect(event.entityType, 'user_issue_state');
      expect(event.schemaVersion, 2);
      expect(event.payload['baseValues'], {
        'notes': 'Old note',
        'condition': 'Very Fine',
        'grade': '9.0',
        'purchaseStore': 'Old Store',
      });
      expect(event.payload['readStateIsManual'], isTrue);
      final state = await database.getIssueTrackingState('issue-sync');
      expect(state.readStateIsManual, isTrue);
    },
  );

  test(
    'failed event is deferred and stores only a safe failure code',
    () async {
      await database.enqueueSyncEvent(event());
      await database.recordSyncFailure(
        eventId: '11111111-1111-4111-8111-111111111111',
        nextAttempt: 2,
        retryAt: DateTime.utc(2026, 12, 14),
        failureCode: 'network_unavailable',
      );

      expect(
        await database.getPendingSyncEvents(now: DateTime.utc(2026, 12, 13)),
        isEmpty,
      );
      final pending = await database.getPendingSyncEvents(
        now: DateTime.utc(2026, 12, 15),
      );
      expect(pending.single.attemptCount, 2);

      final row = await database
          .customSelect(
            "SELECT last_error_code FROM sync_outbox WHERE event_id = '11111111-1111-4111-8111-111111111111'",
          )
          .getSingle();
      expect(row.data['last_error_code'], 'network_unavailable');
    },
  );

  test(
    'checkpoint cursor is scoped to user and device and can advance',
    () async {
      await database.saveSyncCheckpoint(
        SyncCheckpoint(
          userId: 'user-1',
          deviceId: '22222222-2222-4222-8222-222222222222',
          lastPulledCursor: 12,
          lastSuccessAt: DateTime.utc(2026, 12, 12),
        ),
      );
      await database.saveSyncCheckpoint(
        SyncCheckpoint(
          userId: 'user-1',
          deviceId: '22222222-2222-4222-8222-222222222222',
          lastPulledCursor: 18,
          lastSuccessAt: DateTime.utc(2026, 12, 13),
        ),
      );

      final checkpoint = await database.getSyncCheckpoint(
        userId: 'user-1',
        deviceId: '22222222-2222-4222-8222-222222222222',
      );
      expect(checkpoint?.lastPulledCursor, 18);
      expect(checkpoint?.lastSuccessAt, DateTime.utc(2026, 12, 13));
      expect(
        await database.getSyncCheckpoint(
          userId: 'another-user',
          deviceId: '22222222-2222-4222-8222-222222222222',
        ),
        isNull,
      );
    },
  );

  test(
    'local mutation rolls back when its outbox event cannot be queued',
    () async {
      final invalidEvent = SyncEvent(
        eventId: 'not-a-uuid',
        deviceId: '22222222-2222-4222-8222-222222222222',
        entityType: 'bookmark',
        entityId: 'bookmark-1',
        operation: SyncOperation.upsert,
        payload: const {'pageIndex': 4},
        createdAt: DateTime.utc(2026, 12, 12),
        schemaVersion: 1,
      );

      await expectLater(
        database.commitWithSyncEvent<void>(
          event: invalidEvent,
          mutation: () async {
            await database.customInsert(
              'INSERT INTO sync_checkpoint '
              '(user_id, device_id, last_pulled_cursor, last_success_at) '
              'VALUES (?, ?, ?, ?)',
              variables: [
                Variable.withString('user-rollback'),
                Variable.withString('22222222-2222-4222-8222-222222222222'),
                Variable.withInt(9),
                Variable<int>(null),
              ],
            );
          },
        ),
        throwsArgumentError,
      );

      expect(
        await database.getSyncCheckpoint(
          userId: 'user-rollback',
          deviceId: '22222222-2222-4222-8222-222222222222',
        ),
        isNull,
      );
      expect(
        await database.getPendingSyncEvents(now: DateTime.utc(2026, 12, 13)),
        isEmpty,
      );
    },
  );

  test(
    'counts syncable local records and persists the first-sync choice',
    () async {
      final counts = await database.getSyncableLocalRecordCounts();

      expect(
        counts.keys,
        containsAll([
          'librarySeries',
          'libraryIssues',
          'seriesStates',
          'issueStates',
          'readSessions',
          'bookmarks',
          'readingLists',
          'readingListItems',
          'categories',
        ]),
      );
      expect(counts.values.every((count) => count == 0), isTrue);

      await database.saveSyncAccountLinkChoice(
        userId: 'account-1',
        choice: 'downloadCloud',
      );

      expect(
        await database.getSyncAccountLinkChoice('account-1'),
        'downloadCloud',
      );
      expect(
        await database.getSyncAccountLinkChoice('another-account'),
        isNull,
      );
    },
  );
}
