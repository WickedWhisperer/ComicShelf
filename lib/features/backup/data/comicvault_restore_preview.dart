import 'dart:convert';

import '../../library/data/comic_shelf_database.dart';
import 'comicvault_backup_validator.dart';

class ComicVaultDatasetPreview {
  const ComicVaultDatasetPreview({
    required this.path,
    required this.backupRecords,
    required this.existingRecords,
    required this.newRecords,
    required this.ambiguousRecords,
    required this.unmatchedFileRecords,
  });

  final String path;
  final int backupRecords;
  final int existingRecords;
  final int newRecords;
  final int ambiguousRecords;
  final int unmatchedFileRecords;
}

class ComicVaultRestorePreview {
  const ComicVaultRestorePreview({
    required this.validation,
    required this.datasets,
  });

  final ComicVaultBackupValidation validation;
  final List<ComicVaultDatasetPreview> datasets;

  int get backupRecords =>
      datasets.fold(0, (total, item) => total + item.backupRecords);

  int get existingRecords =>
      datasets.fold(0, (total, item) => total + item.existingRecords);

  int get newRecords =>
      datasets.fold(0, (total, item) => total + item.newRecords);

  int get ambiguousRecords =>
      datasets.fold(0, (total, item) => total + item.ambiguousRecords);

  int get unmatchedFileRecords =>
      datasets.fold(0, (total, item) => total + item.unmatchedFileRecords);

  bool get hasAmbiguousFileMatches => ambiguousRecords > 0;
}

class ComicVaultRestorePreviewBuilder {
  const ComicVaultRestorePreviewBuilder({required this.database});

  final ComicShelfDatabase database;

  static const _identities = <String, _DatasetIdentity>{
    'data/publishers.json': _DatasetIdentity('publisher', ['id']),
    'data/imprints.json': _DatasetIdentity('imprint', ['id']),
    'data/creators.json': _DatasetIdentity('creator', ['id']),
    'data/series.json': _DatasetIdentity('series', ['id']),
    'data/issues.json': _DatasetIdentity('issue', ['id']),
    'data/issue_variants.json': _DatasetIdentity('issue_variant', ['id']),
    'data/editions.json': _DatasetIdentity('edition', ['id']),
    'data/edition_issues.json': _DatasetIdentity('edition_issue', [
      'edition_id',
      'issue_id',
    ]),
    'data/issue_credits.json': _DatasetIdentity('issue_credit', [
      'issue_id',
      'creator_id',
      'role',
    ]),
    'data/external_identifiers.json': _DatasetIdentity('external_identifier', [
      'id',
    ]),
    'data/story_arcs.json': _DatasetIdentity('story_arc', ['id']),
    'data/story_arc_issues.json': _DatasetIdentity('story_arc_issue', ['id']),
    'data/read_sessions.json': _DatasetIdentity('read_session', ['id']),
    'data/bookmarks.json': _DatasetIdentity(
      'comic_reader_bookmarks',
      ['contentSha256', 'pageIndex'],
      sqlColumns: ['local_comic_sha256', 'page_index'],
      sql:
          'SELECT c.sha256 AS local_comic_sha256, b.page_index FROM '
          'comic_reader_bookmarks b JOIN local_comics c ON c.id = b.comic_id',
    ),
    'data/source_repositories.json': _DatasetIdentity('comic_sources', ['id']),
  };

  static const _groupedIdentities = <String, Map<String, _DatasetIdentity>>{
    'data/user_library.json': {
      'categories': _DatasetIdentity('library_categories', ['id']),
      'series': _DatasetIdentity('library_series', ['id']),
      'issues': _DatasetIdentity('library_issue', ['id']),
      'localComics': _DatasetIdentity(
        'local_comics',
        ['contentSha256'],
        sqlColumns: ['sha256'],
      ),
      'localCategoryAssignments': _DatasetIdentity(
        'comic_category_assignments',
        ['contentSha256', 'categoryId'],
        sqlColumns: ['local_comic_sha256', 'category_id'],
        sql:
            'SELECT c.sha256 AS local_comic_sha256, a.category_id '
            'FROM comic_category_assignments a JOIN local_comics c '
            'ON c.id = a.comic_id',
      ),
      'localFileLinks': _DatasetIdentity(
        'local_file_link',
        ['contentSha256', 'targetType', 'targetId'],
        sqlColumns: ['local_comic_sha256', 'target_type', 'target_id'],
        sql:
            'SELECT c.sha256 AS local_comic_sha256, l.target_type, l.target_id '
            'FROM local_file_link l JOIN local_comics c '
            'ON c.id = l.local_comic_id',
      ),
    },
    'data/tracking.json': {
      'series': _DatasetIdentity('user_series_state', ['series_id']),
      'issues': _DatasetIdentity('user_issue_state', ['issue_id']),
      'localReadingProgress': _DatasetIdentity(
        'comic_reader_progress',
        ['contentSha256'],
        sqlColumns: ['local_comic_sha256'],
        sql:
            'SELECT c.sha256 AS local_comic_sha256 FROM comic_reader_progress p '
            'JOIN local_comics c ON c.id = p.comic_id',
      ),
    },
    'data/lists.json': {
      'lists': _DatasetIdentity('reading_list', ['id']),
      'items': _DatasetIdentity('reading_list_item', ['id']),
    },
    'data/settings.json': {
      'preferences': _DatasetIdentity(
        'library_preferences',
        ['key'],
        sqlColumns: ['preference_key'],
      ),
      'metadataProviders': _DatasetIdentity('metadata_provider_config', ['id']),
      'savedSourceSearches': _DatasetIdentity('source_saved_searches', ['id']),
    },
  };

  Future<ComicVaultRestorePreview> build(
    ComicVaultBackupValidation validation,
  ) async {
    final previews = <ComicVaultDatasetPreview>[];
    await database.transaction(() async {
      for (final entry in validation.datasets.entries) {
        final grouped = _groupedIdentities[entry.key];
        if (grouped != null) {
          final values = entry.value as Map<String, dynamic>;
          for (final group in grouped.entries) {
            final rows = values[group.key] as List<dynamic>;
            previews.add(
              await _previewRows(
                '${entry.key}#${group.key}',
                rows,
                group.value,
              ),
            );
          }
        } else {
          final identity = _identities[entry.key];
          if (identity == null) {
            throw FormatException(
              'No duplicate-detection rule exists for ${entry.key}.',
            );
          }
          previews.add(
            await _previewRows(
              entry.key,
              entry.value as List<dynamic>,
              identity,
            ),
          );
        }
      }
    });

    return ComicVaultRestorePreview(
      validation: validation,
      datasets: List.unmodifiable(previews),
    );
  }

  Future<ComicVaultDatasetPreview> _previewRows(
    String path,
    List<dynamic> backupRows,
    _DatasetIdentity identity,
  ) async {
    final sql =
        identity.sql ??
        'SELECT ${identity.sqlColumns.join(', ')} FROM ${identity.table}';
    final existingRows = await database.customSelect(sql).get();
    final existingKeys = <String>{
      for (final row in existingRows)
        _encodeKey([
          for (final column in identity.sqlColumns) row.data[column],
        ]),
    };
    final ambiguousHashes = <String>{};
    if (identity.backupFields.contains('contentSha256')) {
      final duplicateHashes = await database
          .customSelect(
            'SELECT sha256 FROM local_comics WHERE sha256 IS NOT NULL '
            'AND sha256 <> \'\' GROUP BY sha256 HAVING COUNT(*) > 1',
          )
          .get();
      ambiguousHashes.addAll(
        duplicateHashes.map((row) => row.data['sha256'] as String),
      );
    }
    final backupKeys = <String>{};
    var existingCount = 0;
    var ambiguousCount = 0;
    var unmatchedFileCount = 0;
    for (final raw in backupRows) {
      final row = raw as Map<String, dynamic>;
      final keyValues = [for (final field in identity.backupFields) row[field]];
      if (keyValues.any((value) => value == null)) {
        throw FormatException('A record in $path has no stable identity.');
      }
      final key = _encodeKey(keyValues);
      if (!backupKeys.add(key)) {
        throw FormatException(
          'The backup contains duplicate record identities in $path.',
        );
      }
      if (identity.backupFields.contains('contentSha256') &&
          ambiguousHashes.contains(row['contentSha256'])) {
        ambiguousCount++;
      } else if (existingKeys.contains(key)) {
        existingCount++;
      } else if (identity.backupFields.contains('contentSha256')) {
        unmatchedFileCount++;
      }
    }
    return ComicVaultDatasetPreview(
      path: path,
      backupRecords: backupRows.length,
      existingRecords: existingCount,
      newRecords:
          backupRows.length -
          existingCount -
          ambiguousCount -
          unmatchedFileCount,
      ambiguousRecords: ambiguousCount,
      unmatchedFileRecords: unmatchedFileCount,
    );
  }

  String _encodeKey(List<Object?> values) => jsonEncode(values);
}

class _DatasetIdentity {
  const _DatasetIdentity(
    this.table,
    this.backupFields, {
    List<String>? sqlColumns,
    this.sql,
  }) : sqlColumns = sqlColumns ?? backupFields;

  final String table;
  final List<String> backupFields;
  final List<String> sqlColumns;
  final String? sql;
}
