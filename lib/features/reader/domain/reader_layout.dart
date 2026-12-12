import 'comic_document.dart';

enum ReaderPresentationMode { singlePage, continuousVertical, doublePage }

class ReaderPageGroup {
  const ReaderPageGroup(this.pageIndices);

  final List<int> pageIndices;

  bool get isSpread => pageIndices.length == 2;
}

/// Groups logical page indices for a reader presentation.
///
/// Page indices always remain in source-document order. Direction and visual
/// navigation are presentation concerns and must not rewrite saved progress.
List<ReaderPageGroup> buildReaderPageGroups({
  required int pageCount,
  required ReaderPresentationMode mode,
  bool coverFirst = true,
  Set<int> doublePageIndices = const {},
}) {
  if (pageCount < 0) {
    throw ArgumentError.value(pageCount, 'pageCount', 'Must not be negative.');
  }

  if (mode != ReaderPresentationMode.doublePage) {
    return List.unmodifiable([
      for (var index = 0; index < pageCount; index++)
        ReaderPageGroup(List.unmodifiable([index])),
    ]);
  }

  final groups = <ReaderPageGroup>[];
  var index = 0;

  while (index < pageCount) {
    final isCover = coverFirst && index == 0;
    final isDoublePage = doublePageIndices.contains(index);

    if (isCover || isDoublePage || index == pageCount - 1) {
      groups.add(ReaderPageGroup(List.unmodifiable([index])));
      index++;
      continue;
    }

    final nextIsDoublePage = doublePageIndices.contains(index + 1);
    if (nextIsDoublePage) {
      groups.add(ReaderPageGroup(List.unmodifiable([index])));
      index++;
      continue;
    }

    groups.add(ReaderPageGroup(List.unmodifiable([index, index + 1])));
    index += 2;
  }

  return List.unmodifiable(groups);
}


/// Returns the presentation group containing an original logical page index.
///
/// A missing page returns -1. This lets mode changes preserve the reader's
/// source-page identity even when the number of visible groups changes.
int readerPageGroupIndexForPage(
  List<ReaderPageGroup> groups,
  int pageIndex,
) {
  return groups.indexWhere((group) => group.pageIndices.contains(pageIndex));
}


enum ReaderTapAction { previousPage, nextPage, toggleControls }

/// Maps reader tap zones to navigation actions, respecting reading direction.
ReaderTapAction readerTapActionForPosition({
  required double x,
  required double width,
  required PageDirection direction,
}) {
  if (width <= 0) return ReaderTapAction.toggleControls;
  if (x < width * 0.28) {
    return direction == PageDirection.leftToRight
        ? ReaderTapAction.previousPage
        : ReaderTapAction.nextPage;
  }
  if (x > width * 0.72) {
    return direction == PageDirection.leftToRight
        ? ReaderTapAction.nextPage
        : ReaderTapAction.previousPage;
  }
  return ReaderTapAction.toggleControls;
}
