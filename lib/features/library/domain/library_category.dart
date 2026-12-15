class LibraryCategory {
  const LibraryCategory({
    required this.id,
    required this.name,
    required this.position,
    required this.hidden,
    required this.itemCount,
  });

  final String id;
  final String name;
  final int position;
  final bool hidden;
  final int itemCount;
}

class CategoryNameAlreadyExistsException implements Exception {
  const CategoryNameAlreadyExistsException(this.name);

  final String name;

  @override
  String toString() => 'A category named "$name" already exists.';
}
