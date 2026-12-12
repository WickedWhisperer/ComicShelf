import 'dart:typed_data';

enum ComicSourceCapability {
  search,
  latest,
  popular,
  seriesDetails,
  issues,
  pages,
  pagination,
  authentication,
}

class ComicSourceDescriptor {
  const ComicSourceDescriptor({
    required this.id,
    required this.name,
    required this.baseUri,
    required this.capabilities,
    this.language = 'und',
    this.version = 1,
    this.isLocal = false,
  });

  final String id;
  final String name;
  final Uri baseUri;
  final Set<ComicSourceCapability> capabilities;
  final String language;
  final int version;
  final bool isLocal;
}

class SourcePage<T> {
  const SourcePage({
    required this.items,
    this.nextPage,
    this.previousPage,
  });

  final List<T> items;
  final String? nextPage;
  final String? previousPage;
}

class SourceSeries {
  const SourceSeries({
    required this.id,
    required this.sourceId,
    required this.title,
    required this.uri,
    this.description,
    this.coverUri,
    this.language = 'und',
  });

  final String id;
  final String sourceId;
  final String title;
  final Uri uri;
  final String? description;
  final Uri? coverUri;
  final String language;
}

class SourceIssue {
  const SourceIssue({
    required this.id,
    required this.sourceId,
    required this.seriesId,
    required this.title,
    required this.uri,
    this.displayNumber,
    this.releaseDate,
    this.mediaType,
    this.sizeBytes,
  });

  final String id;
  final String sourceId;
  final String seriesId;
  final String title;
  final Uri uri;
  final String? displayNumber;
  final DateTime? releaseDate;
  final String? mediaType;
  final int? sizeBytes;
}

class SourcePageDescriptor {
  const SourcePageDescriptor({
    required this.index,
    required this.uri,
    this.mediaType,
    this.headers = const {},
  });

  final int index;
  final Uri uri;
  final String? mediaType;
  final Map<String, String> headers;
}

abstract interface class ComicSource {
  ComicSourceDescriptor get descriptor;

  Future<SourcePage<SourceSeries>> searchSeries(
    String query, {
    String? page,
  });

  Future<SourcePage<SourceSeries>> latestSeries({String? page});

  Future<SourceSeries> getSeries(String seriesId);

  Future<SourcePage<SourceIssue>> getIssues(
    String seriesId, {
    String? page,
  });

  Future<List<SourcePageDescriptor>> getPages(String issueId);

  Future<Uint8List> downloadPage(SourcePageDescriptor page);
}

abstract interface class SourceCredentialStore {
  Future<String?> read(String sourceId, String key);
  Future<void> write(String sourceId, String key, String value);
  Future<void> delete(String sourceId, String key);
}

class MemorySourceCredentialStore implements SourceCredentialStore {
  final Map<String, Map<String, String>> _values = {};

  @override
  Future<String?> read(String sourceId, String key) async =>
      _values[sourceId]?[key];

  @override
  Future<void> write(String sourceId, String key, String value) async {
    _values.putIfAbsent(sourceId, () => {})[key] = value;
  }

  @override
  Future<void> delete(String sourceId, String key) async {
    _values[sourceId]?.remove(key);
    if (_values[sourceId]?.isEmpty ?? false) _values.remove(sourceId);
  }
}
