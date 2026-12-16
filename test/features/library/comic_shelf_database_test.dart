import 'package:comic_shelf/features/library/data/comic_shelf_database.dart';
import 'package:comic_shelf/features/library/domain/comic_import_candidate.dart';
import 'package:comic_shelf/features/library/domain/comic_info_metadata.dart';
import 'package:comic_shelf/features/library/domain/library_category.dart';
import 'package:comic_shelf/features/library/domain/library_query.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late ComicShelfDatabase database;

  setUp(() {
    database = ComicShelfDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await database.close();
  });

  test('persists a comic and its page index atomically', () async {
    final candidate = ComicImportCandidate(
      id: 'comic-1',
      sourceUri: 'content://provider/document/one',
      fileName: 'example.cbz',
      fileSize: 4096,
      importedAt: DateTime.utc(2026, 12, 12),
      sha256: 'hash-one',
      coverPath: '/private/covers/comic-1.jpg',
      metadata: const ComicInfoMetadata(
        fields: {
          'Series': 'Example Series',
          'Number': '4',
          'Publisher': 'Example Press',
        },
        pages: [],
        rawXml: '<ComicInfo />',
      ),
      pages: const [
        ComicPageIndexEntry(
          index: 0,
          archivePath: '0001.jpg',
          uncompressedSize: 1024,
          compressedSize: 800,
          crc32: 123,
          stableKey: 'page-1',
        ),
        ComicPageIndexEntry(
          index: 1,
          archivePath: '0002.jpg',
          uncompressedSize: 1100,
          compressedSize: 850,
          crc32: 456,
          stableKey: 'page-2',
        ),
      ],
    );

    await database.insertImportedComic(candidate);

    final comics = await database.getLibrary();
    final count = await database.countComics();
    final pages = await database
        .customSelect(
          'SELECT page_index, archive_path FROM comic_pages '
          'WHERE comic_id = ? ORDER BY page_index',
          variables: [Variable.withString('comic-1')],
        )
        .get();

    expect(count, 1);
    expect(comics.single.displayTitle, 'Example Series #4');
    expect(comics.single.publisher, 'Example Press');
    expect(comics.single.pageCount, 2);
    expect(pages, hasLength(2));
    expect(pages.last.data['archive_path'], '0002.jpg');
  });

  test('detects duplicates by both persisted URI and content hash', () async {
    final candidate = ComicImportCandidate(
      id: 'comic-2',
      sourceUri: 'content://provider/document/two',
      fileName: 'duplicate.cbz',
      fileSize: 128,
      importedAt: DateTime.utc(2026, 12, 12),
      sha256: 'same-hash',
      pages: const [],
      coverPath: '/private/covers/comic-2.jpg',
    );
    await database.insertImportedComic(candidate);

    expect(await database.containsSourceUri(candidate.sourceUri), isTrue);
    expect(await database.containsHash(candidate.sha256), isTrue);
    expect(
      await database.containsSourceUri('content://other/document'),
      isFalse,
    );
  });
  test(
    'supports categories, hidden state, filters and bulk assignment',
    () async {
      final candidate = ComicImportCandidate(
        id: 'comic-category',
        sourceUri: 'content://provider/document/category',
        fileName: 'category.cbz',
        fileSize: 2048,
        importedAt: DateTime.utc(2026, 12, 10),
        sha256: 'category-hash',
        coverPath: '/private/covers/category.jpg',
        metadata: const ComicInfoMetadata(
          fields: {
            'Series': 'Detective Comics',
            'Number': '27',
            'Publisher': 'DC Comics',
            'Year': '1939',
          },
          pages: [],
          rawXml: '<ComicInfo />',
        ),
        pages: const [],
      );
      await database.insertImportedComic(candidate);
      final categoryId = await database.createCategory('Favorites');
      await database.updateComicCategories(candidate.id, [categoryId]);

      final categories = await database.getCategories();
      expect(categories.single.name, 'Favorites');
      expect(categories.single.itemCount, 1);
      await database.renameCategory(categoryId, 'Starred');
      expect((await database.getCategories()).single.name, 'Starred');
      await database.saveLibraryPreference('sort', 'title');
      expect(await database.getLibraryPreference('sort'), 'title');
      expect(
        (await database.getLibrary(query: LibraryQuery(categoryId: categoryId)))
            .single
            .id,
        candidate.id,
      );
      expect(
        (await database.getLibrary(
          query: const LibraryQuery(search: 'detective', descending: false),
        )).single.displayTitle,
        'Detective Comics #27',
      );
      expect(
        (await database.getLibrary(
          query: const LibraryQuery(publisher: 'dc comics', year: '1939'),
        )),
        hasLength(1),
      );
      await database.setCategoryHidden(categoryId, true);
      expect((await database.getCategories()).single.hidden, isTrue);
      final assignmentCount = await database
          .customSelect(
            'SELECT COUNT(*) AS count FROM comic_category_assignments',
          )
          .getSingle();
      expect(assignmentCount.data['count'], 1);

      await database.deleteCategory(categoryId);
      expect(await database.getCategories(), isEmpty);
      expect(await database.countComics(), 1);
      final remainingAssignments = await database
          .customSelect(
            'SELECT COUNT(*) AS count FROM comic_category_assignments',
          )
          .getSingle();
      expect(remainingAssignments.data['count'], 0);
    },
  );

  test(
    'user metadata overrides do not replace imported ComicInfo values',
    () async {
      final candidate = ComicImportCandidate(
        id: 'comic-override',
        sourceUri: 'content://provider/document/override',
        fileName: 'override.cbz',
        fileSize: 1024,
        importedAt: DateTime.utc(2026, 12, 11),
        sha256: 'override-hash',
        coverPath: '/private/covers/override.jpg',
        metadata: const ComicInfoMetadata(
          fields: {'Series': 'Original Series', 'Number': '5'},
          pages: [],
          rawXml: '<ComicInfo><Series>Original Series</Series></ComicInfo>',
        ),
        pages: const [],
      );
      await database.insertImportedComic(candidate);
      await database.updateMetadataOverrides(
        comicId: candidate.id,
        title: null,
        series: 'My Corrected Series',
        issueNumber: '5A',
        volume: null,
        publisher: null,
        summary: null,
        year: null,
      );

      final comic = await database.getComicById(candidate.id);
      expect(comic!.series, 'Original Series');
      expect(comic.seriesOverride, 'My Corrected Series');
      expect(comic.issueNumber, '5');
      expect(comic.displayTitle, 'My Corrected Series #5A');
      await database.updateMetadataOverrides(
        comicId: candidate.id,
        title: 'Corrected Cover Title',
        series: 'My Corrected Series',
        issueNumber: '5A',
        volume: null,
        publisher: null,
        summary: null,
        year: null,
      );
      expect(
        (await database.getComicById(candidate.id))!.displayTitle,
        'Corrected Cover Title',
      );
    },
  );

  test('sorts the persisted library by title and file size', () async {
    for (final item in [('comic-z', 'Zulu', 200), ('comic-a', 'Alpha', 100)]) {
      await database.insertImportedComic(
        ComicImportCandidate(
          id: item.$1,
          sourceUri: 'content://provider/document/${item.$1}',
          fileName: '${item.$2}.cbz',
          fileSize: item.$3,
          importedAt: DateTime.utc(2026, 12, 12),
          sha256: '${item.$1}-hash',
          coverPath: '/private/covers/${item.$1}.jpg',
          metadata: ComicInfoMetadata(
            fields: {'Series': item.$2},
            pages: const [],
            rawXml: '<ComicInfo />',
          ),
          pages: const [],
        ),
      );
    }
    final titleSorted = await database.getLibrary(
      query: const LibraryQuery(sort: LibrarySort.title, descending: false),
    );
    expect(titleSorted.map((comic) => comic.id), ['comic-a', 'comic-z']);
    final sizeSorted = await database.getLibrary(
      query: const LibraryQuery(sort: LibrarySort.fileSize, descending: false),
    );
    expect(sizeSorted.map((comic) => comic.id), ['comic-a', 'comic-z']);
  });

  test(
    'category DAO exposes the same transactional category contract',
    () async {
      final dao = database.libraryCategoryDao;
      final firstId = await dao.createCategory('Reading');
      final secondId = await dao.createCategory('Favorites');

      final categories = await dao.getCategories();

      expect(categories.map((category) => category.name), [
        'Reading',
        'Favorites',
      ]);
      expect(categories.map((category) => category.position), [0, 1]);
      expect(secondId, isNot(firstId));
      await expectLater(
        dao.createCategory('reading'),
        throwsA(isA<CategoryNameAlreadyExistsException>()),
      );
    },
  );

  test('library comic DAO preserves filtering and row mapping', () async {
    final candidate = ComicImportCandidate(
      id: 'comic-dao',
      sourceUri: 'content://provider/document/comic-dao',
      fileName: 'silver-surfer-01.cbz',
      fileSize: 2048,
      importedAt: DateTime.utc(2026, 12, 15),
      sha256: 'comic-dao-hash',
      coverPath: '/private/covers/comic-dao.jpg',
      metadata: const ComicInfoMetadata(
        fields: {
          'Series': 'Silver Surfer',
          'Number': '1',
          'Publisher': 'Marvel',
        },
        pages: [],
        rawXml: '<ComicInfo />',
      ),
      pages: const [],
    );
    await database.insertImportedComic(candidate);

    final dao = database.libraryComicDao;
    final results = await dao.getLibrary(
      query: const LibraryQuery(search: 'silver surfer'),
    );
    final comic = await dao.getComicById(candidate.id);

    expect(results.map((item) => item.id), [candidate.id]);
    expect(comic, isNotNull);
    expect(comic!.displayTitle, 'Silver Surfer #1');
    expect(comic.publisher, 'Marvel');
    expect(comic.coverPath, candidate.coverPath);
    expect(await dao.getComicById('missing'), isNull);
  });

  group('category integrity', () {
    test(
      'rejects case-insensitive duplicate names on create and rename',
      () async {
        await database.createCategory('Favorites');

        await expectLater(
          database.createCategory(' favorites '),
          throwsA(isA<CategoryNameAlreadyExistsException>()),
        );

        final readingId = await database.createCategory('Reading');
        await expectLater(
          database.renameCategory(readingId, 'FAVORITES'),
          throwsA(isA<CategoryNameAlreadyExistsException>()),
        );

        final categories = await database.getCategories();
        expect(categories.map((category) => category.name), [
          'Favorites',
          'Reading',
        ]);
      },
    );

    test(
      'assigns unique contiguous positions for concurrent creates',
      () async {
        final names = List.generate(20, (index) => 'Category $index');

        final ids = await Future.wait(
          names.map((name) => database.createCategory(name)),
        );

        final categories = await database.getCategories();
        final positions = categories
            .map((category) => category.position)
            .toList();

        expect(ids.toSet(), hasLength(names.length));
        expect(categories, hasLength(names.length));
        expect(positions.toSet(), hasLength(names.length));
        expect(positions, List.generate(names.length, (index) => index));
        expect(
          categories.map((category) => category.name).toSet(),
          names.toSet(),
        );
      },
    );

    test(
      'preserves insertion order for sequential category creation',
      () async {
        await database.createCategory('Reading');
        await database.createCategory('Favorites');
        await database.createCategory('Archived');

        final categories = await database.getCategories();
        expect(categories.map((category) => category.name), [
          'Reading',
          'Favorites',
          'Archived',
        ]);
        expect(categories.map((category) => category.position), [0, 1, 2]);
      },
    );
  });
}
