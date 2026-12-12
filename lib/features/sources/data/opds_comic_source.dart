import 'dart:convert';
import 'dart:typed_data';

import '../domain/comic_source.dart';
import 'opds_parser.dart';
import 'safe_source_http_client.dart';

class OpdsComicSource implements ComicSource {
  OpdsComicSource({
    required this.descriptor,
    required this.rootUri,
    required SafeSourceHttpClient client,
    this.headers = const {},
    OpdsParser parser = const OpdsParser(),
  }) : _client = client,
       _parser = parser;

  @override
  final ComicSourceDescriptor descriptor;
  final Uri rootUri;
  final SafeSourceHttpClient _client;
  final OpdsParser _parser;
  final Map<String, String> headers;

  Future<({String body, Uri uri})> _fetch(Uri uri) async {
    final bytes = await _client.get(uri, headers: headers);
    return (body: utf8.decode(bytes, allowMalformed: false), uri: uri);
  }

  Future<SourcePage<SourceSeries>> _readFeed(Uri uri) async {
    final response = await _fetch(uri);
    final feed = _parser.parse(response.body, response.uri);
    return SourcePage(
      items: feed.entries
          .map((entry) {
            final target =
                entry.alternate?.href ?? entry.acquisition?.href ?? uri;
            return SourceSeries(
              id: target.toString(),
              sourceId: descriptor.id,
              title: entry.title,
              uri: target,
              description: entry.subtitle,
              coverUri: entry.cover?.href,
              language: descriptor.language,
            );
          })
          .toList(growable: false),
      nextPage: feed.next?.toString(),
      previousPage: feed.previous?.toString(),
    );
  }

  @override
  Future<SourcePage<SourceSeries>> latestSeries({String? page}) =>
      _readFeed(page == null ? rootUri : Uri.parse(page));

  @override
  Future<SourcePage<SourceSeries>> searchSeries(
    String query, {
    String? page,
  }) async {
    final target = page == null ? rootUri : Uri.parse(page);
    final response = await _fetch(target);
    final feed = _parser.parse(response.body, response.uri);
    if (page != null) return _readFeed(target);
    final searchLink = feed.search;
    if (searchLink == null) {
      throw const SourceNetworkException(
        'This OPDS catalogue has no search link.',
      );
    }
    final descriptionBytes = await _client.get(searchLink, headers: headers);
    final description = utf8.decode(descriptionBytes, allowMalformed: false);
    Uri searchUri;
    try {
      searchUri = _parser.parseSearchTemplate(description, searchLink, query);
    } on FormatException {
      _parser.parse(description, searchLink);
      searchUri = searchLink.replace(
        queryParameters: {...searchLink.queryParameters, 'searchTerms': query},
      );
    }
    return _readFeed(searchUri);
  }

  @override
  Future<SourceSeries> getSeries(String seriesId) async {
    final uri = Uri.tryParse(seriesId);
    if (uri == null || !uri.hasScheme)
      throw const FormatException('OPDS series identifier must be a URL.');
    final response = await _fetch(uri);
    final feed = _parser.parse(response.body, response.uri);
    if (feed.entries.isNotEmpty) {
      final entry = feed.entries.first;
      return SourceSeries(
        id: uri.toString(),
        sourceId: descriptor.id,
        title: entry.title,
        uri: entry.alternate?.href ?? uri,
        description: entry.subtitle,
        coverUri: entry.cover?.href,
        language: descriptor.language,
      );
    }
    return SourceSeries(
      id: uri.toString(),
      sourceId: descriptor.id,
      title: feed.title,
      uri: uri,
      language: descriptor.language,
    );
  }

  @override
  Future<SourcePage<SourceIssue>> getIssues(
    String seriesId, {
    String? page,
  }) async {
    final uri = page == null ? Uri.parse(seriesId) : Uri.parse(page);
    final response = await _fetch(uri);
    final feed = _parser.parse(response.body, response.uri);
    return SourcePage(
      items: feed.entries
          .map((entry) {
            final acquisition = entry.acquisition;
            return SourceIssue(
              id: acquisition?.href.toString() ?? entry.id,
              sourceId: descriptor.id,
              seriesId: seriesId,
              title: entry.title,
              uri: acquisition?.href ?? entry.alternate?.href ?? uri,
              mediaType: acquisition?.mediaType,
              sizeBytes: acquisition?.length,
              displayNumber: entry.title,
              releaseDate: entry.updated,
            );
          })
          .toList(growable: false),
      nextPage: feed.next?.toString(),
      previousPage: feed.previous?.toString(),
    );
  }

  @override
  Future<List<SourcePageDescriptor>> getPages(String issueId) async {
    final uri = Uri.tryParse(issueId);
    if (uri == null || !uri.hasScheme)
      throw const FormatException('OPDS issue identifier must be a URL.');
    return [
      SourcePageDescriptor(
        index: 0,
        uri: uri,
        mediaType: 'application/vnd.comicbook+zip',
      ),
    ];
  }

  @override
  Future<Uint8List> downloadPage(SourcePageDescriptor page) =>
      _client.get(page.uri, headers: headers);
}
