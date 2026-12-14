enum LibrarySort {
  title,
  dateAdded,
  publisher,
  series,
  issueNumber,
  year,
  fileSize,
}

class LibraryQuery {
  const LibraryQuery({
    this.categoryId,
    this.search,
    this.publisher,
    this.year,
    this.hasMetadata,
    this.sort = LibrarySort.dateAdded,
    this.descending = true,
  });

  final String? categoryId;
  final String? search;
  final String? publisher;
  final String? year;
  final bool? hasMetadata;
  final LibrarySort sort;
  final bool descending;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LibraryQuery &&
          categoryId == other.categoryId &&
          search == other.search &&
          publisher == other.publisher &&
          year == other.year &&
          hasMetadata == other.hasMetadata &&
          sort == other.sort &&
          descending == other.descending;

  @override
  int get hashCode => Object.hash(
    categoryId,
    search,
    publisher,
    year,
    hasMetadata,
    sort,
    descending,
  );
}
