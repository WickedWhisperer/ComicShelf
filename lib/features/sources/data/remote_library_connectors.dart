import '../../catalogue/data/provider_http_client.dart';

class RemoteLibraryItem {
  const RemoteLibraryItem({
    required this.serverId,
    required this.title,
    required this.sourceUrl,
    this.subtitle,
    this.coverUrl,
  });

  final String serverId;
  final String title;
  final String sourceUrl;
  final String? subtitle;
  final String? coverUrl;
}

abstract interface class RemoteLibraryConnector {
  String get providerId;
  String get displayName;
  Future<void> testConnection();
  Future<List<RemoteLibraryItem>> search(String query);
}

class KomgaConnector implements RemoteLibraryConnector {
  KomgaConnector({
    required Uri serverUri,
    required this.apiKey,
    ProviderHttpClient? client,
  }) : _client = client ?? ProviderHttpClient(baseUri: serverUri);

  final String apiKey;
  final ProviderHttpClient _client;

  @override
  String get providerId => 'komga';

  @override
  String get displayName => 'Komga';

  Map<String, String> get _headers => {
    'X-API-Key': apiKey,
    'Accept': 'application/json',
  };

  @override
  Future<void> testConnection() async {
    if (apiKey.trim().isEmpty) {
      throw StateError('A Komga API key is required.');
    }
    await _client.get('api/v1/libraries', headers: _headers);
  }

  @override
  Future<List<RemoteLibraryItem>> search(String query) async {
    if (apiKey.trim().isEmpty) {
      throw StateError('A Komga API key is required.');
    }
    final response = await _client.postJson(
      'api/v1/series/list',
      body: {
        'condition': {
          'anyOf': [null],
        },
        'fullTextSearch': query.trim(),
      },
      query: {'page': '0', 'size': '20'},
      headers: _headers,
    );
    final body = response.body;
    if (body is! Map<String, dynamic> || body['content'] is! List) {
      throw const FormatException('Unexpected Komga series response shape.');
    }
    return (body['content'] as List)
        .whereType<Map<String, dynamic>>()
        .map(
          (item) => RemoteLibraryItem(
            serverId: item['id']?.toString() ?? '',
            title: item['metadata'] is Map<String, dynamic>
                ? (item['metadata']['title']?.toString() ??
                      item['name']?.toString() ??
                      'Untitled series')
                : (item['name']?.toString() ?? 'Untitled series'),
            subtitle: item['booksCount'] == null
                ? null
                : item['booksCount'].toString() + ' books',
            sourceUrl: item['url']?.toString() ?? '',
            coverUrl: item['thumbnail']?.toString(),
          ),
        )
        .where((item) => item.serverId.isNotEmpty)
        .toList(growable: false);
  }

  void close() => _client.close();
}

class KavitaConnector implements RemoteLibraryConnector {
  KavitaConnector({
    required Uri serverUri,
    required this.apiKey,
    ProviderHttpClient? client,
  }) : _client = client ?? ProviderHttpClient(baseUri: serverUri);

  final String apiKey;
  final ProviderHttpClient _client;

  @override
  String get providerId => 'kavita';

  @override
  String get displayName => 'Kavita';

  Map<String, String> get _headers => {
    'x-api-key': apiKey,
    'Accept': 'application/json',
  };

  @override
  Future<void> testConnection() async {
    if (apiKey.trim().isEmpty) {
      throw StateError('A Kavita auth key is required.');
    }
    await _client.get('api/Account', headers: _headers);
  }

  @override
  Future<List<RemoteLibraryItem>> search(String query) async {
    if (apiKey.trim().isEmpty) {
      throw StateError('A Kavita auth key is required.');
    }
    final response = await _client.get(
      'api/Search/search',
      query: {'queryString': query.trim(), 'includeChapterAndFiles': 'false'},
      headers: _headers,
    );
    final body = response.body;
    if (body is! Map<String, dynamic>) {
      throw const FormatException('Unexpected Kavita search response shape.');
    }
    final records = body['series'] ?? body['Series'];
    if (records is! List) return const [];
    return records
        .whereType<Map<String, dynamic>>()
        .map(
          (item) => RemoteLibraryItem(
            serverId:
                item['seriesId']?.toString() ?? item['id']?.toString() ?? '',
            title:
                item['name']?.toString() ??
                item['originalName']?.toString() ??
                'Untitled series',
            subtitle: item['libraryName']?.toString(),
            sourceUrl: item['url']?.toString() ?? '',
            coverUrl: item['coverImage']?.toString(),
          ),
        )
        .where((item) => item.serverId.isNotEmpty)
        .toList(growable: false);
  }

  void close() => _client.close();
}
