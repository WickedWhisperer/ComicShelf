import 'package:comic_shelf/features/library/data/comic_shelf_database.dart';
import 'package:comic_shelf/features/sync/data/supabase_auth_client.dart';
import 'package:comic_shelf/features/sync/data/supabase_sync_transport_client.dart';
import 'package:comic_shelf/features/sync/data/sync_account_link_service.dart';
import 'package:comic_shelf/features/sync/data/sync_database_extension.dart';
import 'package:comic_shelf/features/sync/data/sync_transport_coordinator.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemoryTokenStore implements SyncRefreshTokenStore {
  @override
  Future<String?> read() async => null;

  @override
  Future<void> write(String value) async {}

  @override
  Future<void> clear() async {}
}

class _NoNetworkTransport implements SupabaseAuthTransport {
  int requestCount = 0;

  @override
  Future<SupabaseHttpResponse> post(
    Uri uri, {
    required Map<String, String> headers,
    required String body,
  }) async {
    requestCount++;
    throw StateError('A blocked sync choice reached the network.');
  }

  @override
  Future<SupabaseHttpResponse> get(
    Uri uri, {
    required Map<String, String> headers,
  }) async {
    requestCount++;
    throw StateError('A blocked sync choice reached the network.');
  }

  @override
  void close() {}
}

void main() {
  const userId = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
  const deviceId = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';

  late ComicShelfDatabase database;
  late _NoNetworkTransport http;
  late SyncTransportCoordinator coordinator;

  setUp(() {
    database = ComicShelfDatabase(NativeDatabase.memory());
    http = _NoNetworkTransport();
    final config = SupabaseAuthConfig(
      baseUrl: Uri.parse('https://example.supabase.co'),
      publishableKey: 'public-key',
    );
    final auth = SupabaseAuthClient(
      config: config,
      tokenStore: _MemoryTokenStore(),
      transport: http,
    );
    final transport = SupabaseSyncTransportClient(
      config: config,
      authClient: auth,
      transport: http,
    );
    coordinator = SyncTransportCoordinator(
      database: database,
      transport: transport,
    );
  });

  tearDown(() async {
    await database.close();
  });

  Future<void> runSync() => coordinator.runOnce(
    userId: userId,
    deviceId: deviceId,
    deviceLabel: 'Test device',
    platform: 'android',
  );

  test(
    'blocks sync when no explicit first-link choice has been saved',
    () async {
      await expectLater(
        runSync(),
        throwsA(isA<SyncAccountLinkRequiredException>()),
      );

      expect(http.requestCount, 0);
    },
  );

  test('keep-separate choice blocks sync before device registration', () async {
    await database.saveSyncAccountLinkChoice(
      userId: userId,
      choice: SyncAccountLinkChoice.keepSeparate.name,
    );

    await expectLater(
      runSync(),
      throwsA(isA<SyncAccountLinkSeparateException>()),
    );

    expect(http.requestCount, 0);
  });

  test(
    'download-cloud choice fails closed until safe restore is available',
    () async {
      await database.saveSyncAccountLinkChoice(
        userId: userId,
        choice: SyncAccountLinkChoice.downloadCloud.name,
      );

      await expectLater(
        runSync(),
        throwsA(isA<SyncAccountLinkModeUnavailableException>()),
      );

      expect(http.requestCount, 0);
    },
  );

  test('upload-and-merge is the only choice accepted by the policy', () async {
    expect(
      SyncAccountLinkPolicy.requireTransportPermission(
        SyncAccountLinkChoice.uploadLocalAndMerge.name,
      ),
      SyncAccountLinkChoice.uploadLocalAndMerge,
    );
  });

  test('unknown stored choice is treated as no choice', () {
    expect(
      () => SyncAccountLinkPolicy.requireTransportPermission('unexpected'),
      throwsA(isA<SyncAccountLinkRequiredException>()),
    );
  });
}
