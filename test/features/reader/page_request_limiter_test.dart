import 'dart:async';

import 'package:comic_shelf/features/reader/data/page_request_limiter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'limits concurrent page work and releases queued requests in order',
    () async {
      final limiter = PageRequestLimiter(maxConcurrentRequests: 2);
      final release = Completer<void>();
      final started = <int>[];
      var active = 0;
      var peakActive = 0;

      Future<int> run(int id) => limiter.run(() async {
        started.add(id);
        active++;
        if (active > peakActive) peakActive = active;
        await release.future;
        active--;
        return id;
      });

      final requests = [run(1), run(2), run(3), run(4)];
      await Future<void>.delayed(Duration.zero);

      expect(started, [1, 2]);
      expect(limiter.activeRequests, 2);
      expect(limiter.queuedRequests, 2);
      expect(peakActive, 2);

      release.complete();
      expect(await Future.wait(requests), [1, 2, 3, 4]);
      expect(started, [1, 2, 3, 4]);
      expect(active, 0);
      expect(limiter.activeRequests, 0);
    },
  );

  test('releases a slot when a page request throws', () async {
    final limiter = PageRequestLimiter(maxConcurrentRequests: 1);

    await expectLater(
      limiter.run<void>(() async => throw StateError('decode failed')),
      throwsStateError,
    );

    expect(await limiter.run(() async => 42), 42);
    expect(limiter.activeRequests, 0);
  });
}
