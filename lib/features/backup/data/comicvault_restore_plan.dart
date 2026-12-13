import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';

import '../../library/data/comic_shelf_database.dart';
import 'comicvault_restore_preview.dart';

enum ComicVaultRestoreMode { merge, replace }

class ComicVaultRestoreConflict {
  const ComicVaultRestoreConflict({
    required this.dataset,
    required this.record,
    required this.reason,
  });

  final String dataset;
  final String record;
  final String reason;

  @override
  String toString() => '$dataset · $record: $reason';
}

class ComicVaultRestoreOperation {
  const ComicVaultRestoreOperation({
    required this.table,
    required this.identity,
    required this.identityColumns,
    required this.values,
    this.localFileId,
    this.isUpdate = false,
  });

  final String table;
  final List<Object?> identity;
  final List<String> identityColumns;
  final Map<String, Object?> values;
  final String? localFileId;
  final bool isUpdate;
}

class ComicVaultRestorePlan {
  ComicVaultRestorePlan({
    required this.mode,
    required this.databaseFingerprint,
    required this.operations,
    required this.conflicts,
    required this.unmatchedFileRecords,
    required this.ambiguousFileRecords,
    required this.matchedLocalFileIds,
    required this.preservedCategoryIds,
    required this.deleteCounts,
    required this.preservedLocalFileCount,
  });

  final ComicVaultRestoreMode mode;
  final String databaseFingerprint;
  final List<ComicVaultRestoreOperation> operations;
  final List<ComicVaultRestoreConflict> conflicts;
  final int unmatchedFileRecords;
  final int ambiguousFileRecords;
  final Set<String> matchedLocalFileIds;
  final Set<String> preservedCategoryIds;
  final Map<String, int> deleteCounts;
  final int preservedLocalFileCount;

  bool get canApply => conflicts.isEmpty && ambiguousFileRecords == 0;
  int get insertCount => operations.where((item) => !item.isUpdate).length;
  int get updateCount => operations.where((item) => item.isUpdate).length;
  int get deleteCount =>
      deleteCounts.values.fold(0, (total, count) => total + count);
}

class ComicVaultRestorePlanner {
  const ComicVaultRestorePlanner({required this.database});

  final ComicShelfDatabase database;

  static const replaceDeleteOrder = <String>[
    'metadata_field_candidate',
    'metadata_field_provenance',
    'reading_list_item',
    'reading_list',
    'story_arc_issue',
    'story_arc',
    'read_session',
    'user_issue_state',
    'user_series_state',
    'library_issue',
    'library_series',
    'issue_credit',
    'issue_variant',
    'edition_issue',
    'external_identifier',
    'issue',
    'edition',
    'series',
    'imprint',
    'creator',
    'publisher',
    'source_saved_searches',
    'comic_sources',
    'metadata_provider_config',
    'library_preferences',
  ];

  static const _replaceManagedTables = <String>{
    'creator',
    'edition',
    'edition_issue',
    'external_identifier',
    'imprint',
    'issue',
    'issue_credit',
    'issue_variant',
    'library_categories',
    'library_issue',
    'library_preferences',
    'library_series',
    'metadata_field_candidate',
    'metadata_field_provenance',
    'metadata_provider_config',
    'publisher',
    'read_session',
    'reading_list',
    'reading_list_item',
    'series',
    'source_saved_searches',
    'comic_sources',
    'story_arc',
    'story_arc_issue',
    'user_issue_state',
    'user_series_state',
  };

  static const _fingerprintTables = <String>[
    'comic_category_assignments',
    'metadata_field_candidate',
    'metadata_field_provenance',
    'comic_reader_bookmarks',
    'comic_reader_progress',
    'creator',
    'edition',
    'edition_issue',
    'external_identifier',
    'imprint',
    'issue',
    'issue_credit',
    'issue_variant',
    'library_categories',
    'library_issue',
    'library_preferences',
    'library_series',
    'local_comics',
    'local_file_link',
    'metadata_provider_config',
    'publisher',
    'read_session',
    'reading_list',
    'reading_list_item',
    'series',
    'source_saved_searches',
    'comic_sources',
    'story_arc',
    'story_arc_issue',
    'user_issue_state',
    'user_series_state',
  ];

  Future<ComicVaultRestorePlan> build(
    ComicVaultRestorePreview preview, {
    required ComicVaultRestoreMode mode,
  }) async {
    final operations = <ComicVaultRestoreOperation>[];
    final conflicts = <ComicVaultRestoreConflict>[];
    var unmatchedFiles = 0;
    var ambiguousFiles = 0;
    late String fingerprint;
    final matchedLocalFileIds = <String>{};
    final preservedCategoryIds = <String>{};
    late Map<String, int> deleteCounts;
    var preservedLocalFileCount = 0;

    await database.transaction(() async {
      final localFiles = await _localFileMatches();
      final unmatchedBefore = preview.unmatchedFileRecords;
      final ambiguousBefore = preview.ambiguousRecords;

      void add(
        String path,
        String table,
        List<String> identityColumns,
        List<Map<String, Object?>> rows, {
        Map<String, Object?> Function(Map<String, Object?> row)? transform,
      }) {
        for (final row in rows) {
          final values = transform == null ? row : transform(row);
          final identity = [
            for (final column in identityColumns) values[column],
          ];
          if (identity.any((value) => value == null)) {
            conflicts.add(
              ComicVaultRestoreConflict(
                dataset: path,
                record: jsonEncode(identity),
                reason: 'Stable identity is incomplete.',
              ),
            );
            continue;
          }
          operations.add(
            ComicVaultRestoreOperation(
              table: table,
              identity: List.unmodifiable(identity),
              identityColumns: List.unmodifiable(identityColumns),
              values: Map.unmodifiable(values),
            ),
          );
        }
      }

      List<Map<String, Object?>> list(String path) =>
          (preview.validation.datasets[path]! as List<dynamic>)
              .cast<Map<String, Object?>>()
              .toList(growable: false);

      Map<String, dynamic> group(String path) =>
          preview.validation.datasets[path]! as Map<String, dynamic>;

      add('publishers', 'publisher', ['id'], list('data/publishers.json'));
      add('imprints', 'imprint', ['id'], list('data/imprints.json'));
      add('creators', 'creator', ['id'], list('data/creators.json'));
      add('series', 'series', ['id'], list('data/series.json'));
      add('issues', 'issue', ['id'], list('data/issues.json'));
      add('issue variants', 'issue_variant', [
        'id',
      ], list('data/issue_variants.json'));
      add('editions', 'edition', ['id'], list('data/editions.json'));
      add('edition issues', 'edition_issue', [
        'edition_id',
        'issue_id',
      ], list('data/edition_issues.json'));
      add('issue credits', 'issue_credit', [
        'issue_id',
        'creator_id',
        'role',
      ], list('data/issue_credits.json'));
      add('external identifiers', 'external_identifier', [
        'id',
      ], list('data/external_identifiers.json'));
      add('story arcs', 'story_arc', ['id'], list('data/story_arcs.json'));
      add('story arc issues', 'story_arc_issue', [
        'id',
      ], list('data/story_arc_issues.json'));
      add('read sessions', 'read_session', [
        'id',
      ], list('data/read_sessions.json'));
      add(
        'source repositories',
        'comic_sources',
        ['id'],
        list('data/source_repositories.json'),
        transform: (row) => {
          'id': row['id'],
          'name': row['name'],
          'kind': row['kind'],
          'base_uri': row['baseUri'],
          'is_enabled': row['isEnabled'],
          'added_at': row['addedAt'],
        },
      );

      final library = group('data/user_library.json');
      add('library categories', 'library_categories', [
        'id',
      ], _asRows(library['categories']));
      add('library series', 'library_series', [
        'id',
      ], _asRows(library['series']));
      add('library issues', 'library_issue', [
        'id',
      ], _asRows(library['issues']));

      final tracking = group('data/tracking.json');
      add('series tracking', 'user_series_state', [
        'series_id',
      ], _asRows(tracking['series']));
      add('issue tracking', 'user_issue_state', [
        'issue_id',
      ], _asRows(tracking['issues']));

      final lists = group('data/lists.json');
      add('reading lists', 'reading_list', ['id'], _asRows(lists['lists']));
      add('reading list items', 'reading_list_item', [
        'id',
      ], _asRows(lists['items']));

      final settings = group('data/settings.json');
      add(
        'preferences',
        'library_preferences',
        ['preference_key'],
        _asRows(settings['preferences']),
        transform: (row) => {
          'preference_key': row['key'],
          'preference_value': row['value'],
        },
      );
      add('metadata providers', 'metadata_provider_config', [
        'id',
      ], _asRows(settings['metadataProviders']));
      add(
        'saved source searches',
        'source_saved_searches',
        ['id'],
        _asRows(settings['savedSourceSearches']),
        transform: (row) => {
          'id': row['id'],
          'source_id': row['sourceId'],
          'query': row['query'],
          'created_at': row['createdAt'],
        },
      );

      final localRows = _asRows(library['localComics']);
      for (final row in localRows) {
        final hash = row['contentSha256'] as String?;
        final match = hash == null ? null : localFiles[hash];
        if (match == null) {
          if (hash != null && localFiles.containsKey('$hash#ambiguous')) {
            ambiguousFiles++;
          } else {
            unmatchedFiles++;
          }
          continue;
        }
        matchedLocalFileIds.add(match);
        if (mode == ComicVaultRestoreMode.replace) {
          operations.add(
            ComicVaultRestoreOperation(
              table: 'local_comics',
              identity: [match],
              identityColumns: const ['id'],
              localFileId: match,
              isUpdate: true,
              values: {
                'title_override': row['titleOverride'],
                'series_override': row['seriesOverride'],
                'issue_number_override': row['issueNumberOverride'],
                'volume_override': row['volumeOverride'],
                'publisher_override': row['publisherOverride'],
                'summary_override': row['summaryOverride'],
                'year_override': row['yearOverride'],
              },
            ),
          );
        }
      }

      String? resolveLocalId(Map<String, Object?> row) {
        final hash = row['contentSha256'] as String?;
        if (hash == null) return null;
        final match = localFiles[hash];
        if (match != null) return match;
        if (localFiles.containsKey('$hash#ambiguous')) {
          ambiguousFiles++;
        } else {
          unmatchedFiles++;
        }
        return null;
      }

      for (final row in _asRows(library['localCategoryAssignments'])) {
        final localId = resolveLocalId(row);
        if (localId == null) continue;
        add(
          'local category assignments',
          'comic_category_assignments',
          ['comic_id', 'category_id'],
          [
            {'comic_id': localId, 'category_id': row['categoryId']},
          ],
        );
      }

      for (final row in _asRows(library['localFileLinks'])) {
        final localId = resolveLocalId(row);
        if (localId == null) continue;
        add(
          'local file links',
          'local_file_link',
          ['local_comic_id', 'target_type', 'target_id'],
          [
            {
              'id':
                  'restore-link-${sha256.convert(utf8.encode('$localId:${row['targetType']}:${row['targetId']}')).toString()}',
              'local_comic_id': localId,
              'target_type': row['targetType'],
              'target_id': row['targetId'],
              'match_confidence': row['matchConfidence'],
              'match_source': row['matchSource'],
              'linked_at': row['linkedAt'],
            },
          ],
        );
      }

      for (final row in _asRows(tracking['localReadingProgress'])) {
        final localId = resolveLocalId(row);
        if (localId == null) continue;
        add(
          'local reading progress',
          'comic_reader_progress',
          ['comic_id'],
          [
            {
              'comic_id': localId,
              'current_page_index': row['currentPageIndex'],
              'updated_at': row['updatedAt'],
            },
          ],
        );
      }

      final bookmarks = list('data/bookmarks.json');
      for (final row in bookmarks) {
        final localId = resolveLocalId(row);
        if (localId == null) continue;
        final page = row['pageIndex'];
        final label = row['label'];
        final createdAt = row['createdAt'];
        add(
          'bookmarks',
          'comic_reader_bookmarks',
          ['comic_id', 'page_index'],
          [
            {
              'id':
                  'restore-bookmark-${sha256.convert(utf8.encode('$localId:$page')).toString()}',
              'comic_id': localId,
              'page_index': page,
              'label': label,
              'created_at': createdAt,
            },
          ],
        );
      }

      if (mode == ComicVaultRestoreMode.merge) {
        final candidates = List<ComicVaultRestoreOperation>.from(operations);
        operations.clear();
        for (final operation in candidates) {
          if (!await _identityExists(operation)) {
            operations.add(operation);
          }
        }
      }

      final staged = <String, List<ComicVaultRestoreOperation>>{};
      for (final operation in operations) {
        staged.putIfAbsent(operation.table, () => []).add(operation);
      }

      for (final entry in staged.entries) {
        await _validateTableRows(entry.key, entry.value, mode, conflicts);
      }
      for (final entry in staged.entries) {
        await _validateForeignKeys(
          entry.key,
          entry.value,
          staged,
          mode,
          conflicts,
        );
      }

      await _validateExternalIdentifiers(
        staged['external_identifier'] ?? const [],
        staged,
        mode,
        conflicts,
      );

      await _validateLocalFileLinks(
        staged['local_file_link'] ?? const [],
        staged,
        mode,
        conflicts,
      );

      if (mode == ComicVaultRestoreMode.replace) {
        preservedCategoryIds.addAll(
          await _collectPreservedCategories(
            matchedLocalFileIds,
            library,
            conflicts,
          ),
        );
        // A category used by an unmatched local comic belongs to the local
        // file state being preserved. Keep its existing name and position even
        // when the backup contains the same category ID.
        operations.removeWhere(
          (operation) =>
              operation.table == 'library_categories' &&
              preservedCategoryIds.contains(operation.values['id']),
        );
        await _validateUnmatchedLocalFileLinks(
          matchedLocalFileIds,
          staged,
          conflicts,
        );
        deleteCounts = await _countReplaceDeletions(
          matchedLocalFileIds,
          preservedCategoryIds,
        );
        final localComicCount = await database
            .customSelect('SELECT COUNT(*) AS count FROM local_comics')
            .getSingle();
        preservedLocalFileCount =
            (localComicCount.data['count'] as int) - matchedLocalFileIds.length;
      } else {
        deleteCounts = const {};
      }

      // The preview already reports unmatched/ambiguous file records. Include
      // planner-side matches too, so every file-specific dataset is accounted.
      unmatchedFiles = unmatchedFiles > unmatchedBefore
          ? unmatchedFiles
          : unmatchedBefore;
      ambiguousFiles = ambiguousFiles > ambiguousBefore
          ? ambiguousFiles
          : ambiguousBefore;
      fingerprint = await databaseFingerprint();
    });

    return ComicVaultRestorePlan(
      mode: mode,
      databaseFingerprint: fingerprint,
      operations: List.unmodifiable(operations),
      conflicts: List.unmodifiable(conflicts),
      unmatchedFileRecords: unmatchedFiles,
      ambiguousFileRecords: ambiguousFiles,
      matchedLocalFileIds: Set.unmodifiable(matchedLocalFileIds),
      preservedCategoryIds: Set.unmodifiable(preservedCategoryIds),
      deleteCounts: Map.unmodifiable(deleteCounts),
      preservedLocalFileCount: preservedLocalFileCount,
    );
  }

  List<Map<String, Object?>> _asRows(Object? value) {
    if (value is! List) {
      throw const FormatException('A backup dataset group is not a list.');
    }
    return value
        .map((row) {
          if (row is! Map) {
            throw const FormatException('A backup record is not an object.');
          }
          return Map<String, Object?>.from(row);
        })
        .toList(growable: false);
  }

  Future<Map<String, String>> _localFileMatches() async {
    final rows = await database
        .customSelect(
          "SELECT id, sha256 FROM local_comics WHERE sha256 IS NOT NULL AND sha256 <> ''",
        )
        .get();
    final byHash = <String, List<String>>{};
    for (final row in rows) {
      final hash = row.data['sha256'] as String;
      byHash.putIfAbsent(hash, () => []).add(row.data['id'] as String);
    }
    final result = <String, String>{};
    for (final entry in byHash.entries) {
      if (entry.value.length == 1) {
        result[entry.key] = entry.value.single;
      } else {
        result['${entry.key}#ambiguous'] = '';
      }
    }
    return result;
  }

  Future<bool> _identityExists(ComicVaultRestoreOperation operation) async {
    final where = operation.identityColumns
        .map((column) => '"$column" IS ?')
        .join(' AND ');
    final rows = await database
        .customSelect(
          'SELECT 1 FROM ${operation.table} WHERE $where LIMIT 1',
          variables: operation.identity
              .map((value) => Variable<Object>(value))
              .toList(growable: false),
        )
        .get();
    return rows.isNotEmpty;
  }

  Future<void> _validateTableRows(
    String table,
    List<ComicVaultRestoreOperation> operations,
    ComicVaultRestoreMode mode,
    List<ComicVaultRestoreConflict> conflicts,
  ) async {
    final columns = await database
        .customSelect('PRAGMA table_info($table)')
        .get();
    if (columns.isEmpty) {
      conflicts.add(
        ComicVaultRestoreConflict(
          dataset: table,
          record: '*',
          reason: 'The target table does not exist in this database schema.',
        ),
      );
      return;
    }
    final allowedColumns = columns
        .map((row) => row.data['name'] as String)
        .toSet();
    final columnInfo = {
      for (final row in columns) row.data['name'] as String: row.data,
    };
    for (final operation in operations) {
      final unknown = operation.values.keys.where(
        (key) => !allowedColumns.contains(key),
      );
      if (unknown.isNotEmpty) {
        conflicts.add(
          ComicVaultRestoreConflict(
            dataset: table,
            record: jsonEncode(operation.identity),
            reason: 'Unknown columns: ${unknown.join(', ')}.',
          ),
        );
      }
      for (final entry in operation.values.entries) {
        final info = columnInfo[entry.key]!;
        if (entry.value == null &&
            info['notnull'] == 1 &&
            info['dflt_value'] == null) {
          conflicts.add(
            ComicVaultRestoreConflict(
              dataset: table,
              record: jsonEncode(operation.identity),
              reason: 'Required column ${entry.key} is missing.',
            ),
          );
        }
      }
      if (!operation.isUpdate) {
        for (final entry in columnInfo.entries) {
          final info = entry.value;
          if (info['notnull'] == 1 &&
              info['dflt_value'] == null &&
              info['pk'] == 0 &&
              !operation.values.containsKey(entry.key)) {
            conflicts.add(
              ComicVaultRestoreConflict(
                dataset: table,
                record: jsonEncode(operation.identity),
                reason: 'Required column ${entry.key} is missing.',
              ),
            );
          }
        }
      }
    }

    final indexes = await database
        .customSelect('PRAGMA index_list($table)')
        .get();
    for (final index in indexes.where((row) => row.data['unique'] == 1)) {
      final indexName = index.data['name'] as String;
      final indexColumns = await database
          .customSelect('PRAGMA index_info("$indexName")')
          .get();
      final uniqueColumns = indexColumns
          .map((row) => row.data['name'] as String?)
          .whereType<String>()
          .toList(growable: false);
      if (uniqueColumns.isEmpty) {
        if (table == 'library_categories' &&
            indexName == 'library_categories_name') {
          await _checkCategoryNameCollisions(operations, mode, conflicts);
          continue;
        }
        conflicts.add(
          ComicVaultRestoreConflict(
            dataset: table,
            record: '*',
            reason: 'Unique index $indexName cannot be safely preflighted.',
          ),
        );
        continue;
      }
      final seen = <String>{};
      for (final operation in operations) {
        if (!uniqueColumns.every(operation.values.containsKey)) continue;
        final values = [
          for (final column in uniqueColumns) operation.values[column],
        ];
        final key = jsonEncode(values);
        if (!seen.add(key)) {
          conflicts.add(
            ComicVaultRestoreConflict(
              dataset: table,
              record: key,
              reason: 'Two backup records collide on unique index $indexName.',
            ),
          );
          continue;
        }
        if (mode == ComicVaultRestoreMode.replace) continue;
        final where = uniqueColumns
            .map((column) => '"$column" IS ?')
            .join(' AND ');
        final variables = values
            .map((value) => Variable<Object>(value))
            .toList();
        final existing = await database
            .customSelect(
              'SELECT 1 FROM $table WHERE $where LIMIT 1',
              variables: variables,
            )
            .get();
        if (existing.isNotEmpty) {
          conflicts.add(
            ComicVaultRestoreConflict(
              dataset: table,
              record: key,
              reason:
                  'A different local record occupies unique index $indexName.',
            ),
          );
        }
      }
    }
  }

  Future<void> _validateForeignKeys(
    String table,
    List<ComicVaultRestoreOperation> operations,
    Map<String, List<ComicVaultRestoreOperation>> staged,
    ComicVaultRestoreMode mode,
    List<ComicVaultRestoreConflict> conflicts,
  ) async {
    final foreignKeys = await database
        .customSelect('PRAGMA foreign_key_list($table)')
        .get();
    for (final foreignKey in foreignKeys) {
      final column = foreignKey.data['from'] as String;
      final parentTable = foreignKey.data['table'] as String;
      final parentColumn = foreignKey.data['to'] as String;
      final parentOperations = staged[parentTable];
      for (final operation in operations) {
        final value = operation.values[column];
        if (value == null) continue;
        var parentExists = false;
        if (parentOperations != null) {
          parentExists = parentOperations.any(
            (parent) => parent.values[parentColumn] == value,
          );
        }
        if (!parentExists &&
            (mode == ComicVaultRestoreMode.merge ||
                !_replaceManagedTables.contains(parentTable))) {
          final rows = await database
              .customSelect(
                'SELECT 1 FROM $parentTable WHERE "$parentColumn" IS ? LIMIT 1',
                variables: [Variable<Object>(value)],
              )
              .get();
          parentExists = rows.isNotEmpty;
        } else if (!parentExists &&
            parentOperations == null &&
            !_replaceManagedTables.contains(parentTable)) {
          final rows = await database
              .customSelect(
                'SELECT 1 FROM $parentTable WHERE "$parentColumn" IS ? LIMIT 1',
                variables: [Variable<Object>(value)],
              )
              .get();
          parentExists = rows.isNotEmpty;
        }
        if (!parentExists) {
          conflicts.add(
            ComicVaultRestoreConflict(
              dataset: table,
              record: jsonEncode(operation.identity),
              reason:
                  'Foreign key $column references missing $parentTable.$parentColumn.',
            ),
          );
        }
      }
    }
  }

  Future<void> _checkCategoryNameCollisions(
    List<ComicVaultRestoreOperation> operations,
    ComicVaultRestoreMode mode,
    List<ComicVaultRestoreConflict> conflicts,
  ) async {
    final names = <String>{};
    for (final operation in operations) {
      final name = operation.values['name'];
      if (name is! String) continue;
      if (!names.add(name.toLowerCase())) {
        conflicts.add(
          ComicVaultRestoreConflict(
            dataset: 'library categories',
            record: name,
            reason: 'Category names must be unique regardless of case.',
          ),
        );
      }
      if (mode == ComicVaultRestoreMode.merge) {
        final existing = await database
            .customSelect(
              'SELECT id FROM library_categories WHERE lower(name) = lower(?) LIMIT 1',
              variables: [Variable.withString(name)],
            )
            .get();
        if (existing.isNotEmpty) {
          conflicts.add(
            ComicVaultRestoreConflict(
              dataset: 'library categories',
              record: name,
              reason: 'A local category already uses this name.',
            ),
          );
        }
      }
    }
  }

  Future<void> _validateLocalFileLinks(
    List<ComicVaultRestoreOperation> operations,
    Map<String, List<ComicVaultRestoreOperation>> staged,
    ComicVaultRestoreMode mode,
    List<ComicVaultRestoreConflict> conflicts,
  ) async {
    const targetTables = <String, String>{
      'issue': 'issue',
      'series': 'series',
      'edition': 'edition',
      'story_arc': 'story_arc',
      'publisher': 'publisher',
    };
    for (final operation in operations) {
      final targetType = operation.values['target_type'];
      final targetId = operation.values['target_id'];
      final targetTable = targetType is String
          ? targetTables[targetType]
          : null;
      if (targetTable == null || targetId is! String || targetId.isEmpty) {
        conflicts.add(
          ComicVaultRestoreConflict(
            dataset: 'local file links',
            record: jsonEncode(operation.identity),
            reason: 'The local file link has an unsupported target type or missing target ID.',
          ),
        );
        continue;
      }
      final targetOperations = staged[targetTable];
      var exists =
          targetOperations?.any((target) => target.values['id'] == targetId) ??
          false;
      if (!exists &&
          (mode == ComicVaultRestoreMode.merge ||
              !_replaceManagedTables.contains(targetTable))) {
        final rows = await database
            .customSelect(
              'SELECT 1 FROM $targetTable WHERE id = ? LIMIT 1',
              variables: [Variable.withString(targetId)],
            )
            .get();
        exists = rows.isNotEmpty;
      }
      if (!exists) {
        conflicts.add(
          ComicVaultRestoreConflict(
            dataset: 'local file links',
            record: jsonEncode(operation.identity),
            reason: 'The linked $targetTable record is missing.',
          ),
        );
      }
    }
  }

  Future<void> _validateExternalIdentifiers(
    List<ComicVaultRestoreOperation> operations,
    Map<String, List<ComicVaultRestoreOperation>> staged,
    ComicVaultRestoreMode mode,
    List<ComicVaultRestoreConflict> conflicts,
  ) async {
    const entityTables = <String, String>{
      'publisher': 'publisher',
      'imprint': 'imprint',
      'creator': 'creator',
      'series': 'series',
      'issue': 'issue',
      'edition': 'edition',
      'story_arc': 'story_arc',
      'storyArc': 'story_arc',
      'local_comic': 'local_comics',
      'localComic': 'local_comics',
    };
    for (final operation in operations) {
      final entityType = operation.values['entity_type'];
      final entityId = operation.values['entity_id'];
      final parentTable = entityType is String
          ? entityTables[entityType]
          : null;
      if (parentTable == null || entityId is! String || entityId.isEmpty) {
        conflicts.add(
          ComicVaultRestoreConflict(
            dataset: 'external identifiers',
            record: jsonEncode(operation.identity),
            reason: 'The external identifier has an unsupported entity type or missing entity ID.',
          ),
        );
        continue;
      }
      final parentOperations = staged[parentTable];
      var exists =
          parentOperations?.any((parent) => parent.values['id'] == entityId) ??
          false;
      if (!exists &&
          (mode == ComicVaultRestoreMode.merge ||
              !_replaceManagedTables.contains(parentTable))) {
        final rows = await database
            .customSelect(
              'SELECT 1 FROM $parentTable WHERE id = ? LIMIT 1',
              variables: [Variable.withString(entityId)],
            )
            .get();
        exists = rows.isNotEmpty;
      }
      if (!exists) {
        conflicts.add(
          ComicVaultRestoreConflict(
            dataset: 'external identifiers',
            record: jsonEncode(operation.identity),
            reason: 'The referenced $parentTable record is missing.',
          ),
        );
      }
    }
  }

  Future<void> _validateUnmatchedLocalFileLinks(
    Set<String> matchedLocalFileIds,
    Map<String, List<ComicVaultRestoreOperation>> staged,
    List<ComicVaultRestoreConflict> conflicts,
  ) async {
    const targetTables = <String, String>{
      'issue': 'issue',
      'series': 'series',
      'edition': 'edition',
      'story_arc': 'story_arc',
      'publisher': 'publisher',
    };
    final links = await database
        .customSelect(
          'SELECT local_comic_id, target_type, target_id FROM local_file_link',
        )
        .get();
    for (final row in links) {
      final localComicId = row.data['local_comic_id'] as String;
      if (matchedLocalFileIds.contains(localComicId)) continue;
      final targetType = row.data['target_type'] as String;
      final targetId = row.data['target_id'] as String;
      final table = targetTables[targetType];
      if (table == null || !_replaceManagedTables.contains(table)) continue;
      final targetIsInBackup =
          staged[table]?.any(
            (operation) => operation.values['id'] == targetId,
          ) ??
          false;
      if (targetIsInBackup) continue;
      final target = await database
          .customSelect(
            'SELECT 1 FROM $table WHERE id = ? LIMIT 1',
            variables: [Variable.withString(targetId)],
          )
          .get();
      if (target.isEmpty) continue;
      conflicts.add(
        ComicVaultRestoreConflict(
          dataset: 'local file links',
          record: '$localComicId · $targetType · $targetId',
          reason: 'Replace would delete a catalogue record linked from an unmatched local comic. Use merge or resolve this local link before replacing.',
        ),
      );
    }
  }

  Future<Map<String, int>> _countReplaceDeletions(
    Set<String> matchedLocalFileIds,
    Set<String> preservedCategoryIds,
  ) async {
    final counts = <String, int>{};

    Future<void> countTable(
      String table, {
      String? where,
      List<String> ids = const [],
    }) async {
      final sql =
          'SELECT COUNT(*) AS count FROM "$table"'
          '${where == null ? '' : ' WHERE $where'}';
      final result = await database
          .customSelect(sql, variables: ids.map(Variable.withString).toList())
          .getSingle();
      final count = result.data['count'] as int;
      if (count > 0) counts[table] = count;
    }

    for (final table in replaceDeleteOrder) {
      await countTable(table);
    }

    if (matchedLocalFileIds.isNotEmpty) {
      final ids = matchedLocalFileIds.toList(growable: false);
      final placeholders = List.filled(ids.length, '?').join(', ');
      await countTable(
        'comic_category_assignments',
        where: 'comic_id IN ($placeholders)',
        ids: ids,
      );
      await countTable(
        'local_file_link',
        where: 'local_comic_id IN ($placeholders)',
        ids: ids,
      );
      await countTable(
        'comic_reader_bookmarks',
        where: 'comic_id IN ($placeholders)',
        ids: ids,
      );
      await countTable(
        'comic_reader_progress',
        where: 'comic_id IN ($placeholders)',
        ids: ids,
      );
    }

    if (preservedCategoryIds.isEmpty) {
      await countTable('library_categories');
    } else {
      final ids = preservedCategoryIds.toList(growable: false);
      final placeholders = List.filled(ids.length, '?').join(', ');
      await countTable(
        'library_categories',
        where: 'id NOT IN ($placeholders)',
        ids: ids,
      );
    }
    return Map.unmodifiable(counts);
  }

  Future<Set<String>> _collectPreservedCategories(
    Set<String> matchedLocalFileIds,
    Map<String, dynamic> library,
    List<ComicVaultRestoreConflict> conflicts,
  ) async {
    final backupCategories = _asRows(library['categories']);
    final backupCategoryIds = {for (final row in backupCategories) row['id']};
    final backupCategoryNames = {
      for (final row in backupCategories)
        (row['name'] as String).toLowerCase(): row['id'],
    };
    final preserved = <String>{};
    final assignments = await database
        .customSelect(
          'SELECT a.category_id, c.id AS comic_id, c.sha256 FROM comic_category_assignments a '
          'JOIN local_comics c ON c.id = a.comic_id',
        )
        .get();
    for (final assignment in assignments) {
      final id = assignment.data['comic_id'] as String;
      final categoryId = assignment.data['category_id'] as String;
      if (!matchedLocalFileIds.contains(id)) preserved.add(categoryId);
    }
    if (preserved.isNotEmpty) {
      final rows = await database
          .customSelect(
            'SELECT id, name FROM library_categories WHERE id IN (${preserved.map((_) => '?').join(', ')})',
            variables: preserved.map((id) => Variable.withString(id)).toList(),
          )
          .get();
      for (final row in rows) {
        final id = row.data['id'] as String;
        final name = (row.data['name'] as String).toLowerCase();
        final backupId = backupCategoryNames[name];
        if (backupId != null &&
            backupId != id &&
            !backupCategoryIds.contains(id)) {
          conflicts.add(
            ComicVaultRestoreConflict(
              dataset: 'library categories',
              record: name,
              reason: 'Replace would collide with a category retained for an unmatched local comic.',
            ),
          );
        }
      }
    }
    return preserved;
  }

  Future<String> databaseFingerprint() async {
    final snapshot = <String, Object?>{};
    for (final table in _fingerprintTables) {
      final rows = await database.customSelect('SELECT * FROM $table').get();
      final values = rows.map((row) => row.data).toList()
        ..sort((a, b) => jsonEncode(a).compareTo(jsonEncode(b)));
      snapshot[table] = values;
    }
    return sha256.convert(utf8.encode(jsonEncode(snapshot))).toString();
  }
}
