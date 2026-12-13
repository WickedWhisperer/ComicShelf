import 'dart:convert';

import 'package:drift/drift.dart';

import '../../library/data/comic_shelf_database.dart';
import '../domain/sync_event.dart';

extension SyncDatabaseExtension on ComicShelfDatabase {
  Future<String> getOrCreateSyncDeviceId() async {
    final existing = await customSelect(
      'SELECT device_id FROM sync_device WHERE singleton_id = 1',
    ).getSingleOrNull();
    if (existing != null) return existing.data['device_id'] as String;

    final deviceId = SyncIdGenerator.newUuidV4();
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
      await _recordTextFieldClocks(event);
      return result;
    });
  }

  Future<T> commitWithSyncEventFactory<T>({
    required Future<SyncEvent> Function() eventBuilder,
    required Future<T> Function() mutation,
  }) {
    return transaction(() async {
      final event = await eventBuilder();
      final result = await mutation();
      await enqueueSyncEvent(event);
      await _recordTextFieldClocks(event);
      return result;
    });
  }

  Future<void> _recordTextFieldClocks(SyncEvent event) async {
    if (event.schemaVersion < 2) return;

    final allowedFields = switch (event.entityType) {
      'user_series_state' => const {'notes'},
      'user_issue_state' => const {
        'notes',
        'condition',
        'grade',
        'purchaseStore',
      },
      _ => const <String>{},
    };
    if (allowedFields.isEmpty) return;

    final rawBaseValues = event.payload['baseValues'];
    if (rawBaseValues is! Map ||
        rawBaseValues.length != allowedFields.length ||
        !allowedFields.every(rawBaseValues.containsKey)) {
      throw const FormatException(
        'Version 2 text state event requires complete baseValues.',
      );
    }

    for (final entry in rawBaseValues.entries) {
      if (entry.key is! String || !allowedFields.contains(entry.key)) {
        throw const FormatException('Unsupported text field base value.');
      }
      final fieldName = entry.key as String;
      final baseValue = entry.value;
      final currentValue = event.payload[fieldName];
      if ((baseValue != null && baseValue is! String) ||
          (currentValue != null && currentValue is! String)) {
        throw const FormatException('Invalid text field base value.');
      }
      if (baseValue == currentValue) continue;

      await customInsert(
        '''
          INSERT INTO sync_field_clock (
            entity_type, entity_id, field_name, base_value, current_value,
            updated_at, device_id, event_id
          ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
          ON CONFLICT(entity_type, entity_id, field_name) DO UPDATE SET
            base_value = excluded.base_value,
            current_value = excluded.current_value,
            updated_at = excluded.updated_at,
            device_id = excluded.device_id,
            event_id = excluded.event_id
        ''',
        variables: [
          Variable.withString(event.entityType),
          Variable.withString(event.entityId),
          Variable.withString(fieldName),
          Variable<String>(baseValue as String?),
          Variable<String>(currentValue as String?),
          Variable.withInt(event.createdAt.toUtc().millisecondsSinceEpoch),
          Variable.withString(event.deviceId),
          Variable.withString(event.eventId),
        ],
      );
    }
  }

  Future<void> enqueueSyncEvent(SyncEvent event) async {
    if (!SyncIdGenerator.isUuidV4(event.eventId) ||
        !SyncIdGenerator.isUuidV4(event.deviceId)) {
      throw ArgumentError('Sync event and device IDs must be UUIDv4 values.');
    }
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

  Future<Map<String, int>> getSyncableLocalRecordCounts() async {
    final row = await customSelect('''
      SELECT
        (SELECT COUNT(*) FROM library_series) AS library_series,
        (SELECT COUNT(*) FROM library_issue) AS library_issues,
        (SELECT COUNT(*) FROM user_series_state) AS series_states,
        (SELECT COUNT(*) FROM user_issue_state) AS issue_states,
        (SELECT COUNT(*) FROM read_session) AS read_sessions,
        (SELECT COUNT(*) FROM comic_reader_bookmarks) AS bookmarks,
        (SELECT COUNT(*) FROM reading_list) AS reading_lists,
        (SELECT COUNT(*) FROM reading_list_item) AS reading_list_items,
        (SELECT COUNT(*) FROM library_categories) AS categories
    ''').getSingle();
    return {
      'librarySeries': row.data['library_series'] as int,
      'libraryIssues': row.data['library_issues'] as int,
      'seriesStates': row.data['series_states'] as int,
      'issueStates': row.data['issue_states'] as int,
      'readSessions': row.data['read_sessions'] as int,
      'bookmarks': row.data['bookmarks'] as int,
      'readingLists': row.data['reading_lists'] as int,
      'readingListItems': row.data['reading_list_items'] as int,
      'categories': row.data['categories'] as int,
    };
  }

  Future<String?> getSyncAccountLinkChoice(String userId) async {
    final row = await customSelect(
      'SELECT preference_value FROM library_preferences WHERE preference_key = ?',
      variables: [Variable.withString('sync.account_link.$userId')],
    ).getSingleOrNull();
    return row?.data['preference_value'] as String?;
  }

  Future<void> saveSyncAccountLinkChoice({
    required String userId,
    required String choice,
  }) async {
    const allowed = {'uploadLocalAndMerge', 'downloadCloud', 'keepSeparate'};
    if (!allowed.contains(choice)) {
      throw ArgumentError.value(choice, 'choice', 'Unsupported link choice.');
    }
    await customInsert(
      '''
        INSERT INTO library_preferences (preference_key, preference_value)
        VALUES (?, ?)
        ON CONFLICT(preference_key) DO UPDATE SET
          preference_value = excluded.preference_value
      ''',
      variables: [
        Variable.withString('sync.account_link.$userId'),
        Variable.withString(choice),
      ],
    );
  }
}
