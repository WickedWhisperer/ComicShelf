import '../domain/metadata_provider.dart';
import 'gcd_metadata_adapter.dart';
import 'provider_http_client.dart';

class _CandidateCacheEntry {
  const _CandidateCacheEntry(this.items, this.expiresAt);

  final List<ExternalMetadataCandidate> items;
  final DateTime expiresAt;

  bool get isFresh => DateTime.now().isBefore(expiresAt);
}

class _MetronDetailCacheEntry {
  const _MetronDetailCacheEntry(this.record, this.lastModified);

  final Map<String, dynamic> record;
  final String? lastModified;
}

class GcdApiProvider implements ExternalMetadataProvider {
  GcdApiProvider({ProviderHttpClient? client, bool enabled = false})
    : _client =
          client ??
          ProviderHttpClient(baseUri: Uri.parse('https://www.comics.org/api/')),
      _isEnabled = enabled;

  final ProviderHttpClient _client;
  final Map<String, _CandidateCacheEntry> _cache = {};
  bool _isEnabled;

  @override
  String get id => 'gcd';

  @override
  String get displayName => 'Grand Comics Database';

  @override
  bool get isEnabled => _isEnabled;

  @override
  set isEnabled(bool value) => _isEnabled = value;

  Future<ProviderHttpResponse> _getWithBackoff(
    Map<String, String> query,
  ) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        return await _client.get(
          'series/',
          query: query,
          headers: const {
            'Accept': 'application/json',
            'User-Agent': 'ComicShelf/1.0',
          },
        );
      } on ProviderRateLimitException catch (error) {
        if (attempt == 1) rethrow;
        await Future<void>.delayed(_retryDelay(error.retryAfter));
      }
    }
    throw const ProviderHttpException('GCD request could not be completed.');
  }

  @override
  Future<List<ExternalMetadataCandidate>> search(String query) async {
    if (!isEnabled) return const [];
    final normalized = query.trim();
    if (normalized.isEmpty) return const [];
    final cached = _cache[normalized];
    if (cached != null && cached.isFresh) return cached.items;

    var pageQuery = <String, String>{'name': normalized};
    final candidates = <ExternalMetadataCandidate>[];
    final seenIds = <String>{};
    for (var page = 0; page < 3; page++) {
      final response = await _getWithBackoff(pageQuery);
      for (final record in _records(response.body)) {
        final mapped = const GcdMetadataAdapter().mapSeries(
          record,
          localId:
              'candidate-' + DateTime.now().microsecondsSinceEpoch.toString(),
        );
        final externalId = mapped.externalId;
        if (!seenIds.add(externalId)) continue;
        candidates.add(
          ExternalMetadataCandidate(
            providerId: id,
            externalId: externalId,
            kind: MetadataRecordKind.series,
            title: mapped.series.title,
            publisher: mapped.publisherName,
            volume: mapped.series.volume,
            startYear: mapped.series.startYear,
            endYear: mapped.series.endYear,
            sourceUrl: 'https://www.comics.org/series/' + externalId + '/',
            retrievedAt: DateTime.now().toUtc(),
            attribution: 'Grand Comics Database (GCD)',
            apiVersion: 'unversioned-public-api',
            mappingVersion: mapped.adapterVersion,
            licenseId: 'CC-BY-SA-4.0',
            description: mapped.series.description,
          ),
        );
      }
      final next = _nextPageQuery(response.body);
      if (next == null) break;
      pageQuery = next;
    }
    final results = List<ExternalMetadataCandidate>.unmodifiable(candidates);
    _cache[normalized] = _CandidateCacheEntry(
      results,
      DateTime.now().add(const Duration(minutes: 10)),
    );
    return results;
  }

  List<Map<String, dynamic>> _records(Object? body) {
    if (body is List) {
      return body.whereType<Map<String, dynamic>>().toList();
    }
    if (body is Map<String, dynamic> && body['results'] is List) {
      return (body['results'] as List)
          .whereType<Map<String, dynamic>>()
          .toList();
    }
    throw const FormatException('Unexpected GCD series response shape.');
  }

  Map<String, String>? _nextPageQuery(Object? body) {
    if (body is! Map<String, dynamic>) return null;
    final next = body['next']?.toString();
    if (next == null || next.isEmpty) return null;
    final uri = _client.baseUri.resolve(next);
    if (uri.scheme != 'https' ||
        uri.host != 'www.comics.org' ||
        !uri.path.startsWith('/api/series/')) {
      throw const ProviderHttpException(
        'GCD pagination link escaped the documented API origin.',
      );
    }
    return uri.queryParameters.isEmpty
        ? null
        : Map<String, String>.from(uri.queryParameters);
  }

  void close() => _client.close();
}

class MetronApiProvider implements ExternalMetadataProvider {
  MetronApiProvider({
    required this.apiToken,
    ProviderHttpClient? client,
    bool enabled = false,
  }) : _client =
           client ??
           ProviderHttpClient(baseUri: Uri.parse('https://metron.cloud/api/')),
       _isEnabled = enabled;

  final String apiToken;
  final ProviderHttpClient _client;
  final Map<String, _CandidateCacheEntry> _searchCache = {};
  final Map<String, _MetronDetailCacheEntry> _detailCache = {};
  bool _isEnabled;

  @override
  String get id => 'metron';

  @override
  String get displayName => 'Metron';

  @override
  bool get isEnabled => _isEnabled;

  @override
  set isEnabled(bool value) => _isEnabled = value;

  Map<String, String> get _headers => {
    'Authorization': 'Bearer ' + apiToken.trim(),
    'Accept': 'application/json',
    'User-Agent': 'ComicShelf/1.0',
  };

  Future<ProviderHttpResponse> _getWithBackoff(
    String path, {
    Map<String, String> query = const {},
    Map<String, String> headers = const {},
  }) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        return await _client.get(
          path,
          query: query,
          headers: {..._headers, ...headers},
        );
      } on ProviderRateLimitException catch (error) {
        if (attempt == 1) rethrow;
        await Future<void>.delayed(_retryDelay(error.retryAfter));
      }
    }
    throw const ProviderHttpException('Metron request could not be completed.');
  }

  @override
  Future<List<ExternalMetadataCandidate>> search(String query) async {
    if (!isEnabled) return const [];
    if (apiToken.trim().isEmpty) {
      throw StateError('Add a user-generated Metron API token first.');
    }
    final normalized = query.trim();
    if (normalized.isEmpty) return const [];
    final cached = _searchCache[normalized];
    if (cached != null && cached.isFresh) return cached.items;

    var pageQuery = <String, String>{'name': normalized, 'page': '1'};
    final records = <Map<String, dynamic>>[];
    final seenIds = <String>{};
    for (var page = 0; page < 3; page++) {
      final response = await _getWithBackoff('series/', query: pageQuery);
      for (final record in _records(response.body)) {
        final externalId = record['id']?.toString();
        if (externalId != null && seenIds.add(externalId)) {
          records.add(record);
        }
      }
      final next = _nextPageQuery(response.body);
      if (next == null) break;
      pageQuery = next;
    }

    final candidates = <ExternalMetadataCandidate>[];
    for (final summary in records.take(10)) {
      final externalId = summary['id']?.toString();
      if (externalId == null || externalId.isEmpty) continue;
      final detail = await _getSeriesDetail(externalId);
      final record = detail ?? summary;
      final title = (record['series'] ?? record['name'])?.toString().trim();
      if (title == null || title.isEmpty) continue;
      final imprint = record['imprint'];
      final imprintPublisher = imprint is Map<String, dynamic>
          ? _named(imprint['publisher'])
          : null;
      final publisher = _named(record['publisher']) ?? imprintPublisher;
      final relatedIds = <String, String>{};
      if (record['gcd_id'] != null) {
        relatedIds['gcd'] = record['gcd_id'].toString();
      }
      candidates.add(
        ExternalMetadataCandidate(
          providerId: id,
          externalId: externalId,
          relatedExternalIds: relatedIds,
          kind: MetadataRecordKind.series,
          title: title,
          publisher: publisher,
          volume: record['volume']?.toString(),
          startYear: _integer(record['year_began']),
          endYear: _integer(record['year_end']),
          sourceUrl:
              record['resource_url']?.toString() ??
              'https://metron.cloud/series/' + externalId,
          retrievedAt: DateTime.now().toUtc(),
          attribution: 'Metron',
          apiVersion: 'v1.0',
          mappingVersion: 'metron-series-v1',
          description: record['desc']?.toString(),
        ),
      );
    }
    final results = List<ExternalMetadataCandidate>.unmodifiable(candidates);
    _searchCache[normalized] = _CandidateCacheEntry(
      results,
      DateTime.now().add(const Duration(minutes: 5)),
    );
    return results;
  }

  Future<Map<String, dynamic>?> _getSeriesDetail(String id) async {
    final cached = _detailCache[id];
    final headers = <String, String>{};
    if (cached?.lastModified != null) {
      headers['If-Modified-Since'] = cached!.lastModified!;
    }
    final response = await _getWithBackoff(
      'series/' + id + '/',
      headers: headers,
    );
    if (response.statusCode == 304) return cached?.record;
    final body = response.body;
    if (body is! Map<String, dynamic>) {
      throw const FormatException('Unexpected Metron series detail response.');
    }
    _detailCache[id] = _MetronDetailCacheEntry(
      body,
      response.headers.value('last-modified'),
    );
    return body;
  }

  List<Map<String, dynamic>> _records(Object? body) {
    if (body is Map<String, dynamic> && body['results'] is List) {
      return (body['results'] as List)
          .whereType<Map<String, dynamic>>()
          .toList();
    }
    if (body is List) {
      return body.whereType<Map<String, dynamic>>().toList();
    }
    throw const FormatException('Unexpected Metron series response shape.');
  }

  Map<String, String>? _nextPageQuery(Object? body) {
    if (body is! Map<String, dynamic>) return null;
    final next = body['next']?.toString();
    if (next == null || next.isEmpty) return null;
    final uri = _client.baseUri.resolve(next);
    if (uri.scheme != 'https' ||
        uri.host != 'metron.cloud' ||
        !uri.path.startsWith('/api/series/')) {
      throw const ProviderHttpException(
        'Metron pagination link escaped the configured API origin.',
      );
    }
    return uri.queryParameters.isEmpty
        ? null
        : Map<String, String>.from(uri.queryParameters);
  }

  String? _named(Object? value) {
    if (value is String) return value;
    if (value is Map<String, dynamic>) return value['name']?.toString();
    return null;
  }

  int? _integer(Object? value) =>
      value is int ? value : int.tryParse(value?.toString() ?? '');

  void close() => _client.close();
}

class OpenLibraryEditionProvider implements ExternalMetadataProvider {
  OpenLibraryEditionProvider({
    required this.contactEmail,
    ProviderHttpClient? client,
    bool enabled = false,
  }) : _client =
           client ??
           ProviderHttpClient(baseUri: Uri.parse('https://openlibrary.org/')),
       _isEnabled = enabled;

  final String contactEmail;
  final ProviderHttpClient _client;
  bool _isEnabled;
  DateTime? _lastRequestAt;

  @override
  String get id => 'openlibrary';

  @override
  String get displayName => 'Open Library editions';

  @override
  bool get isEnabled => _isEnabled;

  @override
  set isEnabled(bool value) => _isEnabled = value;

  Future<ProviderHttpResponse> _getRateLimited(
    String path, {
    Map<String, String> query = const {},
  }) async {
    final previousRequest = _lastRequestAt;
    if (previousRequest != null) {
      final elapsed = DateTime.now().difference(previousRequest);
      if (elapsed < const Duration(seconds: 1)) {
        await Future<void>.delayed(const Duration(seconds: 1) - elapsed);
      }
    }
    _lastRequestAt = DateTime.now();
    return _client.get(
      path,
      query: query,
      headers: {
        'User-Agent': 'ComicShelf/1.0 (' + contactEmail.trim() + ')',
        'Accept': 'application/json',
      },
    );
  }

  @override
  Future<List<ExternalMetadataCandidate>> search(String query) async {
    if (!isEnabled) return const [];
    if (contactEmail.trim().isEmpty || !contactEmail.contains('@')) {
      throw StateError(
        'Configure a contact email before using Open Library lookup.',
      );
    }
    final response = await _getRateLimited(
      'search.json',
      query: {
        'title': query.trim(),
        'limit': '10',
        'fields': 'key,title,edition_key',
      },
    );
    final body = response.body;
    if (body is! Map<String, dynamic> || body['docs'] is! List) {
      throw const FormatException('Unexpected Open Library search response.');
    }

    final editionIds = <String>[];
    for (final document in body['docs'] as List) {
      if (document is! Map<String, dynamic>) continue;
      final editions = document['edition_key'];
      if (editions is! List) continue;
      for (final edition in editions) {
        final editionId = edition.toString();
        if (editionId.isNotEmpty && !editionIds.contains(editionId)) {
          editionIds.add(editionId);
        }
        if (editionIds.length == 5) break;
      }
      if (editionIds.length == 5) break;
    }

    final candidates = <ExternalMetadataCandidate>[];
    for (final editionId in editionIds) {
      final detail = await _getRateLimited('books/' + editionId + '.json');
      final record = detail.body;
      if (record is! Map<String, dynamic>) continue;
      final title = record['title']?.toString().trim();
      if (title == null || title.isEmpty) continue;
      final publishers = record['publishers'];
      final isbn13 = record['isbn_13'];
      final isbn10 = record['isbn_10'];
      final isbn = isbn13 is List && isbn13.isNotEmpty
          ? isbn13.first.toString()
          : isbn10 is List && isbn10.isNotEmpty
          ? isbn10.first.toString()
          : null;
      candidates.add(
        ExternalMetadataCandidate(
          providerId: id,
          externalId: editionId,
          kind: MetadataRecordKind.collectedEdition,
          title: title,
          sourceUrl: 'https://openlibrary.org/books/' + editionId,
          retrievedAt: DateTime.now().toUtc(),
          attribution: 'Open Library',
          apiVersion: 'search-and-edition-json',
          mappingVersion: 'openlibrary-edition-v1',
          publisher: publishers is List && publishers.isNotEmpty
              ? publishers.first.toString()
              : null,
          isbn: isbn,
          publicationDate: record['publish_date']?.toString(),
          pageCount: _integer(record['number_of_pages']),
          format: 'open_library_edition',
          licenseId: 'CC0-1.0',
        ),
      );
    }
    return candidates;
  }

  int? _integer(Object? value) =>
      value is int ? value : int.tryParse(value?.toString() ?? '');

  void close() => _client.close();
}

Duration _retryDelay(Duration? requested) {
  final delay = requested ?? const Duration(seconds: 5);
  return delay > const Duration(seconds: 30)
      ? const Duration(seconds: 30)
      : delay;
}
