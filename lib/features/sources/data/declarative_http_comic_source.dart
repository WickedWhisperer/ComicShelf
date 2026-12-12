import 'dart:convert';
import 'dart:typed_data';

import '../domain/comic_source.dart';
import 'safe_source_http_client.dart';
import 'source_manifest.dart';

class DeclarativeHttpComicSource implements ComicSource {
  DeclarativeHttpComicSource({
    required this.manifest,
    required this.client,
    this.headers = const {},
  });
  final DeclarativeSourceManifest manifest;
  final SafeSourceHttpClient client;
  final Map<String, String> headers;
  @override
  ComicSourceDescriptor get descriptor => manifest.descriptor;

  Uri _endpoint(String name, Map<String, String> values) {
    final endpoint = manifest.endpoints[name];
    if (endpoint == null) {
      throw StateError('Source does not provide the $name endpoint.');
    }
    final query = <String, String>{};
    for (final entry in endpoint.query.entries) {
      final value = values[entry.value];
      if (value != null) query[entry.key] = value;
    }
    return manifest.baseUri
        .resolve(endpoint.path)
        .replace(queryParameters: query.isEmpty ? null : query);
  }

  Future<Map<String, dynamic>> _json(Uri uri) async {
    final bytes = await client.get(uri, headers: headers);
    final decoded = jsonDecode(utf8.decode(bytes, allowMalformed: false));
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Source response must be a JSON object.');
    }
    return decoded;
  }

  String _requiredString(Map<String, dynamic> value, String key) {
    final item = value[key];
    if (item is! String || item.trim().isEmpty) {
      throw FormatException('Source response is missing $key.');
    }
    return item;
  }

  Uri _safeItemUri(String value) {
    final uri = manifest.baseUri.resolve(value);
    if (uri.scheme != 'https' ||
        !manifest.allowedHosts.contains(uri.host.toLowerCase()) ||
        uri.userInfo.isNotEmpty ||
        uri.hasFragment) {
      throw const FormatException(
        'Source response URL is outside its host allowlist.',
      );
    }
    return uri;
  }

  SourcePage<SourceSeries> _seriesPage(Map<String, dynamic> json) {
    final rawItems = json['items'];
    if (rawItems is! List || rawItems.length > 200) {
      throw const FormatException(
        'Source series response has an invalid items array.',
      );
    }
    final items = <SourceSeries>[];
    for (final raw in rawItems) {
      if (raw is! Map<String, dynamic>) continue;
      final cover = raw['coverUrl'];
      items.add(
        SourceSeries(
          id: _requiredString(raw, 'id'),
          sourceId: descriptor.id,
          title: _requiredString(raw, 'title'),
          uri: _safeItemUri(_requiredString(raw, 'url')),
          description: raw['description'] is String
              ? raw['description'] as String
              : null,
          coverUri: cover is String ? _safeItemUri(cover) : null,
          language: raw['language'] is String
              ? raw['language'] as String
              : manifest.language,
        ),
      );
    }
    return SourcePage(
      items: List.unmodifiable(items),
      nextPage: json['nextPage'] is String ? json['nextPage'] as String : null,
      previousPage: json['previousPage'] is String
          ? json['previousPage'] as String
          : null,
    );
  }

  SourcePage<SourceIssue> _issuePage(
    Map<String, dynamic> json,
    String seriesId,
  ) {
    final rawItems = json['items'];
    if (rawItems is! List || rawItems.length > 200) {
      throw const FormatException(
        'Source issue response has an invalid items array.',
      );
    }
    final items = <SourceIssue>[];
    for (final raw in rawItems) {
      if (raw is! Map<String, dynamic>) continue;
      final size = raw['sizeBytes'];
      final date = raw['releaseDate'];
      items.add(
        SourceIssue(
          id: _requiredString(raw, 'id'),
          sourceId: descriptor.id,
          seriesId: seriesId,
          title: _requiredString(raw, 'title'),
          uri: _safeItemUri(_requiredString(raw, 'url')),
          displayNumber: raw['displayNumber'] is String
              ? raw['displayNumber'] as String
              : null,
          releaseDate: date is String ? DateTime.tryParse(date) : null,
          mediaType: raw['mediaType'] is String
              ? raw['mediaType'] as String
              : null,
          sizeBytes: size is int && size >= 0 ? size : null,
        ),
      );
    }
    return SourcePage(
      items: List.unmodifiable(items),
      nextPage: json['nextPage'] is String ? json['nextPage'] as String : null,
      previousPage: json['previousPage'] is String
          ? json['previousPage'] as String
          : null,
    );
  }

  @override
  Future<SourcePage<SourceSeries>> searchSeries(
    String query, {
    String? page,
  }) async {
    if (!descriptor.capabilities.contains(ComicSourceCapability.search)) {
      throw StateError('Search is not supported by this source.');
    }
    return _seriesPage(
      await _json(
        page == null
            ? _endpoint('search', {'query': query})
            : _safeItemUri(page),
      ),
    );
  }

  @override
  Future<SourcePage<SourceSeries>> latestSeries({String? page}) async {
    if (!descriptor.capabilities.contains(ComicSourceCapability.latest)) {
      throw StateError('Latest listings are not supported by this source.');
    }
    return _seriesPage(
      await _json(
        page == null ? _endpoint('latest', const {}) : _safeItemUri(page),
      ),
    );
  }

  @override
  Future<SourceSeries> getSeries(String seriesId) async {
    final json = await _json(_endpoint('series', {'seriesId': seriesId}));
    final cover = json['coverUrl'];
    return SourceSeries(
      id: _requiredString(json, 'id'),
      sourceId: descriptor.id,
      title: _requiredString(json, 'title'),
      uri: _safeItemUri(_requiredString(json, 'url')),
      description: json['description'] is String
          ? json['description'] as String
          : null,
      coverUri: cover is String ? _safeItemUri(cover) : null,
      language: manifest.language,
    );
  }

  @override
  Future<SourcePage<SourceIssue>> getIssues(
    String seriesId, {
    String? page,
  }) async => _issuePage(
    await _json(
      page == null
          ? _endpoint('issues', {'seriesId': seriesId})
          : _safeItemUri(page),
    ),
    seriesId,
  );
  @override
  Future<List<SourcePageDescriptor>> getPages(String issueId) async {
    final json = await _json(_endpoint('pages', {'issueId': issueId}));
    final rawItems = json['items'];
    if (rawItems is! List || rawItems.length > 500) {
      throw const FormatException(
        'Source page response has an invalid items array.',
      );
    }
    final pages = <SourcePageDescriptor>[];
    for (var index = 0; index < rawItems.length; index++) {
      final raw = rawItems[index];
      if (raw is! Map<String, dynamic>) continue;
      pages.add(
        SourcePageDescriptor(
          index: index,
          uri: _safeItemUri(_requiredString(raw, 'url')),
          mediaType: raw['mediaType'] is String
              ? raw['mediaType'] as String
              : null,
        ),
      );
    }
    return List.unmodifiable(pages);
  }

  @override
  Future<Uint8List> downloadPage(SourcePageDescriptor page) =>
      client.get(page.uri, headers: headers);
}
