import 'package:comic_shelf/features/catalogue/domain/catalogue_models.dart';
import 'package:comic_shelf/features/catalogue/domain/event_models.dart';
import 'package:comic_shelf/features/catalogue/domain/reading_order_models.dart';
import 'package:comic_shelf/features/library/data/comic_shelf_database.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late ComicShelfDatabase database;

  setUp(() {
    database = ComicShelfDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await database.close();
  });

  Future<void> seedIssues() async {
    await database.insertSeries(
      const ComicSeries(
        id: 'series-a',
        title: 'Amazing Spider-Man',
        sortTitle: 'Amazing Spider-Man',
        startYear: 1963,
      ),
    );
    await database.insertSeries(
      const ComicSeries(
        id: 'series-b',
        title: 'Fantastic Four',
        sortTitle: 'Fantastic Four',
        startYear: 1961,
      ),
    );
    await database.insertIssue(
      const ComicIssue(
        id: 'spider-1',
        seriesId: 'series-a',
        displayNumber: '1',
      ),
    );
    await database.insertIssue(
      const ComicIssue(
        id: 'fantastic-1',
        seriesId: 'series-b',
        displayNumber: '1',
      ),
    );
  }

  test(
    'stores source-attributed reading orders across series and preserves gaps',
    () async {
      await seedIssues();
      await database.insertReadingOrder(
        const ReadingOrder(
          id: 'order-event',
          title: 'Example Crossover Reading Order',
          description: 'A cross-series sequence.',
          sourceName: 'ComicShelf Editorial',
          sourceVersion: '2026.1',
          attribution: 'Curated reading order, used with permission.',
          sourceUrl: 'https://example.org/reading-order',
        ),
      );

      await database.addReadingOrderEntry(
        const ReadingOrderEntry(
          id: 'entry-1',
          readingOrderId: 'order-event',
          issueId: 'spider-1',
          position: 0,
          displayLabel: 'Amazing Spider-Man #1',
          role: EventIssueRole.prologue,
        ),
      );
      await database.addReadingOrderEntry(
        const ReadingOrderEntry(
          id: 'entry-gap',
          readingOrderId: 'order-event',
          position: 1,
          displayLabel: 'Unavailable tie-in — Fantastic Four #2',
          role: EventIssueRole.tieIn,
          notes: 'Issue is not yet present in the local catalogue.',
        ),
      );
      await database.addReadingOrderEntry(
        const ReadingOrderEntry(
          id: 'entry-3',
          readingOrderId: 'order-event',
          issueId: 'fantastic-1',
          position: 2,
          displayLabel: 'Fantastic Four #1',
        ),
      );

      final order = await database.getReadingOrder('order-event');
      final entries = await database.getReadingOrderEntries('order-event');
      expect(order?.sourceName, 'ComicShelf Editorial');
      expect(order?.sourceVersion, '2026.1');
      expect(order?.attribution, contains('permission'));
      expect(entries.map((entry) => entry.position), [0, 1, 2]);
      expect(entries.map((entry) => entry.issueId), [
        'spider-1',
        null,
        'fantastic-1',
      ]);
      expect(entries[1].isUnmatched, isTrue);
      expect(entries[1].displayLabel, contains('Fantastic Four #2'));
      expect(entries.first.role, EventIssueRole.prologue);
      expect(
        (await database.searchReadingOrders('crossover')).single.id,
        'order-event',
      );
    },
  );

  test(
    'keeps a reading-order entry when its catalogue issue is deleted',
    () async {
      await seedIssues();
      await database.insertReadingOrder(
        const ReadingOrder(id: 'order-1', title: 'Preserved sequence'),
      );
      await database.addReadingOrderEntry(
        const ReadingOrderEntry(
          id: 'entry-1',
          readingOrderId: 'order-1',
          issueId: 'spider-1',
          position: 0,
          displayLabel: 'Amazing Spider-Man #1',
        ),
      );

      await database.customStatement("DELETE FROM issue WHERE id = 'spider-1'");

      final entries = await database.getReadingOrderEntries('order-1');
      expect(entries, hasLength(1));
      expect(entries.single.issueId, isNull);
      expect(entries.single.displayLabel, 'Amazing Spider-Man #1');
    },
  );

  test(
    'validates positions and labels and does not mutate issue read state',
    () async {
      await seedIssues();
      await database.insertReadingOrder(
        const ReadingOrder(id: 'order-1', title: 'Independent sequence'),
      );

      await expectLater(
        database.addReadingOrderEntry(
          const ReadingOrderEntry(
            id: 'negative',
            readingOrderId: 'order-1',
            position: -1,
            displayLabel: 'Invalid position',
          ),
        ),
        throwsArgumentError,
      );
      await expectLater(
        database.addReadingOrderEntry(
          const ReadingOrderEntry(
            id: 'blank',
            readingOrderId: 'order-1',
            position: 0,
            displayLabel: ' ',
          ),
        ),
        throwsArgumentError,
      );

      await database.addReadingOrderEntry(
        const ReadingOrderEntry(
          id: 'entry-1',
          readingOrderId: 'order-1',
          issueId: 'spider-1',
          position: 0,
          displayLabel: 'Amazing Spider-Man #1',
        ),
      );

      final state = await database
          .customSelect(
            "SELECT COUNT(*) AS count FROM user_issue_state WHERE issue_id = 'spider-1'",
          )
          .getSingle();
      expect(state.data['count'], 0);
    },
  );

  test(
    'tracks completion per reading-order entry and navigates to the next issue',
    () async {
      await seedIssues();
      await database.insertIssue(
        const ComicIssue(
          id: 'spider-2',
          seriesId: 'series-a',
          displayNumber: '2',
        ),
      );
      await database.insertReadingOrder(
        const ReadingOrder(id: 'order-1', title: 'Navigation order'),
      );
      final entries = [
        const ReadingOrderEntry(
          id: 'entry-1',
          readingOrderId: 'order-1',
          issueId: 'spider-1',
          position: 0,
          displayLabel: 'Amazing Spider-Man #1',
        ),
        const ReadingOrderEntry(
          id: 'entry-gap',
          readingOrderId: 'order-1',
          position: 1,
          displayLabel: 'Unavailable issue',
          role: EventIssueRole.tieIn,
        ),
        const ReadingOrderEntry(
          id: 'entry-optional',
          readingOrderId: 'order-1',
          issueId: 'fantastic-1',
          position: 2,
          displayLabel: 'Fantastic Four #1',
          role: EventIssueRole.optional,
        ),
        const ReadingOrderEntry(
          id: 'entry-3',
          readingOrderId: 'order-1',
          issueId: 'spider-2',
          position: 3,
          displayLabel: 'Amazing Spider-Man #2',
        ),
      ];
      for (final entry in entries) {
        await database.addReadingOrderEntry(entry);
      }

      await database.setReadingOrderEntryCompleted(
        readingOrderId: 'order-1',
        entryId: 'entry-1',
        completed: true,
      );

      final progress = await database.getReadingOrderProgress('order-1');
      expect(progress, hasLength(1));
      expect(progress.single.entryId, 'entry-1');

      await database.insertReadingOrder(
        const ReadingOrder(id: 'order-2', title: 'Independent progress'),
      );
      await database.addReadingOrderEntry(
        const ReadingOrderEntry(
          id: 'entry-1-second-order',
          readingOrderId: 'order-2',
          issueId: 'spider-1',
          position: 0,
          displayLabel: 'Amazing Spider-Man #1',
        ),
      );
      expect(await database.getReadingOrderProgress('order-2'), isEmpty);
      expect(
        (await database.getNextReadingOrderEntry('order-2'))?.id,
        'entry-1-second-order',
      );

      final nextIncludingOptional = await database.getNextReadingOrderEntry(
        'order-1',
        afterEntryId: 'entry-1',
      );
      expect(nextIncludingOptional?.id, 'entry-optional');

      final nextRequiredOnly = await database.getNextReadingOrderEntry(
        'order-1',
        afterEntryId: 'entry-1',
        includeOptional: false,
      );
      expect(nextRequiredOnly?.id, 'entry-3');

      await database.setReadingOrderEntryCompleted(
        readingOrderId: 'order-1',
        entryId: 'entry-1',
        completed: false,
      );
      expect(await database.getReadingOrderProgress('order-1'), isEmpty);

      final issueStateCount = await database
          .customSelect(
            "SELECT COUNT(*) AS count FROM user_issue_state WHERE issue_id = 'spider-1'",
          )
          .getSingle();
      expect(issueStateCount.data['count'], 0);
    },
  );

  test(
    'unmatched entries remain visible but cannot be marked completed',
    () async {
      await database.insertReadingOrder(
        const ReadingOrder(id: 'order-gap', title: 'Gaps'),
      );
      await database.addReadingOrderEntry(
        const ReadingOrderEntry(
          id: 'entry-gap',
          readingOrderId: 'order-gap',
          position: 0,
          displayLabel: 'Not yet catalogued',
        ),
      );

      await expectLater(
        database.setReadingOrderEntryCompleted(
          readingOrderId: 'order-gap',
          entryId: 'entry-gap',
          completed: true,
        ),
        throwsArgumentError,
      );
      expect(await database.getNextReadingOrderEntry('order-gap'), isNull);
      expect(
        (await database.getReadingOrderEntries('order-gap')).single.isUnmatched,
        isTrue,
      );
    },
  );
  test('reorders entries transactionally without changing issue or completion state', () async {
    await seedIssues();
    await database.insertReadingOrder(
      const ReadingOrder(id: 'order-reorder', title: 'Reorder me'),
    );
    final entries = [
      const ReadingOrderEntry(
        id: 'entry-a',
        readingOrderId: 'order-reorder',
        issueId: 'spider-1',
        position: 0,
        displayLabel: 'Amazing Spider-Man #1',
      ),
      const ReadingOrderEntry(
        id: 'entry-gap',
        readingOrderId: 'order-reorder',
        position: 1,
        displayLabel: 'Unavailable issue',
      ),
      const ReadingOrderEntry(
        id: 'entry-b',
        readingOrderId: 'order-reorder',
        issueId: 'fantastic-1',
        position: 2,
        displayLabel: 'Fantastic Four #1',
      ),
    ];
    for (final entry in entries) {
      await database.addReadingOrderEntry(entry);
    }
    await database.setReadingOrderEntryCompleted(
      readingOrderId: 'order-reorder',
      entryId: 'entry-a',
      completed: true,
    );

    await database.reorderReadingOrderEntries(
      readingOrderId: 'order-reorder',
      orderedEntryIds: ['entry-b', 'entry-gap', 'entry-a'],
    );

    final reordered = await database.getReadingOrderEntries('order-reorder');
    expect(reordered.map((entry) => entry.id), [
      'entry-b',
      'entry-gap',
      'entry-a',
    ]);
    expect(reordered.map((entry) => entry.position), [0, 1, 2]);
    expect(
      (await database.getReadingOrderProgress('order-reorder'))
          .map((item) => item.entryId),
      ['entry-a'],
    );
    expect(
      (await database.getIssueTrackingState('spider-1')).readStatus,
      IssueReadingStatus.unread,
    );

    await expectLater(
      database.reorderReadingOrderEntries(
        readingOrderId: 'order-reorder',
        orderedEntryIds: ['entry-b', 'entry-a'],
      ),
      throwsArgumentError,
    );
    final afterInvalidRequest = await database.getReadingOrderEntries(
      'order-reorder',
    );
    expect(afterInvalidRequest.map((entry) => entry.id), [
      'entry-b',
      'entry-gap',
      'entry-a',
    ]);
  });

}
