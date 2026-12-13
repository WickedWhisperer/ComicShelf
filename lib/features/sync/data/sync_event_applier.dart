import 'package:drift/drift.dart';

import '../../library/data/comic_shelf_database.dart';
import '../domain/sync_conflict_resolver.dart';
import '../domain/sync_event.dart';
import '../domain/sync_payload_codec.dart';
import 'sync_conflict_copy_store.dart';
import 'sync_database_extension.dart';

enum SyncApplyStatus { applied, duplicate, deferred }

class SyncApplyResult {
  const SyncApplyResult(this.status, {this.reason});

  final SyncApplyStatus status;
  final String? reason;
}

class SyncDeferredEventException implements Exception {
  const SyncDeferredEventException(this.eventId, this.reason);

  final String eventId;
  final String reason;

  @override
  String toString() => 'Remote event $eventId was deferred ($reason).';
}

class SyncDependencyException implements Exception {
  const SyncDependencyException(this.entityType, this.entityId);

  final String entityType;
  final String entityId;

  @override
  String toString() => 'Missing sync dependency: $entityType/$entityId';
}

/// Applies validated remote events without touching the local outbox.
///
/// The event receipt, entity mutation and conflict clock share one SQLite
/// transaction. Callers must not advance a pull cursor for a deferred event.
extension SyncEventApplier on ComicShelfDatabase {
  /// Applies a complete server page and advances its cursor atomically.
  ///
  /// If any event is deferred or fails validation/dependency checks, all
  /// earlier event mutations and the cursor update are rolled back together.
  Future<void> applyRemoteSyncPageAndCheckpoint({
    required String userId,
    required String deviceId,
    required int afterRevision,
    required SyncPullPage page,
    DateTime? appliedAt,
  }) async {
    if (userId.isEmpty ||
        deviceId.isEmpty ||
        afterRevision < 0 ||
        page.nextCursor < afterRevision ||
        (page.events.isEmpty
            ? page.nextCursor != afterRevision
            : page.nextCursor != page.events.last.serverRevision)) {
      throw ArgumentError('Invalid remote sync page or checkpoint.');
    }

    var previousRevision = afterRevision;
    for (final remote in page.events) {
      if (remote.serverRevision <= previousRevision) {
        throw ArgumentError('Remote sync revisions must be strictly ordered.');
      }
      previousRevision = remote.serverRevision;
    }

    await transaction(() async {
      final current = await getSyncCheckpoint(
        userId: userId,
        deviceId: deviceId,
      );
      if ((current?.lastPulledCursor ?? 0) != afterRevision) {
        throw StateError('The local sync cursor changed before page apply.');
      }

      for (final remote in page.events) {
        final result = await applyRemoteSyncEvent(remote.event);
        if (result.status == SyncApplyStatus.deferred) {
          throw SyncDeferredEventException(
            remote.event.eventId,
            result.reason ?? 'remote_event_deferred',
          );
        }
      }

      await saveSyncCheckpoint(
        SyncCheckpoint(
          userId: userId,
          deviceId: deviceId,
          lastPulledCursor: page.nextCursor,
          lastSuccessAt: (appliedAt ?? DateTime.now()).toUtc(),
        ),
      );
    });
  }

  Future<SyncApplyResult> applyRemoteSyncEvent(SyncEvent event) async {
    return transaction(() async {
      await _ensureRemoteApplySchema();

      final alreadyApplied = await customSelect(
        'SELECT 1 AS found FROM sync_applied_event WHERE event_id = ?',
        variables: [Variable.withString(event.eventId)],
      ).getSingleOrNull();
      if (alreadyApplied != null) {
        return const SyncApplyResult(SyncApplyStatus.duplicate);
      }

      final payload = const SyncPayloadCodecRegistry().decodeEvent(event);
      // Every structural list mutation, including item deletes, is list-
      // revision scoped. Applying a single legacy item event could leave the
      // local snapshot inconsistent with the list revision.
      if (event.entityType == 'reading_list_item') {
        return const SyncApplyResult(
          SyncApplyStatus.deferred,
          reason: 'reading_list_revision_required',
        );
      }
      if (payload is ReadingListRevisionPayload) {
        final result = await _applyReadingListRevision(event, payload);
        await _recordAppliedEvent(
          event,
          updateClock: result.reason != 'stale_list_revision_ignored',
        );
        return result;
      }
      if (await _shouldIgnoreStaleEvent(event, payload.toJson())) {
        await customInsert(
          'INSERT INTO sync_applied_event (event_id, entity_type, entity_id, applied_at) VALUES (?, ?, ?, ?)',
          variables: [
            Variable.withString(event.eventId),
            Variable.withString(event.entityType),
            Variable.withString(event.entityId),
            Variable.withInt(DateTime.now().toUtc().millisecondsSinceEpoch),
          ],
        );
        return const SyncApplyResult(
          SyncApplyStatus.applied,
          reason: 'stale_event_ignored',
        );
      }

      if (event.operation == SyncOperation.delete) {
        await _deleteRemoteEntity(event.entityType, event.entityId);
        await _deleteTextFieldClocks(event.entityType, event.entityId);
      } else {
        final json = Map<String, Object?>.from(payload.toJson());
        if (event.entityType == 'user_series_state' ||
            event.entityType == 'user_issue_state') {
          if (event.schemaVersion >= 2) {
            await _mergeRemoteTextFields(event, json);
          } else {
            await _deleteTextFieldClocks(event.entityType, event.entityId);
          }
        }
        await _upsertRemoteEntity(event, json);
      }

      await _recordAppliedEvent(event);
      return const SyncApplyResult(SyncApplyStatus.applied);
    });
  }

  Future<SyncApplyResult> _applyReadingListRevision(
    SyncEvent event,
    ReadingListRevisionPayload payload,
  ) async {
    final readingListId = event.entityId;
    final list = await customSelect(
      'SELECT revision FROM reading_list WHERE id = ?',
      variables: [Variable.withString(readingListId)],
    ).getSingleOrNull();
    if (list == null) {
      throw SyncDependencyException('reading_list', readingListId);
    }

    final currentRevision = list.data['revision'] as int? ?? 0;
    if (payload.revision < currentRevision ||
        (payload.revision == currentRevision && await _isStale(event))) {
      return const SyncApplyResult(
        SyncApplyStatus.applied,
        reason: 'stale_list_revision_ignored',
      );
    }

    // Validate every catalogue dependency before replacing any rows. The
    // surrounding transaction also guarantees rollback if an insert fails.
    for (final item in payload.items) {
      if (item.issueId != null) {
        await _requireRow('issue', 'id', item.issueId!);
      }
      if (item.seriesId != null) {
        await _requireRow('series', 'id', item.seriesId!);
      }
    }

    await customStatement(
      'DELETE FROM reading_list_item WHERE reading_list_id = ?',
      [readingListId],
    );
    for (final item in payload.items) {
      await customStatement(
        '''
        INSERT INTO reading_list_item (
          id, reading_list_id, issue_id, series_id, series_title_snapshot,
          display_number_snapshot, issue_title_snapshot, role, is_optional,
          sequence_index, notes
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ''',
        [
          item.id,
          readingListId,
          item.issueId,
          item.seriesId,
          item.seriesTitleSnapshot,
          item.displayNumberSnapshot,
          item.issueTitleSnapshot,
          item.role,
          _boolInt(item.isOptional),
          item.sequenceIndex,
          item.notes,
        ],
      );
    }
    await customStatement(
      'UPDATE reading_list SET revision = ?, updated_at = ? WHERE id = ?',
      [
        payload.revision,
        event.createdAt.toUtc().millisecondsSinceEpoch,
        readingListId,
      ],
    );
    return const SyncApplyResult(SyncApplyStatus.applied);
  }

  Future<void> _mergeRemoteTextFields(
    SyncEvent event,
    Map<String, Object?> payload,
  ) async {
    final rawBaseValues = payload['baseValues'];
    if (rawBaseValues is! Map) {
      throw const FormatException(
        'Version 2 text state event requires baseValues.',
      );
    }

    for (final entry in rawBaseValues.entries) {
      final fieldName = entry.key as String;
      final remoteBaseValue = entry.value as String?;
      final remoteValue = payload[fieldName] as String?;
      if (remoteBaseValue == remoteValue) continue;

      final localRow = await customSelect(
        '''
          SELECT base_value, current_value, updated_at, device_id, event_id
          FROM sync_field_clock
          WHERE entity_type = ? AND entity_id = ? AND field_name = ?
        ''',
        variables: [
          Variable.withString(event.entityType),
          Variable.withString(event.entityId),
          Variable.withString(fieldName),
        ],
      ).getSingleOrNull();

      if (localRow == null) {
        await _writeTextFieldClock(
          event: event,
          fieldName: fieldName,
          baseValue: remoteBaseValue,
          currentValue: remoteValue,
        );
        continue;
      }

      final local = FieldValueMutation<String?>(
        baseValue: localRow.data['base_value'] as String?,
        value: localRow.data['current_value'] as String?,
        occurredAt: DateTime.fromMillisecondsSinceEpoch(
          localRow.data['updated_at'] as int,
          isUtc: true,
        ),
        deviceId: localRow.data['device_id'] as String,
        eventId: localRow.data['event_id'] as String,
      );
      final remote = FieldValueMutation<String?>(
        baseValue: remoteBaseValue,
        value: remoteValue,
        occurredAt: event.createdAt,
        deviceId: event.deviceId,
        eventId: event.eventId,
      );
      final remoteWins = _isRemoteTextMutationLater(
        event,
        local.occurredAt,
        local.deviceId,
        local.eventId,
      );
      final result = await mergeAndStoreTextConflict(
        entityType: event.entityType,
        entityId: event.entityId,
        fieldName: fieldName,
        local: local,
        remote: remote,
      );
      payload[fieldName] = result.value;

      if (remoteWins) {
        await _writeTextFieldClock(
          event: event,
          fieldName: fieldName,
          baseValue: remoteBaseValue,
          currentValue: remoteValue,
        );
      }
    }
  }

  bool _isRemoteTextMutationLater(
    SyncEvent event,
    DateTime localAt,
    String localDeviceId,
    String localEventId,
  ) {
    final timeOrder = event.createdAt.compareTo(localAt);
    if (timeOrder != 0) return timeOrder > 0;
    final deviceOrder = event.deviceId.compareTo(localDeviceId);
    if (deviceOrder != 0) return deviceOrder > 0;
    return event.eventId.compareTo(localEventId) > 0;
  }

  Future<void> _writeTextFieldClock({
    required SyncEvent event,
    required String fieldName,
    required String? baseValue,
    required String? currentValue,
  }) async {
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
        Variable<String>(baseValue),
        Variable<String>(currentValue),
        Variable.withInt(event.createdAt.toUtc().millisecondsSinceEpoch),
        Variable.withString(event.deviceId),
        Variable.withString(event.eventId),
      ],
    );
  }

  Future<void> _deleteTextFieldClocks(
    String entityType,
    String entityId,
  ) async {
    await customStatement(
      'DELETE FROM sync_field_clock WHERE entity_type = ? AND entity_id = ?',
      [entityType, entityId],
    );
  }

  Future<void> _recordAppliedEvent(
    SyncEvent event, {
    bool updateClock = true,
  }) async {
    await customInsert(
      'INSERT INTO sync_applied_event (event_id, entity_type, entity_id, applied_at) VALUES (?, ?, ?, ?)',
      variables: [
        Variable.withString(event.eventId),
        Variable.withString(event.entityType),
        Variable.withString(event.entityId),
        Variable.withInt(DateTime.now().toUtc().millisecondsSinceEpoch),
      ],
    );
    if (!updateClock) return;
    await customInsert(
      '''
      INSERT INTO sync_entity_clock (
        entity_type, entity_id, created_at, device_id, event_id
      ) VALUES (?, ?, ?, ?, ?)
      ON CONFLICT(entity_type, entity_id) DO UPDATE SET
        created_at = excluded.created_at,
        device_id = excluded.device_id,
        event_id = excluded.event_id
      ''',
      variables: [
        Variable.withString(event.entityType),
        Variable.withString(event.entityId),
        Variable.withInt(event.createdAt.toUtc().millisecondsSinceEpoch),
        Variable.withString(event.deviceId),
        Variable.withString(event.eventId),
      ],
    );
  }

  Future<bool> _shouldIgnoreStaleEvent(
    SyncEvent event,
    Map<String, Object?> payload,
  ) async {
    if (event.entityType == 'user_issue_state' &&
        payload['readStateIsManual'] == true) {
      final current = await customSelect(
        'SELECT read_state_is_manual FROM user_issue_state WHERE issue_id = ?',
        variables: [Variable.withString(event.entityId)],
      ).getSingleOrNull();
      final currentIsManual =
          (current?.data['read_state_is_manual'] as int? ?? 0) == 1;
      // An explicit user action outranks automatic page progress even when
      // its timestamp is older than an automatic event from another device.
      if (!currentIsManual) return false;
    }
    return _isStale(event);
  }

  Future<bool> _isStale(SyncEvent event) async {
    final row = await customSelect(
      '''
      SELECT created_at, device_id, event_id FROM sync_entity_clock
      WHERE entity_type = ? AND entity_id = ?
      ''',
      variables: [
        Variable.withString(event.entityType),
        Variable.withString(event.entityId),
      ],
    ).getSingleOrNull();
    if (row == null) return false;
    final incomingTime = event.createdAt.toUtc().millisecondsSinceEpoch;
    final currentTime = row.data['created_at'] as int;
    if (incomingTime != currentTime) return incomingTime < currentTime;
    final incomingDevice = event.deviceId.compareTo(
      row.data['device_id'] as String,
    );
    if (incomingDevice != 0) return incomingDevice < 0;
    return event.eventId.compareTo(row.data['event_id'] as String) <= 0;
  }

  Future<void> _ensureRemoteApplySchema() async {
    await customStatement('''
      CREATE TABLE IF NOT EXISTS sync_applied_event (
        event_id TEXT PRIMARY KEY NOT NULL,
        entity_type TEXT NOT NULL,
        entity_id TEXT NOT NULL,
        applied_at INTEGER NOT NULL
      )
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS sync_entity_clock (
        entity_type TEXT NOT NULL,
        entity_id TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        device_id TEXT NOT NULL,
        event_id TEXT NOT NULL,
        PRIMARY KEY(entity_type, entity_id)
      )
    ''');
    final columns = await customSelect('PRAGMA table_info(user_issue_state)')
        .get();
    if (!columns.any((row) => row.data['name'] == 'read_state_is_manual')) {
      await customStatement(
        'ALTER TABLE user_issue_state ADD COLUMN read_state_is_manual INTEGER NOT NULL DEFAULT 0',
      );
    }
  }

  Future<void> _upsertRemoteEntity(
    SyncEvent event,
    Map<String, Object?> json,
  ) async {
    final id = event.entityId;
    final values = <String, Object?>{};

    switch (event.entityType) {
      case 'library_category':
        values.addAll({
          'id': id,
          'name': json['name'],
          'position': json['position'],
          'is_hidden': _boolInt(json['isHidden']),
          'created_at': json['createdAt'],
        });
        await _upsert('library_categories', values, 'id');
        break;
      case 'library_series':
        final seriesId = json['seriesId']! as String;
        await _requireRow('series', 'id', seriesId);
        final categoryId = json['categoryId'] as String?;
        if (categoryId != null) {
          await _requireRow('library_categories', 'id', categoryId);
        }
        values.addAll({
          'id': id,
          'series_id': seriesId,
          'category_id': categoryId,
          'added_at': json['addedAt'],
          'sort_order': json['sortOrder'],
          'pinned': _boolInt(json['pinned']),
        });
        await _upsert('library_series', values, 'series_id');
        break;
      case 'library_issue':
        final issueId = json['issueId']! as String;
        await _requireRow('issue', 'id', issueId);
        values.addAll({
          'id': id,
          'issue_id': issueId,
          'added_at': json['addedAt'],
          'personal_tags': json['personalTags'],
        });
        await _upsert('library_issue', values, 'issue_id');
        break;
      case 'user_series_state':
        final seriesId = event.entityId;
        await _requireRow('series', 'id', seriesId);
        values.addAll({
          'series_id': seriesId,
          'reading_status': json['readingStatus'],
          'started_at': json['startedAt'],
          'completed_at': json['completedAt'],
          'rating': json['rating'],
          'notes': json['notes'],
          'updated_at': json['updatedAt'],
        });
        await _upsert('user_series_state', values, 'series_id');
        break;
      case 'user_issue_state':
        final issueId = event.entityId;
        await _requireRow('issue', 'id', issueId);
        final incomingManual = json['readStateIsManual']! as bool;
        final current = await customSelect(
          'SELECT read_state_is_manual FROM user_issue_state WHERE issue_id = ?',
          variables: [Variable.withString(issueId)],
        ).getSingleOrNull();
        final existingManual =
            (current?.data['read_state_is_manual'] as int? ?? 0) == 1;
        values.addAll({
          'issue_id': issueId,
          'read_status': json['readStatus'],
          'current_page': json['currentPage'],
          'progress': json['progress'],
          'read_at': json['readAt'],
          'rating': json['rating'],
          'notes': json['notes'],
          'ownership_status': json['ownershipStatus'],
          'owned_format': json['ownedFormat'],
          'condition': json['condition'],
          'grade': json['grade'],
          'purchase_price_minor': json['purchasePriceMinor'],
          'purchase_currency': json['purchaseCurrency'],
          'purchase_store': json['purchaseStore'],
          'purchase_date': json['purchaseDate'],
          'updated_at': json['updatedAt'],
          'read_state_is_manual': _boolInt(incomingManual || existingManual),
        });
        if (existingManual && !incomingManual) {
          final old = await customSelect(
            'SELECT read_status, current_page, progress, read_at FROM user_issue_state WHERE issue_id = ?',
            variables: [Variable.withString(issueId)],
          ).getSingle();
          values['read_status'] = old.data['read_status'];
          values['current_page'] = old.data['current_page'];
          values['progress'] = old.data['progress'];
          values['read_at'] = old.data['read_at'];
        }
        await _upsert('user_issue_state', values, 'issue_id');
        break;
      case 'read_session':
        final issueId = json['issueId']! as String;
        await _requireRow('issue', 'id', issueId);
        values.addAll({
          'id': id,
          'issue_id': issueId,
          'started_at': json['startedAt'],
          'ended_at': json['endedAt'],
          'start_page': json['startPage'],
          'end_page': json['endPage'],
          'duration_seconds': json['durationSeconds'],
        });
        await _upsert('read_session', values, 'id');
        break;
      case 'reading_list':
        final storyArcId = json['storyArcId'] as String?;
        if (storyArcId != null) {
          await _requireRow('story_arc', 'id', storyArcId);
        }
        values.addAll({
          'id': id,
          'title': json['title'],
          'description': json['description'],
          'list_type': json['listType'],
          'story_arc_id': storyArcId,
          'created_at': json['createdAt'],
          'updated_at': json['updatedAt'],
        });
        await _upsert('reading_list', values, 'id');
        break;
      case 'comic_bookmark':
        final fingerprint = json['contentSha256']! as String;
        final comic = await customSelect(
          'SELECT id FROM local_comics WHERE lower(sha256) = ? ORDER BY imported_at, id LIMIT 1',
          variables: [Variable.withString(fingerprint)],
        ).getSingleOrNull();
        if (comic == null) {
          throw SyncDependencyException('local_comic_sha256', fingerprint);
        }
        values.addAll({
          'id': id,
          'comic_id': comic.data['id'],
          'page_index': json['pageIndex'],
          'label': json['label'],
          'created_at': json['createdAt'],
        });
        await _upsert('comic_reader_bookmarks', values, 'comic_id, page_index');
        break;
      default:
        throw FormatException('Unsupported sync entity: ${event.entityType}');
    }
  }

  Future<void> _deleteRemoteEntity(String entityType, String id) async {
    final table = switch (entityType) {
      'library_category' => 'library_categories',
      'library_series' => 'library_series',
      'library_issue' => 'library_issue',
      'user_series_state' => 'user_series_state',
      'user_issue_state' => 'user_issue_state',
      'read_session' => 'read_session',
      'reading_list' => 'reading_list',
      'reading_list_item' => 'reading_list_item',
      'comic_bookmark' => 'comic_reader_bookmarks',
      _ => throw FormatException('Unsupported sync entity: $entityType'),
    };
    final key = switch (entityType) {
      'user_series_state' => 'series_id',
      'user_issue_state' => 'issue_id',
      _ => 'id',
    };
    await customStatement('DELETE FROM $table WHERE $key = ?', [id]);
  }

  Future<void> _requireRow(String table, String key, String id) async {
    // Table/key names are selected only by the fixed call sites above.
    final row = await customSelect(
      'SELECT 1 AS found FROM $table WHERE $key = ? LIMIT 1',
      variables: [Variable.withString(id)],
    ).getSingleOrNull();
    if (row == null) throw SyncDependencyException(table, id);
  }

  Future<void> _upsert(
    String table,
    Map<String, Object?> values,
    String conflictKey,
  ) async {
    final columns = values.keys.toList(growable: false);
    final placeholders = List.filled(columns.length, '?').join(', ');
    final updates = columns
        .where((column) => column != conflictKey)
        .map((column) => '$column = excluded.$column')
        .join(', ');
    final sql =
        '''
      INSERT INTO $table (${columns.join(', ')})
      VALUES ($placeholders)
      ON CONFLICT($conflictKey) DO UPDATE SET $updates
    ''';
    await customStatement(
      sql,
      columns.map((column) => values[column]).toList(),
    );
  }

  int _boolInt(Object? value) => value == true ? 1 : 0;
}
