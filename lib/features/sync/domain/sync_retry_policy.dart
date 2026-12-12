// Retry scheduling is deterministic when the caller supplies its jitter sample.
// Production workers should sample jitter independently for each retry.
class SyncRetryPolicy {
  const SyncRetryPolicy({
    this.baseDelay = const Duration(seconds: 5),
    this.maxDelay = const Duration(hours: 1),
    this.jitterRatio = 0.2,
  });

  final Duration baseDelay;
  final Duration maxDelay;
  final double jitterRatio;

  Duration delayForAttempt(
    int attempt, {
    required double jitterSample,
  }) {
    if (attempt < 1) {
      throw ArgumentError.value(attempt, 'attempt', 'Must be at least 1.');
    }
    if (jitterSample < 0 || jitterSample > 1) {
      throw ArgumentError.value(
        jitterSample,
        'jitterSample',
        'Must be between 0 and 1.',
      );
    }

    var delay = baseDelay;
    for (var index = 1; index < attempt && delay < maxDelay; index++) {
      final doubled = Duration(microseconds: delay.inMicroseconds * 2);
      delay = doubled > maxDelay ? maxDelay : doubled;
    }

    final jitterFactor =
        (1 - jitterRatio) + (2 * jitterRatio * jitterSample);
    final jitteredMicros = (delay.inMicroseconds * jitterFactor).round();
    return Duration(
      microseconds: jitteredMicros.clamp(1, maxDelay.inMicroseconds).toInt(),
    );
  }

  DateTime retryAt(
    DateTime failedAt,
    int attempt, {
    required double jitterSample,
  }) {
    return failedAt.toUtc().add(
      delayForAttempt(attempt, jitterSample: jitterSample),
    );
  }
}
