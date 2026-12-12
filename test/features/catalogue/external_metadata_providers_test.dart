import 'package:flutter_test/flutter_test.dart';

import 'package:comic_shelf/features/catalogue/data/external_metadata_providers.dart';
import 'package:comic_shelf/features/catalogue/data/provider_http_client.dart';
import 'package:comic_shelf/features/catalogue/domain/metadata_provider.dart';
import 'package:comic_shelf/features/sources/data/remote_library_connectors.dart';

void main() {
  group('metadata provider registry', () {
    test('disabled providers are not queried', () async {
      final provider = _FakeMetadataProvider();
      final registry = MetadataProviderRegistry([provider]);

      final results = await registry.searchEnabled('Batman');

      expect(results, isEmpty);
      expect(provider.searchCount, 0);
    });

    test('enabled providers contribute candidates', () async {
      final provider = _FakeMetadataProvider()..isEnabled = true;
      final registry = MetadataProviderRegistry([provider]);

      final results = await registry.searchEnabled('Batman');

      expect(results, hasLength(1));
      expect(results.single.externalId, 'external-1');
      expect(provider.searchCount, 1);
    });

    test('one provider failure does not hide other provider results', () async {
      final healthy = _FakeMetadataProvider(id: 'healthy')..isEnabled = true;
      final failing = _FakeMetadataProvider(
        id: 'offline',
        shouldFail: true,
      )..isEnabled = true;
      final registry = MetadataProviderRegistry([healthy, failing]);

      final batch = await registry.searchEnabledWithErrors('Batman');

      expect(batch.candidates, hasLength(1));
      expect(batch.candidates.single.providerId, 'healthy');
      expect(batch.errors.keys, contains('offline'));
    });

    test('blank query does not contact providers', () async {
      final provider = _FakeMetadataProvider()..isEnabled = true;
      final registry = MetadataProviderRegistry([provider]);

      expect(await registry.searchEnabled('   '), isEmpty);
      expect(provider.searchCount, 0);
    });
  });

  group('provider security and configuration', () {
    test('provider HTTP client rejects cleartext and credentialed URLs', () {
      expect(
        () => ProviderHttpClient(baseUri: Uri.parse('http://example.org')),
        throwsA(isA<ProviderHttpException>()),
      );
      expect(
        () => ProviderHttpClient(
          baseUri: Uri.parse('https://user:pass@example.org'),
        ),
        throwsA(isA<ProviderHttpException>()),
      );
    });

    test('Metron requires a user token when enabled', () async {
      final provider = MetronApiProvider(apiToken: '', enabled: true);
      addTearDown(provider.close);

      await expectLater(provider.search('Batman'), throwsA(isA<StateError>()));
    });

    test('Open Library requires contact email when enabled', () async {
      final provider = OpenLibraryEditionProvider(
        contactEmail: '',
        enabled: true,
      );
      addTearDown(provider.close);

      await expectLater(provider.search('Batman'), throwsA(isA<StateError>()));
    });

    test('Komga requires an API key', () async {
      final connector = KomgaConnector(
        serverUri: Uri.parse('https://komga.example.org/'),
        apiKey: '',
      );
      addTearDown(connector.close);

      await expectLater(connector.testConnection(), throwsA(isA<StateError>()));
    });

    test('Kavita requires an auth key', () async {
      final connector = KavitaConnector(
        serverUri: Uri.parse('https://kavita.example.org/'),
        apiKey: '',
      );
      addTearDown(connector.close);

      await expectLater(connector.testConnection(), throwsA(isA<StateError>()));
    });
  });
}

class _FakeMetadataProvider implements ExternalMetadataProvider {
  _FakeMetadataProvider({this.id = 'fake', this.shouldFail = false});

  @override
  final String id;
  final bool shouldFail;
  int searchCount = 0;
  bool _enabled = false;

  @override
  String get displayName => 'Fake provider';

  @override
  bool get isEnabled => _enabled;

  @override
  set isEnabled(bool value) => _enabled = value;

  @override
  Future<List<ExternalMetadataCandidate>> search(String query) async {
    searchCount++;
    if (shouldFail) throw StateError('provider unavailable');
    return [
      ExternalMetadataCandidate(
        providerId: id,
        externalId: 'external-1',
        kind: MetadataRecordKind.series,
        title: query,
        sourceUrl: 'https://example.org/series/1',
        retrievedAt: DateTime.utc(2026, 12, 12),
      ),
    ];
  }
}
