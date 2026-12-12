import 'package:comic_shelf/features/library/data/comic_shelf_database.dart';
import 'package:comic_shelf/features/library/domain/comic_import_candidate.dart';
import 'package:comic_shelf/features/library/domain/comic_info_metadata.dart';
import 'package:drift/drift.dart';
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
    final pages = await database.customSelect(
      'SELECT page_index, archive_path FROM comic_pages '
      'WHERE comic_id = ? ORDER BY page_index',
      variables: [Variable.withString('comic-1')],
    ).get();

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
    expect(await database.containsSourceUri('content://other/document'), isFalse);
  });
}
