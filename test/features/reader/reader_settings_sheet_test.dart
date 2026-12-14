import 'package:comic_shelf/features/reader/domain/comic_document.dart';
import 'package:comic_shelf/features/reader/domain/reader_layout.dart';
import 'package:comic_shelf/features/reader/presentation/reader_settings_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('settings sheet groups options and returns the selected action', (
    tester,
  ) async {
    ReaderSettingsAction? selectedAction;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  selectedAction = await ReaderSettingsSheet.show(
                    context,
                    presentationMode: ReaderPresentationMode.singlePage,
                    direction: PageDirection.leftToRight,
                    coverFirst: true,
                    rotationQuarterTurns: 0,
                    cropMargins: false,
                    background: ReaderBackground.black,
                    fitMode: PageFitMode.fitScreen,
                  );
                },
                child: const Text('Open settings'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open settings'));
    await tester.pumpAndSettle();

    expect(find.text('Reader settings'), findsOneWidget);
    expect(find.text('Reading mode'), findsOneWidget);
    expect(find.text('Reading direction'), findsOneWidget);
    expect(find.text('Page appearance'), findsOneWidget);
    expect(find.text('Single page'), findsOneWidget);
    expect(find.byIcon(Icons.check), findsNWidgets(5));

    await tester.tap(find.text('Continuous vertical'));
    await tester.pumpAndSettle();

    expect(selectedAction, ReaderSettingsAction.continuousVertical);
  });

  testWidgets('spread options are shown only in double-page mode', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () {
                  ReaderSettingsSheet.show(
                    context,
                    presentationMode: ReaderPresentationMode.doublePage,
                    direction: PageDirection.leftToRight,
                    coverFirst: true,
                    rotationQuarterTurns: 0,
                    cropMargins: false,
                    background: ReaderBackground.black,
                    fitMode: PageFitMode.fitScreen,
                  );
                },
                child: const Text('Open settings'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open settings'));
    await tester.pumpAndSettle();

    expect(find.text('Spread layout'), findsOneWidget);
    expect(find.text('Cover-first spread'), findsOneWidget);

    await tester.drag(find.byType(ListView).last, const Offset(0, -600));
    await tester.pumpAndSettle();

    expect(find.text('Image fit'), findsOneWidget);
  });
}
