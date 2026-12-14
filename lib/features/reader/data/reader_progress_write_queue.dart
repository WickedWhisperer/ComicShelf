/// Serializes reader progress persistence and keeps the queue usable after
/// an individual write fails.
class ReaderProgressWriteQueue {
  Future<void> _tail = Future<void>.value();

  Future<void> enqueue(Future<void> Function() write) {
    final result = _tail.then((_) => write());
    _tail = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace __) {},
    );
    return result;
  }

  Future<void> flush() => _tail;
}
