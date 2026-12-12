import '../domain/metadata_provider.dart';
import 'gcd_metadata_adapter.dart';
import 'provider_http_client.dart';

class GcdApiProvider implements ExternalMetadataProvider {
  GcdApiProvider({
    ProviderHttpClient? client,
    bool enabled = false,
  }) : _client = client ??
           ProviderHttpClient(baseUri: Uri.parse('https://www.comics.org/api/')),
       _isEnabled = enabled;

  final ProviderHttpClient _client;
  bool _isEnabled;

  @override
  String get id => 'gcd';

  @override
  String get displayName => 'Grand Comics Database';

  @override
  bool get isEnabled => _isEnabled;

  @override
  set isEnabled(bool value) => _isEnabled = value;

  @override
  Future<List<ExternalMetadataCandidate>> search(String query) async {
    if (!isEnabled) return const [];
    final response = await _client.get(
      'series/',
      query: {'name': query.trim()},
      headers: const {'Accept': 'application/json'},
    );
    final records = _records(response.body);
    const mapper = GcdMetadataAdapter();
    return records.map((record) {
      final externalId = _externalId(record);
      final mapped = mapper.mapSeries(
        record,
        localId: 'candidate-' + DateTime.now().microsecondsSinceEpoch.toString(),
      );
      return ExternalMetadataCandidate(
        providerId: id,
        externalId: externalId,
        kind: MetadataRecordKind.series,
        title: mapped.series.title,
        publisher: mapped.publisherName,
        volume: mapped.series.volume,
        startYear: mapped.series.startYear,
        endYear: mapped.series.endYear,
        sourceUrl: mapped.sourceUrl ??
            'https://www.comics.org/series/' + externalId + '/',
        retrievedAt: DateTime.now().toUtc(),
        attribution: 'Grand Comics Database (GCD)',
        apiVersion: 'unversioned-public-api',
        mappingVersion: 'gcd-series-v1',
        licenseId: 'CC-BY-SA-4.0',
        description: mapped.series.description,
      );
    }).toList(growable: false);
  }

  String _externalId(Map<String, dynamic> record) {
    final id = record['id'];
    if (id != null) return id.toString();
    final url = record['api_url']?.toString() ?? '';
    final match = RegExp(r'/(\d+)/?).firstMatch(url);
    if (match != null) return match.group(1)!;
    throw const FormatException('GCD record has no external identifier.');
  }

  List<Map<String, dynamic>> _records(Object? body) {
    if (body is List) {
      return body.whereType<Map<String, dynamic>>().toList();
    }
    if (body is Map<String, dynamic>) {
      final results = body['results'];
      if (results is List) {
        return results.whereType<Map<String, dynamic>>().toList();
      }
    }
    throw const FormatException('Unexpected GCD series response shape.');
  }

  void close() => _client.close();
}

class MetronApiProvider implements ExternalMetadataProvider {
  MetronApiProvider({
    required this.apiToken,
    ProviderHttpClient? client,
    bool enabled = false,
  }) : _client = client ??
           ProviderHttpClient(baseUri: Uri.parse('https://metron.cloud/api/')),
       _isEnabled = enabled;

  final String apiToken;
  final ProviderHttpClient _client;
  bool _isEnabled;

  @override
  String get id => 'metron';

  @override
  String get displayName => 'Metron';

  @override
  bool get isEnabled => _isEnabled;

  @override
  set isEnabled(bool value) => _isEnabled = value;

  @override
  Future<List<ExternalMetadataCandidate>> search(String query) async {
    if (!isEnabled) return const [];
    if (apiToken.trim().isEmpty) {
      throw StateError('Add a user-generated Metron API token first.');
    }
    final response = await _client.get(
      'series/',
      query: {'name': query.trim(), 'page': '1'},
      headers: {
        'Authorization': 'Bearer ' + apiToken.trim(),
        'Accept': 'application/json',
        'User-Agent': 'ComicShelf',
      },
    );
    final records = _records(response.body);
    return records.map((record) {
      final externalId = record['id']?.toString();
      final title = record['name']?.toString().trim();
      if (externalId == null || title == null || title.isEmpty) {
        throw const FormatException('Metron series record is incomplete.');
      }
      final publisher = _named(record['publisher']);
      final startYear = _integer(record['year_began']);
      final endYear = _integer(record['year_ended']);
      return ExternalMetadataCandidate(
        providerId: id,
        externalId: externalId,
        kind: MetadataRecordKind.series,
        title: title,
        publisher: publisher,
        volume: record['volume']?.toString(),
        startYear: startYear,
        endYear: endYear,
        sourceUrl: record['resource_url']?.toString() ??
            'https://metron.cloud/series/' + externalId,
        retrievedAt: DateTime.now().toUtc(),
        attribution: 'Metron',
        apiVersion: 'v1.0',
        mappingVersion: 'metron-series-v1',
      );
    }).toList(growable: false);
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
  }) : _client = client ??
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
        final id = edition.toString();
        if (id.isNotEmpty && !editionIds.contains(id)) {
          editionIds.add(id);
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
).firstMatch(url);
    if (match != null) return match.group(1)!;
    throw const FormatException('GCD record has no external identifier.');
  }

  List<Map<String, dynamic>> _records(Object? body) {
    if (body is List) {
      return body.whereType<Map<String, dynamic>>().toList();
    }
    if (body is Map<String, dynamic>) {
      final results = body['results'];
      if (results is List) {
        return results.whereType<Map<String, dynamic>>().toList();
      }
    }
    throw const FormatException('Unexpected GCD series response shape.');
  }

  void close() => _client.close();
}

class MetronApiProvider implements ExternalMetadataProvider {
  MetronApiProvider({
    required this.apiToken,
    ProviderHttpClient? client,
    bool enabled = false,
  }) : _client = client ??
           ProviderHttpClient(baseUri: Uri.parse('https://metron.cloud/api/')),
       _isEnabled = enabled;

  final String apiToken;
  final ProviderHttpClient _client;
  bool _isEnabled;

  @override
  String get id => 'metron';

  @override
  String get displayName => 'Metron';

  @override
  bool get isEnabled => _isEnabled;

  @override
  set isEnabled(bool value) => _isEnabled = value;

  @override
  Future<List<ExternalMetadataCandidate>> search(String query) async {
    if (!isEnabled) return const [];
    if (apiToken.trim().isEmpty) {
      throw StateError('Add a user-generated Metron API token first.');
    }
    final response = await _client.get(
      'series/',
      query: {'name': query.trim(), 'page': '1'},
      headers: {
        'Authorization': 'Bearer ' + apiToken.trim(),
        'Accept': 'application/json',
        'User-Agent': 'ComicShelf',
      },
    );
    final records = _records(response.body);
    return records.map((record) {
      final externalId = record['id']?.toString();
      final title = record['name']?.toString().trim();
      if (externalId == null || title == null || title.isEmpty) {
        throw const FormatException('Metron series record is incomplete.');
      }
      final publisher = _named(record['publisher']);
      final startYear = _integer(record['year_began']);
      final endYear = _integer(record['year_ended']);
      return ExternalMetadataCandidate(
        providerId: id,
        externalId: externalId,
        kind: MetadataRecordKind.series,
        title: title,
        publisher: publisher,
        volume: record['volume']?.toString(),
        startYear: startYear,
        endYear: endYear,
        sourceUrl: record['resource_url']?.toString() ??
            'https://metron.cloud/series/' + externalId,
        retrievedAt: DateTime.now().toUtc(),
        attribution: 'Metron',
        apiVersion: 'v1.0',
        mappingVersion: 'metron-series-v1',
      );
    }).toList(growable: false);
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
  }) : _client = client ??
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
        final id = edition.toString();
        if (id.isNotEmpty && !editionIds.contains(id)) {
          editionIds.add(id);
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
