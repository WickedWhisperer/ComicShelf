import 'package:comic_shelf/features/sync/domain/sync_conflict_resolver.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const resolver = SyncConflictResolver();
  final earlier = DateTime.utc(2026, 12, 12, 10);
  final later = DateTime.utc(2026, 12, 12, 11);

  group('issue read state', () {
    test('manual state outranks newer automatic page progress', () {
      final manual = ReadStateMutation(
        status: SyncedReadStatus.read,
        isManual: true,
        occurredAt: earlier,
        deviceId: 'device-a',
        eventId: 'event-a',
      );
      final automatic = ReadStateMutation(
        status: SyncedReadStatus.inProgress,
        isManual: false,
        occurredAt: later,
        deviceId: 'device-b',
        eventId: 'event-b',
      );

      expect(
        resolver.resolveReadState(manual, automatic).status,
        SyncedReadStatus.read,
      );
    });

    test('a later manual Mark Unread can reverse an earlier Mark Read', () {
      final read = ReadStateMutation(
        status: SyncedReadStatus.read,
        isManual: true,
        occurredAt: earlier,
        deviceId: 'device-a',
        eventId: 'event-a',
      );
      final unread = ReadStateMutation(
        status: SyncedReadStatus.unread,
        isManual: true,
        occurredAt: later,
        deviceId: 'device-b',
        eventId: 'event-b',
      );

      expect(
        resolver.resolveReadState(read, unread).status,
        SyncedReadStatus.unread,
      );
    });
  });

  test('page position uses timestamp then stable device/event tie-breaks', () {
    final local = PagePositionMutation(
      pageIndex: 12,
      occurredAt: earlier,
      deviceId: 'device-z',
      eventId: 'event-z',
    );
    final remote = PagePositionMutation(
      pageIndex: 7,
      occurredAt: earlier,
      deviceId: 'device-a',
      eventId: 'event-a',
    );

    expect(resolver.resolvePagePosition(local, remote).pageIndex, 12);
  });

  test(
    'concurrent note edits preserve the losing value as a conflict copy',
    () {
      final local = FieldValueMutation<String>(
        baseValue: 'Original note',
        value: 'Local edit',
        occurredAt: later,
        deviceId: 'device-a',
        eventId: 'event-a',
      );
      final remote = FieldValueMutation<String>(
        baseValue: 'Original note',
        value: 'Remote edit',
        occurredAt: earlier,
        deviceId: 'device-b',
        eventId: 'event-b',
      );

      final result = resolver.resolveField(local, remote);
      expect(result.value, 'Local edit');
      expect(result.conflictCopy, 'Remote edit');
      expect(result.hasConflict, isTrue);
    },
  );

  test('same field value does not create a conflict copy', () {
    final local = FieldValueMutation<String>(
      baseValue: 'Before',
      value: 'After',
      occurredAt: later,
      deviceId: 'device-a',
      eventId: 'event-a',
    );
    final remote = FieldValueMutation<String>(
      baseValue: 'Before',
      value: 'After',
      occurredAt: earlier,
      deviceId: 'device-b',
      eventId: 'event-b',
    );

    final result = resolver.resolveField(local, remote);
    expect(result.value, 'After');
    expect(result.hasConflict, isFalse);
  });
}
