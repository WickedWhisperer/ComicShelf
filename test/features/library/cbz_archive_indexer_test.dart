import 'dart:io';

import 'package:archive/archive.dart';
import 'package:comic_shelf/features/library/data/cbz_archive_indexer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;

void main() {
  late Directory temporaryDirectory;
  late Directory coverDirectory;
  late ComicArchiveIndexer indexer;

  setUp(() async {
    temporaryDirectory = await Directory.systemTemp.createTemp(
      'comic-shelf-test-',
    );
    coverDirectory = Directory('${temporaryDirectory.path}/covers');
    indexer = ComicArchiveIndexer(coverDirectory: coverDirectory);
  });

  tearDown(() async {
    if (await temporaryDirectory.exists()) {
      await temporaryDirectory.delete(recursive: true);
    }
  });

  Future<ComicArchiveIndex> indexArchive(Archive archive) async {
    final encoded = ZipEncoder().encode(archive);
    final archiveFile = File('${temporaryDirectory.path}/fixture.cbz');
    await archiveFile.writeAsBytes(encoded);
    return indexer.index(archivePath: archiveFile.path, comicId: 'test-comic');
  }

  Future<ComicArchiveIndex> indexBytes(List<int> bytes) async {
    final archiveFile = File('${temporaryDirectory.path}/fixture.cbz');
    await archiveFile.writeAsBytes(bytes);
    return indexer.index(archivePath: archiveFile.path, comicId: 'test-comic');
  }

  List<int> tinyPng() {
    final bitmap = image.Image(width: 2, height: 2);
    return image.encodePng(bitmap);
  }

  test(
    'indexes a CBZ in natural order and uses ComicInfo page order',
    () async {
      final archive = Archive()
        ..addFile(ArchiveFile.bytes('1.png', tinyPng()))
        ..addFile(ArchiveFile.bytes('10.png', tinyPng()))
        ..addFile(ArchiveFile.bytes('2.png', tinyPng()))
        ..addFile(
          ArchiveFile.string('ComicInfo.xml', '''
            <ComicInfo>
              <Series>Example Series</Series>
              <Number>7</Number>
              <Pages>
                <Page Image="2" Type="FrontCover" />
                <Page Image="0" Type="Story" />
                <Page Image="1" Type="Story" />
              </Pages>
            </ComicInfo>
          '''),
        );

      final result = await indexArchive(archive);

      expect(result.pages, hasLength(3));
      expect(result.pages.map((page) => page.archivePath), [
        '2.png',
        '1.png',
        '10.png',
      ]);
      expect(result.pages.first.role, 'FrontCover');
      expect(result.metadata?.series, 'Example Series');
      expect(result.metadata?.issueNumber, '7');
      expect(await File(result.coverPath).exists(), isTrue);
    },
  );

  test(
    'uses natural numeric filename order when ComicInfo order is absent',
    () async {
      final archive = Archive()
        ..addFile(ArchiveFile.bytes('1.png', tinyPng()))
        ..addFile(ArchiveFile.bytes('10.png', tinyPng()))
        ..addFile(ArchiveFile.bytes('2.png', tinyPng()));

      final result = await indexArchive(archive);

      expect(result.pages.map((page) => page.archivePath), [
        '1.png',
        '2.png',
        '10.png',
      ]);
    },
  );

  test('rejects path traversal entries before any extraction', () async {
    final archive = Archive()
      ..addFile(ArchiveFile.bytes('../outside.png', tinyPng()))
      ..addFile(ArchiveFile.bytes('1.png', tinyPng()));

    await expectLater(indexArchive(archive), throwsA(isA<FormatException>()));
  });

  test(
    'rejects symbolic links even when they point inside the archive',
    () async {
      final archive = Archive()
        ..addFile(ArchiveFile.symlink('linked-page.png', '1.png'))
        ..addFile(ArchiveFile.bytes('1.png', tinyPng()));

      await expectLater(indexArchive(archive), throwsA(isA<FormatException>()));
    },
  );

  test(
    'rejects a high-ratio compressed archive before decoding page data',
    () async {
      final archive = Archive()
        ..addFile(
          ArchiveFile.bytes('1.png', List<int>.filled(2 * 1024 * 1024, 0)),
        );

      await expectLater(indexArchive(archive), throwsA(isA<FormatException>()));
    },
  );

  test('keeps a readable archive when ComicInfo.xml is malformed', () async {
    final archive = Archive()
      ..addFile(ArchiveFile.bytes('1.png', tinyPng()))
      ..addFile(
        ArchiveFile.string('ComicInfo.xml', '<ComicInfo><Series>broken'),
      );

    final result = await indexArchive(archive);

    expect(result.pages, hasLength(1));
    expect(result.metadata, isNull);
    expect(result.warning, contains('malformed'));
  });

  test(
    'rejects a truncated ZIP instead of accepting a partial index',
    () async {
      final archive = Archive()..addFile(ArchiveFile.bytes('1.png', tinyPng()));
      final encoded = ZipEncoder().encode(archive);

      await expectLater(
        indexBytes(encoded.sublist(0, encoded.length - 10)),
        throwsA(anything),
      );
    },
  );

  test('rejects archives with no supported raster image signatures', () async {
    final archive = Archive()
      ..addFile(ArchiveFile.string('not-an-image.jpg', 'plain text'));

    await expectLater(indexArchive(archive), throwsA(isA<FormatException>()));
  });
}
