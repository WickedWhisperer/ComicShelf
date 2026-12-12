import 'comic_document.dart';

class ReaderSessionController {
  ReaderSessionController({
    required this.pageCount,
    int initialPageIndex = 0,
    this.direction = PageDirection.leftToRight,
    this.fitMode = PageFitMode.fitScreen,
  }) : currentPageIndex = pageCount <= 0
           ? 0
           : initialPageIndex.clamp(0, pageCount - 1).toInt();

  final int pageCount;
  int currentPageIndex;
  PageDirection direction;
  PageFitMode fitMode;
  bool controlsVisible = true;

  bool get canGoPrevious => currentPageIndex > 0;
  bool get canGoNext => currentPageIndex < pageCount - 1;

  void goTo(int index) => currentPageIndex = pageCount <= 0
      ? 0
      : index.clamp(0, pageCount - 1).toInt();
  void next() {
    if (canGoNext) currentPageIndex++;
  }

  void previous() {
    if (canGoPrevious) currentPageIndex--;
  }

  void toggleDirection() {
    direction = direction == PageDirection.leftToRight
        ? PageDirection.rightToLeft
        : PageDirection.leftToRight;
  }

  void toggleControls() => controlsVisible = !controlsVisible;
}
