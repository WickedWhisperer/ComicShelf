import 'package:comic_shelf/features/library/domain/library_query.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LibraryQuery', () {
    test('uses value equality for identical filters', () {
      final first = LibraryQuery(
        categoryId: 'favorites',
        search: 'batman',
        publisher: 'DC',
        year: '2026',
        hasMetadata: true,
        sort: LibrarySort.title,
        descending: false,
      );
      final second = LibraryQuery(
        categoryId: 'favorites',
        search: 'batman',
        publisher: 'DC',
        year: '2026',
        hasMetadata: true,
        sort: LibrarySort.title,
        descending: false,
      );

      expect(first, equals(second));
      expect(first.hashCode, second.hashCode);
      expect({first, second}, hasLength(1));
    });

    test('compares every query field', () {
      const query = LibraryQuery(
        categoryId: 'favorites',
        search: 'batman',
        publisher: 'DC',
        year: '2026',
        hasMetadata: true,
        sort: LibrarySort.title,
        descending: false,
      );

      expect(
        const LibraryQuery(
          categoryId: 'other',
          search: 'batman',
          publisher: 'DC',
          year: '2026',
          hasMetadata: true,
          sort: LibrarySort.title,
          descending: false,
        ),
        isNot(query),
      );
      expect(
        const LibraryQuery(
          categoryId: 'favorites',
          search: 'batman',
          publisher: 'DC',
          year: '2026',
          hasMetadata: true,
          sort: LibrarySort.title,
          descending: true,
        ),
        isNot(query),
      );
    });
  });
}
