import 'dart:async';

import 'package:comic_shelf/features/reader/data/reader_progress_write_queue.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('writes progress snapshots in enqueue order', () async {
    final queue = ReaderProgressWriteQueue();
    final firstWriteStarted = Completer<void>();
    final releaseFirstWrite = Completer<void>();
    final events = <String>[];

    final first = queue.enqueue(() async {
      events.add('first-start');
      firstWriteStarted.complete();
      await releaseFirstWrite.future;
      events.add('first-end');
    });
    final second = queue.enqueue(() async {
      events.add('second');
    });

    await firstWriteStarted.future;
    expect(events, ['first-start']);

    releaseFirstWrite.complete();
    await Future.wait([first, second]);

    expect(events, ['first-start', 'first-end', 'second']);
  });

  test('a failed write does not block later progress writes', () async {
    final queue = ReaderProgressWriteQueue();
    final events = <String>[];

    final failed = queue.enqueue(() async {
      events.add('failed');
      throw StateError('database unavailable');
    });
    final next = queue.enqueue(() async {
      events.add('next');
    });

    await expectLater(failed, throwsStateError);
    await next;

    expect(events, ['failed', 'next']);
    await queue.flush();
  });
}
