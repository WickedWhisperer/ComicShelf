// Versioned event envelope shared by the local outbox and cloud transport.
import 'dart:convert';
import 'dart:math';

class SyncIdGenerator {
  static final RegExp _uuidV4Pattern = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}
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

    if (!SyncIdGenerator.isUuidV4(eventId) ||
        !SyncIdGenerator.isUuidV4(deviceId) ||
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
,
    caseSensitive: false,
  );

  static bool isUuidV4(String value) => _uuidV4Pattern.hasMatch(value);

  static String newUuidV4() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final value = bytes
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
    return '${value.substring(0, 8)}-${value.substring(8, 12)}-'
        '${value.substring(12, 16)}-${value.substring(16, 20)}-'
        '${value.substring(20)}';
  }
}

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
