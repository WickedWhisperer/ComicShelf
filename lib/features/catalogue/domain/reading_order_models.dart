import 'event_models.dart';

class ReadingOrder {
  const ReadingOrder({
    required this.id,
    required this.title,
    this.description,
    this.sourceName = 'Manual',
    this.sourceVersion,
    this.attribution,
    this.sourceUrl,
    this.updatedAt,
  });

  final String id;
  final String title;
  final String? description;
  final String sourceName;
  final String? sourceVersion;
  final String? attribution;
  final String? sourceUrl;
  final DateTime? updatedAt;
}

class ReadingOrderEntry {
  const ReadingOrderEntry({
    required this.id,
    required this.readingOrderId,
    required this.position,
    required this.displayLabel,
    this.issueId,
    this.role = EventIssueRole.main,
    this.notes,
  });

  final String id;
  final String readingOrderId;
  final String? issueId;
  final int position;
  final EventIssueRole role;
  final String displayLabel;
  final String? notes;

  bool get isUnmatched => issueId == null;
}

class ReadingOrderEntryProgress {
  const ReadingOrderEntryProgress({
    required this.entryId,
    required this.completedAt,
  });

  final String entryId;
  final DateTime completedAt;
}
