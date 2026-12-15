import 'dart:typed_data';

enum ComicDocumentFormat { cbz }

enum PageDirection { leftToRight, rightToLeft }

enum PageFitMode { fitScreen, fitWidth, fitHeight, originalSize }

enum PageRequestPriority { preload, visible }

class PageRequestCancelledException implements Exception {
  const PageRequestCancelledException();

  @override
  String toString() => 'The page request is no longer needed.';
}

class ComicPageDescriptor {
  const ComicPageDescriptor({
    required this.pageIndex,
    required this.stableId,
    required this.archivePath,
    required this.uncompressedSize,
    required this.crc32,
    this.role,
    this.doublePage = false,
  });
  final int pageIndex;
  final String stableId;
  final String archivePath;
  final int uncompressedSize;
  final int crc32;
  final String? role;
  final bool doublePage;
}

abstract interface class ComicDocument {
  String get documentId;
  String get displayName;
  ComicDocumentFormat get format;
  int get pageCount;
  List<ComicPageDescriptor> get pages;
  Future<Uint8List> loadPageImage(
    int pageIndex, {
    required int targetWidth,
    required int targetHeight,
    PageRequestPriority priority = PageRequestPriority.preload,
  });
  void updatePageRequestWindow({
    required Set<int> visiblePageIndices,
    required Set<int> preloadPageIndices,
  });
  Future<void> close();
}

abstract interface class ComicDocumentRepository {
  Future<ComicDocument> open(String comicId);
  Future<void> relink(String comicId);
}
