import 'package:comic_shelf/features/catalogue/domain/catalogue_models.dart';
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

  test(
    'reading order spans series, preserves placeholders and advances',
    () async {
      await database.insertSeries(
        const ComicSeries(
          id: 'series-a',
          title: 'Batman',
          sortTitle: 'Batman',
          startYear: 2016,
        ),
      );
      await database.insertSeries(
        const ComicSeries(
          id: 'series-b',
          title: 'Nightwing',
          sortTitle: 'Nightwing',
          startYear: 2016,
        ),
      );
      await database.insertIssue(
        const ComicIssue(
          id: 'batman-1',
          seriesId: 'series-a',
          displayNumber: '1',
          title: 'I Am Gotham',
        ),
      );
      await database.insertIssue(
        const ComicIssue(
          id: 'nightwing-1',
          seriesId: 'series-b',
          displayNumber: '1',
          title: 'Better Than Batman',
        ),
      );
      await database.insertIssue(
        const ComicIssue(
          id: 'batman-annual',
          seriesId: 'series-a',
          displayNumber: 'Annual 1',
        ),
      );

      await database.createStoryArc(
        id: 'arc-1',
        title: 'Night of the Monster Men',
        description: 'A multi-series crossover.',
      );
      await database.addStoryArcIssue(
        id: 'arc-entry-1',
        storyArcId: 'arc-1',
        issueId: 'batman-1',
        role: 'prologue',
      );
      await database.addStoryArcIssue(
        id: 'arc-entry-2',
        storyArcId: 'arc-1',
        issueId: 'nightwing-1',
        role: 'main',
      );
      final arcs = await database.searchStoryArcs('monster');
      expect(arcs, hasLength(1));
      expect(arcs.single['issue_count'], 2);

      await database.createReadingList(
        id: 'list-1',
        title: 'Night of the Monster Men',
        listType: 'event',
        storyArcId: 'arc-1',
      );
      await database.addReadingListItem(
        id: 'entry-1',
        readingListId: 'list-1',
        issueId: 'batman-1',
        role: 'prologue',
      );
      await database.addReadingListItem(
        id: 'entry-missing',
        readingListId: 'list-1',
        seriesTitle: 'Detective Comics',
        displayNumber: '941',
        role: 'main',
      );
      await database.addReadingListItem(
        id: 'entry-2',
        readingListId: 'list-1',
        issueId: 'nightwing-1',
        role: 'main',
      );
      await database.addReadingListItem(
        id: 'entry-optional',
        readingListId: 'list-1',
        issueId: 'batman-annual',
        role: 'tieIn',
        optional: true,
      );

      var progress = await database.getReadingListProgress('list-1');
      expect(progress['requiredTotal'], 3);
      expect(progress['missingRequired'], 1);
      expect(progress['readRequired'], 0);
      expect(progress['optionalTotal'], 1);

      var next = await database.getNextUnreadReadingListItem('list-1');
      expect(next?['issue_id'], 'batman-1');

      await database.setIssueReadStatus('batman-1', IssueReadingStatus.read);
      next = await database.getNextUnreadReadingListItem('list-1');
      expect(next?['issue_id'], 'nightwing-1');

      await database.setIssueReadStatus('nightwing-1', IssueReadingStatus.read);
      next = await database.getNextUnreadReadingListItem('list-1');
      expect(next, isNull);
      next = await database.getNextUnreadReadingListItem(
        'list-1',
        includeOptional: true,
      );
      expect(next?['issue_id'], 'batman-annual');

      progress = await database.getReadingListProgress('list-1');
      expect(progress['readRequired'], 2);

      final items = await database.getReadingListItems('list-1');
      expect(items[1]['is_missing'], 1);
      expect(items[1]['display_number'], '941');
    },
  );

  test('custom reading list preserves user order after reorder', () async {
    await database.insertSeries(
      const ComicSeries(
        id: 'series-1',
        title: 'Daredevil',
        sortTitle: 'Daredevil',
      ),
    );
    for (var i = 1; i <= 3; i++) {
      await database.insertIssue(
        ComicIssue(
          id: 'issue-$i',
          seriesId: 'series-1',
          displayNumber: i.toString(),
        ),
      );
    }
    await database.createReadingList(id: 'custom-1', title: 'My sequence');
    for (var i = 1; i <= 3; i++) {
      await database.addReadingListItem(
        id: 'entry-$i',
        readingListId: 'custom-1',
        issueId: 'issue-$i',
      );
    }

    await database.reorderReadingList('custom-1', [
      'entry-3',
      'entry-1',
      'entry-2',
    ]);
    final items = await database.getReadingListItems('custom-1');
    expect(items.map((item) => item['issue_id']).toList(), [
      'issue-3',
      'issue-1',
      'issue-2',
    ]);
  });

  test('pull and wishlist are separate list types', () async {
    await database.createReadingList(
      id: 'pull-1',
      title: 'This month',
      listType: 'pull',
    );
    await database.createReadingList(
      id: 'wishlist-1',
      title: 'To collect',
      listType: 'wishlist',
    );
    expect(
      (await database.getReadingLists(listType: 'pull')).single['title'],
      'This month',
    );
    expect(
      (await database.getReadingLists(listType: 'wishlist')).single['title'],
      'To collect',
    );
  });
}
