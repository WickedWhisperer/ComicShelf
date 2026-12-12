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
    temporaryDirectory = await Directory.systemTemp.createTemp('comic-shelf-test-');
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
    return indexer.index(
      archivePath: archiveFile.path,
      comicId: 'test-comic',
    );
  }

  List<int> tinyPng() {
    final bitmap = image.Image(width: 2, height: 2);
    return image.encodePng(bitmap);
  }

  test('indexes a CBZ in natural order and uses ComicInfo page order', () async {
    final archive = Archive()
      ..addFile(ArchiveFile.bytes('1.png', tinyPng()))
      ..addFile(ArchiveFile.bytes('10.png', tinyPng()))
      ..addFile(ArchiveFile.bytes('2.png', tinyPng()))
      ..addFile(
        ArchiveFile.string(
          'ComicInfo.xml',
          '''
            <ComicInfo>
              <Series>Example Series</Series>
              <Number>7</Number>
              <Pages>
                <Page Image="2" Type="FrontCover" />
                <Page Image="0" Type="Story" />
                <Page Image="1" Type="Story" />
              </Pages>
            </ComicInfo>
          ''',
        ),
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
  });

  test('uses natural numeric filename order when ComicInfo order is absent', () async {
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
  });

  test('rejects path traversal entries before any extraction', () async {
    final archive = Archive()
      ..addFile(ArchiveFile.bytes('../outside.png', tinyPng()))
      ..addFile(ArchiveFile.bytes('1.png', tinyPng()));

    await expectLater(indexArchive(archive), throwsA(isA<FormatException>()));
  });

  test('rejects archives with no supported raster image signatures', () async {
    final archive = Archive()
      ..addFile(ArchiveFile.string('not-an-image.jpg', 'plain text'));

    await expectLater(indexArchive(archive), throwsA(isA<FormatException>()));
  });

  Future<ComicArchiveIndex> _index(Archive archive) async {
    final encoded = ZipEncoder().encode(archive);
    final archiveFile = File('${temporaryDirectory.path}/fixture.cbz');
    await archiveFile.writeAsBytes(encoded);
    return indexer.index(
      archivePath: archiveFile.path,
      comicId: 'test-comic',
    );
  }

  List<int> tinyPng() {
    final bitmap = image.Image(width: 2, height: 2);
    return image.encodePng(bitmap);
  }
}
