enum SeriesReadingStatus { planned, reading, onHold, dropped, completed }

enum IssueReadingStatus { unread, inProgress, read }

enum IssueOwnershipStatus { notOwned, wanted, owned, borrowed, sold }

enum OwnedIssueFormat {
  physicalSingleIssue,
  digitalFile,
  tradePaperback,
  hardcover,
  omnibus,
  signedCopy,
  custom,
}

enum CreatorCreditRole {
  writer,
  penciller,
  inker,
  colorist,
  letterer,
  coverArtist,
  editor,
  translator,
  other,
}

class Publisher {
  const Publisher({
    required this.id,
    required this.name,
    required this.slug,
    this.country,
    this.website,
  });

  final String id;
  final String name;
  final String slug;
  final String? country;
  final String? website;
}

class Imprint {
  const Imprint({
    required this.id,
    required this.publisherId,
    required this.name,
    this.startYear,
    this.endYear,
  });

  final String id;
  final String publisherId;
  final String name;
  final int? startYear;
  final int? endYear;
}

class Creator {
  const Creator({
    required this.id,
    required this.displayName,
    required this.sortName,
    this.biography,
    this.birthDate,
    this.deathDate,
  });

  final String id;
  final String displayName;
  final String sortName;
  final String? biography;
  final String? birthDate;
  final String? deathDate;
}

class ComicSeries {
  const ComicSeries({
    required this.id,
    required this.title,
    required this.sortTitle,
    this.publisherId,
    this.imprintId,
    this.volume,
    this.startYear,
    this.endYear,
    this.seriesType = 'ongoing',
    this.publicationStatus = 'unknown',
    this.description,
  });

  final String id;
  final String title;
  final String sortTitle;
  final String? publisherId;
  final String? imprintId;
  final String? volume;
  final int? startYear;
  final int? endYear;
  final String seriesType;
  final String publicationStatus;
  final String? description;
}

class ComicIssue {
  const ComicIssue({
    required this.id,
    required this.seriesId,
    required this.displayNumber,
    this.numberSort,
    this.title,
    this.coverDate,
    this.storeDate,
    this.releaseDate,
    this.volume,
    this.barcode,
    this.description,
    this.pageCount,
    this.publicationStatus = 'unknown',
  });

  final String id;
  final String seriesId;
  final String displayNumber;
  final double? numberSort;
  final String? title;
  final String? coverDate;
  final String? storeDate;
  final String? releaseDate;
  final String? volume;
  final String? barcode;
  final String? description;
  final int? pageCount;
  final String publicationStatus;
}

class IssueVariant {
  const IssueVariant({
    required this.id,
    required this.baseIssueId,
    required this.variantIssueId,
    this.variantCode,
    this.coverDescription,
    this.ratio,
    this.printing,
  });

  final String id;
  final String baseIssueId;
  final String variantIssueId;
  final String? variantCode;
  final String? coverDescription;
  final String? ratio;
  final int? printing;
}

class ComicEdition {
  const ComicEdition({
    required this.id,
    required this.title,
    required this.format,
    this.publisherId,
    this.isbn,
    this.upc,
    this.releaseDate,
    this.pageCount,
    this.description,
  });

  final String id;
  final String title;
  final String format;
  final String? publisherId;
  final String? isbn;
  final String? upc;
  final String? releaseDate;
  final int? pageCount;
  final String? description;
}

class SeriesTrackingState {
  const SeriesTrackingState({
    required this.seriesId,
    required this.status,
    this.startedAt,
    this.completedAt,
    this.rating,
    this.notes,
  });

  final String seriesId;
  final SeriesReadingStatus status;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final double? rating;
  final String? notes;
}

class IssueTrackingState {
  const IssueTrackingState({
    required this.issueId,
    required this.readStatus,
    this.currentPage = 0,
    this.progress = 0,
    this.readAt,
    this.rating,
    this.notes,
    this.ownershipStatus = IssueOwnershipStatus.notOwned,
    this.ownedFormat,
    this.condition,
    this.grade,
    this.purchasePriceMinor,
    this.purchaseCurrency,
    this.purchaseStore,
    this.purchaseDate,
    this.readStateIsManual = false,
  });

  final String issueId;
  final IssueReadingStatus readStatus;
  final int currentPage;
  final double progress;
  final DateTime? readAt;
  final double? rating;
  final String? notes;
  final IssueOwnershipStatus ownershipStatus;
  final OwnedIssueFormat? ownedFormat;
  final String? condition;
  final String? grade;
  final int? purchasePriceMinor;
  final String? purchaseCurrency;
  final String? purchaseStore;
  final DateTime? purchaseDate;

  /// True only when read/unread was changed by an explicit user action.
  /// Reader page-progress updates must leave this false.
  final bool readStateIsManual;
}
