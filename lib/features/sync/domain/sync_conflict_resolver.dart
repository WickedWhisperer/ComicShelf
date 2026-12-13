enum SyncedReadStatus { unread, inProgress, read }

class ReadStateMutation {
  const ReadStateMutation({
    required this.status,
    required this.isManual,
    required this.occurredAt,
    required this.deviceId,
    required this.eventId,
  });

  final SyncedReadStatus status;
  final bool isManual;
  final DateTime occurredAt;
  final String deviceId;
  final String eventId;
}

class PagePositionMutation {
  const PagePositionMutation({
    required this.pageIndex,
    required this.occurredAt,
    required this.deviceId,
    required this.eventId,
  });

  final int pageIndex;
  final DateTime occurredAt;
  final String deviceId;
  final String eventId;
}

class FieldValueMutation<T> {
  const FieldValueMutation({
    required this.baseValue,
    required this.value,
    required this.occurredAt,
    required this.deviceId,
    required this.eventId,
  });

  final T baseValue;
  final T value;
  final DateTime occurredAt;
  final String deviceId;
  final String eventId;
}

class FieldMergeResult<T> {
  const FieldMergeResult({
    required this.value,
    this.conflictCopy,
    this.conflictDetected = false,
  });

  final T value;
  final T? conflictCopy;
  final bool conflictDetected;

  bool get hasConflict => conflictDetected;
}

class SyncConflictResolver {
  const SyncConflictResolver();

  ReadStateMutation resolveReadState(
    ReadStateMutation local,
    ReadStateMutation remote,
  ) {
    if (local.isManual != remote.isManual) {
      return local.isManual ? local : remote;
    }
    return _isLater(
          local.occurredAt,
          local.deviceId,
          local.eventId,
          remote.occurredAt,
          remote.deviceId,
          remote.eventId,
        )
        ? local
        : remote;
  }

  PagePositionMutation resolvePagePosition(
    PagePositionMutation local,
    PagePositionMutation remote,
  ) {
    return _isLater(
          local.occurredAt,
          local.deviceId,
          local.eventId,
          remote.occurredAt,
          remote.deviceId,
          remote.eventId,
        )
        ? local
        : remote;
  }

  FieldMergeResult<T> resolveField<T>(
    FieldValueMutation<T> local,
    FieldValueMutation<T> remote,
  ) {
    if (local.value == remote.value) {
      return FieldMergeResult(
        value:
            _isLater(
              local.occurredAt,
              local.deviceId,
              local.eventId,
              remote.occurredAt,
              remote.deviceId,
              remote.eventId,
            )
            ? local.value
            : remote.value,
      );
    }

    final localWins = _isLater(
      local.occurredAt,
      local.deviceId,
      local.eventId,
      remote.occurredAt,
      remote.deviceId,
      remote.eventId,
    );
    final winner = localWins ? local : remote;
    final loser = localWins ? remote : local;
    final concurrent = local.baseValue == remote.baseValue;

    return FieldMergeResult(
      value: winner.value,
      conflictCopy: concurrent ? loser.value : null,
      conflictDetected: concurrent,
    );
  }

  bool _isLater(
    DateTime firstAt,
    String firstDevice,
    String firstEvent,
    DateTime secondAt,
    String secondDevice,
    String secondEvent,
  ) {
    final timeOrder = firstAt.compareTo(secondAt);
    if (timeOrder != 0) return timeOrder > 0;
    final deviceOrder = firstDevice.compareTo(secondDevice);
    if (deviceOrder != 0) return deviceOrder > 0;
    return firstEvent.compareTo(secondEvent) > 0;
  }
}
