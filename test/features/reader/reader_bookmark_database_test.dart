import 'package:comic_shelf/features/library/data/comic_shelf_database.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late ComicShelfDatabase database;

  setUp(() async {
    database = ComicShelfDatabase(NativeDatabase.memory());
    await database.customStatement(
      '''
        INSERT INTO local_comics (
          id, source_uri, file_name, file_size, imported_at, page_count,
          cover_path, sha256
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
      ''',
      [
        'comic-1',
        'content://provider/comic.cbz',
        'comic.cbz',
        1024,
        1,
        12,
        '/covers/comic.jpg',
        'sha256',
      ],
    );
  });

  tearDown(() async {
    await database.close();
  });

  test(
    'bookmarks are stored by original page index and can be removed',
    () async {
      await database.addReaderBookmark(
        id: 'comic-1-5',
        comicId: 'comic-1',
        pageIndex: 5,
        label: 'Page 6',
      );

      var bookmarks = await database.getReaderBookmarks('comic-1');
      expect(bookmarks, hasLength(1));
      expect(bookmarks.single.pageIndex, 5);
      expect(bookmarks.single.label, 'Page 6');

      await database.deleteReaderBookmark(bookmarks.single.id);
      bookmarks = await database.getReaderBookmarks('comic-1');
      expect(bookmarks, isEmpty);
    },
  );

  test('adding a bookmark for the same page updates its label', () async {
    await database.addReaderBookmark(
      id: 'comic-1-2',
      comicId: 'comic-1',
      pageIndex: 2,
      label: 'First note',
    );
    await database.addReaderBookmark(
      id: 'replacement-id',
      comicId: 'comic-1',
      pageIndex: 2,
      label: 'Updated note',
    );

    final bookmarks = await database.getReaderBookmarks('comic-1');
    expect(bookmarks, hasLength(1));
    expect(bookmarks.single.id, 'comic-1-2');
    expect(bookmarks.single.label, 'Updated note');
  });
}
