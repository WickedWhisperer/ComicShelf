import 'package:flutter_test/flutter_test.dart';
import 'package:comic_shelf/features/sources/data/opds_parser.dart';

void main() {
  const parser = OpdsParser();

  test('retains navigation, acquisition media type and pagination links', () {
    final catalog = parser.parse('''
      <feed xmlns="http://www.w3.org/2005/Atom">
        <id>root</id><title>Comics</title>
        <link rel="next" href="?page=2" type="application/atom+xml"/>
        <link rel="search" href="search.xml" type="application/opensearchdescription+xml"/>
        <link rel="subsection" href="marvel/" title="Marvel"/>
        <entry>
          <id>issue-1</id><title>Issue One</title>
          <author><name>Writer</name></author>
          <link rel="http://opds-spec.org/acquisition/open-access"
                href="files/one.cbz" type="application/vnd.comicbook+zip" length="1024"/>
          <link rel="http://opds-spec.org/image" href="covers/one.jpg" type="image/jpeg"/>
        </entry>
      </feed>
    ''', Uri.parse('https://catalog.example/opds/'));

    expect(catalog.title, 'Comics');
    expect(catalog.next, Uri.parse('https://catalog.example/opds/?page=2'));
    expect(
      catalog.search,
      Uri.parse('https://catalog.example/opds/search.xml'),
    );
    expect(
      catalog.navigationLinks.single.href,
      Uri.parse('https://catalog.example/opds/marvel/'),
    );
    expect(catalog.entries.single.authors, ['Writer']);
    expect(
      catalog.entries.single.acquisition?.href,
      Uri.parse('https://catalog.example/opds/files/one.cbz'),
    );
    expect(
      catalog.entries.single.acquisition?.mediaType,
      'application/vnd.comicbook+zip',
    );
    expect(catalog.entries.single.acquisition?.length, 1024);
    expect(
      catalog.entries.single.cover?.href,
      Uri.parse('https://catalog.example/opds/covers/one.jpg'),
    );
  });

  test('rejects non-feed documents and oversized payloads', () {
    expect(
      () => parser.parse('<html/>', Uri.parse('https://example.com')),
      throwsFormatException,
    );
    expect(
      () => parser.parse(
        'x' * (2 * 1024 * 1024 + 1),
        Uri.parse('https://example.com'),
      ),
      throwsFormatException,
    );
  });

  test('ignores unsafe link schemes', () {
    final catalog = parser.parse('''
      <feed xmlns="http://www.w3.org/2005/Atom">
        <title>Unsafe</title>
        <entry><id>x</id><title>X</title>
          <link rel="alternate" href="javascript:alert(1)"/>
        </entry>
      </feed>
    ''', Uri.parse('https://example.com/catalog'));
    expect(catalog.entries.single.links, isEmpty);
  });
  test('expands OpenSearch Atom templates with an encoded query', () {
    final uri = parser.parseSearchTemplate(
      '''
      <OpenSearchDescription xmlns="http://a9.com/-/spec/opensearch/1.1/">
        <Url type="application/atom+xml"
             template="https://catalog.example/search?q={searchTerms}&amp;page={startIndex}"/>
      </OpenSearchDescription>
    ''',
      Uri.parse('https://catalog.example/opensearch.xml'),
      'Batman & Robin',
    );
    expect(uri.host, 'catalog.example');
    expect(uri.queryParameters['q'], 'Batman & Robin');
    expect(uri.queryParameters['page'], '1');
  });

  test('rejects OpenSearch templates that leave the source host', () {
    expect(
      () => parser.parseSearchTemplate(
        '''
        <OpenSearchDescription>
          <Url type="application/atom+xml" template="https://evil.example/?q={searchTerms}"/>
        </OpenSearchDescription>
      ''',
        Uri.parse('https://catalog.example/search.xml'),
        'x',
      ),
      throwsFormatException,
    );
  });
}
