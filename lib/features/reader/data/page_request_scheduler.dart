import 'dart:async';

enum PageRequestPriority { preload, visible }

class PageRequestCancelledException implements Exception {
  const PageRequestCancelledException();

  @override
  String toString() => 'The queued page request is no longer needed.';
}

/// Schedules page work with visible pages ahead of speculative preloads.
class PageRequestScheduler {
  PageRequestScheduler({this.maxConcurrentRequests = 1})
    : assert(maxConcurrentRequests > 0);

  final int maxConcurrentRequests;
  final List<_QueuedPageRequest> _queue = [];
  int _activeRequests = 0;
  int _nextSequence = 0;
  bool _closed = false;

  int get activeRequests => _activeRequests;
  int get queuedRequests => _queue.length;

  Future<T> run<T>({
    required int pageIndex,
    required PageRequestPriority priority,
    required Future<T> Function() request,
  }) async {
    if (_closed) throw StateError('The page request scheduler is closed.');

    if (_activeRequests < maxConcurrentRequests && _queue.isEmpty) {
      _activeRequests++;
      return _runActive(request);
    }

    final queued = _QueuedPageRequest(
      pageIndex: pageIndex,
      priority: priority,
      sequence: _nextSequence++,
    );
    _queue.add(queued);
    _sortQueue();
    await queued.ready.future;
    return _runActive(request);
  }

  /// Retains only current/nearby work and promotes pages that are now visible.
  void updateWindow({
    required Set<int> visiblePageIndices,
    required Set<int> preloadPageIndices,
  }) {
    if (_closed) return;
    final cancelled = <_QueuedPageRequest>[];
    for (final request in _queue) {
      if (visiblePageIndices.contains(request.pageIndex)) {
        request.priority = PageRequestPriority.visible;
      } else if (preloadPageIndices.contains(request.pageIndex)) {
        request.priority = PageRequestPriority.preload;
      } else {
        cancelled.add(request);
      }
    }
    for (final request in cancelled) {
      _queue.remove(request);
      request.ready.completeError(const PageRequestCancelledException());
    }
    _sortQueue();
    _drain();
  }

  /// Cancels every request that has not started. Active decodes finish safely.
  void cancelQueuedRequests() {
    if (_closed) return;
    _closed = true;
    final cancelled = _queue.toList(growable: false);
    _queue.clear();
    for (final request in cancelled) {
      request.ready.completeError(const PageRequestCancelledException());
    }
  }

  Future<T> _runActive<T>(Future<T> Function() request) async {
    try {
      return await request();
    } finally {
      _activeRequests--;
      _drain();
    }
  }

  void _sortQueue() {
    _queue.sort((a, b) {
      final priority = b.priority.index.compareTo(a.priority.index);
      return priority != 0 ? priority : a.sequence.compareTo(b.sequence);
    });
  }

  void _drain() {
    if (_closed) return;
    _sortQueue();
    while (_activeRequests < maxConcurrentRequests && _queue.isNotEmpty) {
      final next = _queue.removeAt(0);
      _activeRequests++;
      next.ready.complete();
    }
  }
}

class _QueuedPageRequest {
  _QueuedPageRequest({
    required this.pageIndex,
    required this.priority,
    required this.sequence,
  });

  final int pageIndex;
  PageRequestPriority priority;
  final int sequence;
  final Completer<void> ready = Completer<void>();
}
