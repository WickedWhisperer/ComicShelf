import 'package:comic_shelf/features/catalogue/data/gcd_metadata_adapter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const adapter = GcdMetadataAdapter();

  test('maps GCD series while retaining provider identity and license', () {
    final mapped = adapter.mapSeries(
      {
        'api_url': 'https://www.comics.org/api/series/7096/',
        'name': 'Batman',
        'year_began': 2016,
        'year_ended': null,
        'publisher': 'DC Comics',
      },
      localId: 'series-batman-2016',
    );

    expect(mapped.series.title, 'Batman');
    expect(mapped.series.startYear, 2016);
    expect(mapped.externalId, '7096');
    expect(mapped.licenseId, 'CC-BY-SA-4.0');
    expect(mapped.adapterVersion, GcdMetadataAdapter.adapterVersion);
  });

  test('maps issue display numbers without numeric coercion', () {
    final mapped = adapter.mapIssue(
      {
        'api_url': 'https://www.comics.org/api/issue/256114/',
        'number': '1A',
        'title': 'I Am Gotham',
        'publication_date': '2016-08-01',
        'barcode': '76194134123400111',
        'page_count': 32,
      },
      localId: 'issue-1a',
      localSeriesId: 'series-batman-2016',
    );

    expect(mapped.issue.displayNumber, '1A');
    expect(mapped.issue.barcode, '76194134123400111');
    expect(mapped.externalId, '256114');
  });

  test('rejects missing required fields instead of guessing schema', () {
    expect(
      () => adapter.mapSeries({'id': 1}, localId: 'series-1'),
      throwsFormatException,
    );
  });
}
