class ReaderProgress {
  const ReaderProgress({
    required this.comicId,
    required this.currentPageIndex,
    required this.updatedAt,
  });
  final String comicId;
  final int currentPageIndex;
  final DateTime updatedAt;
}
