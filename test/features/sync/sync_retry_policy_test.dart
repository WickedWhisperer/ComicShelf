import 'package:comic_shelf/features/sync/domain/sync_retry_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const policy = SyncRetryPolicy();

  test('exponential delay grows and remains capped', () {
    final first = policy.delayForAttempt(1, jitterSample: 0.5);
    final second = policy.delayForAttempt(2, jitterSample: 0.5);
    final third = policy.delayForAttempt(3, jitterSample: 0.5);
    final capped = policy.delayForAttempt(20, jitterSample: 0.5);

    expect(first, const Duration(seconds: 5));
    expect(second, const Duration(seconds: 10));
    expect(third, const Duration(seconds: 20));
    expect(capped, const Duration(hours: 1));
  });

  test('jitter remains within the configured twenty percent range', () {
    final minimum = policy.delayForAttempt(2, jitterSample: 0);
    final maximum = policy.delayForAttempt(2, jitterSample: 1);

    expect(minimum, const Duration(seconds: 8));
    expect(maximum, const Duration(seconds: 12));
  });

  test('rejects invalid attempts and jitter samples', () {
    expect(
      () => policy.delayForAttempt(0, jitterSample: 0.5),
      throwsArgumentError,
    );
    expect(
      () => policy.delayForAttempt(1, jitterSample: 1.1),
      throwsArgumentError,
    );
  });

  test('retry timestamp is UTC and based on the failure time', () {
    final failedAt = DateTime(2026, 12, 12, 10);
    final retryAt = policy.retryAt(
      failedAt,
      1,
      jitterSample: 0.5,
    );

    expect(retryAt.isUtc, isTrue);
    expect(retryAt.difference(failedAt.toUtc()), const Duration(seconds: 5));
  });
}
