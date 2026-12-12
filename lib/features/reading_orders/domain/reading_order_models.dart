enum ReadingListType { custom, event, pull, wishlist }

enum ReadingEntryRole {
  prologue,
  main,
  tieIn,
  epilogue,
  optional,
  oneShot,
  annual,
  unknown,
}

class StoryArc {
  const StoryArc({
    required this.id,
    required this.title,
    this.description,
    this.publisherId,
    this.startDate,
    this.endDate,
    this.sourceProvider,
    this.sourceUrl,
  });

  final String id;
  final String title;
  final String? description;
  final String? publisherId;
  final String? startDate;
  final String? endDate;
  final String? sourceProvider;
  final String? sourceUrl;
}

class ReadingList {
  const ReadingList({
    required this.id,
    required this.title,
    required this.type,
    this.description,
    this.storyArcId,
  });

  final String id;
  final String title;
  final ReadingListType type;
  final String? description;
  final String? storyArcId;
}

class ReadingOrderEntry {
  const ReadingOrderEntry({
    required this.id,
    required this.readingListId,
    required this.sequenceIndex,
    required this.role,
    this.issueId,
    this.seriesId,
    this.seriesTitle,
    this.displayNumber,
    this.issueTitle,
    this.optional = false,
    this.notes,
    this.isMissing = false,
    this.isRead = false,
  });

  final String id;
  final String readingListId;
  final int sequenceIndex;
  final ReadingEntryRole role;
  final String? issueId;
  final String? seriesId;
  final String? seriesTitle;
  final String? displayNumber;
  final String? issueTitle;
  final bool optional;
  final String? notes;
  final bool isMissing;
  final bool isRead;
}
