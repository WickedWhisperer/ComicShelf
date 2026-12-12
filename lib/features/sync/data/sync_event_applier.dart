import 'package:drift/drift.dart';

import '../../library/data/comic_shelf_database.dart';
import '../domain/sync_event.dart';
import '../domain/sync_payload_codec.dart';

enum SyncApplyStatus { applied, duplicate, deferred }

class SyncApplyResult {
  const SyncApplyResult(this.status, {this.reason});

  final SyncApplyStatus status;
  final String? reason;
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
      // Item order is list-revision scoped. The v1 item payload has no list
      // revision, so applying concurrent reorder events as independent LWW
      // rows could create duplicate sequence indexes or silently reorder a
      // list. Keep the event retryable until the revisioned contract exists.
      if (payload is ReadingListItemPayload) {
        return const SyncApplyResult(
          SyncApplyStatus.deferred,
          reason: 'reading_list_revision_required',
        );
      }

      if (event.operation == SyncOperation.delete) {
        await _deleteRemoteEntity(event.entityType, event.entityId);
      } else {
        await _upsertRemoteEntity(event, payload.toJson());
      }

      await _recordAppliedEvent(event);
      return const SyncApplyResult(SyncApplyStatus.applied);
    });
  }

  Future<void> _recordAppliedEvent(SyncEvent event) async {
    await customInsert(
      'INSERT INTO sync_applied_event (event_id, entity_type, entity_id, applied_at) VALUES (?, ?, ?, ?)',
      variables: [
        Variable.withString(event.eventId),
        Variable.withString(event.entityType),
        Variable.withString(event.entityId),
        Variable.withInt(DateTime.now().toUtc().millisecondsSinceEpoch),
      ],
    );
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