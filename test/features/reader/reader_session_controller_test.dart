import 'package:comic_shelf/features/reader/domain/comic_document.dart';
import 'package:comic_shelf/features/reader/domain/reader_session_controller.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('clamps restored progress and respects page boundaries', () {
    final session = ReaderSessionController(pageCount: 4, initialPageIndex: 99);
    expect(session.currentPageIndex, 3);
    expect(session.canGoNext, isFalse);
    session.next();
    expect(session.currentPageIndex, 3);
    session.previous();
    expect(session.currentPageIndex, 2);
    session.goTo(-4);
    expect(session.currentPageIndex, 0);
    expect(session.canGoPrevious, isFalse);
  });

  test('direction changes do not change the logical page index', () {
    final session = ReaderSessionController(
      pageCount: 12,
      initialPageIndex: 6,
      direction: PageDirection.leftToRight,
    );
    session.toggleDirection();
    expect(session.direction, PageDirection.rightToLeft);
    expect(session.currentPageIndex, 6);
  });
}
