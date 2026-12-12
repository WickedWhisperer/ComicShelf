import 'package:comic_shelf/features/library/data/comic_info_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final parser = ComicInfoParser();

  test('parses Western comic metadata and ComicInfo page roles', () {
    const xml = '''
      <?xml version="1.0"?>
      <ComicInfo>
        <Series>Fantastic Example</Series>
        <Number>12A</Number>
        <Volume>3</Volume>
        <Publisher>Example Comics</Publisher>
        <Year>2026</Year>
        <CustomFutureField>kept for forward compatibility</CustomFutureField>
        <Pages>
          <Page Image="0" Type="FrontCover" />
          <Page Image="1" Type="Story" DoublePage="true" />
        </Pages>
      </ComicInfo>
    ''';

    final result = parser.parse(xml);

    expect(result.warning, isNull);
    expect(result.metadata?.series, 'Fantastic Example');
    expect(result.metadata?.issueNumber, '12A');
    expect(result.metadata?.volume, '3');
    expect(result.metadata?.publisher, 'Example Comics');
    expect(result.metadata?.year, '2026');
    expect(
      result.metadata?.value('CustomFutureField'),
      'kept for forward compatibility',
    );
    expect(result.metadata?.pages, hasLength(2));
    expect(result.metadata?.pages.first.type, 'FrontCover');
    expect(result.metadata?.pages.last.doublePage, isTrue);
  });

  test('rejects DTD and entity declarations without resolving them', () {
    final result = parser.parse(
      '<!DOCTYPE ComicInfo [<!ENTITY x SYSTEM "file:///secret">]>'
      '<ComicInfo><Series>&x;</Series></ComicInfo>',
    );

    expect(result.metadata, isNull);
    expect(result.warning, contains('DTD or entity'));
  });

  test('returns a warning instead of failing import for malformed XML', () {
    final result = parser.parse('<ComicInfo><Series>Broken</ComicInfo>');

    expect(result.metadata, isNull);
    expect(result.warning, contains('malformed'));
  });

  test('does not treat a different root element as ComicInfo', () {
    final result = parser.parse(
      '<ComicBook><Series>Not metadata</Series></ComicBook>',
    );

    expect(result.metadata, isNull);
    expect(result.warning, contains('unexpected root'));
  });
}
