class ComicInfoPage {
  const ComicInfoPage({
    required this.imageIndex,
    this.type,
    this.doublePage = false,
  });

  final int imageIndex;
  final String? type;
  final bool doublePage;
}

class ComicInfoMetadata {
  const ComicInfoMetadata({
    required this.fields,
    required this.pages,
    required this.rawXml,
  });

  final Map<String, String> fields;
  final List<ComicInfoPage> pages;
  final String rawXml;

  String? value(String name) {
    final value = fields[name];
    if (value == null || value.trim().isEmpty) return null;
    return value.trim();
  }

  String? get series => value('Series');
  String? get issueNumber => value('Number');
  String? get title => value('Title');
  String? get volume => value('Volume');
  String? get publisher => value('Publisher');
  String? get summary => value('Summary');
  String? get year => value('Year');
  String? get month => value('Month');
  String? get day => value('Day');
  String? get manga => value('Manga');
}

class ComicInfoParseResult {
  const ComicInfoParseResult({
    this.metadata,
    this.warning,
  });

  final ComicInfoMetadata? metadata;
  final String? warning;
}
