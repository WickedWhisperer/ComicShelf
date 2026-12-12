class OpdsLink {
  const OpdsLink({
    required this.href,
    required this.rel,
    this.mediaType,
    this.title,
    this.length,
  });

  final Uri href;
  final String rel;
  final String? mediaType;
  final String? title;
  final int? length;

  bool get isAcquisition =>
      rel == 'http://opds-spec.org/acquisition' ||
      rel.startsWith('http://opds-spec.org/acquisition/') ||
      rel.startsWith('https://opds-spec.org/acquisition/');
}

class OpdsEntry {
  const OpdsEntry({
    required this.id,
    required this.title,
    required this.links,
    this.subtitle,
    this.updated,
    this.authors = const [],
  });

  final String id;
  final String title;
  final String? subtitle;
  final DateTime? updated;
  final List<String> authors;
  final List<OpdsLink> links;

  OpdsLink? get acquisition =>
      links.where((link) => link.isAcquisition).firstOrNull;

  OpdsLink? get cover => links
      .where(
        (link) =>
            link.rel == 'http://opds-spec.org/image' ||
            link.rel == 'http://opds-spec.org/image/thumbnail',
      )
      .firstOrNull;

  OpdsLink? get alternate =>
      links.where((link) => link.rel == 'alternate').firstOrNull;
}

class OpdsCatalog {
  const OpdsCatalog({
    required this.title,
    required this.entries,
    required this.navigationLinks,
    this.id,
    this.updated,
    this.next,
    this.previous,
    this.start,
    this.search,
  });

  final String title;
  final String? id;
  final DateTime? updated;
  final List<OpdsEntry> entries;
  final List<OpdsLink> navigationLinks;
  final Uri? next;
  final Uri? previous;
  final Uri? start;
  final Uri? search;
}
