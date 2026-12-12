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
