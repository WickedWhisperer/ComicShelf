import 'dart:io';

import 'package:archive/archive.dart';
import 'package:comic_shelf/features/reader/data/cbz_comic_document.dart';
import 'package:comic_shelf/features/reader/domain/comic_document.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;

void main() {
  late Directory temporaryDirectory;

  setUp(() async {
    temporaryDirectory = await Directory.systemTemp.createTemp(
      'comic-reader-test-',
    );
  });

  tearDown(() async {
    if (await temporaryDirectory.exists()) {
      await temporaryDirectory.delete(recursive: true);
    }
  });

  test('decodes only the requested CBZ page and caches the result', () async {
    final bitmap = image.Image(width: 32, height: 48);
    final archive = Archive()
      ..addFile(ArchiveFile.bytes('pages/001.png', image.encodePng(bitmap)))
      ..addFile(ArchiveFile.bytes('pages/002.png', image.encodePng(bitmap)));
    final archiveBytes = ZipEncoder().encode(archive);
    final archiveFile = File('${temporaryDirectory.path}/reader.cbz');
    await archiveFile.writeAsBytes(archiveBytes);

    final document = CbzComicDocument(
      documentId: 'comic-reader-test',
      displayName: 'Reader Test',
      archivePath: archiveFile.path,
      deleteArchiveOnClose: true,
      pages: const [
        ComicPageDescriptor(
          pageIndex: 0,
          stableId: 'page-1',
          archivePath: 'pages/001.png',
          uncompressedSize: 100,
          crc32: 0,
        ),
        ComicPageDescriptor(
          pageIndex: 1,
          stableId: 'page-2',
          archivePath: 'pages/002.png',
          uncompressedSize: 100,
          crc32: 0,
        ),
      ],
    );

    final results = await Future.wait([
      document.loadPageImage(0, targetWidth: 640, targetHeight: 900),
      document.loadPageImage(0, targetWidth: 640, targetHeight: 900),
    ]);
    final first = results[0];
    final second = results[1];
    final decoded = image.decodeImage(first);

    expect(decoded, isNotNull);
    expect(decoded!.width, 32);
    expect(identical(first, second), isTrue);

    final nextPage = await document.loadPageImage(
      1,
      targetWidth: 640,
      targetHeight: 900,
    );
    expect(image.decodeImage(nextPage), isNotNull);

    await document.close();
    expect(await archiveFile.exists(), isFalse);
    await expectLater(
      document.loadPageImage(0, targetWidth: 640, targetHeight: 900),
      throwsStateError,
    );
  });
}
