import 'package:comic_shelf/app/comic_shelf_app.dart';
import 'package:comic_shelf/features/library/data/comic_shelf_database.dart';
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
      await tester.pumpAndSettle(timeout: const Duration(seconds: 5));

      expect(find.text('Your library starts here'), findsOneWidget);

      await tester.tap(find.text('Create category'));
      await tester.pumpAndSettle();
      expect(find.text('New category'), findsOneWidget);

      await tester.enterText(find.byType(TextField).last, 'Favorites');
      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();
      expect(find.text('Favorites · 0'), findsOneWidget);

      await tester.tap(find.text('Browse'));
      await tester.pumpAndSettle();
      expect(find.text('Your catalogue is empty'), findsOneWidget);

      await tester.tap(find.byTooltip('Add series'));
      await tester.pumpAndSettle();
      expect(find.text('Add series'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    },
  );
}
