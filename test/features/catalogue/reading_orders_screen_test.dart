import 'package:comic_shelf/features/catalogue/domain/catalogue_models.dart';
import 'package:comic_shelf/features/catalogue/domain/event_models.dart';
import 'package:comic_shelf/features/catalogue/domain/reading_order_models.dart';
import 'package:comic_shelf/features/catalogue/presentation/reading_orders_screen.dart';
import 'package:comic_shelf/features/library/data/comic_shelf_database.dart';
import 'package:comic_shelf/features/library/presentation/library_providers.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late ComicShelfDatabase database;

  setUp(() async {
    database = ComicShelfDatabase(NativeDatabase.memory());
    await database.customSelect('PRAGMA user_version').getSingle();
  });

  tearDown(() async {
    await database.close();
  });

  Widget buildApp() {
    return ProviderScope(
      overrides: [
        comicShelfDatabaseProvider.overrideWith((ref) async => database),
      ],
      child: const MaterialApp(home: ReadingOrdersScreen()),
    );
  }

  testWidgets('empty state can create a reading order', (tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    expect(find.text('No reading orders yet'), findsOneWidget);
    await tester.tap(find.text('Create reading order'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'X-Men: Krakoa Era');
    await tester.tap(find.text('Create').last);
    await tester.pumpAndSettle();

    expect(find.text('X-Men: Krakoa Era'), findsOneWidget);
    final orders = await database.searchReadingOrders('');
    expect(orders, hasLength(1));
  });

  testWidgets('detail shows gaps and toggles entry-scoped completion', (
    tester,
  ) async {
    await database.insertSeries(
      const ComicSeries(
        id: 'series-xmen',
        title: 'X-Men',
        sortTitle: 'X-Men',
      ),
    );
    await database.insertIssue(
      const ComicIssue(
        id: 'issue-xmen-1',
        seriesId: 'series-xmen',
        displayNumber: '1',
        title: 'House of X',
      ),
    );
    await database.insertReadingOrder(
      const ReadingOrder(
        id: 'order-krakoa',
        title: 'Krakoa Era',
      ),
    );
    await database.addReadingOrderEntry(
      const ReadingOrderEntry(
        id: 'entry-linked',
        readingOrderId: 'order-krakoa',
        issueId: 'issue-xmen-1',
        position: 0,
        displayLabel: 'House of X #1',
        role: EventIssueRole.main,
      ),
    );
    await database.addReadingOrderEntry(
      const ReadingOrderEntry(
        id: 'entry-gap',
        readingOrderId: 'order-krakoa',
        position: 1,
        displayLabel: 'Powers of X #1 (not catalogued)',
        role: EventIssueRole.tieIn,
      ),
    );

    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Krakoa Era'));
    await tester.pumpAndSettle();

    expect(find.text('Next in this order'), findsOneWidget);
    expect(find.text('House of X #1'), findsOneWidget);
    expect(find.text('Powers of X #1 (not catalogued)'), findsOneWidget);
    expect(find.text('Not in catalogue'), findsOneWidget);
    expect(find.byType(Checkbox), findsOneWidget);

    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();

    final progress = await database.getReadingOrderProgress('order-krakoa');
    expect(progress.map((item) => item.entryId), ['entry-linked']);
    final issueState = await database.getIssueTrackingState('issue-xmen-1');
    expect(issueState.readStatus, IssueReadingStatus.unread);
  });
}
