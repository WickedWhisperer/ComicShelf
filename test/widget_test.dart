import 'package:comic_shelf/app/comic_shelf_app.dart';
import 'package:comic_shelf/features/library/presentation/library_providers.dart';
import 'package:comic_shelf/features/library/domain/library_query.dart';
import 'package:comic_shelf/features/library/domain/library_category.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('starts in Library and switches to Browse', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          localLibraryProvider.overrideWith((ref) async => []),
          libraryQueryProvider.overrideWith((ref, query) async => []),
          libraryCategoriesProvider.overrideWith((ref) async => <LibraryCategory>[]),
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
