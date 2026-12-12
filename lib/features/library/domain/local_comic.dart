class LocalComic {
  const LocalComic({
    required this.id,
    required this.sourceUri,
    required this.fileName,
    required this.fileSize,
    required this.importedAt,
    required this.pageCount,
    required this.coverPath,
    this.series,
    this.title,
    this.issueNumber,
    this.volume,
    this.publisher,
    this.summary,
    this.year,
    this.sha256,
    this.titleOverride,
    this.seriesOverride,
    this.issueNumberOverride,
    this.volumeOverride,
    this.publisherOverride,
    this.summaryOverride,
    this.yearOverride,
  });

  final String id;
  final String sourceUri;
  final String fileName;
  final int fileSize;
  final DateTime importedAt;
  final int pageCount;
  final String coverPath;
  final String? series;
  final String? title;
  final String? issueNumber;
  final String? volume;
  final String? publisher;
  final String? summary;
  final String? year;
  final String? sha256;

  // User edits are stored separately from embedded ComicInfo metadata.
  final String? titleOverride;
  final String? seriesOverride;
  final String? issueNumberOverride;
  final String? volumeOverride;
  final String? publisherOverride;
  final String? summaryOverride;
  final String? yearOverride;

  String? get effectiveSeries => seriesOverride ?? series;
  String? get effectiveTitle => titleOverride ?? title;
  String? get effectiveIssueNumber => issueNumberOverride ?? issueNumber;
  String? get effectiveVolume => volumeOverride ?? volume;
  String? get effectivePublisher => publisherOverride ?? publisher;
  String? get effectiveSummary => summaryOverride ?? summary;
  String? get effectiveYear => yearOverride ?? year;

  String get displayTitle {
    final overrideTitle = titleOverride?.trim();
    if (overrideTitle != null && overrideTitle.isNotEmpty) return overrideTitle;
    final seriesTitle = effectiveSeries?.trim();
    if (seriesTitle != null && seriesTitle.isNotEmpty) {
      final number = effectiveIssueNumber?.trim();
      return number == null || number.isEmpty
          ? seriesTitle
          : '$seriesTitle #$number';
    }
    final bookTitle = effectiveTitle?.trim();
    return bookTitle == null || bookTitle.isEmpty ? fileName : bookTitle;
  }
}
