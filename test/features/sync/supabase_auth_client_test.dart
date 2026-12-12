import 'package:comic_shelf/features/sync/data/supabase_auth_client.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeTokenStore implements SyncRefreshTokenStore {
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

class FakeAuthTransport implements SupabaseAuthTransport {
  FakeAuthTransport(this.responses);

  final List<SupabaseHttpResponse> responses;
  final requests = <({Uri uri, Map<String, String> headers, String body})>[];
  final getRequests = <({Uri uri, Map<String, String> headers})>[];
  bool closed = false;

  @override
  Future<SupabaseHttpResponse> post(
    Uri uri, {
    required Map<String, String> headers,
    required String body,
  }) async {
    requests.add((uri: uri, headers: headers, body: body));
    if (responses.isEmpty) {
      throw StateError('No fake response was configured.');
    }
    return responses.removeAt(0);
  }

  @override
  Future<SupabaseHttpResponse> get(
    Uri uri, {
    required Map<String, String> headers,
  }) async {
    getRequests.add((uri: uri, headers: headers));
    if (responses.isEmpty) {
      throw StateError('No fake response was configured.');
    }
    return responses.removeAt(0);
  }

  @override
  void close() {
    closed = true;
  }
}

void main() {
  final config = SupabaseAuthConfig(
    baseUrl: Uri.parse('https://comic-shelf.example.test'),
    publishableKey: 'sb_publishable_test_key',
  );

  test(
    'sign-in sends credentials to the password grant and stores refresh token',
    () async {
      final store = FakeTokenStore();
      final transport = FakeAuthTransport([
        SupabaseHttpResponse(
          200,
          '{"access_token":"access-token",'
              '"refresh_token":"refresh-token","expires_in":3600,'
              '"user":{"id":"aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa",'
              '"email":"reader@example.test"}}',
        ),
      ]);
      final client = SupabaseAuthClient(
        config: config,
        tokenStore: store,
        transport: transport,
      );

      final session = await client.signIn(
        email: ' reader@example.test ',
        password: 'correct horse battery staple',
      );

      expect(transport.requests.single.uri.path, '/auth/v1/token');
      expect(
        transport.requests.single.uri.queryParameters['grant_type'],
        'password',
      );
      expect(
        transport.requests.single.headers['apikey'],
        config.publishableKey,
      );
      expect(
        transport.requests.single.body,
        contains('"email":"reader@example.test"'),
      );
      expect(session.userId, 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
      expect(session.email, 'reader@example.test');
      expect(store.value, 'refresh-token');
      expect(await client.validAccessToken(), 'access-token');
      client.dispose();
      expect(transport.closed, isTrue);
    },
  );

  test(
    'signup confirmation response does not create an authenticated session',
    () async {
      final store = FakeTokenStore();
      final transport = FakeAuthTransport([
        const SupabaseHttpResponse(
          200,
          '{"id":"pending-user","email":"reader@example.test"}',
        ),
      ]);
      final client = SupabaseAuthClient(
        config: config,
        tokenStore: store,
        transport: transport,
      );

      final session = await client.signUp(
        email: 'reader@example.test',
        password: 'correct horse battery staple',
      );

      expect(session, isNull);
      expect(client.currentSession, isNull);
      expect(store.value, isNull);
      client.dispose();
    },
  );

  test(
    'restores an existing session using the saved refresh token',
    () async {
      final store = FakeTokenStore()..value = 'old-refresh-token';
      final transport = FakeAuthTransport([
        SupabaseHttpResponse(
          200,
          '{"access_token":"new-access","refresh_token":"rotated-refresh",'
              '"expires_in":3600,"user":{"id":"aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa"}}',
        ),
      ]);
      final client = SupabaseAuthClient(
        config: config,
        tokenStore: store,
        transport: transport,
      );

      final session = await client.restoreSession();

      expect(
        transport.requests.single.uri.queryParameters['grant_type'],
        'refresh_token',
      );
      expect(
        transport.requests.single.body,
        contains('"refresh_token":"old-refresh-token"'),
      );
      expect(session?.accessToken, 'new-access');
      expect(store.value, 'rotated-refresh');
      client.dispose();
    },
  );

  test(
    'clears a rejected refresh token but keeps network failures retryable',
    () async {
      final invalidStore = FakeTokenStore()..value = 'revoked-refresh-token';
      final invalidTransport = FakeAuthTransport([
        const SupabaseHttpResponse(
          400,
          '{"error_code":"refresh_token_not_found"}',
        ),
      ]);
      final invalidClient = SupabaseAuthClient(
        config: config,
        tokenStore: invalidStore,
        transport: invalidTransport,
      );

      expect(await invalidClient.restoreSession(), isNull);
      expect(invalidStore.value, isNull);
      invalidClient.dispose();

      final offlineStore = FakeTokenStore()
        ..value = 'still-valid-refresh-token';
      final offlineTransport = FakeAuthTransport([]);
      final offlineClient = SupabaseAuthClient(
        config: config,
        tokenStore: offlineStore,
        transport: offlineTransport,
      );
      await expectLater(offlineClient.restoreSession(), throwsStateError);
      expect(offlineStore.value, 'still-valid-refresh-token');
      offlineClient.dispose();
    },
  );

  test(
    'reads an exact cloud event count using the user session',
    () async {
      final store = FakeTokenStore();
      final transport = FakeAuthTransport([
        SupabaseHttpResponse(
          200,
          '[{"server_revision":1}]',
          headers: const {'content-range': '0-0/23'},
        ),
      ]);
      final client = SupabaseAuthClient(
        config: config,
        tokenStore: store,
        transport: transport,
      );
      await client.signIn(
        email: 'reader@example.test',
        password: 'correct horse battery staple',
      );
      transport.responses.add(
        const SupabaseHttpResponse(
          206,
          '[{"server_revision":1}]',
          headers: {'content-range': '0-0/23'},
        ),
      );

      final count = await client.fetchCloudEventCount();

      expect(count, 23);
      expect(transport.getRequests.single.uri.path, '/rest/v1/sync_events');
      expect(
        transport.getRequests.single.headers['Authorization'],
        'Bearer access-token',
      );
      expect(
        transport.getRequests.single.headers['Prefer'],
        'count=exact',
      );
      client.dispose();
    },
  );

  test(
    'does not expose raw Supabase error response bodies',
    () async {
      final store = FakeTokenStore();
      final transport = FakeAuthTransport([
        const SupabaseHttpResponse(
          400,
          '{"error_code":"invalid_credentials","access_token":"must-not-leak"}',
        ),
      ]);
      final client = SupabaseAuthClient(
        config: config,
        tokenStore: store,
        transport: transport,
      );

      try {
        await client.signIn(
          email: 'reader@example.test',
          password: 'incorrect',
        );
        fail('Expected authentication failure.');
      } on SupabaseAuthException catch (error) {
        expect(error.code, 'invalid_credentials');
        expect(error.toString(), isNot(contains('must-not-leak')));
        expect(error.toString(), isNot(contains('incorrect')));
      }
      client.dispose();
    },
  );
}
