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

  String get displayTitle {
    final seriesTitle = series?.trim();
    if (seriesTitle != null && seriesTitle.isNotEmpty) {
      final number = issueNumber?.trim();
      return number == null || number.isEmpty
          ? seriesTitle
          : '$seriesTitle #$number';
    }
    final bookTitle = title?.trim();
    return bookTitle == null || bookTitle.isEmpty ? fileName : bookTitle;
  }
}
