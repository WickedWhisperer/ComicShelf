import 'package:comic_shelf/app/comic_shelf_app.dart';
import 'package:comic_shelf/features/library/data/comic_shelf_database.dart';
import 'package:comic_shelf/features/library/domain/comic_import_candidate.dart';
import 'package:comic_shelf/features/library/domain/comic_info_metadata.dart';
import 'package:comic_shelf/features/library/presentation/library_providers.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'library loads and category creation and dialog cancellation are stable',
    (tester) async {
      final database = ComicShelfDatabase(NativeDatabase.memory());
      await database.insertImportedComic(
        ComicImportCandidate(
          id: 'visible-comic',
          sourceUri: 'content://test/visible-comic',
          fileName: 'visible.cbz',
          fileSize: 1024,
          importedAt: DateTime.utc(2026, 12, 14),
          sha256: 'visible-comic-hash',
          coverPath: '',
          metadata: const ComicInfoMetadata(
            fields: {'Series': 'Imported Test Comic', 'Number': '1'},
            pages: [],
            rawXml: '<ComicInfo />',
          ),
          pages: const [],
        ),
      );
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await database.close();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            comicShelfDatabaseProvider.overrideWith((ref) async => database),
          ],
          child: const ComicShelfApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Imported Test Comic #1'), findsOneWidget);

      await tester.tap(find.text('Create category'));
      await tester.pumpAndSettle();
      expect(find.text('New category'), findsOneWidget);

      await tester.enterText(find.byType(TextField).last, 'Favorites');
      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();
      expect(find.text('Favorites · 0'), findsOneWidget);

      await tester.tap(find.byType(PopupMenuButton<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Manage categories'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add category'));
      await tester.pumpAndSettle();
      expect(find.text('New category'), findsOneWidget);

      await tester.enterText(find.byType(TextField).last, 'favorites');
      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();
      expect(
        find.text('A category named "favorites" already exists.'),
        findsOneWidget,
      );
      expect(find.text('Favorites · 0'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byType(PopupMenuButton<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Manage categories'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add category'));
      await tester.pumpAndSettle();
      expect(find.text('New category'), findsOneWidget);

      await tester.enterText(find.byType(TextField).last, 'Archive');
      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();
      expect(find.text('Archive · 0'), findsOneWidget);

      await tester.tap(find.text('Browse'));
      await tester.pumpAndSettle();
      expect(find.text('Your catalogue is empty'), findsOneWidget);

      await tester.tap(find.byTooltip('Add series'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    },
  );
}
