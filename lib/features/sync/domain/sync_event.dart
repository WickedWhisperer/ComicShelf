// Versioned event envelope shared by the local outbox and cloud transport.
import 'dart:convert';

enum SyncOperation {
  upsert,
  delete;

  static SyncOperation fromJsonValue(Object? value) {
    return switch (value) {
      'upsert' => SyncOperation.upsert,
      'delete' => SyncOperation.delete,
      _ => throw FormatException('Unsupported sync operation: $value'),
    };
  }
}

class SyncEvent {
  const SyncEvent({
    required this.eventId,
    required this.deviceId,
    required this.entityType,
    required this.entityId,
    required this.operation,
    required this.payload,
    required this.createdAt,
    required this.schemaVersion,
  });

  final String eventId;
  final String deviceId;
  final String entityType;
  final String entityId;
  final SyncOperation operation;
  final Map<String, Object?> payload;
  final DateTime createdAt;
  final int schemaVersion;

  Map<String, Object?> toJson() => {
    'eventId': eventId,
    'deviceId': deviceId,
    'entityType': entityType,
    'entityId': entityId,
    'operation': operation.name,
    'payload': payload,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'schemaVersion': schemaVersion,
  };

  String encode() => jsonEncode(toJson());

  factory SyncEvent.fromJson(Map<String, Object?> json) {
    final payload = json['payload'];
    final createdAt = DateTime.tryParse(json['createdAt']?.toString() ?? '');
    final schemaVersion = json['schemaVersion'];
    final eventId = json['eventId']?.toString().trim() ?? '';
    final deviceId = json['deviceId']?.toString().trim() ?? '';
    final entityType = json['entityType']?.toString().trim() ?? '';
    final entityId = json['entityId']?.toString().trim() ?? '';

    if (eventId.isEmpty ||
        deviceId.isEmpty ||
        entityType.isEmpty ||
        entityId.isEmpty ||
        payload is! Map ||
        createdAt == null ||
        schemaVersion is! int ||
        schemaVersion < 1) {
      throw const FormatException('Invalid sync event payload.');
    }

    return SyncEvent(
      eventId: eventId,
      deviceId: deviceId,
      entityType: entityType,
      entityId: entityId,
      operation: SyncOperation.fromJsonValue(json['operation']),
      payload: Map<String, Object?>.from(payload),
      createdAt: createdAt.toUtc(),
      schemaVersion: schemaVersion,
    );
  }

  factory SyncEvent.decode(String source) {
    final decoded = jsonDecode(source);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('A sync event must be a JSON object.');
    }
    return SyncEvent.fromJson(Map<String, Object?>.from(decoded));
  }
}

class SyncOutboxItem {
  const SyncOutboxItem({
    required this.event,
    required this.attemptCount,
    required this.nextAttemptAt,
  });

  final SyncEvent event;
  final int attemptCount;
  final DateTime nextAttemptAt;
}

class SyncCheckpoint {
  const SyncCheckpoint({
    required this.userId,
    required this.deviceId,
    required this.lastPulledCursor,
    this.lastSuccessAt,
  });

  final String userId;
  final String deviceId;
  final int lastPulledCursor;
  final DateTime? lastSuccessAt;
}
