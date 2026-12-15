enum EventIssueRole {
  main,
  tieIn,
  prologue,
  epilogue,
  recap,
  optional,
  alternatePath,
}

class StoryArc {
  const StoryArc({
    required this.id,
    required this.title,
    this.description,
    this.startYear,
    this.endYear,
  });

  final String id;
  final String title;
  final String? description;
  final int? startYear;
  final int? endYear;
}

class ComicEvent {
  const ComicEvent({
    required this.id,
    required this.title,
    this.description,
    this.startYear,
    this.endYear,
  });

  final String id;
  final String title;
  final String? description;
  final int? startYear;
  final int? endYear;
}

class StoryArcIssue {
  const StoryArcIssue({
    required this.arcId,
    required this.issueId,
    required this.position,
    this.notes,
  });

  final String arcId;
  final String issueId;
  final int position;
  final String? notes;
}

class ComicEventIssue {
  const ComicEventIssue({
    required this.eventId,
    required this.issueId,
    required this.position,
    required this.role,
    this.notes,
  });

  final String eventId;
  final String issueId;
  final int position;
  final EventIssueRole role;
  final String? notes;
}
