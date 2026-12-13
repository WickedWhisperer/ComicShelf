import 'package:comic_shelf/features/library/data/comic_shelf_database.dart';
import 'package:comic_shelf/features/sync/data/sync_database_extension.dart';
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

  SyncEvent categoryEvent() => SyncEvent(
    eventId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
    deviceId: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
    entityType: 'library_category',
    entityId: 'category-1',
    operation: SyncOperation.upsert,
    payload: const {
      'name': 'Reading',
      'position': 0,
      'isHidden': false,
      'createdAt': 1797000000000,
    },
    createdAt: DateTime.utc(2026, 12, 13),
    schemaVersion: 1,
  );

  test(
    'applies every event and persists its cursor in one transaction',
    () async {
      final event = categoryEvent();
      final page = SyncPullPage(
        events: [SyncRemoteEvent(serverRevision: 4, event: event)],
        nextCursor: 4,
      );

      await database.applyRemoteSyncPageAndCheckpoint(
        userId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
        deviceId: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
        afterRevision: 0,
        page: page,
      );

      final category = await database
          .customSelect(
            'SELECT name FROM library_categories WHERE id = ?',
            variables: [Variable.withString('category-1')],
          )
          .getSingle();
      final checkpoint = await database.getSyncCheckpoint(
        userId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
        deviceId: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
      );

      expect(category.data['name'], 'Reading');
      expect(checkpoint?.lastPulledCursor, 4);
    },
  );

  test(
    'rolls back earlier event mutations and cursor on a deferred dependency',
    () async {
      final missingDependency = SyncEvent(
        eventId: 'cccccccc-cccc-4ccc-8ccc-cccccccccccc',
        deviceId: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
        entityType: 'library_series',
        entityId: 'library-series-1',
        operation: SyncOperation.upsert,
        payload: const {
          'seriesId': 'series-does-not-exist',
          'categoryId': null,
          'addedAt': 1797000000000,
          'sortOrder': 0,
          'pinned': false,
        },
        createdAt: DateTime.utc(2026, 12, 13, 1),
        schemaVersion: 1,
      );
      final page = SyncPullPage(
        events: [
          SyncRemoteEvent(serverRevision: 1, event: categoryEvent()),
          SyncRemoteEvent(serverRevision: 2, event: missingDependency),
        ],
        nextCursor: 2,
      );

      await expectLater(
        database.applyRemoteSyncPageAndCheckpoint(
          userId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
          deviceId: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
          afterRevision: 0,
          page: page,
        ),
        throwsA(isA<SyncDependencyException>()),
      );

      final categories = await database
          .customSelect('SELECT id FROM library_categories')
          .get();
      final checkpoint = await database.getSyncCheckpoint(
        userId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
        deviceId: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
      );
      final receipt = await database
          .customSelect(
            'SELECT 1 FROM sync_applied_event WHERE event_id = ?',
            variables: [Variable.withString(categoryEvent().eventId)],
          )
          .getSingleOrNull();

      expect(categories, isEmpty);
      expect(checkpoint, isNull);
      expect(receipt, isNull);
    },
  );

  test(
    'rejects a page when the local cursor changed since it was fetched',
    () async {
      await database.saveSyncCheckpoint(
        const SyncCheckpoint(
          userId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
          deviceId: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
          lastPulledCursor: 3,
        ),
      );

      await expectLater(
        database.applyRemoteSyncPageAndCheckpoint(
          userId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
          deviceId: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
          afterRevision: 0,
          page: const SyncPullPage(events: [], nextCursor: 0),
        ),
        throwsStateError,
      );
    },
  );
}
