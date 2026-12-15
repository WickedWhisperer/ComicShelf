import 'dart:async';

import 'package:comic_shelf/features/reader/data/page_request_scheduler.dart';
import 'package:comic_shelf/features/reader/domain/comic_document.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('visible requests are promoted ahead of queued preloads', () async {
    final scheduler = PageRequestScheduler(maxConcurrentRequests: 1);
    final release = Completer<void>();
    final started = <int>[];

    final active = scheduler.run<int>(
      pageIndex: 0,
      priority: PageRequestPriority.visible,
      request: () async {
        started.add(0);
        await release.future;
        return 0;
      },
    );
    final preload = scheduler.run<int>(
      pageIndex: 1,
      priority: PageRequestPriority.preload,
      request: () async {
        started.add(1);
        return 1;
      },
    );
    final newlyVisible = scheduler.run<int>(
      pageIndex: 2,
      priority: PageRequestPriority.preload,
      request: () async {
        started.add(2);
        return 2;
      },
    );

    await Future<void>.delayed(Duration.zero);
    expect(started, [0]);
    scheduler.updateWindow(visiblePageIndices: {2}, preloadPageIndices: {1, 3});
    release.complete();

    expect(await Future.wait([active, newlyVisible, preload]), [0, 2, 1]);
    expect(started, [0, 2, 1]);
    expect(scheduler.activeRequests, 0);
    expect(scheduler.queuedRequests, 0);
  });

  test(
    'obsolete queued preloads are cancelled when the window moves',
    () async {
      final scheduler = PageRequestScheduler(maxConcurrentRequests: 1);
      final release = Completer<void>();
      final started = <int>[];

      final active = scheduler.run<int>(
        pageIndex: 0,
        priority: PageRequestPriority.visible,
        request: () async {
          started.add(0);
          await release.future;
          return 0;
        },
      );
      final obsolete = scheduler.run<int>(
        pageIndex: 1,
        priority: PageRequestPriority.preload,
        request: () async {
          started.add(1);
          return 1;
        },
      );
      final retained = scheduler.run<int>(
        pageIndex: 3,
        priority: PageRequestPriority.preload,
        request: () async {
          started.add(3);
          return 3;
        },
      );

      await Future<void>.delayed(Duration.zero);
      scheduler.updateWindow(
        visiblePageIndices: {3},
        preloadPageIndices: {2, 4},
      );
      await expectLater(
        obsolete,
        throwsA(isA<PageRequestCancelledException>()),
      );

      release.complete();
      expect(await Future.wait([active, retained]), [0, 3]);
      expect(started, [0, 3]);
    },
  );

  test('closing cancels queued work but lets active work finish', () async {
    final scheduler = PageRequestScheduler(maxConcurrentRequests: 1);
    final release = Completer<void>();
    var queuedStarted = false;

    final active = scheduler.run<int>(
      pageIndex: 0,
      priority: PageRequestPriority.visible,
      request: () async {
        await release.future;
        return 0;
      },
    );
    final queued = scheduler.run<int>(
      pageIndex: 1,
      priority: PageRequestPriority.preload,
      request: () async {
        queuedStarted = true;
        return 1;
      },
    );

    await Future<void>.delayed(Duration.zero);
    scheduler.cancelQueuedRequests();
    await expectLater(queued, throwsA(isA<PageRequestCancelledException>()));
    release.complete();
    expect(await active, 0);
    expect(queuedStarted, isFalse);
    await expectLater(
      scheduler.run<int>(
        pageIndex: 2,
        priority: PageRequestPriority.visible,
        request: () async => 2,
      ),
      throwsStateError,
    );
  });

  test('a failed request releases its slot for the next request', () async {
    final scheduler = PageRequestScheduler(maxConcurrentRequests: 1);
    await expectLater(
      scheduler.run<void>(
        pageIndex: 0,
        priority: PageRequestPriority.visible,
        request: () async => throw StateError('decode failed'),
      ),
      throwsStateError,
    );

    expect(
      await scheduler.run<int>(
        pageIndex: 1,
        priority: PageRequestPriority.visible,
        request: () async => 42,
      ),
      42,
    );
    expect(scheduler.activeRequests, 0);
  });
}

