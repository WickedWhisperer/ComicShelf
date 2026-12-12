import 'comic_info_metadata.dart';

class ComicPageIndexEntry {
  const ComicPageIndexEntry({
    required this.index,
    required this.archivePath,
    required this.uncompressedSize,
    required this.compressedSize,
    required this.crc32,
    required this.stableKey,
    this.role,
    this.doublePage = false,
  });

  final int index;
  final String archivePath;
  final int uncompressedSize;
  final int compressedSize;
  final int crc32;
  final String stableKey;
  final String? role;
  final bool doublePage;
}

class ComicImportCandidate {
  const ComicImportCandidate({
    required this.id,
    required this.sourceUri,
    required this.fileName,
    required this.fileSize,
    required this.importedAt,
    required this.sha256,
    required this.pages,
    required this.coverPath,
    this.metadata,
    this.warning,
    this.duplicate = false,
  });

  final String id;
  final String sourceUri;
  final String fileName;
  final int fileSize;
  final DateTime importedAt;
  final String sha256;
  final List<ComicPageIndexEntry> pages;
  final String coverPath;
  final ComicInfoMetadata? metadata;
  final String? warning;
  final bool duplicate;

  String get displayTitle {
    final series = metadata?.series;
    if (series != null) {
      final number = metadata?.issueNumber;
      return number == null ? series : '$series #$number';
    }
    return metadata?.title ?? fileName;
  }
}

class ComicImportFailure {
  const ComicImportFailure({required this.fileName, required this.message});

  final String fileName;
  final String message;
}

class ComicImportScanResult {
  const ComicImportScanResult({
    required this.candidates,
    required this.failures,
    this.cancelled = false,
  });

  final List<ComicImportCandidate> candidates;
  final List<ComicImportFailure> failures;
  final bool cancelled;
}
