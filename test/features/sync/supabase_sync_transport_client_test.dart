import 'dart:convert';

import 'package:comic_shelf/features/sync/data/supabase_auth_client.dart';
import 'package:comic_shelf/features/sync/data/supabase_sync_transport_client.dart';
import 'package:comic_shelf/features/sync/domain/sync_event.dart';
import 'package:flutter_test/flutter_test.dart';

class MemoryTokenStore implements SyncRefreshTokenStore {
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String value) async {
    this.value = value;
  }

  @override
  Future<void> clear() async {
    value = null;
  }
}

class FakeTransport implements SupabaseAuthTransport {
  FakeTransport(this.responses);

  final List<SupabaseHttpResponse> responses;
  final List<({Uri uri, Map<String, String> headers, String body})> requests =
      [];

  @override
  Future<SupabaseHttpResponse> post(
    Uri uri, {
    required Map<String, String> headers,
    required String body,
  }) async {
    requests.add((uri: uri, headers: headers, body: body));
    return responses.removeAt(0);
  }

  @override
  Future<SupabaseHttpResponse> get(
    Uri uri, {
    required Map<String, String> headers,
  }) async {
    throw UnimplementedError();
  }

  @override
  void close() {}
}

void main() {
  const deviceId = '11111111-1111-4111-8111-111111111111';
  const eventId = '22222222-2222-4222-8222-222222222222';

  SupabaseHttpResponse authResponse() => const SupabaseHttpResponse(
    200,
    '{"access_token":"user-jwt","refresh_token":"refresh","expires_in":3600,'
        '"user":{"id":"aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa"}}',
  );

  SyncEvent sampleEvent() => SyncEvent(
    eventId: eventId,
    deviceId: deviceId,
    entityType: 'comic_bookmark',
    entityId: 'bookmark-1',
    operation: SyncOperation.upsert,
    payload: const {'pageIndex': 4},
    createdAt: DateTime.utc(2026, 12, 13),
    schemaVersion: 1,
  );

  test('push uses the authenticated RPC and bounded event envelope', () async {
    final fake = FakeTransport([
      authResponse(),
      const SupabaseHttpResponse(200, '1'),
    ]);
    final config = SupabaseAuthConfig(
      baseUrl: Uri.parse('https://example.supabase.co'),
      publishableKey: 'public-key',
    );
    final auth = SupabaseAuthClient(
      config: config,
      tokenStore: MemoryTokenStore(),
      transport: fake,
    );
    await auth.signIn(email: 'reader@example.test', password: 'password');
    final client = SupabaseSyncTransportClient(
      config: config,
      authClient: auth,
      transport: fake,
    );

    final accepted = await client.pushEvents(
      deviceId: deviceId,
      events: [sampleEvent()],
    );
    final request = fake.requests.last;
    final body = jsonDecode(request.body) as Map<String, dynamic>;

    expect(accepted, 1);
    expect(request.uri.path, '/rest/v1/rpc/push_sync_events');
    expect(request.headers['Authorization'], 'Bearer user-jwt');
    expect(body['p_device_id'], deviceId);
    expect((body['p_events'] as List).single['eventId'], eventId);
  });

  test('pull parses ordered revisions and validates the next cursor', () async {
    final fake = FakeTransport([
      authResponse(),
      SupabaseHttpResponse(
        200,
        jsonEncode({
          'events': [
            {
              ...sampleEvent().toJson(),
              'serverRevision': 7,
            },
          ],
          'nextCursor': 7,
        }),
      ),
    ]);
    final config = SupabaseAuthConfig(
      baseUrl: Uri.parse('https://example.supabase.co'),
      publishableKey: 'public-key',
    );
    final auth = SupabaseAuthClient(
      config: config,
      tokenStore: MemoryTokenStore(),
      transport: fake,
    );
    await auth.signIn(email: 'reader@example.test', password: 'password');
    final client = SupabaseSyncTransportClient(
      config: config,
      authClient: auth,
      transport: fake,
    );

    final page = await client.pullEvents(
      deviceId: deviceId,
      afterRevision: 4,
      limit: 20,
    );

    expect(page.events, hasLength(1));
    expect(page.events.single.serverRevision, 7);
    expect(page.events.single.event.eventId, eventId);
    expect(page.nextCursor, 7);
    expect(fake.requests.last.uri.path, '/rest/v1/rpc/pull_sync_events');
  });

  test('pull rejects a cursor that does not match the returned page', () async {
    final fake = FakeTransport([
      authResponse(),
      const SupabaseHttpResponse(
        200,
        '{"events":[],"nextCursor":9}',
      ),
    ]);
    final config = SupabaseAuthConfig(
      baseUrl: Uri.parse('https://example.supabase.co'),
      publishableKey: 'public-key',
    );
    final auth = SupabaseAuthClient(
      config: config,
      tokenStore: MemoryTokenStore(),
      transport: fake,
    );
    await auth.signIn(email: 'reader@example.test', password: 'password');
    final client = SupabaseSyncTransportClient(
      config: config,
      authClient: auth,
      transport: fake,
    );

    await expectLater(
      client.pullEvents(deviceId: deviceId, afterRevision: 4),
      throwsA(isA<FormatException>()),
    );
  });

  test('push rejects batches outside the server limit before networking', () async {
    final fake = FakeTransport([authResponse()]);
    final config = SupabaseAuthConfig(
      baseUrl: Uri.parse('https://example.supabase.co'),
      publishableKey: 'public-key',
    );
    final auth = SupabaseAuthClient(
      config: config,
      tokenStore: MemoryTokenStore(),
      transport: fake,
    );
    await auth.signIn(email: 'reader@example.test', password: 'password');
    final client = SupabaseSyncTransportClient(
      config: config,
      authClient: auth,
      transport: fake,
    );

    await expectLater(
      client.pushEvents(
        deviceId: deviceId,
        events: List.filled(51, sampleEvent()),
      ),
      throwsArgumentError,
    );
    expect(fake.requests, hasLength(1));
  });
}
