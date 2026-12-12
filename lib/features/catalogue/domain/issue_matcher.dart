import 'catalogue_models.dart';

class IssueMatchInput {
  const IssueMatchInput({
    this.provider,
    this.externalId,
    this.barcode,
    this.seriesTitle,
    this.publisher,
    this.imprint,
    this.startYear,
    this.volume,
    this.displayNumber,
    this.issueTitle,
    this.coverDate,
    this.creators = const {},
  });

  final String? provider;
  final String? externalId;
  final String? barcode;
  final String? seriesTitle;
  final String? publisher;
  final String? imprint;
  final int? startYear;
  final String? volume;
  final String? displayNumber;
  final String? issueTitle;
  final String? coverDate;
  final Set<String> creators;
}

class CatalogueIssueCandidate extends IssueMatchInput {
  // ignore: use_super_parameters
  CatalogueIssueCandidate({
    required this.issue,
    required this.series,
    this.providerIds = const {},
    String? barcode,
    String? publisher,
    String? imprint,
    Set<String> creators = const {},
  }) : super(
         seriesTitle: series.title,
         startYear: series.startYear,
         volume: series.volume,
         displayNumber: issue.displayNumber,
         issueTitle: issue.title,
         coverDate: issue.coverDate,
         barcode: barcode,
         publisher: publisher,
         imprint: imprint,
         creators: creators,
       );

  final ComicIssue issue;
  final ComicSeries series;
  final Map<String, String> providerIds;
}

class MatchCandidate {
  const MatchCandidate({
    required this.candidate,
    required this.score,
    required this.matchedFields,
    required this.mismatches,
  });

  final CatalogueIssueCandidate candidate;
  final int score;
  final List<String> matchedFields;
  final List<String> mismatches;
}

class IssueMatchResult {
  const IssueMatchResult({
    required this.rankedCandidates,
    required this.autoMatch,
  });

  final List<MatchCandidate> rankedCandidates;
  final MatchCandidate? autoMatch;
}

String _normalize(String? value) =>
    (value ?? '').trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '');

IssueMatchResult rankIssueMatches(
  IssueMatchInput input,
  List<CatalogueIssueCandidate> candidates, {
  int autoMatchThreshold = 85,
  int minimumLead = 15,
}) {
  final ranked = candidates.map((candidate) {
    var score = 0;
    final matched = <String>[];
    final mismatches = <String>[];

    final external = input.externalId;
    if (external != null &&
        external.isNotEmpty &&
        input.provider != null &&
        candidate.providerIds[input.provider] == external) {
      score = 100;
      matched.add('provider ID');
    } else {
      if (_normalize(input.barcode).isNotEmpty &&
          _normalize(input.barcode) == _normalize(candidate.barcode)) {
        score += 95;
        matched.add('barcode');
      } else if (_normalize(input.barcode).isNotEmpty &&
          _normalize(candidate.barcode).isNotEmpty) {
        mismatches.add('barcode');
      }

      void compare(String label, String? left, String? right, int weight) {
        final a = _normalize(left);
        final b = _normalize(right);
        if (a.isEmpty || b.isEmpty) return;
        if (a == b) {
          score += weight;
          matched.add(label);
        } else {
          mismatches.add(label);
        }
      }

      compare('series title', input.seriesTitle, candidate.seriesTitle, 30);
      compare('publisher', input.publisher, candidate.publisher, 10);
      compare('imprint', input.imprint, candidate.imprint, 5);
      compare('volume', input.volume, candidate.volume, 5);
      compare('issue number', input.displayNumber, candidate.displayNumber, 25);
      compare('issue title', input.issueTitle, candidate.issueTitle, 10);
      compare('cover date', input.coverDate, candidate.coverDate, 10);

      if (input.startYear != null && candidate.startYear != null) {
        if (input.startYear == candidate.startYear) {
          score += 10;
          matched.add('series year');
        } else {
          mismatches.add('series year');
        }
      }

      if (input.creators.isNotEmpty && candidate.creators.isNotEmpty) {
        final overlap = input.creators.intersection(candidate.creators).length;
        if (overlap > 0) {
          score += 5;
          matched.add('creator overlap');
        } else {
          mismatches.add('creators');
        }
      }
    }

    return MatchCandidate(
      candidate: candidate,
      score: score.clamp(0, 100).toInt(),
      matchedFields: List.unmodifiable(matched),
      mismatches: List.unmodifiable(mismatches),
    );
  }).toList()..sort((a, b) => b.score.compareTo(a.score));

  MatchCandidate? autoMatch;
  if (ranked.isNotEmpty && ranked.first.score >= autoMatchThreshold) {
    final runnerUp = ranked.length > 1 ? ranked[1].score : 0;
    const identityFields = {
      'series title',
      'publisher',
      'imprint',
      'series year',
      'issue number',
    };
    final hasIdentityConflict = ranked.first.mismatches.any(
      identityFields.contains,
    );
    if (ranked.first.score - runnerUp >= minimumLead &&
        !hasIdentityConflict) {
      autoMatch = ranked.first;
    }
  }

  return IssueMatchResult(
    rankedCandidates: List.unmodifiable(ranked),
    autoMatch: autoMatch,
  );
}
