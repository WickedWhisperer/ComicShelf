import 'package:comic_shelf/features/sync/domain/sync_event.dart';
import 'package:comic_shelf/features/sync/domain/sync_payload_codec.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const registry = SyncPayloadCodecRegistry();

  final payloads = <SyncEntityPayload>[
    const LibraryCategoryPayload(
      name: 'Reading',
      position: 2,
      isHidden: false,
      createdAt: 1797000000000,
    ),
    const LibrarySeriesPayload(
      seriesId: 'series-1',
      categoryId: null,
      addedAt: 1797000000001,
      sortOrder: 4,
      pinned: true,
    ),
    const LibraryIssuePayload(
      issueId: 'issue-1',
      addedAt: 1797000000002,
      personalTags: 'favourite,first-printing',
    ),
    const UserSeriesStatePayload(
      readingStatus: 'reading',
      startedAt: 1797000000003,
      completedAt: null,
      rating: 8.5,
      notes: 'Read with the event order.',
      updatedAt: 1797000000004,
    ),
    const UserIssueStatePayload(
      readStatus: 'inProgress',
      currentPage: 12,
      progress: 0.4,
      readAt: null,
      rating: 9,
      notes: null,
      ownershipStatus: 'owned',
      ownedFormat: 'physicalSingleIssue',
      condition: 'Near Mint',
      grade: null,
      purchasePriceMinor: 499,
      purchaseCurrency: 'USD',
      purchaseStore: 'Local shop',
      purchaseDate: '2026-12-10',
      updatedAt: 1797000000005,
      readStateIsManual: false,
    ),
    const ReadSessionPayload(
      issueId: 'issue-1',
      startedAt: 1797000000006,
      endedAt: 1797000001006,
      startPage: 0,
      endPage: 12,
      durationSeconds: 60,
    ),
    const ReadingListPayload(
      title: 'Event reading order',
      description: null,
      listType: 'event',
      storyArcId: 'arc-1',
      createdAt: 1797000000007,
      updatedAt: 1797000000008,
    ),
    const ReadingListItemPayload(
      readingListId: 'list-1',
      issueId: 'issue-1',
      seriesId: 'series-1',
      seriesTitleSnapshot: 'Example Series',
      displayNumberSnapshot: '1A',
      issueTitleSnapshot: 'First issue',
      role: 'main',
      isOptional: false,
      sequenceIndex: 0,
      notes: null,
    ),
    const ReadingListRevisionPayload(
      revision: 3,
      items: [
        ReadingListRevisionItemPayload(
          id: 'entry-1',
          issueId: 'issue-1',
          seriesId: 'series-1',
          seriesTitleSnapshot: 'Example Series',
          displayNumberSnapshot: '1',
          issueTitleSnapshot: null,
          role: 'main',
          isOptional: false,
          sequenceIndex: 0,
          notes: null,
        ),
      ],
    ),
    ComicBookmarkPayload(
      contentSha256: List.filled(64, 'a').join(),
      pageIndex: 12,
      label: 'First appearance',
      createdAt: 1797000000009,
    ),
  ];

  SyncEvent eventFor(
    String entityType,
    Map<String, Object?> payload, {
    SyncOperation operation = SyncOperation.upsert,
    int schemaVersion = 1,
  }) {
    return SyncEvent(
      eventId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
      deviceId: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
      entityType: entityType,
      entityId: 'entity-1',
      operation: operation,
      payload: payload,
      createdAt: DateTime.utc(2026, 12, 12),
      schemaVersion: schemaVersion,
    );
  }

  test('round-trips every supported entity through its typed codec', () {
    for (final payload in payloads) {
      final encoded = registry.encode(payload);
      final decoded = registry.decodeEvent(
        eventFor(payload.entityType, encoded),
      );

      expect(decoded.entityType, payload.entityType);
      expect(decoded.toJson(), payload.toJson());
    }
  });

  test('version 2 state payloads preserve allowlisted field base values', () {
    const seriesState = UserSeriesStatePayload(
      readingStatus: 'reading',
      startedAt: null,
      completedAt: null,
      rating: null,
      notes: 'Remote note',
      updatedAt: 1797000000004,
      baseValues: {'notes': 'Original note'},
    );
    const issueState = UserIssueStatePayload(
      readStatus: 'unread',
      currentPage: 0,
      progress: 0,
      readAt: null,
      rating: null,
      notes: null,
      ownershipStatus: 'owned',
      ownedFormat: null,
      condition: null,
      grade: null,
      purchasePriceMinor: null,
      purchaseCurrency: null,
      purchaseStore: null,
      purchaseDate: null,
      updatedAt: 1797000000005,
      readStateIsManual: false,
      baseValues: {
        'notes': 'Old note',
        'condition': null,
        'grade': '8.0',
        'purchaseStore': 'Old store',
      },
    );

    for (final payload in [seriesState, issueState]) {
      final encoded = registry.encode(payload, schemaVersion: 2);
      final decoded = registry.decodeEvent(
        eventFor(payload.entityType, encoded, schemaVersion: 2),
      );
      expect(decoded.toJson()['baseValues'], payload.toJson()['baseValues']);
    }
  });

  test('version 2 requires base values and rejects unknown text fields', () {
    final issueState = payloads[4] as UserIssueStatePayload;
    final withoutBaseValues = issueState.toJson()..remove('baseValues');
    final invalidBaseValues = issueState.toJson()
      ..['baseValues'] = {'sourceToken': 'must not sync'};

    expect(
      () => registry.decodeEvent(
        eventFor('user_issue_state', withoutBaseValues, schemaVersion: 2),
      ),
      throwsFormatException,
    );
    expect(
      () => registry.decodeEvent(
        eventFor('user_issue_state', invalidBaseValues, schemaVersion: 2),
      ),
      throwsFormatException,
    );
  });

  test('rejects malformed reading-list revision snapshots', () {
    final valid = (payloads.whereType<ReadingListRevisionPayload>().single)
        .toJson();
    final duplicateIds = {
      'revision': 4,
      'items': [
        {...(valid['items'] as List).first as Map, 'id': 'same'},
        {
          ...(valid['items'] as List).first as Map,
          'id': 'same',
          'sequenceIndex': 1,
        },
      ],
    };
    final nonContiguous = {
      'revision': 4,
      'items': [
        {...(valid['items'] as List).first as Map, 'sequenceIndex': 2},
      ],
    };
    final tooMany = {
      'revision': 4,
      'items': List.filled(501, (valid['items'] as List).first),
    };

    expect(
      () =>
          registry.decodeEvent(eventFor('reading_list_revision', duplicateIds)),
      throwsFormatException,
    );
    expect(
      () => registry.decodeEvent(
        eventFor('reading_list_revision', nonContiguous),
      ),
      throwsFormatException,
    );
    expect(
      () => registry.decodeEvent(eventFor('reading_list_revision', tooMany)),
      throwsFormatException,
    );
  });

  test('bounds encoded reading-list revision payload size', () {
    final item = {
      'id': 'entry',
      'issueId': null,
      'seriesId': null,
      'seriesTitleSnapshot': 'Series',
      'displayNumberSnapshot': '1',
      'issueTitleSnapshot': null,
      'role': 'main',
      'isOptional': false,
      'sequenceIndex': 0,
      'notes': List.filled(10000, 'x').join(),
    };
    final oversized = {
      'revision': 1,
      'items': List.generate(
        30,
        (index) => {...item, 'id': 'entry-$index', 'sequenceIndex': index},
      ),
    };

    expect(
      () => registry.decodeEvent(eventFor('reading_list_revision', oversized)),
      throwsFormatException,
    );
  });

  test('reading-list revision snapshots cannot be deleted', () {
    expect(
      () => registry.decodeEvent(
        eventFor(
          'reading_list_revision',
          const {},
          operation: SyncOperation.delete,
        ),
      ),
      throwsFormatException,
    );
  });

  test('delete events have an empty payload and retain their entity type', () {
    final decoded = registry.decodeEvent(
      eventFor('library_category', const {}, operation: SyncOperation.delete),
    );

    expect(decoded, isA<SyncDeletePayload>());
    expect(decoded.entityType, 'library_category');
    expect(decoded.toJson(), isEmpty);
  });

  test('rejects extra and missing payload fields', () {
    final category = payloads.first as LibraryCategoryPayload;
    final extraField = category.toJson()..['localPath'] = '/private/file.cbz';
    final missingField = category.toJson()..remove('createdAt');

    expect(
      () => registry.decodeEvent(eventFor('library_category', extraField)),
      throwsFormatException,
    );
    expect(
      () => registry.decodeEvent(eventFor('library_category', missingField)),
      throwsFormatException,
    );
  });

  test('rejects unsupported entity types and schema versions', () {
    expect(
      () => registry.decodeEvent(eventFor('source_credentials', const {})),
      throwsFormatException,
    );
    expect(
      () => registry.decodeEvent(
        eventFor('library_category', payloads.first.toJson(), schemaVersion: 2),
      ),
      throwsFormatException,
    );
  });

  test('rejects non-empty delete payloads', () {
    expect(
      () => registry.decodeEvent(
        eventFor('library_category', const {
          'unexpected': true,
        }, operation: SyncOperation.delete),
      ),
      throwsFormatException,
    );
  });

  test('rejects invalid enum values and out-of-range tracking values', () {
    final issueState = payloads[4] as UserIssueStatePayload;
    final invalidStatus = issueState.toJson()..['readStatus'] = 'finished';
    final invalidProgress = issueState.toJson()..['progress'] = 1.5;
    final invalidRating = issueState.toJson()..['rating'] = 11;

    expect(
      () => registry.decodeEvent(eventFor('user_issue_state', invalidStatus)),
      throwsFormatException,
    );
    expect(
      () => registry.decodeEvent(eventFor('user_issue_state', invalidProgress)),
      throwsFormatException,
    );
    expect(
      () => registry.decodeEvent(eventFor('user_issue_state', invalidRating)),
      throwsFormatException,
    );
  });

  test('bookmark payloads use content fingerprints instead of local paths', () {
    final bookmark = payloads.last as ComicBookmarkPayload;
    final encoded = registry.encode(bookmark);

    expect(encoded, contains('contentSha256'));
    expect(encoded.containsKey('comicId'), isFalse);
    expect(encoded.containsKey('path'), isFalse);
    expect(
      () => registry.decodeEvent(
        eventFor('comic_bookmark', {
          ...encoded,
          'contentSha256': 'not-a-sha256',
        }),
      ),
      throwsFormatException,
    );
  });

  test('encoding validates constructor values before returning JSON', () {
    const invalid = UserIssueStatePayload(
      readStatus: 'read',
      currentPage: 0,
      progress: 2,
      readAt: null,
      rating: null,
      notes: null,
      ownershipStatus: 'owned',
      ownedFormat: null,
      condition: null,
      grade: null,
      purchasePriceMinor: null,
      purchaseCurrency: null,
      purchaseStore: null,
      purchaseDate: null,
      updatedAt: 1797000000010,
      readStateIsManual: true,
    );

    expect(() => registry.encode(invalid), throwsFormatException);
  });
}
