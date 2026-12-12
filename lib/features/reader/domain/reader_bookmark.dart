class ReaderBookmark {
  const ReaderBookmark({
    required this.id,
    required this.comicId,
    required this.pageIndex,
    required this.label,
    required this.createdAt,
  });

  final String id;
  final String comicId;
  final int pageIndex;
  final String label;
  final DateTime createdAt;
}
