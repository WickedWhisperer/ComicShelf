import 'dart:convert';

import '../../catalogue/domain/catalogue_models.dart';
import '../../reading_orders/domain/reading_order_models.dart';
import 'sync_event.dart';

sealed class SyncEntityPayload {
  const SyncEntityPayload();

  String get entityType;

  Map<String, Object?> toJson();
}

class SyncDeletePayload extends SyncEntityPayload {
  const SyncDeletePayload(this.entityType);

  @override
  final String entityType;

  @override
  Map<String, Object?> toJson() => const {};
}

class LibraryCategoryPayload extends SyncEntityPayload {
  const LibraryCategoryPayload({
    required this.name,
    required this.position,
    required this.isHidden,
    required this.createdAt,
  });

  @override
  String get entityType => 'library_category';

  final String name;
  final int position;
  final bool isHidden;
  final int createdAt;

  @override
  Map<String, Object?> toJson() => {
    'name': name,
    'position': position,
    'isHidden': isHidden,
    'createdAt': createdAt,
  };

  factory LibraryCategoryPayload.fromJson(Map<String, Object?> json) {
    _requireKeys(json, const {'name', 'position', 'isHidden', 'createdAt'});
    return LibraryCategoryPayload(
      name: _string(json, 'name', maxLength: 200),
      position: _integer(json, 'position', min: 0),
      isHidden: _boolean(json, 'isHidden'),
      createdAt: _timestamp(json, 'createdAt'),
    );
  }
}

class LibrarySeriesPayload extends SyncEntityPayload {
  const LibrarySeriesPayload({
    required this.seriesId,
    required this.categoryId,
    required this.addedAt,
    required this.sortOrder,
    required this.pinned,
  });

  @override
  String get entityType => 'library_series';

  final String seriesId;
  final String? categoryId;
  final int addedAt;
  final int sortOrder;
  final bool pinned;

  @override
  Map<String, Object?> toJson() => {
    'seriesId': seriesId,
    'categoryId': categoryId,
    'addedAt': addedAt,
    'sortOrder': sortOrder,
    'pinned': pinned,
  };

  factory LibrarySeriesPayload.fromJson(Map<String, Object?> json) {
    _requireKeys(json, const {
      'seriesId',
      'categoryId',
      'addedAt',
      'sortOrder',
      'pinned',
    });
    return LibrarySeriesPayload(
      seriesId: _string(json, 'seriesId'),
      categoryId: _nullableString(json, 'categoryId'),
      addedAt: _timestamp(json, 'addedAt'),
      sortOrder: _integer(json, 'sortOrder', min: 0),
      pinned: _boolean(json, 'pinned'),
    );
  }
}

class LibraryIssuePayload extends SyncEntityPayload {
  const LibraryIssuePayload({
    required this.issueId,
    required this.addedAt,
    required this.personalTags,
  });

  @override
  String get entityType => 'library_issue';

  final String issueId;
  final int addedAt;
  final String? personalTags;

  @override
  Map<String, Object?> toJson() => {
    'issueId': issueId,
    'addedAt': addedAt,
    'personalTags': personalTags,
  };

  factory LibraryIssuePayload.fromJson(Map<String, Object?> json) {
    _requireKeys(json, const {'issueId', 'addedAt', 'personalTags'});
    return LibraryIssuePayload(
      issueId: _string(json, 'issueId'),
      addedAt: _timestamp(json, 'addedAt'),
      personalTags: _nullableString(json, 'personalTags', maxLength: 4000),
    );
  }
}

class UserSeriesStatePayload extends SyncEntityPayload {
  const UserSeriesStatePayload({
    required this.readingStatus,
    required this.startedAt,
    required this.completedAt,
    required this.rating,
    required this.notes,
    required this.updatedAt,
    this.baseValues = const {},
  });

  @override
  String get entityType => 'user_series_state';

  final String readingStatus;
  final int? startedAt;
  final int? completedAt;
  final double? rating;
  final String? notes;
  final int updatedAt;
  final Map<String, String?> baseValues;

  @override
  Map<String, Object?> toJson() => {
    'readingStatus': readingStatus,
    'startedAt': startedAt,
    'completedAt': completedAt,
    'rating': rating,
    'notes': notes,
    'updatedAt': updatedAt,
    'baseValues': baseValues,
  };

  factory UserSeriesStatePayload.fromJson(
    Map<String, Object?> json, {
    int schemaVersion = 1,
  }) {
    _requireVersionedKeys(
      json,
      const {
        'readingStatus',
        'startedAt',
        'completedAt',
        'rating',
        'notes',
        'updatedAt',
      },
      schemaVersion: schemaVersion,
    );
    return UserSeriesStatePayload(
      readingStatus: _enumValue(
        json,
        'readingStatus',
        SeriesReadingStatus.values.map((value) => value.name).toSet(),
      ),
      startedAt: _nullableTimestamp(json, 'startedAt'),
      completedAt: _nullableTimestamp(json, 'completedAt'),
      rating: _nullableNumber(json, 'rating', min: 0, max: 10),
      notes: _nullableString(json, 'notes', maxLength: 10000),
      updatedAt: _timestamp(json, 'updatedAt'),
      baseValues: schemaVersion >= 2
          ? _nullableStringMap(
              json,
              'baseValues',
              allowedFields: const {'notes'},
              maxLength: 10000,
            )
          : const {},
    );
  }
}

class UserIssueStatePayload extends SyncEntityPayload {
  const UserIssueStatePayload({
    required this.readStatus,
    required this.currentPage,
    required this.progress,
    required this.readAt,
    required this.rating,
    required this.notes,
    required this.ownershipStatus,
    required this.ownedFormat,
    required this.condition,
    required this.grade,
    required this.purchasePriceMinor,
    required this.purchaseCurrency,
    required this.purchaseStore,
    required this.purchaseDate,
    required this.updatedAt,
    required this.readStateIsManual,
    this.baseValues = const {},
  });

  @override
  String get entityType => 'user_issue_state';

  final String readStatus;
  final int currentPage;
  final double progress;
  final int? readAt;
  final double? rating;
  final String? notes;
  final String ownershipStatus;
  final String? ownedFormat;
  final String? condition;
  final String? grade;
  final int? purchasePriceMinor;
  final String? purchaseCurrency;
  final String? purchaseStore;
  final String? purchaseDate;
  final int updatedAt;

  /// True only for an explicit user action such as Mark Read/Unread.
  /// Automatic page progress must set this to false.
  final bool readStateIsManual;
  final Map<String, String?> baseValues;

  @override
  Map<String, Object?> toJson() => {
    'readStatus': readStatus,
    'currentPage': currentPage,
    'progress': progress,
    'readAt': readAt,
    'rating': rating,
    'notes': notes,
    'ownershipStatus': ownershipStatus,
    'ownedFormat': ownedFormat,
    'condition': condition,
    'grade': grade,
    'purchasePriceMinor': purchasePriceMinor,
    'purchaseCurrency': purchaseCurrency,
    'purchaseStore': purchaseStore,
    'purchaseDate': purchaseDate,
    'updatedAt': updatedAt,
    'readStateIsManual': readStateIsManual,
    'baseValues': baseValues,
  };

  factory UserIssueStatePayload.fromJson(
    Map<String, Object?> json, {
    int schemaVersion = 1,
  }) {
    _requireVersionedKeys(
      json,
      const {
        'readStatus',
        'currentPage',
        'progress',
        'readAt',
        'rating',
        'notes',
        'ownershipStatus',
        'ownedFormat',
        'condition',
        'grade',
        'purchasePriceMinor',
        'purchaseCurrency',
        'purchaseStore',
        'purchaseDate',
        'updatedAt',
        'readStateIsManual',
      },
      schemaVersion: schemaVersion,
    );
    final currency = _nullableString(json, 'purchaseCurrency', maxLength: 3);
    if (currency != null && !RegExp(r'^[A-Z]{3}$').hasMatch(currency)) {
      throw const FormatException('Invalid purchase currency code.');
    }
    return UserIssueStatePayload(
      readStatus: _enumValue(
        json,
        'readStatus',
        IssueReadingStatus.values.map((value) => value.name).toSet(),
      ),
      currentPage: _integer(json, 'currentPage', min: 0),
      progress: _number(json, 'progress', min: 0, max: 1),
      readAt: _nullableTimestamp(json, 'readAt'),
      rating: _nullableNumber(json, 'rating', min: 0, max: 10),
      notes: _nullableString(json, 'notes', maxLength: 10000),
      ownershipStatus: _enumValue(
        json,
        'ownershipStatus',
        IssueOwnershipStatus.values.map((value) => value.name).toSet(),
      ),
      ownedFormat: _nullableEnumValue(
        json,
        'ownedFormat',
        OwnedIssueFormat.values.map((value) => value.name).toSet(),
      ),
      condition: _nullableString(json, 'condition', maxLength: 200),
      grade: _nullableString(json, 'grade', maxLength: 100),
      purchasePriceMinor: _nullableInteger(json, 'purchasePriceMinor', min: 0),
      purchaseCurrency: currency,
      purchaseStore: _nullableString(json, 'purchaseStore', maxLength: 300),
      purchaseDate: _nullableString(json, 'purchaseDate', maxLength: 32),
      updatedAt: _timestamp(json, 'updatedAt'),
      readStateIsManual: _boolean(json, 'readStateIsManual'),
      baseValues: schemaVersion >= 2
          ? _nullableStringMap(
              json,
              'baseValues',
              allowedFields: const {
                'notes',
                'condition',
                'grade',
                'purchaseStore',
              },
              maxLength: 10000,
            )
          : const {},
    );
  }
}

class ReadSessionPayload extends SyncEntityPayload {
  const ReadSessionPayload({
    required this.issueId,
    required this.startedAt,
    required this.endedAt,
    required this.startPage,
    required this.endPage,
    required this.durationSeconds,
  });

  @override
  String get entityType => 'read_session';

  final String issueId;
  final int startedAt;
  final int? endedAt;
  final int startPage;
  final int? endPage;
  final int? durationSeconds;

  @override
  Map<String, Object?> toJson() => {
    'issueId': issueId,
    'startedAt': startedAt,
    'endedAt': endedAt,
    'startPage': startPage,
    'endPage': endPage,
    'durationSeconds': durationSeconds,
  };

  factory ReadSessionPayload.fromJson(Map<String, Object?> json) {
    _requireKeys(json, const {
      'issueId',
      'startedAt',
      'endedAt',
      'startPage',
      'endPage',
      'durationSeconds',
    });
    return ReadSessionPayload(
      issueId: _string(json, 'issueId'),
      startedAt: _timestamp(json, 'startedAt'),
      endedAt: _nullableTimestamp(json, 'endedAt'),
      startPage: _integer(json, 'startPage', min: 0),
      endPage: _nullableInteger(json, 'endPage', min: 0),
      durationSeconds: _nullableInteger(json, 'durationSeconds', min: 0),
    );
  }
}

class ReadingListPayload extends SyncEntityPayload {
  const ReadingListPayload({
    required this.title,
    required this.description,
    required this.listType,
    required this.storyArcId,
    required this.createdAt,
    required this.updatedAt,
  });

  @override
  String get entityType => 'reading_list';

  final String title;
  final String? description;
  final String listType;
  final String? storyArcId;
  final int createdAt;
  final int updatedAt;

  @override
  Map<String, Object?> toJson() => {
    'title': title,
    'description': description,
    'listType': listType,
    'storyArcId': storyArcId,
    'createdAt': createdAt,
    'updatedAt': updatedAt,
  };

  factory ReadingListPayload.fromJson(Map<String, Object?> json) {
    _requireKeys(json, const {
      'title',
      'description',
      'listType',
      'storyArcId',
      'createdAt',
      'updatedAt',
    });
    return ReadingListPayload(
      title: _string(json, 'title', maxLength: 300),
      description: _nullableString(json, 'description', maxLength: 10000),
      listType: _enumValue(
        json,
        'listType',
        ReadingListType.values.map((value) => value.name).toSet(),
      ),
      storyArcId: _nullableString(json, 'storyArcId'),
      createdAt: _timestamp(json, 'createdAt'),
      updatedAt: _timestamp(json, 'updatedAt'),
    );
  }
}

class ReadingListItemPayload extends SyncEntityPayload {
  const ReadingListItemPayload({
    required this.readingListId,
    required this.issueId,
    required this.seriesId,
    required this.seriesTitleSnapshot,
    required this.displayNumberSnapshot,
    required this.issueTitleSnapshot,
    required this.role,
    required this.isOptional,
    required this.sequenceIndex,
    required this.notes,
  });

  @override
  String get entityType => 'reading_list_item';

  final String readingListId;
  final String? issueId;
  final String? seriesId;
  final String? seriesTitleSnapshot;
  final String? displayNumberSnapshot;
  final String? issueTitleSnapshot;
  final String role;
  final bool isOptional;
  final int sequenceIndex;
  final String? notes;

  @override
  Map<String, Object?> toJson() => {
    'readingListId': readingListId,
    'issueId': issueId,
    'seriesId': seriesId,
    'seriesTitleSnapshot': seriesTitleSnapshot,
    'displayNumberSnapshot': displayNumberSnapshot,
    'issueTitleSnapshot': issueTitleSnapshot,
    'role': role,
    'isOptional': isOptional,
    'sequenceIndex': sequenceIndex,
    'notes': notes,
  };

  factory ReadingListItemPayload.fromJson(Map<String, Object?> json) {
    _requireKeys(json, const {
      'readingListId',
      'issueId',
      'seriesId',
      'seriesTitleSnapshot',
      'displayNumberSnapshot',
      'issueTitleSnapshot',
      'role',
      'isOptional',
      'sequenceIndex',
      'notes',
    });
    return ReadingListItemPayload(
      readingListId: _string(json, 'readingListId'),
      issueId: _nullableString(json, 'issueId'),
      seriesId: _nullableString(json, 'seriesId'),
      seriesTitleSnapshot: _nullableString(
        json,
        'seriesTitleSnapshot',
        maxLength: 500,
      ),
      displayNumberSnapshot: _nullableString(
        json,
        'displayNumberSnapshot',
        maxLength: 100,
      ),
      issueTitleSnapshot: _nullableString(
        json,
        'issueTitleSnapshot',
        maxLength: 500,
      ),
      role: _enumValue(
        json,
        'role',
        ReadingEntryRole.values.map((value) => value.name).toSet(),
      ),
      isOptional: _boolean(json, 'isOptional'),
      sequenceIndex: _integer(json, 'sequenceIndex', min: 0),
      notes: _nullableString(json, 'notes', maxLength: 10000),
    );
  }
}

class ReadingListRevisionItemPayload {
  const ReadingListRevisionItemPayload({
    required this.id,
    required this.issueId,
    required this.seriesId,
    required this.seriesTitleSnapshot,
    required this.displayNumberSnapshot,
    required this.issueTitleSnapshot,
    required this.role,
    required this.isOptional,
    required this.sequenceIndex,
    required this.notes,
  });

  final String id;
  final String? issueId;
  final String? seriesId;
  final String? seriesTitleSnapshot;
  final String? displayNumberSnapshot;
  final String? issueTitleSnapshot;
  final String role;
  final bool isOptional;
  final int sequenceIndex;
  final String? notes;

  Map<String, Object?> toJson() => {
    'id': id,
    'issueId': issueId,
    'seriesId': seriesId,
    'seriesTitleSnapshot': seriesTitleSnapshot,
    'displayNumberSnapshot': displayNumberSnapshot,
    'issueTitleSnapshot': issueTitleSnapshot,
    'role': role,
    'isOptional': isOptional,
    'sequenceIndex': sequenceIndex,
    'notes': notes,
  };

  factory ReadingListRevisionItemPayload.fromJson(Map<String, Object?> json) {
    _requireKeys(json, const {
      'id',
      'issueId',
      'seriesId',
      'seriesTitleSnapshot',
      'displayNumberSnapshot',
      'issueTitleSnapshot',
      'role',
      'isOptional',
      'sequenceIndex',
      'notes',
    });
    return ReadingListRevisionItemPayload(
      id: _string(json, 'id'),
      issueId: _nullableString(json, 'issueId'),
      seriesId: _nullableString(json, 'seriesId'),
      seriesTitleSnapshot: _nullableString(
        json,
        'seriesTitleSnapshot',
        maxLength: 500,
      ),
      displayNumberSnapshot: _nullableString(
        json,
        'displayNumberSnapshot',
        maxLength: 100,
      ),
      issueTitleSnapshot: _nullableString(
        json,
        'issueTitleSnapshot',
        maxLength: 500,
      ),
      role: _enumValue(
        json,
        'role',
        ReadingEntryRole.values.map((value) => value.name).toSet(),
      ),
      isOptional: _boolean(json, 'isOptional'),
      sequenceIndex: _integer(json, 'sequenceIndex', min: 0),
      notes: _nullableString(json, 'notes', maxLength: 10000),
    );
  }
}

/// A complete ordered snapshot. One event replaces the entire list atomically;
/// item-level last-write-wins is intentionally not used for reorder operations.
class ReadingListRevisionPayload extends SyncEntityPayload {
  const ReadingListRevisionPayload({
    required this.revision,
    required this.items,
  });

  @override
  String get entityType => 'reading_list_revision';

  final int revision;
  final List<ReadingListRevisionItemPayload> items;

  @override
  Map<String, Object?> toJson() => {
    'revision': revision,
    'items': items.map((item) => item.toJson()).toList(growable: false),
  };

  factory ReadingListRevisionPayload.fromJson(Map<String, Object?> json) {
    _requireKeys(json, const {'revision', 'items'});
    final revision = _integer(json, 'revision', min: 1);
    final rawItems = json['items'];
    if (rawItems is! List || rawItems.length > 500) {
      throw const FormatException('Invalid reading-list revision items.');
    }
    final items = rawItems
        .map((raw) {
          if (raw is! Map) {
            throw const FormatException('Invalid reading-list revision item.');
          }
          return ReadingListRevisionItemPayload.fromJson(
            Map<String, Object?>.from(raw),
          );
        })
        .toList(growable: false);
    final ids = items.map((item) => item.id).toSet();
    final positions = items.map((item) => item.sequenceIndex).toSet();
    if (ids.length != items.length ||
        positions.length != items.length ||
        items.any((item) => item.sequenceIndex >= items.length) ||
        positions.length != items.length) {
      throw const FormatException(
        'Reading-list revision items must have unique contiguous positions and IDs.',
      );
    }
    final encodedSize = utf8
        .encode(
          jsonEncode({
            'revision': revision,
            'items': items.map((item) => item.toJson()).toList(growable: false),
          }),
        )
        .length;
    if (encodedSize > 200 * 1024) {
      throw const FormatException(
        'Reading-list revision exceeds the payload size limit.',
      );
    }
    return ReadingListRevisionPayload(revision: revision, items: items);
  }
}

class ComicBookmarkPayload extends SyncEntityPayload {
  const ComicBookmarkPayload({
    required this.contentSha256,
    required this.pageIndex,
    required this.label,
    required this.createdAt,
  });

  @override
  String get entityType => 'comic_bookmark';

  final String contentSha256;
  final int pageIndex;
  final String label;
  final int createdAt;

  @override
  Map<String, Object?> toJson() => {
    'contentSha256': contentSha256,
    'pageIndex': pageIndex,
    'label': label,
    'createdAt': createdAt,
  };

  factory ComicBookmarkPayload.fromJson(Map<String, Object?> json) {
    _requireKeys(json, const {
      'contentSha256',
      'pageIndex',
      'label',
      'createdAt',
    });
    final fingerprint = _string(json, 'contentSha256', maxLength: 64);
    if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(fingerprint)) {
      throw const FormatException('Invalid comic content SHA-256 fingerprint.');
    }
    return ComicBookmarkPayload(
      contentSha256: fingerprint,
      pageIndex: _integer(json, 'pageIndex', min: 0),
      label: _string(json, 'label', maxLength: 500, allowEmpty: true),
      createdAt: _timestamp(json, 'createdAt'),
    );
  }
}

class SyncPayloadCodecRegistry {
  const SyncPayloadCodecRegistry();

  static const supportedEntityTypes = {
    'library_category',
    'library_series',
    'library_issue',
    'user_series_state',
    'user_issue_state',
    'read_session',
    'reading_list',
    'reading_list_item',
    'reading_list_revision',
    'comic_bookmark',
  };

  Map<String, Object?> encode(
    SyncEntityPayload payload, {
    int schemaVersion = 1,
  }) {
    _requireVersion(schemaVersion);
    if (!supportedEntityTypes.contains(payload.entityType)) {
      throw FormatException('Unsupported sync entity: ${payload.entityType}');
    }
    if (payload is SyncDeletePayload) return const {};
    final json = payload.toJson();
    if (schemaVersion == 1) json.remove('baseValues');
    final normalized = _decodePayload(
      payload.entityType,
      json,
      schemaVersion: schemaVersion,
    ).toJson();
    if (schemaVersion == 1) normalized.remove('baseValues');
    return normalized;
  }

  SyncEntityPayload decodeEvent(SyncEvent event) {
    _requireVersion(event.schemaVersion);
    if (!supportedEntityTypes.contains(event.entityType)) {
      throw FormatException('Unsupported sync entity: ${event.entityType}');
    }
    if (event.entityType == 'reading_list_revision' &&
        event.operation == SyncOperation.delete) {
      throw const FormatException(
        'Reading-list revisions are complete upsert snapshots, not deletable entities.',
      );
    }
    if (event.operation == SyncOperation.delete) {
      if (event.payload.isNotEmpty) {
        throw const FormatException(
          'Delete events must have an empty payload.',
        );
      }
      return SyncDeletePayload(event.entityType);
    }

    return _decodePayload(
      event.entityType,
      event.payload,
      schemaVersion: event.schemaVersion,
    );
  }

  void _requireVersion(int version) {
    if (version != 1 && version != 2) {
      throw FormatException(
        'Unsupported sync payload schema version: $version',
      );
    }
  }
}

SyncEntityPayload _decodePayload(
  String entityType,
  Map<String, Object?> payload, {
  int schemaVersion = 1,
}) {
  return switch (entityType) {
    'library_category' => LibraryCategoryPayload.fromJson(payload),
    'library_series' => LibrarySeriesPayload.fromJson(payload),
    'library_issue' => LibraryIssuePayload.fromJson(payload),
    'user_series_state' => UserSeriesStatePayload.fromJson(
      payload,
      schemaVersion: schemaVersion,
    ),
    'user_issue_state' => UserIssueStatePayload.fromJson(
      payload,
      schemaVersion: schemaVersion,
    ),
    'read_session' => ReadSessionPayload.fromJson(payload),
    'reading_list' => ReadingListPayload.fromJson(payload),
    'reading_list_item' => ReadingListItemPayload.fromJson(payload),
    'reading_list_revision' => ReadingListRevisionPayload.fromJson(payload),
    'comic_bookmark' => ComicBookmarkPayload.fromJson(payload),
    _ => throw FormatException('Unsupported sync entity: $entityType'),
  };
}

void _requireKeys(Map<String, Object?> json, Set<String> expected) {
  if (json.length != expected.length ||
      !expected.every((key) => json.containsKey(key))) {
    throw const FormatException('Sync payload fields do not match its schema.');
  }
}

void _requireVersionedKeys(
  Map<String, Object?> json,
  Set<String> baseKeys, {
  required int schemaVersion,
}) {
  final expected = {...baseKeys};
  if (schemaVersion >= 2) expected.add('baseValues');
  _requireKeys(json, expected);
}

Map<String, String?> _nullableStringMap(
  Map<String, Object?> json,
  String key, {
  required Set<String> allowedFields,
  required int maxLength,
}) {
  final raw = json[key];
  if (raw is! Map) {
    throw FormatException('Invalid sync field-base map: $key');
  }
  final result = <String, String?>{};
  for (final entry in raw.entries) {
    if (entry.key is! String || !allowedFields.contains(entry.key)) {
      throw FormatException(
        'Unsupported sync field-base key: ' + entry.key.toString(),
      );
    }
    final value = entry.value;
    if (value != null && (value is! String || value.length > maxLength)) {
      throw FormatException(
        'Invalid sync field-base value: ' + entry.key.toString(),
      );
    }
    result[entry.key as String] = value as String?;
  }
  if (result.keys.toSet().length != allowedFields.length ||
      !allowedFields.every(result.containsKey)) {
    throw FormatException('Incomplete sync field-base map: ' + key);
  }
  return result;
}

String _string(
  Map<String, Object?> json,
  String key, {
  int maxLength = 500,
  bool allowEmpty = false,
}) {
  final value = json[key];
  if (value is! String ||
      value.length > maxLength ||
      (!allowEmpty && value.trim().isEmpty)) {
    throw FormatException('Invalid sync string field: $key');
  }
  return value;
}

String? _nullableString(
  Map<String, Object?> json,
  String key, {
  int maxLength = 500,
}) {
  if (json[key] == null) return null;
  return _string(json, key, maxLength: maxLength, allowEmpty: true);
}

int _integer(Map<String, Object?> json, String key, {required int min}) {
  final value = json[key];
  if (value is! int || value < min) {
    throw FormatException('Invalid sync integer field: $key');
  }
  return value;
}

int? _nullableInteger(
  Map<String, Object?> json,
  String key, {
  required int min,
}) {
  if (json[key] == null) return null;
  return _integer(json, key, min: min);
}

int _timestamp(Map<String, Object?> json, String key) =>
    _integer(json, key, min: 0);

int? _nullableTimestamp(Map<String, Object?> json, String key) =>
    _nullableInteger(json, key, min: 0);

bool _boolean(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! bool) throw FormatException('Invalid sync boolean field: $key');
  return value;
}

double _number(
  Map<String, Object?> json,
  String key, {
  required double min,
  required double max,
}) {
  final value = json[key];
  if (value is! num || !value.isFinite || value < min || value > max) {
    throw FormatException('Invalid sync number field: $key');
  }
  return value.toDouble();
}

double? _nullableNumber(
  Map<String, Object?> json,
  String key, {
  required double min,
  required double max,
}) {
  if (json[key] == null) return null;
  return _number(json, key, min: min, max: max);
}

String _enumValue(Map<String, Object?> json, String key, Set<String> allowed) {
  final value = _string(json, key);
  if (!allowed.contains(value)) {
    throw FormatException('Unsupported sync enum value: $key');
  }
  return value;
}

String? _nullableEnumValue(
  Map<String, Object?> json,
  String key,
  Set<String> allowed,
) {
  if (json[key] == null) return null;
  return _enumValue(json, key, allowed);
}
