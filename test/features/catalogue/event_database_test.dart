import 'package:comic_shelf/features/catalogue/domain/catalogue_models.dart';
import 'package:comic_shelf/features/catalogue/domain/event_models.dart';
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
        id: 'spider-2',
        seriesId: 'series-a',
        displayNumber: '2',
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
    'creates schema v11 and persists cross-series events and story arcs',
    () async {
      final version = await database
          .customSelect('PRAGMA user_version')
          .getSingle();
      expect(version.data['user_version'], 11);

      await seedIssues();
      await database.insertStoryArc(
        const StoryArc(
          id: 'arc-cosmic',
          title: 'Cosmic Saga',
          description: 'A story arc spanning multiple issues.',
          startYear: 2025,
        ),
      );

      await expectLater(
        database.addIssueToStoryArc(
          arcId: 'arc-cosmic',
          issueId: 'spider-1',
          position: -1,
        ),
        throwsArgumentError,
      );
      await database.insertComicEvent(
        const ComicEvent(
          id: 'event-crossover',
          title: 'Worlds Collide',
          description: 'A cross-series event.',
          startYear: 2025,
          endYear: 2026,
        ),
      );

      await database.addIssueToStoryArc(
        arcId: 'arc-cosmic',
        issueId: 'spider-1',
        position: 0,
      );
      await database.addIssueToStoryArc(
        arcId: 'arc-cosmic',
        issueId: 'spider-2',
        position: 1,
      );
      await database.addIssueToComicEvent(
        eventId: 'event-crossover',
        issueId: 'fantastic-1',
        position: 0,
        role: EventIssueRole.prologue,
      );
      await database.addIssueToComicEvent(
        eventId: 'event-crossover',
        issueId: 'spider-1',
        position: 1,
        role: EventIssueRole.main,
        notes: 'Main event issue',
      );

      expect(
        (await database.getIssuesForStoryArc('arc-cosmic'))
            .map((entry) => entry.issueId)
            .toList(),
        ['spider-1', 'spider-2'],
      );
      final eventIssues = await database.getIssuesForComicEvent(
        'event-crossover',
      );
      expect(eventIssues.map((entry) => entry.issueId).toList(), [
        'fantastic-1',
        'spider-1',
      ]);
      expect(eventIssues.first.role, EventIssueRole.prologue);
      expect(eventIssues.last.notes, 'Main event issue');
      expect(
        (await database.searchComicEvents('world')).single.id,
        'event-crossover',
      );
    },
  );

  test('rejects negative positions and duplicate issue membership', () async {
    await seedIssues();
    await database.insertComicEvent(
      const ComicEvent(id: 'event-1', title: 'Event'),
    );

    await expectLater(
      database.addIssueToComicEvent(
        eventId: 'event-1',
        issueId: 'spider-1',
        position: -1,
      ),
      throwsArgumentError,
    );
    await database.addIssueToComicEvent(
      eventId: 'event-1',
      issueId: 'spider-1',
    );
    await expectLater(
      database.addIssueToComicEvent(eventId: 'event-1', issueId: 'spider-1'),
      throwsA(anything),
    );
  });

  test(
    'event and arc memberships cascade when their issue is deleted',
    () async {
      await seedIssues();
      await database.insertStoryArc(const StoryArc(id: 'arc-1', title: 'Arc'));
      await database.insertComicEvent(
        const ComicEvent(id: 'event-1', title: 'Event'),
      );
      await database.addIssueToStoryArc(arcId: 'arc-1', issueId: 'spider-1');
      await database.addIssueToComicEvent(
        eventId: 'event-1',
        issueId: 'spider-1',
      );

      await database.customStatement("DELETE FROM issue WHERE id = 'spider-1'");

      final arcRows = await database.getIssuesForStoryArc('arc-1');
      final eventRows = await database.getIssuesForComicEvent('event-1');
      expect(arcRows, isEmpty);
      expect(eventRows, isEmpty);
    },
  );
  test(
    'event completion is independent from global issue read state',
    () async {
      await seedIssues();
      await database.insertComicEvent(
        const ComicEvent(id: 'event-progress', title: 'Progress Event'),
      );
      await database.addIssueToComicEvent(
        eventId: 'event-progress',
        issueId: 'spider-1',
        position: 0,
        role: EventIssueRole.main,
      );
      await database.addIssueToComicEvent(
        eventId: 'event-progress',
        issueId: 'fantastic-1',
        position: 1,
        role: EventIssueRole.optional,
      );

      await database.setIssueReadStatus('spider-1', IssueReadingStatus.unread);
      await database.setComicEventIssueCompleted(
        eventId: 'event-progress',
        issueId: 'spider-1',
        completed: true,
      );

      expect(await database.getCompletedComicEventIssueIds('event-progress'), {
        'spider-1',
      });
      expect(
        (await database.getIssueTrackingLabels('spider-1'))['read'],
        'unread',
      );

      final displays = await database.getComicEventIssueDisplays(
        'event-progress',
      );
      expect(displays, hasLength(2));
      expect(displays.first.seriesTitle, 'Amazing Spider-Man');
      expect(displays.first.displayNumber, '1');
      expect(displays.first.role, EventIssueRole.main);
      expect(displays.first.isCompleted, isTrue);
      expect(displays.last.role, EventIssueRole.optional);
      expect(displays.last.isCompleted, isFalse);

      await database.setComicEventIssueCompleted(
        eventId: 'event-progress',
        issueId: 'spider-1',
        completed: false,
      );
      expect(
        await database.getCompletedComicEventIssueIds('event-progress'),
        isEmpty,
      );

      await expectLater(
        database.setComicEventIssueCompleted(
          eventId: 'event-progress',
          issueId: 'spider-2',
          completed: true,
        ),
        throwsArgumentError,
      );
    },
  );
  test('event progress cascades when an event membership is removed', () async {
    await seedIssues();
    await database.insertComicEvent(
      const ComicEvent(id: 'event-cascade', title: 'Cascade Event'),
    );
    await database.addIssueToComicEvent(
      eventId: 'event-cascade',
      issueId: 'spider-1',
    );
    await database.setComicEventIssueCompleted(
      eventId: 'event-cascade',
      issueId: 'spider-1',
      completed: true,
    );

    await database.customStatement(
      "DELETE FROM comic_event_issue WHERE event_id = 'event-cascade' AND issue_id = 'spider-1'",
    );

    expect(
      await database.getCompletedComicEventIssueIds('event-cascade'),
      isEmpty,
    );
  });

  test(
    'story arc completion is independent from global issue read state',
    () async {
      await seedIssues();
      await database.insertStoryArc(
        const StoryArc(id: 'arc-progress', title: 'Progress Arc'),
      );
      await database.addIssueToStoryArc(
        arcId: 'arc-progress',
        issueId: 'spider-1',
        position: 0,
      );
      await database.addIssueToStoryArc(
        arcId: 'arc-progress',
        issueId: 'fantastic-1',
        position: 1,
      );

      await database.setIssueReadStatus('spider-1', IssueReadingStatus.unread);
      await database.setStoryArcIssueCompleted(
        arcId: 'arc-progress',
        issueId: 'spider-1',
        completed: true,
      );

      expect(await database.getCompletedStoryArcIssueIds('arc-progress'), {
        'spider-1',
      });
      expect(
        (await database.getIssueTrackingLabels('spider-1'))['read'],
        'unread',
      );

      final displays = await database.getStoryArcIssueDisplays('arc-progress');
      expect(displays, hasLength(2));
      expect(displays.first.seriesTitle, 'Amazing Spider-Man');
      expect(displays.first.displayNumber, '1');
      expect(displays.first.isCompleted, isTrue);
      expect(displays.last.isCompleted, isFalse);
      expect(displays.first.ownershipStatus, 'notOwned');

      await database.setStoryArcIssueCompleted(
        arcId: 'arc-progress',
        issueId: 'spider-1',
        completed: false,
      );
      expect(
        await database.getCompletedStoryArcIssueIds('arc-progress'),
        isEmpty,
      );

      await expectLater(
        database.setStoryArcIssueCompleted(
          arcId: 'arc-progress',
          issueId: 'spider-2',
          completed: true,
        ),
        throwsArgumentError,
      );
    },
  );

  test(
    'story arc progress cascades when an arc membership is removed',
    () async {
      await seedIssues();
      await database.insertStoryArc(
        const StoryArc(id: 'arc-cascade', title: 'Cascade Arc'),
      );
      await database.addIssueToStoryArc(
        arcId: 'arc-cascade',
        issueId: 'spider-1',
      );
      await database.setStoryArcIssueCompleted(
        arcId: 'arc-cascade',
        issueId: 'spider-1',
        completed: true,
      );

      await database.customStatement(
        "DELETE FROM story_arc_issue WHERE arc_id = 'arc-cascade' AND issue_id = 'spider-1'",
      );

      expect(
        await database.getCompletedStoryArcIssueIds('arc-cascade'),
        isEmpty,
      );
    },
  );
}
