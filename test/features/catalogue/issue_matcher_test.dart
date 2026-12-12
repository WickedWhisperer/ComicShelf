import 'package:comic_shelf/features/catalogue/domain/catalogue_models.dart';
import 'package:comic_shelf/features/catalogue/domain/issue_matcher.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const series = ComicSeries(
    id: 'batman-2016',
    title: 'Batman',
    sortTitle: 'Batman',
    publisherId: 'dc',
    volume: '3',
    startYear: 2016,
  );
  const issueOne = ComicIssue(
    id: 'batman-2016-1',
    seriesId: 'batman-2016',
    displayNumber: '1',
    title: 'I Am Gotham',
    coverDate: '2016-08-01',
  );

  test('exact provider identity is a decisive match', () {
    final candidate = CatalogueIssueCandidate(
      issue: issueOne,
      series: series,
      providerIds: const {'gcd': 'issue-123'},
    );
    final result = rankIssueMatches(
      const IssueMatchInput(provider: 'gcd', externalId: 'issue-123'),
      [candidate],
    );

    expect(result.autoMatch?.candidate.issue.id, issueOne.id);
    expect(result.autoMatch?.score, 100);
  });

  test('same issue number in another run is not enough to auto-match', () {
    const reboot = ComicSeries(
      id: 'batman-2025',
      title: 'Batman',
      sortTitle: 'Batman',
      publisherId: 'dc',
      volume: '4',
      startYear: 2025,
    );
    const rebootIssue = ComicIssue(
      id: 'batman-2025-1',
      seriesId: 'batman-2025',
      displayNumber: '1',
      title: 'Dark Prisons',
      coverDate: '2025-03-01',
    );
    final candidates = [
      CatalogueIssueCandidate(issue: issueOne, series: series, publisher: 'DC'),
      CatalogueIssueCandidate(
        issue: rebootIssue,
        series: reboot,
        publisher: 'DC',
      ),
    ];
    final result = rankIssueMatches(
      const IssueMatchInput(
        seriesTitle: 'Batman',
        publisher: 'DC',
        startYear: 2025,
        displayNumber: '1',
      ),
      candidates,
    );

    expect(result.rankedCandidates, hasLength(2));
    expect(result.autoMatch, isNull);
  });


  test('barcode match cannot override a conflicting series identity', () {
    final candidate = CatalogueIssueCandidate(
      issue: issueOne,
      series: series,
      barcode: '123456789',
    );
    final result = rankIssueMatches(
      const IssueMatchInput(
        barcode: '123456789',
        seriesTitle: 'Superman',
        displayNumber: '1',
      ),
      [candidate],
    );

    expect(result.rankedCandidates.single.score, 95);
    expect(result.rankedCandidates.single.mismatches, contains('series title'));
    expect(result.autoMatch, isNull);
  });

  test('display-number suffixes are matched exactly', () {
    final base = CatalogueIssueCandidate(issue: issueOne, series: series);
    final result = rankIssueMatches(
      const IssueMatchInput(seriesTitle: 'Batman', displayNumber: '1A'),
      [base],
    );

    expect(result.rankedCandidates.single.mismatches, contains('issue number'));
    expect(result.autoMatch, isNull);
  });
}
