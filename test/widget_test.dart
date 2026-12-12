import 'package:comic_shelf/app/comic_shelf_app.dart';
import 'package:comic_shelf/features/library/data/comic_shelf_database.dart';
import 'package:comic_shelf/features/library/presentation/library_providers.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('starts in Library and switches to Browse', (tester) async {
    final database = ComicShelfDatabase(NativeDatabase.memory());
    addTearDown(database.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          comicShelfDatabaseProvider.overrideWith((ref) async => database),
        ],
        child: const ComicShelfApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Your library starts here'), findsOneWidget);

    await tester.tap(find.text('Browse'));
    await tester.pumpAndSettle();

    expect(find.text('Browse'), findsWidgets);
    expect(find.textContaining('Discover catalogue entries'), findsOneWidget);
  });
}
