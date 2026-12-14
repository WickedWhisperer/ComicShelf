import 'dart:async';
import 'dart:collection';

/// Limits simultaneous page decodes so rapid scrolling cannot start an
/// unbounded number of CPU- and memory-intensive archive/image operations.
class PageRequestLimiter {
  PageRequestLimiter({this.maxConcurrentRequests = 2})
    : assert(maxConcurrentRequests > 0);

  final int maxConcurrentRequests;
  final Queue<Completer<void>> _waiters = Queue<Completer<void>>();
  int _activeRequests = 0;

  int get activeRequests => _activeRequests;
  int get queuedRequests => _waiters.length;

  Future<T> run<T>(Future<T> Function() request) async {
    await _acquire();
    try {
      return await request();
    } finally {
      _release();
    }
  }

  Future<void> _acquire() async {
    if (_activeRequests < maxConcurrentRequests) {
      _activeRequests++;
      return;
    }

    final waiter = Completer<void>();
    _waiters.addLast(waiter);
    await waiter.future;
  }

  void _release() {
    if (_waiters.isEmpty) {
      _activeRequests--;
      return;
    }

    _waiters.removeFirst().complete();
  }
}
