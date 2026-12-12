class SourceRecord {
  const SourceRecord({
    required this.id,
    required this.name,
    required this.kind,
    required this.baseUri,
    required this.isEnabled,
    required this.addedAt,
  });
  final String id;
  final String name;
  final String kind;
  final String baseUri;
  final bool isEnabled;
  final DateTime addedAt;
}

class SavedSourceSearch {
  const SavedSourceSearch({
    required this.id,
    required this.sourceId,
    required this.sourceName,
    required this.query,
    required this.createdAt,
  });
  final String id;
  final String sourceId;
  final String sourceName;
  final String query;
  final DateTime createdAt;
}
