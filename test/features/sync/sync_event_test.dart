import 'package:comic_shelf/features/sync/domain/sync_event.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'encodes and decodes a versioned event without losing payload types',
    () {
      final event = SyncEvent(
        eventId: 'event-123',
        deviceId: 'device-456',
        entityType: 'bookmark',
        entityId: 'bookmark-789',
        operation: SyncOperation.upsert,
        payload: const {
          'pageIndex': 14,
          'label': 'Continue here',
          'isPinned': true,
        },
        createdAt: DateTime.utc(2026, 12, 12, 12),
        schemaVersion: 1,
      );

      final decoded = SyncEvent.decode(event.encode());
      expect(decoded.eventId, event.eventId);
      expect(decoded.deviceId, event.deviceId);
      expect(decoded.entityType, event.entityType);
      expect(decoded.operation, SyncOperation.upsert);
      expect(decoded.payload, event.payload);
      expect(decoded.createdAt, event.createdAt);
      expect(decoded.schemaVersion, 1);
    },
  );

  test('rejects malformed events and unsupported operations', () {
    expect(
      () => SyncEvent.fromJson(const {
        'eventId': '',
        'deviceId': 'device',
        'entityType': 'bookmark',
        'entityId': 'bookmark',
        'operation': 'upsert',
        'payload': {},
        'createdAt': '2026-12-12T00:00:00Z',
        'schemaVersion': 1,
      }),
      throwsFormatException,
    );

    expect(
      () => SyncEvent.fromJson(const {
        'eventId': 'event',
        'deviceId': 'device',
        'entityType': 'bookmark',
        'entityId': 'bookmark',
        'operation': 'replace_everything',
        'payload': {},
        'createdAt': '2026-12-12T00:00:00Z',
        'schemaVersion': 1,
      }),
      throwsFormatException,
    );
  });
}
