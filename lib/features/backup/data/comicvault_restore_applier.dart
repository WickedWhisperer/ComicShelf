import 'package:drift/drift.dart';

import '../../library/data/comic_shelf_database.dart';
import 'comicvault_restore_plan.dart';

class ComicVaultRestoreApplyResult {
  const ComicVaultRestoreApplyResult({
    required this.mode,
    required this.insertedRecords,
    required this.updatedRecords,
  });

  final ComicVaultRestoreMode mode;
  final int insertedRecords;
  final int updatedRecords;
}

/// Applies a staged ComicVault plan atomically.
///
/// This class is deliberately separate from preview/planning. The caller must
/// pass the mode that the user explicitly confirmed. Any stale plan, SQL
/// constraint failure, injected cancellation or foreign-key failure aborts the
/// transaction and leaves the database unchanged.
class ComicVaultRestoreApplier {
  ComicVaultRestoreApplier({required this.database, this.beforeOperation});

  final ComicShelfDatabase database;
  final Future<void> Function(int operationIndex)? beforeOperation;

  static const _replaceDeleteOrder = <String>[
    // These provider-derived rows are not part of the backup format. Clear
    // them when their catalogue snapshot is replaced so they cannot become
    // stale provenance/candidate data attached to newly restored entities.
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

  Future<ComicVaultRestoreApplyResult> apply(
    ComicVaultRestorePlan plan, {
    required ComicVaultRestoreMode confirmedMode,
    required bool userConfirmed,
  }) async {
    if (!userConfirmed) {
      throw StateError('Restore requires explicit user confirmation.');
    }
    if (confirmedMode != plan.mode) {
      throw StateError('The confirmed restore mode does not match the plan.');
    }
    if (!plan.canApply) {
      throw StateError('The restore plan contains unresolved conflicts.');
    }

    var inserted = 0;
    var updated = 0;
    await database.transaction(() async {
      final fingerprint = await ComicVaultRestorePlanner(database: database)
          .databaseFingerprint();
      if (fingerprint != plan.databaseFingerprint) {
        throw StateError(
          'The library changed after the restore preview. Build a new preview and confirm again.',
        );
      }

      final foreignKeys = await database
          .customSelect('PRAGMA foreign_keys')
          .getSingle();
      if (foreignKeys.data['foreign_keys'] != 1) {
        throw StateError('SQLite foreign-key enforcement is not enabled.');
      }

      if (plan.mode == ComicVaultRestoreMode.replace) {
        await _clearReplaceSnapshot(plan);
      }

      for (var index = 0; index < plan.operations.length; index++) {
        await beforeOperation?.call(index);
        final operation = plan.operations[index];
        if (operation.isUpdate) {
          await _update(operation);
          updated++;
        } else {
          await _insert(operation, replaceMode: plan.mode);
          inserted++;
        }
      }

      final violations = await database
          .customSelect('PRAGMA foreign_key_check')
          .get();
      if (violations.isNotEmpty) {
        throw StateError(
          'Restore would leave ${violations.length} foreign-key violation(s).',
        );
      }
    });

    return ComicVaultRestoreApplyResult(
      mode: plan.mode,
      insertedRecords: inserted,
      updatedRecords: updated,
    );
  }

  Future<void> _clearReplaceSnapshot(ComicVaultRestorePlan plan) async {
    final localIds = plan.matchedLocalFileIds.toList(growable: false);
    if (localIds.isNotEmpty) {
      final placeholders = List.filled(localIds.length, '?').join(', ');
      final variables = localIds;
      await database.customStatement(
        'DELETE FROM comic_category_assignments WHERE comic_id IN ($placeholders)',
        variables,
      );
      await database.customStatement(
        'DELETE FROM local_file_link WHERE local_comic_id IN ($placeholders)',
        variables,
      );
      await database.customStatement(
        'DELETE FROM comic_reader_bookmarks WHERE comic_id IN ($placeholders)',
        variables,
      );
      await database.customStatement(
        'DELETE FROM comic_reader_progress WHERE comic_id IN ($placeholders)',
        variables,
      );
    }

    for (final table in _replaceDeleteOrder) {
      await database.customStatement('DELETE FROM "$table"');
    }

    final preserved = plan.preservedCategoryIds.toList(growable: false);
    if (preserved.isEmpty) {
      await database.customStatement('DELETE FROM library_categories');
    } else {
      final placeholders = List.filled(preserved.length, '?').join(', ');
      await database.customStatement(
        'DELETE FROM library_categories WHERE id NOT IN ($placeholders)',
        preserved,
      );
    }
  }

  Future<void> _insert(
    ComicVaultRestoreOperation operation, {
    required ComicVaultRestoreMode replaceMode,
  }) async {
    final columns = operation.values.keys.toList(growable: false);
    if (columns.isEmpty) {
      throw StateError('A restore insert has no columns.');
    }
    final quotedColumns = columns.map(_quote).join(', ');
    final placeholders = List.filled(columns.length, '?').join(', ');
    final values = columns.map((column) => operation.values[column]).toList();

    if (replaceMode == ComicVaultRestoreMode.replace &&
        operation.table == 'library_categories') {
      final updates = columns
          .where((column) => column != 'id')
          .map((column) => '${_quote(column)} = excluded.${_quote(column)}')
          .join(', ');
      await database.customInsert(
        'INSERT INTO "library_categories" ($quotedColumns) '
        'VALUES ($placeholders) ON CONFLICT(id) DO UPDATE SET $updates',
        variables: values.map(_toVariable).toList(),
      );
      return;
    }

    await database.customInsert(
      'INSERT INTO ${_quote(operation.table)} ($quotedColumns) '
      'VALUES ($placeholders)',
      variables: values.map(_toVariable).toList(),
    );
  }

  Future<void> _update(ComicVaultRestoreOperation operation) async {
    if (operation.identityColumns.isEmpty ||
        operation.identityColumns.length != operation.identity.length) {
      throw StateError('A restore update has an invalid identity.');
    }
    final assignments = operation.values.keys
        .map((column) => '${_quote(column)} = ?')
        .join(', ');
    final where = List.generate(
      operation.identityColumns.length,
      (index) => '${_quote(operation.identityColumns[index])} = ?',
    ).join(' AND ');
    final variables = [
      ...operation.values.values.map(_rawValue),
      ...operation.identity.map(_rawValue),
    ];
    await database.customStatement(
      'UPDATE ${_quote(operation.table)} SET $assignments WHERE $where',
      variables,
    );
  }

  Object? _rawValue(Object? value) => value is bool ? (value ? 1 : 0) : value;

  Variable<Object> _toVariable(Object? value) {
    if (value == null) return Variable<Object>(null);
    if (value is String) return Variable.withString(value);
    if (value is int) return Variable.withInt(value);
    if (value is double) return Variable.withReal(value);
    if (value is bool) return Variable.withInt(value ? 1 : 0);
    throw FormatException(
      'Unsupported value type in restore plan: ${value.runtimeType}.',
    );
  }

  String _quote(String identifier) => '"${identifier.replaceAll('"', '""')}"';
}
