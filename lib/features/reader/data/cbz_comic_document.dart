import 'dart:developer' as developer;
import 'dart:io';
import 'dart:typed_data';

import '../domain/comic_document.dart';
import 'bounded_page_cache.dart';
import 'cbz_page_decode_worker.dart';
import 'page_request_scheduler.dart';

class CbzComicDocument implements ComicDocument {
  CbzComicDocument({
    required this.documentId,
    required this.displayName,
    required this.archivePath,
    required List<ComicPageDescriptor> pages,
    this.deleteArchiveOnClose = false,
    BoundedPageCache? cache,
    PageRequestScheduler? requestScheduler,
  }) : pages = List.unmodifiable(pages),
       _cache = cache ?? BoundedPageCache(),
       _requestScheduler = _createScheduler(requestScheduler);

  static PageRequestScheduler _createScheduler(
    PageRequestScheduler? scheduler,
  ) =>
      scheduler ?? PageRequestScheduler(maxConcurrentRequests: 1);

  static const int maximumPageBytes = 128 * 1024 * 1024;
  static const int maximumDecodedPixels = 40 * 1000 * 1000;
  @override
  final String documentId;
  @override
  final String displayName;
  final String archivePath;
  final bool deleteArchiveOnClose;
  final BoundedPageCache _cache;
  final PageRequestScheduler _requestScheduler;
  Set<int>? _retainedPageIndices;
  final Map<String, Future<Uint8List>> _inFlightRequests = {};
  Future<CbzPageDecodeWorker>? _workerFuture;
  @override
  final List<ComicPageDescriptor> pages;
  bool _closed = false;
  bool _firstPageReadyRecorded = false;

  @override
  ComicDocumentFormat get format => ComicDocumentFormat.cbz;
  @override
  int get pageCount => pages.length;

  @override
  Future<Uint8List> loadPageImage(
    int pageIndex, {
    required int targetWidth,
    required int targetHeight,
    PageRequestPriority priority = PageRequestPriority.preload,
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
    if (cached != null) {
      developer.Timeline.instantSync(
        'ComicShelf.reader.cache.hit',
        arguments: {'pageIndex': '$pageIndex'},
      );
      return cached;
    }
    developer.Timeline.instantSync(
      'ComicShelf.reader.cache.miss',
      arguments: {'pageIndex': '$pageIndex'},
    );

    final existingRequest = _inFlightRequests[key];
    if (existingRequest != null) {
      developer.Timeline.instantSync(
        'ComicShelf.reader.request.deduplicated',
        arguments: {'pageIndex': '$pageIndex'},
      );
      return existingRequest;
    }
    final retained = _retainedPageIndices;
    if (retained != null && !retained.contains(pageIndex)) {
      throw const PageRequestCancelledException();
    }

    final requestTask = developer.TimelineTask()
      ..start(
        'ComicShelf.reader.page_request',
        arguments: {
          'pageIndex': '$pageIndex',
          'priority': priority.name,
        },
      );
    final requestStarted = Stopwatch()..start();
    final request = _requestScheduler.run(
      pageIndex: pageIndex,
      priority: priority,
      request: () async {
        if (_closed) throw StateError('This comic document is closed.');
        final worker = await (_workerFuture ??= CbzPageDecodeWorker.open(
          archivePath: archivePath,
        ));
        if (_closed) {
          throw StateError(
            'The document closed while its archive worker opened.',
          );
        }
        final decoded = await worker.loadPage(
          entryName: page.archivePath,
          pageIndex: pageIndex,
          targetWidth: width,
          targetHeight: height,
          maximumPageBytes: maximumPageBytes,
          maximumDecodedPixels: maximumDecodedPixels,
        );
        if (_closed) {
          throw StateError('The document closed while a page was loading.');
        }
        final retained = _retainedPageIndices;
        if (retained != null && !retained.contains(pageIndex)) {
          throw const PageRequestCancelledException();
        }
        _cache.put(key, decoded);
        return decoded;
      },
    );
    _inFlightRequests[key] = request;
    try {
      final result = await request;
      if (!_firstPageReadyRecorded) {
        _firstPageReadyRecorded = true;
        developer.Timeline.instantSync(
          'ComicShelf.reader.first_page_ready',
          arguments: {
            'pageIndex': '$pageIndex',
            'elapsedMicros': '${requestStarted.elapsedMicroseconds}',
          },
        );
      }
      return result;
    } finally {
      requestTask.finish();
      if (identical(_inFlightRequests[key], request)) {
        _inFlightRequests.remove(key);
      }
    }
  }

  @override
  void updatePageRequestWindow({
    required Set<int> visiblePageIndices,
    required Set<int> preloadPageIndices,
  }) {
    if (_closed) return;
    _retainedPageIndices = {...visiblePageIndices, ...preloadPageIndices};
    _requestScheduler.updateWindow(
      visiblePageIndices: visiblePageIndices,
      preloadPageIndices: preloadPageIndices,
    );
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _requestScheduler.cancelQueuedRequests();
    final pendingRequests = _inFlightRequests.values.toList(growable: false);
    await Future.wait(
      pendingRequests.map((request) async {
        try {
          await request;
        } catch (_) {
          // Closing a document invalidates pending page requests.
        }
      }),
    );
    final workerFuture = _workerFuture;
    if (workerFuture != null) {
      try {
        await (await workerFuture).close();
      } catch (_) {
        // The archive worker may have failed during startup.
      }
    }
    _cache.clear();
    if (deleteArchiveOnClose) {
      final file = File(archivePath);
      if (await file.exists()) await file.delete();
    }
  }
}
