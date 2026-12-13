import 'dart:math';

import '../../library/data/comic_shelf_database.dart';
import '../domain/sync_event.dart';
import '../domain/sync_retry_policy.dart';
import 'supabase_sync_transport_client.dart';
import 'sync_account_link_service.dart';
import 'sync_database_extension.dart';
import 'sync_event_applier.dart';

class SyncCycleResult {
  const SyncCycleResult({
    required this.acknowledgedEvents,
    required this.insertedEvents,
    required this.appliedEvents,
    required this.nextCursor,
  });

  /// Number of local outbox events confirmed by a successful upload RPC.
  final int acknowledgedEvents;

  /// Number of events newly inserted by the server (replays are excluded).
  final int insertedEvents;

  final int appliedEvents;
  final int nextCursor;
}

/// Runs one bounded, foreground sync pass. The caller decides when to invoke
/// it (app resume, connectivity recovery or an explicit Sync Now action).
///
/// It intentionally does not create background scheduling or enable sync UI.
class SyncTransportCoordinator {
  SyncTransportCoordinator({
    required this.database,
    required this.transport,
    this.retryPolicy = const SyncRetryPolicy(),
    Random? random,
  }) : _random = random ?? Random.secure();

  final ComicShelfDatabase database;
  final SupabaseSyncTransportClient transport;
  final SyncRetryPolicy retryPolicy;
  final Random _random;
  bool _running = false;

  Future<SyncCycleResult> runOnce({
    required String userId,
    required String deviceId,
    required String deviceLabel,
    required String platform,
    int pullLimit = 50,
    DateTime? now,
  }) async {
    if (_running) {
      throw StateError('A sync cycle is already running.');
    }
    _running = true;
    try {
      SyncAccountLinkPolicy.requireTransportPermission(
        await database.getSyncAccountLinkChoice(userId),
      );
      final startedAt = (now ?? DateTime.now()).toUtc();
      await transport.registerDevice(
        userId: userId,
        deviceId: deviceId,
        label: deviceLabel,
        platform: platform,
      );

      final pending = await database.getPendingSyncEvents(
        limit: SupabaseSyncTransportClient.maxPushEvents,
        now: startedAt,
      );
      var insertedEvents = 0;
      if (pending.isNotEmpty) {
        try {
          insertedEvents = await transport.pushEvents(
            deviceId: deviceId,
            events: pending.map((item) => item.event).toList(growable: false),
          );
        } catch (error) {
          await _scheduleRetry(pending, startedAt, error);
          rethrow;
        }

        // A successful RPC confirms every submitted ID. The server either
        // inserted it or already had it under the idempotency constraint.
        await database.acknowledgeSyncEvents(
          pending.map((item) => item.event.eventId).toList(growable: false),
          acknowledgedAt: startedAt,
        );
      }

      final checkpoint = await database.getSyncCheckpoint(
        userId: userId,
        deviceId: deviceId,
      );
      final afterRevision = checkpoint?.lastPulledCursor ?? 0;
      final page = await transport.pullEvents(
        deviceId: deviceId,
        afterRevision: afterRevision,
        limit: pullLimit,
      );
      await database.applyRemoteSyncPageAndCheckpoint(
        userId: userId,
        deviceId: deviceId,
        afterRevision: afterRevision,
        page: page,
        appliedAt: startedAt,
      );

      return SyncCycleResult(
        acknowledgedEvents: pending.length,
        insertedEvents: insertedEvents,
        appliedEvents: page.events.length,
        nextCursor: page.nextCursor,
      );
    } finally {
      _running = false;
    }
  }

  Future<void> _scheduleRetry(
    List<SyncOutboxItem> pending,
    DateTime failedAt,
    Object error,
  ) async {
    final code = error is SyncTransportException
        ? error.code
        : 'sync_transport_error';
    for (final item in pending) {
      final attempt = item.attemptCount + 1;
      await database.recordSyncFailure(
        eventId: item.event.eventId,
        nextAttempt: attempt,
        retryAt: retryPolicy.retryAt(
          failedAt,
          attempt,
          jitterSample: _random.nextDouble(),
        ),
        failureCode: code,
      );
    }
  }
}
