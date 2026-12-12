import 'dart:convert';
import 'dart:math';

import 'package:drift/drift.dart';

import '../../library/data/comic_shelf_database.dart';
import '../domain/sync_event.dart';

extension SyncDatabaseExtension on ComicShelfDatabase {
  Future<String> getOrCreateSyncDeviceId() async {
    final existing = await customSelect(
      'SELECT device_id FROM sync_device WHERE singleton_id = 1',
    ).getSingleOrNull();
    if (existing != null) return existing.data['device_id'] as String;

    final deviceId = _newUuidV4();
    await customInsert(
      'INSERT OR IGNORE INTO sync_device (singleton_id, device_id, created_at) VALUES (1, ?, ?)',
      variables: [
        Variable.withString(deviceId),
        Variable.withInt(DateTime.now().toUtc().millisecondsSinceEpoch),
      ],
    );
    final saved = await customSelect(
      'SELECT device_id FROM sync_device WHERE singleton_id = 1',
    ).getSingle();
    return saved.data['device_id'] as String;
  }

  Future<T> commitWithSyncEvent<T>({
    required SyncEvent event,
    required Future<T> Function() mutation,
  }) {
    return transaction(() async {
      final result = await mutation();
      await enqueueSyncEvent(event);
      return result;
    });
  }

  Future<void> enqueueSyncEvent(SyncEvent event) async {
    await customInsert(
      '''
        INSERT OR IGNORE INTO sync_outbox (
          event_id, device_id, entity_type, entity_id, operation,
          payload_json, created_at, schema_version, attempt_count,
          next_attempt_at
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, 0, ?)
      ''',
      variables: [
        Variable.withString(event.eventId),
        Variable.withString(event.deviceId),
        Variable.withString(event.entityType),
        Variable.withString(event.entityId),
        Variable.withString(event.operation.name),
        Variable.withString(jsonEncode(event.payload)),
        Variable.withInt(event.createdAt.toUtc().millisecondsSinceEpoch),
        Variable.withInt(event.schemaVersion),
        Variable.withInt(event.createdAt.toUtc().millisecondsSinceEpoch),
      ],
    );
  }

  Future<List<SyncOutboxItem>> getPendingSyncEvents({
    int limit = 50,
    DateTime? now,
  }) async {
    final safeLimit = limit.clamp(1, 100).toInt();
    final timestamp = (now ?? DateTime.now()).toUtc().millisecondsSinceEpoch;
    final rows = await customSelect(
      '''
        SELECT event_id, device_id, entity_type, entity_id, operation,
               payload_json, created_at, schema_version, attempt_count,
               next_attempt_at
        FROM sync_outbox
        WHERE acknowledged_at IS NULL AND next_attempt_at <= ?
        ORDER BY created_at ASC, event_id ASC
        LIMIT ?
      ''',
      variables: [Variable.withInt(timestamp), Variable.withInt(safeLimit)],
    ).get();

    return rows
        .map((row) {
          final data = row.data;
          final event = SyncEvent(
            eventId: data['event_id'] as String,
            deviceId: data['device_id'] as String,
            entityType: data['entity_type'] as String,
            entityId: data['entity_id'] as String,
            operation: SyncOperation.fromJsonValue(data['operation']),
            payload: Map<String, Object?>.from(
              jsonDecode(data['payload_json'] as String) as Map,
            ),
            createdAt: DateTime.fromMillisecondsSinceEpoch(
              data['created_at'] as int,
              isUtc: true,
            ),
            schemaVersion: data['schema_version'] as int,
          );
          return SyncOutboxItem(
            event: event,
            attemptCount: data['attempt_count'] as int,
            nextAttemptAt: DateTime.fromMillisecondsSinceEpoch(
              data['next_attempt_at'] as int,
              isUtc: true,
            ),
          );
        })
        .toList(growable: false);
  }

  Future<void> acknowledgeSyncEvents(
    List<String> eventIds, {
    DateTime? acknowledgedAt,
  }) async {
    if (eventIds.isEmpty) return;
    final placeholders = List.filled(eventIds.length, '?').join(', ');
    await customStatement(
      'UPDATE sync_outbox SET acknowledged_at = ? WHERE event_id IN ($placeholders)',
      [
        (acknowledgedAt ?? DateTime.now()).toUtc().millisecondsSinceEpoch,
        ...eventIds,
      ],
    );
  }

  Future<void> recordSyncFailure({
    required String eventId,
    required int nextAttempt,
    required DateTime retryAt,
    required String failureCode,
  }) async {
    final safeCode = RegExp(r'^[a-zA-Z0-9_.-]{1,64}$').hasMatch(failureCode)
        ? failureCode
        : 'sync_failure';
    await customUpdate(
      '''
        UPDATE sync_outbox
        SET attempt_count = ?, next_attempt_at = ?, last_error_code = ?
        WHERE event_id = ? AND acknowledged_at IS NULL
      ''',
      variables: [
        Variable.withInt(nextAttempt.clamp(1, 1000).toInt()),
        Variable.withInt(retryAt.toUtc().millisecondsSinceEpoch),
        Variable.withString(safeCode),
        Variable.withString(eventId),
      ],
    );
  }

  Future<void> saveSyncCheckpoint(SyncCheckpoint checkpoint) async {
    await customInsert(
      '''
        INSERT INTO sync_checkpoint (
          user_id, device_id, last_pulled_cursor, last_success_at
        ) VALUES (?, ?, ?, ?)
        ON CONFLICT(user_id, device_id) DO UPDATE SET
          last_pulled_cursor = excluded.last_pulled_cursor,
          last_success_at = excluded.last_success_at
      ''',
      variables: [
        Variable.withString(checkpoint.userId),
        Variable.withString(checkpoint.deviceId),
        Variable.withInt(checkpoint.lastPulledCursor),
        Variable<int>(checkpoint.lastSuccessAt?.toUtc().millisecondsSinceEpoch),
      ],
    );
  }

  Future<SyncCheckpoint?> getSyncCheckpoint({
    required String userId,
    required String deviceId,
  }) async {
    final row = await customSelect(
      '''
        SELECT last_pulled_cursor, last_success_at
        FROM sync_checkpoint WHERE user_id = ? AND device_id = ?
      ''',
      variables: [Variable.withString(userId), Variable.withString(deviceId)],
    ).getSingleOrNull();
    if (row == null) return null;
    return SyncCheckpoint(
      userId: userId,
      deviceId: deviceId,
      lastPulledCursor: row.data['last_pulled_cursor'] as int,
      lastSuccessAt: row.data['last_success_at'] == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(
              row.data['last_success_at'] as int,
              isUtc: true,
            ),
    );
  }

  String _newUuidV4() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((value) => value.toRadixString(16).padLeft(2, '0'));
    final value = hex.join();
    return '${value.substring(0, 8)}-${value.substring(8, 12)}-'
        '${value.substring(12, 16)}-${value.substring(16, 20)}-'
        '${value.substring(20)}';
  }
}
