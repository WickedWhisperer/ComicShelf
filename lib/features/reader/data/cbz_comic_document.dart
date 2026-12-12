import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:archive/archive_io.dart';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as image;

import '../domain/comic_document.dart';
import 'bounded_page_cache.dart';

class CbzComicDocument implements ComicDocument {
  CbzComicDocument({
    required this.documentId,
    required this.displayName,
    required this.archivePath,
    required List<ComicPageDescriptor> pages,
    this.deleteArchiveOnClose = false,
    BoundedPageCache? cache,
  }) : pages = List.unmodifiable(pages),
       _cache = cache ?? BoundedPageCache();

  static const int maximumPageBytes = 128 * 1024 * 1024;
  static const int maximumDecodedPixels = 40 * 1000 * 1000;
  @override
  final String documentId;
  @override
  final String displayName;
  final String archivePath;
  final bool deleteArchiveOnClose;
  final BoundedPageCache _cache;
  @override
  final List<ComicPageDescriptor> pages;
  bool _closed = false;

  @override
  ComicDocumentFormat get format => ComicDocumentFormat.cbz;
  @override
  int get pageCount => pages.length;

  @override
  Future<Uint8List> loadPageImage(
    int pageIndex, {
    required int targetWidth,
    required int targetHeight,
  }) async {
    if (_closed) throw StateError('This comic document is closed.');
    if (pageIndex < 0 || pageIndex >= pages.length) {
      throw RangeError.index(pageIndex, pages, 'pageIndex');
    }
    final width = targetWidth.clamp(320, 4096).toInt();
    final height = targetHeight.clamp(320, 4096).toInt();
    final page = pages[pageIndex];
    final key = '${page.stableId}:$width:$height';
    final cached = _cache.get(key);
    if (cached != null) return cached;

    final decoded = await compute(_decodeArchivePage, <String, Object>{
      'archivePath': archivePath,
      'entryName': page.archivePath,
      'targetWidth': width,
      'targetHeight': height,
      'maximumPageBytes': maximumPageBytes,
      'maximumDecodedPixels': maximumDecodedPixels,
    }, debugLabel: 'ComicShelf CBZ page decoder');
    if (_closed)
      throw StateError('The document closed while a page was loading.');
    _cache.put(key, decoded);
    return decoded;
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _cache.clear();
    if (deleteArchiveOnClose) {
      final file = File(archivePath);
      if (await file.exists()) await file.delete();
    }
  }
}

Uint8List _decodeArchivePage(Map<String, Object> request) {
  final input = InputFileStream(request['archivePath']! as String);
  try {
    final archive = ZipDecoder().decodeStream(input, verify: true);
    final entryName = request['entryName']! as String;
    ArchiveFile? selected;
    for (final entry in archive.files) {
      if (entry.name == entryName && entry.isFile) {
        selected = entry;
        break;
      }
    }
    if (selected == null)
      throw FormatException('Page "$entryName" is missing from the archive.');
    final maximumPageBytes = request['maximumPageBytes']! as int;
    if (selected.size <= 0 || selected.size > maximumPageBytes) {
      throw const FormatException(
        'This page exceeds the supported 128 MiB page limit.',
      );
    }
    final bytes = selected.readBytes();
    if (bytes == null ||
        bytes.isEmpty ||
        bytes.lengthInBytes > maximumPageBytes) {
      throw const FormatException(
        'The page data is empty, damaged or too large.',
      );
    }
    image.Decoder.defaultMaxPixels = request['maximumDecodedPixels']! as int;
    final decoded = image.decodeImage(bytes, frame: 0);
    if (decoded == null)
      throw const FormatException(
        'This page is not a supported or valid image.',
      );
    final width = request['targetWidth']! as int;
    final height = request['targetHeight']! as int;
    final output = decoded.width > width || decoded.height > height
        ? image.copyResize(
            decoded,
            width: width,
            height: height,
            maintainAspect: true,
            interpolation: image.Interpolation.average,
          )
        : decoded;
    return output.hasAlpha
        ? Uint8List.fromList(image.encodePng(output))
        : Uint8List.fromList(image.encodeJpg(output, quality: 92));
  } on ArchiveException {
    throw const FormatException(
      'The archive or page data is damaged (ZIP/CRC validation failed).',
    );
  } finally {
    input.closeSync();
  }
}
