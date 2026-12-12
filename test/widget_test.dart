import 'package:comic_shelf/app/comic_shelf_app.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('starts in Library and switches to Browse', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: ComicShelfApp()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Library'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey('nav-browse')));
    await tester.pumpAndSettle();

    expect(find.text('Browse'), findsWidgets);
    expect(
      find.textContaining('Discover catalogue entries'),
      findsOneWidget,
    );
  });
}
