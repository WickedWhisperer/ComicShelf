import 'package:drift/drift.dart';

import '../../library/data/comic_shelf_database.dart';
import '../domain/sync_conflict_resolver.dart';
import '../domain/sync_event.dart';

class SyncConflictCopy {
  const SyncConflictCopy({
    required this.id,
    required this.entityType,
    required this.entityId,
    required this.fieldName,
    required this.losingValue,
    required this.winningValue,
    required this.sourceEventId,
    required this.sourceDeviceId,
    required this.occurredAt,
    required this.status,
  });

  final String id;
  final String entityType;
  final String entityId;
  final String fieldName;
  final String? losingValue;
  final String? winningValue;
  final String sourceEventId;
  final String sourceDeviceId;
  final DateTime occurredAt;
  final String status;

  factory SyncConflictCopy.fromRow(Map<String, Object?> row) {
    return SyncConflictCopy(
      id: row['id']! as String,
      entityType: row['entity_type']! as String,
      entityId: row['entity_id']! as String,
      fieldName: row['field_name']! as String,
      losingValue: row['losing_value'] as String?,
      winningValue: row['winning_value'] as String?,
      sourceEventId: row['source_event_id']! as String,
      sourceDeviceId: row['source_device_id']! as String,
      occurredAt: DateTime.fromMillisecondsSinceEpoch(
        row['occurred_at']! as int,
        isUtc: true,
      ),
      status: row['status']! as String,
    );
  }
}

/// Persists the losing side of a concurrent text edit without changing the
/// canonical entity value. The caller remains responsible for applying the
/// resolver's winning value in the same surrounding transaction.
extension SyncConflictCopyStore on ComicShelfDatabase {
  Future<FieldMergeResult<String?>> mergeAndStoreTextConflict({
    required String entityType,
    required String entityId,
    required String fieldName,
    required FieldValueMutation<String?> local,
    required FieldValueMutation<String?> remote,
    SyncConflictResolver resolver = const SyncConflictResolver(),
  }) async {
    _validateConflictTarget(entityType, fieldName);
    final result = resolver.resolveField(local, remote);
    if (!result.hasConflict) return result;

    final localWins = result.value == local.value;
    final loser = localWins ? remote : local;
    await customInsert(
      '''
        INSERT OR IGNORE INTO sync_conflict_copy (
          id, entity_type, entity_id, field_name, losing_value, winning_value,
          source_event_id, source_device_id, occurred_at, status
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 'unresolved')
      ''',
      variables: [
        Variable.withString(SyncIdGenerator.newUuidV4()),
        Variable.withString(entityType),
        Variable.withString(entityId),
        Variable.withString(fieldName),
        Variable<String>(loser.value),
        Variable<String>(result.value),
        Variable.withString(loser.eventId),
        Variable.withString(loser.deviceId),
        Variable.withInt(loser.occurredAt.toUtc().millisecondsSinceEpoch),
      ],
    );
    return result;
  }

  Future<List<SyncConflictCopy>> getUnresolvedSyncConflictCopies({
    int limit = 100,
  }) async {
    final safeLimit = limit.clamp(1, 500).toInt();
    final rows = await customSelect(
      '''
        SELECT * FROM sync_conflict_copy
        WHERE status = 'unresolved'
        ORDER BY occurred_at DESC, id DESC
        LIMIT ?
      ''',
      variables: [Variable.withInt(safeLimit)],
    ).get();
    return rows
        .map((row) => SyncConflictCopy.fromRow(row.data))
        .toList(growable: false);
  }

  Future<void> markSyncConflictCopyResolved(String id) async {
    await customUpdate(
      "UPDATE sync_conflict_copy SET status = 'resolved' WHERE id = ? AND status = 'unresolved'",
      variables: [Variable.withString(id)],
    );
  }

  Future<void> dismissSyncConflictCopy(String id) async {
    await customUpdate(
      "UPDATE sync_conflict_copy SET status = 'dismissed' WHERE id = ? AND status = 'unresolved'",
      variables: [Variable.withString(id)],
    );
  }

  void _validateConflictTarget(String entityType, String fieldName) {
    const allowedFields = {
      'user_series_state': {'notes'},
      'user_issue_state': {
        'notes',
        'condition',
        'grade',
        'purchase_store',
        'purchaseStore',
      },
      'local_comics': {
        'title_override',
        'series_override',
        'issue_number_override',
        'volume_override',
        'publisher_override',
        'summary_override',
        'year_override',
      },
    };
    final fields = allowedFields[entityType];
    if (fields == null || !fields.contains(fieldName)) {
      throw ArgumentError('Unsupported sync text-conflict target.');
    }
  }
}
