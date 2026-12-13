import 'dart:convert';

import 'package:comic_shelf/features/library/data/comic_shelf_database.dart';
import 'package:comic_shelf/features/sync/data/supabase_auth_client.dart';
import 'package:comic_shelf/features/sync/data/supabase_sync_transport_client.dart';
import 'package:comic_shelf/features/sync/data/sync_database_extension.dart';
import 'package:comic_shelf/features/sync/data/sync_transport_coordinator.dart';
import 'package:comic_shelf/features/sync/domain/sync_event.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

const _userId = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const _deviceA = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
const _deviceB = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc';

class _MemoryTokenStore implements SyncRefreshTokenStore {
  @override
  Future<String?> read() async => null;

  @override
  Future<void> write(String value) async {}

  @override
  Future<void> clear() async {}
}

/// In-memory Supabase contract fake shared by multiple device clients.
class _FakeSyncServer implements SupabaseAuthTransport {
  final List<Map<String, dynamic>> events = [];
  final Set<String> devices = {};
  int _nextRevision = 1;
  bool failNextPush = false;

  @override
  Future<SupabaseHttpResponse> post(
    Uri uri, {
    required Map<String, String> headers,
    required String body,
  }) async {
    if (uri.path == '/auth/v1/token') {
      return const SupabaseHttpResponse(
        200,
        '{"access_token":"user-access-token",'
        '"refresh_token":"user-refresh-token","expires_in":3600,'
        '"user":{"id":"aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa",'
        '"email":"reader@example.test"}}',
      );
    }

    if (uri.path == '/rest/v1/devices') {
      final request = jsonDecode(body) as Map<String, dynamic>;
      devices.add(request['id'] as String);
      return const SupabaseHttpResponse(201, '');
    }

    if (uri.path == '/rest/v1/rpc/push_sync_events') {
      if (failNextPush) {
        failNextPush = false;
        return const SupabaseHttpResponse(
          503,
          '{"code":"temporary_unavailable"}',
        );
      }

      final request = jsonDecode(body) as Map<String, dynamic>;
      final deviceId = request['p_device_id'] as String;
      if (!devices.contains(deviceId)) {
        return const SupabaseHttpResponse(403, '{"code":"device_not_found"}');
      }

      var inserted = 0;
      for (final rawEvent in request['p_events'] as List) {
        final event = Map<String, dynamic>.from(rawEvent as Map);
        final alreadyStored = events.any(
          (stored) => stored['eventId'] == event['eventId'],
        );
        if (alreadyStored) continue;
        events.add({...event, 'serverRevision': _nextRevision++});
        inserted++;
      }
      return SupabaseHttpResponse(200, '$inserted');
    }

    if (uri.path == '/rest/v1/rpc/pull_sync_events') {
      final request = jsonDecode(body) as Map<String, dynamic>;
      final afterRevision = request['p_after_revision'] as int;
      final limit = request['p_limit'] as int;
      final page = events
          .where((event) => event['serverRevision'] as int > afterRevision)
          .take(limit)
          .toList(growable: false);
      final nextCursor = page.isEmpty
          ? afterRevision
          : page.last['serverRevision'] as int;
      return SupabaseHttpResponse(
        200,
        jsonEncode({'events': page, 'nextCursor': nextCursor}),
      );
    }

    throw StateError('Unexpected fake Supabase endpoint: ${uri.path}');
  }

  @override
  Future<SupabaseHttpResponse> get(
    Uri uri, {
    required Map<String, String> headers,
  }) async {
    throw StateError('Unexpected GET request: ${uri.path}');
  }

  @override
  void close() {}
}

SyncEvent _categoryEvent({
  required String eventId,
  required String deviceId,
  required String name,
  required DateTime createdAt,
}) => SyncEvent(
  eventId: eventId,
  deviceId: deviceId,
  entityType: 'library_category',
  entityId: 'category-shared',
  operation: SyncOperation.upsert,
  payload: {
    'name': name,
    'position': 0,
    'isHidden': false,
    'createdAt': createdAt.millisecondsSinceEpoch,
  },
  createdAt: createdAt,
  schemaVersion: 1,
);

Future<SyncTransportCoordinator> _createCoordinator({
  required ComicShelfDatabase database,
  required _FakeSyncServer server,
}) async {
  final config = SupabaseAuthConfig(
    baseUrl: Uri.parse('https://example.supabase.co'),
    publishableKey: 'public-key',
  );
  final auth = SupabaseAuthClient(
    config: config,
    tokenStore: _MemoryTokenStore(),
    transport: server,
  );
  await auth.signIn(
    email: 'reader@example.test',
    password: 'correct horse battery staple',
  );
  return SyncTransportCoordinator(
    database: database,
    transport: SupabaseSyncTransportClient(
      config: config,
      authClient: auth,
      transport: server,
    ),
  );
}

Future<void> _chooseUploadAndMerge(ComicShelfDatabase database) {
  return database.saveSyncAccountLinkChoice(
    userId: _userId,
    choice: 'uploadLocalAndMerge',
  );
}

Future<void> _recordLocalCategoryEdit(
  ComicShelfDatabase database,
  SyncEvent event,
) {
  return database.commitWithSyncEvent<void>(
    event: event,
    mutation: () async {
      await database.customStatement(
        '''
        INSERT INTO library_categories (
          id, name, position, is_hidden, created_at
        ) VALUES (?, ?, ?, ?, ?)
        ON CONFLICT(id) DO UPDATE SET
          name = excluded.name,
          position = excluded.position,
          is_hidden = excluded.is_hidden,
          created_at = excluded.created_at
        ''',
        [
          event.entityId,
          event.payload['name'],
          event.payload['position'],
          event.payload['isHidden'] == true ? 1 : 0,
          event.payload['createdAt'],
        ],
      );
    },
  );
}

Future<String> _categoryName(ComicShelfDatabase database) async {
  final row = await database
      .customSelect(
        'SELECT name FROM library_categories WHERE id = ?',
        variables: [Variable.withString('category-shared')],
      )
      .getSingle();
  return row.data['name'] as String;
}

void main() {
  test(
    'two devices converge after offline edits and ordered recovery',
    () async {
      final server = _FakeSyncServer();
      final deviceADatabase = ComicShelfDatabase(NativeDatabase.memory());
      final deviceBDatabase = ComicShelfDatabase(NativeDatabase.memory());

      try {
        await _chooseUploadAndMerge(deviceADatabase);
        await _chooseUploadAndMerge(deviceBDatabase);

        final eventA = _categoryEvent(
          eventId: 'dddddddd-dddd-4ddd-8ddd-dddddddddddd',
          deviceId: _deviceA,
          name: 'Device A version',
          createdAt: DateTime.utc(2026, 12, 13, 10),
        );
        final eventB = _categoryEvent(
          eventId: 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee',
          deviceId: _deviceB,
          name: 'Device B version',
          createdAt: DateTime.utc(2026, 12, 13, 10, 1),
        );

        // Both devices make local edits while disconnected. Their outbox
        // entries and local values exist before either device sees the other.
        await _recordLocalCategoryEdit(deviceADatabase, eventA);
        await _recordLocalCategoryEdit(deviceBDatabase, eventB);

        final deviceA = await _createCoordinator(
          database: deviceADatabase,
          server: server,
        );
        final deviceB = await _createCoordinator(
          database: deviceBDatabase,
          server: server,
        );
        final syncAt = DateTime.utc(2026, 12, 13, 11);

        await deviceA.runOnce(
          userId: _userId,
          deviceId: _deviceA,
          deviceLabel: 'Device A',
          platform: 'android',
          now: syncAt,
        );
        await deviceB.runOnce(
          userId: _userId,
          deviceId: _deviceB,
          deviceLabel: 'Device B',
          platform: 'android',
          now: syncAt,
        );
        await deviceA.runOnce(
          userId: _userId,
          deviceId: _deviceA,
          deviceLabel: 'Device A',
          platform: 'android',
          now: syncAt.add(const Duration(minutes: 1)),
        );

        expect(server.events, hasLength(2));
        expect(await _categoryName(deviceADatabase), 'Device B version');
        expect(await _categoryName(deviceBDatabase), 'Device B version');

        final checkpointA = await deviceADatabase.getSyncCheckpoint(
          userId: _userId,
          deviceId: _deviceA,
        );
        final checkpointB = await deviceBDatabase.getSyncCheckpoint(
          userId: _userId,
          deviceId: _deviceB,
        );
        expect(checkpointA?.lastPulledCursor, 2);
        expect(checkpointB?.lastPulledCursor, 2);
      } finally {
        await deviceADatabase.close();
        await deviceBDatabase.close();
      }
    },
  );

  test(
    'failed upload remains pending and recovers after its retry time',
    () async {
      final server = _FakeSyncServer()..failNextPush = true;
      final database = ComicShelfDatabase(NativeDatabase.memory());

      try {
        await _chooseUploadAndMerge(database);
        final event = _categoryEvent(
          eventId: 'ffffffff-ffff-4fff-8fff-ffffffffffff',
          deviceId: _deviceA,
          name: 'Recovered category',
          createdAt: DateTime.utc(2026, 12, 13, 9),
        );
        await _recordLocalCategoryEdit(database, event);
        final coordinator = await _createCoordinator(
          database: database,
          server: server,
        );
        final firstAttemptAt = DateTime.utc(2026, 12, 13, 10);

        await expectLater(
          coordinator.runOnce(
            userId: _userId,
            deviceId: _deviceA,
            deviceLabel: 'Device A',
            platform: 'android',
            now: firstAttemptAt,
          ),
          throwsA(isA<SyncTransportException>()),
        );

        final failedRow = await database
            .customSelect(
              '''SELECT attempt_count, next_attempt_at, last_error_code,
                      acknowledged_at
               FROM sync_outbox WHERE event_id = ?''',
              variables: [Variable.withString(event.eventId)],
            )
            .getSingle();
        expect(failedRow.data['attempt_count'], 1);
        expect(failedRow.data['last_error_code'], 'temporary_unavailable');
        expect(failedRow.data['acknowledged_at'], isNull);
        expect(server.events, isEmpty);

        final retryAt = DateTime.fromMillisecondsSinceEpoch(
          failedRow.data['next_attempt_at'] as int,
          isUtc: true,
        );
        await coordinator.runOnce(
          userId: _userId,
          deviceId: _deviceA,
          deviceLabel: 'Device A',
          platform: 'android',
          now: retryAt.add(const Duration(seconds: 1)),
        );

        final recoveredRow = await database
            .customSelect(
              'SELECT acknowledged_at FROM sync_outbox WHERE event_id = ?',
              variables: [Variable.withString(event.eventId)],
            )
            .getSingle();
        expect(recoveredRow.data['acknowledged_at'], isNotNull);
        expect(server.events, hasLength(1));
        expect(await _categoryName(database), 'Recovered category');

        final checkpoint = await database.getSyncCheckpoint(
          userId: _userId,
          deviceId: _deviceA,
        );
        expect(checkpoint?.lastPulledCursor, 1);
      } finally {
        await database.close();
      }
    },
  );
}
