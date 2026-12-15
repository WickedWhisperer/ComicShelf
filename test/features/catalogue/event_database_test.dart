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
    'creates schema v7 and persists cross-series events and story arcs',
    () async {
      final version = await database
          .customSelect('PRAGMA user_version')
          .getSingle();
      expect(version.data['user_version'], 7);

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
      database.addIssueToComicEvent(
        eventId: 'event-1',
        issueId: 'spider-1',
      ),
      throwsA(anything),
    );
  });

  test(
    'event and arc memberships cascade when their issue is deleted',
    () async {
      await seedIssues();
      await database.insertStoryArc(
        const StoryArc(id: 'arc-1', title: 'Arc'),
      );
      await database.insertComicEvent(
        const ComicEvent(id: 'event-1', title: 'Event'),
      );
      await database.addIssueToStoryArc(arcId: 'arc-1', issueId: 'spider-1');
      await database.addIssueToComicEvent(
        eventId: 'event-1',
        issueId: 'spider-1',
      );

      await database.customStatement(
        "DELETE FROM issue WHERE id = 'spider-1'",
      );

      final arcRows = await database.getIssuesForStoryArc('arc-1');
      final eventRows = await database.getIssuesForComicEvent('event-1');
      expect(arcRows, isEmpty);
      expect(eventRows, isEmpty);
    },
  );
}
