import 'package:comic_shelf/features/library/data/comic_shelf_database.dart';
import 'package:comic_shelf/features/sync/data/sync_conflict_copy_store.dart';
import 'package:comic_shelf/features/sync/domain/sync_conflict_resolver.dart';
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

  FieldValueMutation<String?> mutation({
    required String? value,
    required DateTime at,
    required String eventId,
    required String deviceId,
  }) {
    return FieldValueMutation(
      baseValue: 'Original note',
      value: value,
      occurredAt: at,
      deviceId: deviceId,
      eventId: eventId,
    );
  }

  test('stores losing concurrent note and lists it for review', () async {
    final result = await database.mergeAndStoreTextConflict(
      entityType: 'user_series_state',
      entityId: 'series-1',
      fieldName: 'notes',
      local: mutation(
        value: 'Local edit',
        at: DateTime.utc(2026, 12, 12, 1),
        eventId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
        deviceId: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
      ),
      remote: mutation(
        value: 'Remote edit',
        at: DateTime.utc(2026, 12, 12, 2),
        eventId: 'cccccccc-cccc-4ccc-8ccc-cccccccccccc',
        deviceId: 'dddddddd-dddd-4ddd-8ddd-dddddddddddd',
      ),
    );

    expect(result.value, 'Remote edit');
    expect(result.conflictCopy, 'Local edit');
    final copies = await database.getUnresolvedSyncConflictCopies();
    expect(copies, hasLength(1));
    expect(copies.single.entityType, 'user_series_state');
    expect(copies.single.fieldName, 'notes');
    expect(copies.single.losingValue, 'Local edit');
    expect(copies.single.winningValue, 'Remote edit');
    expect(copies.single.status, 'unresolved');
  });

  test('does not create a copy for edits based on different values', () async {
    await database.mergeAndStoreTextConflict(
      entityType: 'user_issue_state',
      entityId: 'issue-1',
      fieldName: 'notes',
      local: FieldValueMutation(
        baseValue: 'Base A',
        value: 'Local',
        occurredAt: DateTime.utc(2026, 12, 12, 1),
        deviceId: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
        eventId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
      ),
      remote: FieldValueMutation(
        baseValue: 'Base B',
        value: 'Remote',
        occurredAt: DateTime.utc(2026, 12, 12, 2),
        deviceId: 'dddddddd-dddd-4ddd-8ddd-dddddddddddd',
        eventId: 'cccccccc-cccc-4ccc-8ccc-cccccccccccc',
      ),
    );
    expect(await database.getUnresolvedSyncConflictCopies(), isEmpty);
  });

  test(
    'resolves and dismisses copies without deleting their history',
    () async {
      final result = await database.mergeAndStoreTextConflict(
        entityType: 'user_issue_state',
        entityId: 'issue-1',
        fieldName: 'notes',
        local: mutation(
          value: 'Local',
          at: DateTime.utc(2026, 12, 12, 1),
          eventId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
          deviceId: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
        ),
        remote: mutation(
          value: 'Remote',
          at: DateTime.utc(2026, 12, 12, 2),
          eventId: 'cccccccc-cccc-4ccc-8ccc-cccccccccccc',
          deviceId: 'dddddddd-dddd-4ddd-8ddd-dddddddddddd',
        ),
      );
      final copy = (await database.getUnresolvedSyncConflictCopies()).single;
      await database.markSyncConflictCopyResolved(copy.id);
      expect(await database.getUnresolvedSyncConflictCopies(), isEmpty);
      final rows = await database
          .customSelect(
            "SELECT status FROM sync_conflict_copy WHERE id = ?",
            variables: [Variable.withString(copy.id)],
          )
          .getSingle();
      expect(rows.data['status'], 'resolved');
      expect(result.hasConflict, isTrue);
    },
  );

  test('retains a concurrent deletion of nullable text', () async {
    final result = await database.mergeAndStoreTextConflict(
      entityType: 'user_issue_state',
      entityId: 'issue-1',
      fieldName: 'notes',
      local: mutation(
        value: null,
        at: DateTime.utc(2026, 12, 12, 1),
        eventId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
        deviceId: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
      ),
      remote: mutation(
        value: 'Remote replacement',
        at: DateTime.utc(2026, 12, 12, 2),
        eventId: 'cccccccc-cccc-4ccc-8ccc-cccccccccccc',
        deviceId: 'dddddddd-dddd-4ddd-8ddd-dddddddddddd',
      ),
    );

    expect(result.hasConflict, isTrue);
    final copy = (await database.getUnresolvedSyncConflictCopies()).single;
    expect(copy.losingValue, isNull);
    expect(copy.winningValue, 'Remote replacement');
  });

  test('accepts the schema-v2 purchaseStore field name', () async {
    final result = await database.mergeAndStoreTextConflict(
      entityType: 'user_issue_state',
      entityId: 'issue-1',
      fieldName: 'purchaseStore',
      local: mutation(
        value: 'Local Store',
        at: DateTime.utc(2026, 12, 12, 1),
        eventId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
        deviceId: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
      ),
      remote: mutation(
        value: 'Remote Store',
        at: DateTime.utc(2026, 12, 12, 2),
        eventId: 'cccccccc-cccc-4ccc-8ccc-cccccccccccc',
        deviceId: 'dddddddd-dddd-4ddd-8ddd-dddddddddddd',
      ),
    );

    expect(result.hasConflict, isTrue);
    final copy = (await database.getUnresolvedSyncConflictCopies()).single;
    expect(copy.fieldName, 'purchaseStore');
    expect(copy.losingValue, 'Local Store');
  });

  test('rejects fields outside the allowlist', () async {
    expect(
      () => database.mergeAndStoreTextConflict(
        entityType: 'user_issue_state',
        entityId: 'issue-1',
        fieldName: 'source_token',
        local: mutation(
          value: 'a',
          at: DateTime.utc(2026),
          eventId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
          deviceId: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
        ),
        remote: mutation(
          value: 'b',
          at: DateTime.utc(2026, 12, 12, 2),
          eventId: 'cccccccc-cccc-4ccc-8ccc-cccccccccccc',
          deviceId: 'dddddddd-dddd-4ddd-8ddd-dddddddddddd',
        ),
      ),
      throwsArgumentError,
    );
  });
}
