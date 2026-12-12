import 'package:comic_shelf/features/reader/domain/reader_layout.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('buildReaderPageGroups', () {
    test('single-page and vertical modes preserve individual pages', () {
      for (final mode in [
        ReaderPresentationMode.singlePage,
        ReaderPresentationMode.continuousVertical,
      ]) {
        final groups = buildReaderPageGroups(pageCount: 4, mode: mode);
        expect(groups.map((group) => group.pageIndices), [
          [0],
          [1],
          [2],
          [3],
        ]);
      }
    });

    test(
      'double-page mode keeps the cover alone and pairs following pages',
      () {
        final groups = buildReaderPageGroups(
          pageCount: 6,
          mode: ReaderPresentationMode.doublePage,
        );

        expect(groups.map((group) => group.pageIndices), [
          [0],
          [1, 2],
          [3, 4],
          [5],
        ]);
      },
    );

    test('a source-declared double page is never paired with another page', () {
      final groups = buildReaderPageGroups(
        pageCount: 6,
        mode: ReaderPresentationMode.doublePage,
        doublePageIndices: {2},
      );

      expect(groups.map((group) => group.pageIndices), [
        [0],
        [1],
        [2],
        [3, 4],
        [5],
      ]);
    });

    test('cover-first can be disabled', () {
      final groups = buildReaderPageGroups(
        pageCount: 5,
        mode: ReaderPresentationMode.doublePage,
        coverFirst: false,
      );

      expect(groups.map((group) => group.pageIndices), [
        [0, 1],
        [2, 3],
        [4],
      ]);
    });

    test('mode changes keep the active original page in its new group', () {
      const activePage = 4;
      for (final mode in ReaderPresentationMode.values) {
        final groups = buildReaderPageGroups(
          pageCount: 7,
          mode: mode,
          coverFirst: true,
        );
        final groupIndex = readerPageGroupIndexForPage(groups, activePage);
        expect(groupIndex, greaterThanOrEqualTo(0));
        expect(groups[groupIndex].pageIndices, contains(activePage));
      }
    });

    test('missing page has no presentation group', () {
      expect(readerPageGroupIndexForPage(const [], 0), -1);
    });

    test('rejects negative page counts', () {
      expect(
        () => buildReaderPageGroups(
          pageCount: -1,
          mode: ReaderPresentationMode.doublePage,
        ),
        throwsArgumentError,
      );
    });
  });
}
