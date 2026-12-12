import 'package:comic_shelf/features/library/data/comic_shelf_database.dart';
import 'package:comic_shelf/features/library/domain/comic_import_candidate.dart';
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

  test(
    'persists the original page index and clamps invalid positions',
    () async {
      final candidate = ComicImportCandidate(
        id: 'reader-progress-comic',
        sourceUri: 'content://provider/document/reader-progress',
        fileName: 'reader-progress.cbz',
        fileSize: 2048,
        importedAt: DateTime.utc(2026, 12, 12),
        sha256: 'reader-progress-hash',
        coverPath: '/private/covers/reader-progress.jpg',
        pages: const [
          ComicPageIndexEntry(
            index: 0,
            archivePath: '001.jpg',
            uncompressedSize: 120,
            compressedSize: 100,
            crc32: 10,
            stableKey: 'reader-page-1',
          ),
          ComicPageIndexEntry(
            index: 1,
            archivePath: '002.jpg',
            uncompressedSize: 130,
            compressedSize: 110,
            crc32: 20,
            stableKey: 'reader-page-2',
          ),
        ],
      );
      await database.insertImportedComic(candidate);

      final pages = await database.getComicPages(candidate.id);
      expect(pages.map((page) => page.archivePath), ['001.jpg', '002.jpg']);

      await database.saveReaderProgress(
        comicId: candidate.id,
        currentPageIndex: 99,
        pageCount: 2,
      );
      final progress = await database.getReaderProgress(candidate.id);
      expect(progress.currentPageIndex, 1);

      await database.saveReaderProgress(
        comicId: candidate.id,
        currentPageIndex: -10,
        pageCount: 2,
      );
      expect(
        (await database.getReaderProgress(candidate.id)).currentPageIndex,
        0,
      );
    },
  );
}
