import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart' as crypto;
import 'package:image/image.dart' as image;

import '../domain/comic_import_candidate.dart';
import '../domain/comic_info_metadata.dart';
import 'comic_info_parser.dart';

class ComicArchiveIndex {
  const ComicArchiveIndex({
    required this.pages,
    required this.coverPath,
    this.metadata,
    this.warning,
  });

  final List<ComicPageIndexEntry> pages;
  final String coverPath;
  final ComicInfoMetadata? metadata;
  final String? warning;
}

class ComicArchiveIndexer {
  ComicArchiveIndexer({required this.coverDirectory});

  static const int maximumArchiveBytes = 512 * 1024 * 1024;
  static const int maximumEntries = 20000;
  static const int maximumEntryBytes = 128 * 1024 * 1024;
  static const int maximumExpandedBytes = 2 * 1024 * 1024 * 1024;
  static const int maximumMetadataBytes = ComicInfoParser.maximumXmlBytes;
  static const int maximumCoverBytes = 32 * 1024 * 1024;
  static const int maximumCompressionRatio = 200;
  static const int maximumCoverPixels = 40 * 1000 * 1000;

  final Directory coverDirectory;
  final ComicInfoParser _comicInfoParser = ComicInfoParser();

  Future<ComicArchiveIndex> index({
    required String archivePath,
    required String comicId,
  }) async {
    final file = File(archivePath);
    final fileLength = await file.length();
    if (fileLength < 22 || fileLength > maximumArchiveBytes) {
      throw const FormatException(
        'The archive is empty or exceeds the 512 MiB import limit.',
      );
    }

    final signature = await _readSignature(file);
    if (!_isZipSignature(signature)) {
      throw const FormatException(
        'The selected file is not a supported ZIP/CBZ archive.',
      );
    }

    final input = InputFileStream(archivePath);
    try {
      final archive = ZipDecoder().decodeStream(input, throwOnError: true);
      if (archive.files.isEmpty) {
        throw const FormatException('The ZIP archive contains no entries.');
      }
      if (archive.files.length > maximumEntries) {
        throw const FormatException('The archive contains too many entries.');
      }

      var expandedTotal = 0;
      final imageEntries = <ArchiveFile>[];
      ArchiveFile? comicInfoEntry;

      for (final entry in archive.files) {
        _validateEntryPath(entry);
        if (entry.isSymbolicLink) {
          throw const FormatException(
            'Symbolic links are not allowed in comic archives.',
          );
        }
        if (!entry.isFile || _isOperatingSystemMetadata(entry.name)) continue;

        final expandedSize = entry.size;
        final compressedSize = entry.rawContent is ZipFile
            ? (entry.rawContent! as ZipFile).compressedSize
            : expandedSize;
        if (expandedSize < 0 || expandedSize > maximumEntryBytes) {
          throw const FormatException(
            'An archive entry exceeds the 128 MiB entry limit.',
          );
        }
        expandedTotal += expandedSize;
        if (expandedTotal > maximumExpandedBytes) {
          throw const FormatException(
            'The archive expands beyond the 2 GiB safety limit.',
          );
        }
        if (expandedSize > 1024 * 1024 &&
            (compressedSize == 0 ||
                expandedSize / compressedSize > maximumCompressionRatio)) {
          throw const FormatException(
            'The archive contains an implausible compression ratio.',
          );
        }

        if (entry.name.toLowerCase() == 'comicinfo.xml') {
          if (expandedSize > maximumMetadataBytes) {
            throw const FormatException(
              'ComicInfo.xml exceeds the 1 MiB metadata limit.',
            );
          }
          comicInfoEntry ??= entry;
          continue;
        }

        if (await _hasSupportedImageSignature(entry)) {
          imageEntries.add(entry);
        }
      }

      if (imageEntries.isEmpty) {
        throw const FormatException(
          'No supported comic page images were found in the archive.',
        );
      }

      final parseResult = comicInfoEntry == null
          ? const ComicInfoParseResult()
          : _parseComicInfo(comicInfoEntry);

      final pageOrder = _resolvePageOrder(imageEntries, parseResult.metadata);
      final pageEntries = <ComicPageIndexEntry>[];

      for (var index = 0; index < pageOrder.length; index++) {
        final ordered = pageOrder[index];
        final entry = ordered.entry;
        pageEntries.add(
          ComicPageIndexEntry(
            index: index,
            archivePath: entry.name,
            uncompressedSize: entry.size,
            compressedSize: entry.rawContent is ZipFile
                ? (entry.rawContent! as ZipFile).compressedSize
                : entry.size,
            crc32: entry.crc32 ?? 0,
            stableKey: crypto.sha256
                .convert(
                  utf8.encode(
                    '$comicId|${entry.name}|${entry.size}|${entry.crc32 ?? 0}',
                  ),
                )
                .toString(),
            role: ordered.pageInfo?.type,
            doublePage: ordered.pageInfo?.doublePage ?? false,
          ),
        );
      }

      final cover = _selectCover(pageOrder);
      final coverBytes = cover.entry.readBytes();
      if (coverBytes == null ||
          coverBytes.isEmpty ||
          coverBytes.length > maximumCoverBytes) {
        throw const FormatException(
          'The comic cover is invalid or exceeds the 32 MiB limit.',
        );
      }

      final decodedCover = _decodeCover(coverBytes);
      if (decodedCover == null) {
        throw const FormatException(
          'The selected cover image could not be decoded.',
        );
      }
      final thumbnail = image.copyResize(
        decodedCover,
        width: 360,
        interpolation: image.Interpolation.average,
      );
      await coverDirectory.create(recursive: true);
      final coverPath = '${coverDirectory.path}/$comicId.jpg';
      await File(coverPath)
          .writeAsBytes(image.encodeJpg(thumbnail, quality: 82), flush: true);

      final warnings = <String>[];
      if (parseResult.warning != null) warnings.add(parseResult.warning!);
      if (parseResult.metadata != null &&
          parseResult.metadata!.pages.isNotEmpty &&
          !_hasValidPageOrder(parseResult.metadata!, imageEntries.length)) {
        warnings.add(
          'Some ComicInfo page references did not match archive images.',
        );
      }

      return ComicArchiveIndex(
        pages: List.unmodifiable(pageEntries),
        coverPath: coverPath,
        metadata: parseResult.metadata,
        warning: warnings.isEmpty ? null : warnings.join(' '),
      );
    } finally {
      input.closeSync();
    }
  }

  Future<Uint8List> _readSignature(File file) async {
    final handle = await file.open();
    try {
      return await handle.read(8);
    } finally {
      await handle.close();
    }
  }

  bool _isZipSignature(Uint8List bytes) {
    if (bytes.length < 4 || bytes[0] != 0x50 || bytes[1] != 0x4b) {
      return false;
    }
    return (bytes[2] == 0x03 && bytes[3] == 0x04) ||
        (bytes[2] == 0x05 && bytes[3] == 0x06) ||
        (bytes[2] == 0x07 && bytes[3] == 0x08);
  }

  void _validateEntryPath(ArchiveFile entry) {
    final name = entry.name;
    final normalized = name.replaceAll('\\', '/');
    final segments = normalized.split('/');
    if (name.length > 1024 ||
        normalized.startsWith('/') ||
        RegExp(r'^[a-zA-Z]:').hasMatch(normalized) ||
        segments.any((segment) => segment == '..') ||
        normalized.contains('\u0000')) {
      throw const FormatException('The archive contains an unsafe entry path.');
    }
  }

  bool _isOperatingSystemMetadata(String name) {
    final normalized = name.replaceAll('\\', '/');
    final segments = normalized.split('/');
    return normalized == '.DS_Store' ||
        normalized == 'Thumbs.db' ||
        segments.first == '__MACOSX' ||
        segments.any((segment) => segment.startsWith('.'));
  }

  Future<bool> _hasSupportedImageSignature(ArchiveFile entry) async {
    final stream = entry.getContent();
    if (stream == null) return false;
    try {
      final prefix = stream.readBytes(12).toUint8List();
      return _imageFormat(prefix) != null;
    } finally {
      stream.closeSync();
    }
  }

  String? _imageFormat(Uint8List bytes) {
    if (bytes.length >= 3 &&
        bytes[0] == 0xff &&
        bytes[1] == 0xd8 &&
        bytes[2] == 0xff) {
      return 'jpeg';
    }
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4e &&
        bytes[3] == 0x47 &&
        bytes[4] == 0x0d &&
        bytes[5] == 0x0a &&
        bytes[6] == 0x1a &&
        bytes[7] == 0x0a) {
      return 'png';
    }
    if (bytes.length >= 6) {
      final header = ascii.decode(bytes.sublist(0, 6), allowInvalid: true);
      if (header == 'GIF87a' || header == 'GIF89a') return 'gif';
    }
    if (bytes.length >= 12 &&
        ascii.decode(bytes.sublist(0, 4), allowInvalid: true) == 'RIFF' &&
        ascii.decode(bytes.sublist(8, 12), allowInvalid: true) == 'WEBP') {
      return 'webp';
    }
    if (bytes.length >= 2 && bytes[0] == 0x42 && bytes[1] == 0x4d) {
      return 'bmp';
    }
    return null;
  }

  ComicInfoParseResult _parseComicInfo(ArchiveFile entry) {
    try {
      final bytes = entry.readBytes() ?? Uint8List(0);
      return _comicInfoParser.parse(utf8.decode(bytes, allowMalformed: false));
    } on ArchiveException {
      return const ComicInfoParseResult(
        warning: 'ComicInfo.xml could not be decompressed; the comic can still be imported.',
      );
    } on FormatException {
      return const ComicInfoParseResult(
        warning: 'ComicInfo.xml contains invalid text; the comic can still be imported.',
      );
    }
  }

  image.Image? _decodeCover(Uint8List bytes) {
    final format = _imageFormat(bytes);
    if (format == null) return null;
    switch (format) {
      case 'jpeg':
        return image.decodeJpg(bytes, maxPixels: maximumCoverPixels);
      case 'png':
        return image.PngDecoder(maxPixels: maximumCoverPixels).decode(bytes);
      case 'gif':
        final decoder = image.GifDecoder()..maxPixels = maximumCoverPixels;
        return decoder.decode(bytes, frame: 0);
      case 'webp':
        final dimensions = _webpDimensions(bytes);
        if (dimensions == null ||
            dimensions.$1 * dimensions.$2 > maximumCoverPixels) {
          return null;
        }
        final decoder = image.WebPDecoder()..maxPixels = maximumCoverPixels;
        return decoder.decode(bytes, frame: 0);
      case 'bmp':
        return image.BmpDecoder(maxPixels: maximumCoverPixels).decode(bytes);
    }
    return null;
  }

  (int, int)? _webpDimensions(Uint8List bytes) {
    var offset = 12;
    while (offset + 8 <= bytes.length) {
      final chunkType = ascii.decode(
        bytes.sublist(offset, offset + 4),
        allowInvalid: true,
      );
      final chunkSize =
          bytes[offset + 4] |
          (bytes[offset + 5] << 8) |
          (bytes[offset + 6] << 16) |
          (bytes[offset + 7] << 24);
      final dataStart = offset + 8;
      if (chunkSize < 0 || dataStart + chunkSize > bytes.length) return null;

      if (chunkType == 'VP8X' && chunkSize >= 10) {
        final width =
            1 +
            bytes[dataStart + 4] +
            (bytes[dataStart + 5] << 8) +
            (bytes[dataStart + 6] << 16);
        final height =
            1 +
            bytes[dataStart + 7] +
            (bytes[dataStart + 8] << 8) +
            (bytes[dataStart + 9] << 16);
        return (width, height);
      }

      if (chunkType == 'VP8 ' && chunkSize >= 10) {
        final frameStart = dataStart + 3;
        if (bytes[frameStart] != 0x9d ||
            bytes[frameStart + 1] != 0x01 ||
            bytes[frameStart + 2] != 0x2a) {
          return null;
        }
        final width =
            (bytes[frameStart + 3] | (bytes[frameStart + 4] << 8)) & 0x3fff;
        final height =
            (bytes[frameStart + 5] | (bytes[frameStart + 6] << 8)) & 0x3fff;
        return (width, height);
      }

      if (chunkType == 'VP8L' && chunkSize >= 5 && bytes[dataStart] == 0x2f) {
        final width =
            1 + bytes[dataStart + 1] + ((bytes[dataStart + 2] & 0x3f) << 8);
        final height =
            1 +
            ((bytes[dataStart + 2] >> 6) |
                (bytes[dataStart + 3] << 2) |
                ((bytes[dataStart + 4] & 0x0f) << 10));
        return (width, height);
      }

      offset = dataStart + chunkSize + (chunkSize.isOdd ? 1 : 0);
    }
    return null;
  }

  bool _hasValidPageOrder(ComicInfoMetadata metadata, int imageCount) {
    final indexes = metadata.pages.map((page) => page.imageIndex).toSet();
    return metadata.pages.isNotEmpty &&
        indexes.length == metadata.pages.length &&
        metadata.pages.length == imageCount &&
        metadata.pages.every((page) => page.imageIndex < imageCount);
  }

  List<_OrderedArchivePage> _resolvePageOrder(
    List<ArchiveFile> archiveImages,
    ComicInfoMetadata? metadata,
  ) {
    if (metadata == null || metadata.pages.isEmpty) {
      return _naturalPageOrder(archiveImages);
    }

    if (!_hasValidPageOrder(metadata, archiveImages.length)) {
      return _naturalPageOrder(archiveImages);
    }

    final ordered = <_OrderedArchivePage>[];
    for (final page in metadata.pages) {
      final entry = archiveImages[page.imageIndex];
      ordered.add(_OrderedArchivePage(entry: entry, pageInfo: page));
    }
    if (ordered.isEmpty) return _naturalPageOrder(archiveImages);
    return ordered;
  }

  List<_OrderedArchivePage> _naturalPageOrder(List<ArchiveFile> entries) {
    final sorted = entries.toList()..sort(_compareArchiveNames);
    return sorted
        .map((entry) => _OrderedArchivePage(entry: entry))
        .toList(growable: false);
  }

  _OrderedArchivePage _selectCover(List<_OrderedArchivePage> pages) {
    for (final page in pages) {
      if (page.pageInfo?.type?.toLowerCase() == 'frontcover') return page;
    }
    for (final page in pages) {
      if (page.pageInfo?.type?.toLowerCase() != 'delete') return page;
    }
    return pages.first;
  }

  int _compareArchiveNames(ArchiveFile a, ArchiveFile b) {
    return _naturalCompare(a.name.toLowerCase(), b.name.toLowerCase());
  }

  int _naturalCompare(String left, String right) {
    final leftParts = RegExp(r'\d+|\D+').allMatches(left).toList();
    final rightParts = RegExp(r'\d+|\D+').allMatches(right).toList();
    final length = leftParts.length < rightParts.length
        ? leftParts.length
        : rightParts.length;
    for (var index = 0; index < length; index++) {
      final a = leftParts[index].group(0)!;
      final b = rightParts[index].group(0)!;
      final aNumber = int.tryParse(a);
      final bNumber = int.tryParse(b);
      final comparison = aNumber != null && bNumber != null
          ? aNumber.compareTo(bNumber)
          : a.compareTo(b);
      if (comparison != 0) return comparison;
    }
    return leftParts.length.compareTo(rightParts.length);
  }
}

class _OrderedArchivePage {
  const _OrderedArchivePage({required this.entry, this.pageInfo});

  final ArchiveFile entry;
  final ComicInfoPage? pageInfo;
}
