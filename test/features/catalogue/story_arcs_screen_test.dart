import 'package:comic_shelf/features/catalogue/domain/catalogue_models.dart';
import 'package:comic_shelf/features/catalogue/domain/event_models.dart';
import 'package:comic_shelf/features/catalogue/presentation/story_arcs_screen.dart';
import 'package:comic_shelf/features/library/data/comic_shelf_database.dart';
import 'package:comic_shelf/features/library/presentation/library_providers.dart';
import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late ComicShelfDatabase database;

  setUp(() {
    database = ComicShelfDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await database.close();
  });

  Widget buildApp() {
    return ProviderScope(
      overrides: [
        comicShelfDatabaseProvider.overrideWith((ref) async => database),
      ],
      child: const MaterialApp(home: StoryArcsScreen()),
    );
  }

  testWidgets('story arc completion is independent from issue read state', (
    tester,
  ) async {
    await database.insertSeries(
      const ComicSeries(
        id: 'series-spider',
        title: 'Amazing Spider-Man',
        sortTitle: 'Amazing Spider-Man',
      ),
    );
    await database.insertIssue(
      const ComicIssue(
        id: 'spider-1',
        seriesId: 'series-spider',
        displayNumber: '1',
        title: 'Coming Home',
      ),
    );
    await database.insertStoryArc(
      const StoryArc(id: 'arc-cosmic', title: 'Cosmic Saga'),
    );
    await database.addIssueToStoryArc(
      arcId: 'arc-cosmic',
      issueId: 'spider-1',
    );

    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cosmic Saga').first);
    await tester.pumpAndSettle();

    expect(find.text('Amazing Spider-Man #1'), findsOneWidget);
    expect(find.textContaining('Issue status: unread'), findsOneWidget);

    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();

    expect(await database.getCompletedStoryArcIssueIds('arc-cosmic'), {
      'spider-1',
    });
    expect(
      (await database.getIssueTrackingLabels('spider-1'))['read'],
      'unread',
    );
    expect(find.text('1 of 1 completed'), findsOneWidget);
  });
}
