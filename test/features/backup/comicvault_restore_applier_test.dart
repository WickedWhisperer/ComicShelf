import 'package:comic_shelf/features/backup/data/comicvault_backup_exporter.dart';
import 'package:comic_shelf/features/backup/data/comicvault_backup_validator.dart';
import 'package:comic_shelf/features/backup/data/comicvault_restore_applier.dart';
import 'package:comic_shelf/features/backup/data/comicvault_restore_plan.dart';
import 'package:comic_shelf/features/backup/data/comicvault_restore_preview.dart';
import 'package:comic_shelf/features/library/data/comic_shelf_database.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late ComicShelfDatabase target;

  setUp(() {
    target = ComicShelfDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await target.close();
  });

  Future<ComicVaultRestorePlan> planFrom(
    ComicShelfDatabase source, {
    ComicVaultRestoreMode mode = ComicVaultRestoreMode.merge,
  }) async {
    final bytes = await ComicVaultBackupExporter(database: source)
        .buildArchive(appVersion: '1.0.0+1');
    final validation = ComicVaultBackupValidator(
      supportedDatabaseSchemaVersion: target.schemaVersion,
    ).validate(bytes);
    final preview = await ComicVaultRestorePreviewBuilder(database: target)
        .build(validation);
    return ComicVaultRestorePlanner(database: target)
        .build(preview, mode: mode);
  }

  test('applies a confirmed merge plan', () async {
    final source = ComicShelfDatabase(NativeDatabase.memory());
    addTearDown(source.close);
    await source.customStatement(
      "INSERT INTO publisher (id, name, slug, created_at) "
      "VALUES ('backup-publisher', 'Backup Press', 'backup-press', 1)",
    );
    final plan = await planFrom(source);
    final result = await ComicVaultRestoreApplier(database: target).apply(
      plan,
      confirmedMode: ComicVaultRestoreMode.merge,
      userConfirmed: true,
    );

    final rows = await target
        .customSelect('SELECT id, name FROM publisher')
        .get();
    expect(result.insertedRecords, 1);
    expect(rows.single.data['id'], 'backup-publisher');
    expect(rows.single.data['name'], 'Backup Press');
  });

  test('rolls back all writes when an operation fails', () async {
    final source = ComicShelfDatabase(NativeDatabase.memory());
    addTearDown(source.close);
    await source.customStatement(
      "INSERT INTO publisher (id, name, slug, created_at) "
      "VALUES ('backup-publisher', 'Backup Press', 'backup-press', 1)",
    );
    await source.customStatement(
      "INSERT INTO series (id, title, sort_title, publisher_id, created_at, updated_at) "
      "VALUES ('backup-series', 'Example', 'example', 'backup-publisher', 1, 1)",
    );
    final plan = await planFrom(source);
    final applier = ComicVaultRestoreApplier(
      database: target,
      beforeOperation: (index) async {
        if (index == 1) throw StateError('Injected restore failure.');
      },
    );

    await expectLater(
      applier.apply(
        plan,
        confirmedMode: ComicVaultRestoreMode.merge,
        userConfirmed: true,
      ),
      throwsA(isA<StateError>()),
    );
    final publishers = await target
        .customSelect('SELECT COUNT(*) AS count FROM publisher')
        .getSingle();
    final series = await target
        .customSelect('SELECT COUNT(*) AS count FROM series')
        .getSingle();
    expect(publishers.data['count'], 0);
    expect(series.data['count'], 0);
  });

  test('rejects a stale plan before applying any rows', () async {
    final source = ComicShelfDatabase(NativeDatabase.memory());
    addTearDown(source.close);
    await source.customStatement(
      "INSERT INTO publisher (id, name, slug, created_at) "
      "VALUES ('backup-publisher', 'Backup Press', 'backup-press', 1)",
    );
    final plan = await planFrom(source);
    await target.customStatement(
      "INSERT INTO publisher (id, name, slug, created_at) "
      "VALUES ('local-publisher', 'Local Press', 'local-press', 2)",
    );

    await expectLater(
      ComicVaultRestoreApplier(database: target).apply(
        plan,
        confirmedMode: ComicVaultRestoreMode.merge,
        userConfirmed: true,
      ),
      throwsA(isA<StateError>()),
    );
    final rows = await target
        .customSelect('SELECT id FROM publisher ORDER BY id')
        .get();
    expect(rows.map((row) => row.data['id']), ['local-publisher']);
  });

  test(
    'replace restores overrides but preserves local file identity and pages',
    () async {
      const contentHash = 'same-content-hash';
      final source = ComicShelfDatabase(NativeDatabase.memory());
      addTearDown(source.close);
      await source.customStatement(
        'INSERT INTO local_comics '
        '(id, source_uri, file_name, file_size, imported_at, page_count, cover_path, sha256, title_override) '
        "VALUES ('source-file', 'content://source', 'backup.cbz', 100, 1, 1, '/source-cover.jpg', ?, 'Restored title')",
        [contentHash],
      );
      await target.customStatement(
        'INSERT INTO local_comics '
        '(id, source_uri, file_name, file_size, imported_at, page_count, cover_path, sha256, title_override) '
        "VALUES ('target-file', 'content://target', 'local.cbz', 120, 2, 1, '/local-cover.jpg', ?, 'Local title')",
        [contentHash],
      );
      await target.customStatement(
        "INSERT INTO comic_pages "
        "(id, comic_id, page_index, archive_path, uncompressed_size, compressed_size, crc32) "
        "VALUES ('page-1', 'target-file', 0, 'page-1.jpg', 100, 80, 123)",
      );

      final plan = await planFrom(source, mode: ComicVaultRestoreMode.replace);
      final result = await ComicVaultRestoreApplier(database: target).apply(
        plan,
        confirmedMode: ComicVaultRestoreMode.replace,
        userConfirmed: true,
      );
      final file = await target
          .customSelect(
            'SELECT source_uri, title_override FROM local_comics WHERE id = ?',
            variables: [Variable.withString('target-file')],
          )
          .getSingle();
      final pages = await target
          .customSelect(
            'SELECT COUNT(*) AS count FROM comic_pages WHERE comic_id = ?',
            variables: [Variable.withString('target-file')],
          )
          .getSingle();

      expect(result.updatedRecords, 1);
      expect(file.data['source_uri'], 'content://target');
      expect(file.data['title_override'], 'Restored title');
      expect(pages.data['count'], 1);
    },
  );

  test('replace clears stale metadata provenance and candidates', () async {
    final source = ComicShelfDatabase(NativeDatabase.memory());
    addTearDown(source.close);
    await target.customStatement(
      "INSERT INTO publisher (id, name, slug, created_at) "
      "VALUES ('local-publisher', 'Local Press', 'local-press', 1)",
    );
    await target.customStatement(
      "INSERT INTO series (id, title, sort_title, publisher_id, created_at, updated_at) "
      "VALUES ('local-series', 'Local Series', 'local series', 'local-publisher', 1, 1)",
    );
    await target.customStatement(
      "INSERT INTO metadata_field_provenance "
      "(id, entity_type, entity_id, field_name, provider, retrieved_at) "
      "VALUES ('provenance-1', 'series', 'local-series', 'title', 'provider', 1)",
    );
    await target.customStatement(
      "INSERT INTO metadata_field_candidate "
      "(id, entity_type, entity_id, field_name, provider, candidate_value, retrieved_at) "
      "VALUES ('candidate-1', 'series', 'local-series', 'title', 'provider', 'Old title', 1)",
    );

    final plan = await planFrom(source, mode: ComicVaultRestoreMode.replace);
    await ComicVaultRestoreApplier(database: target).apply(
      plan,
      confirmedMode: ComicVaultRestoreMode.replace,
      userConfirmed: true,
    );

    final provenance = await target
        .customSelect('SELECT COUNT(*) AS count FROM metadata_field_provenance')
        .getSingle();
    final candidates = await target
        .customSelect('SELECT COUNT(*) AS count FROM metadata_field_candidate')
        .getSingle();
    expect(provenance.data['count'], 0);
    expect(candidates.data['count'], 0);
  });

  test(
    'replace preserves unmatched links when the target is restored',
    () async {
      final source = ComicShelfDatabase(NativeDatabase.memory());
      addTearDown(source.close);
      for (final database in [source, target]) {
        await database.customStatement(
          "INSERT INTO publisher (id, name, slug, created_at) "
          "VALUES ('publisher-1', 'Press', 'press', 1)",
        );
        await database.customStatement(
          "INSERT INTO series (id, title, sort_title, publisher_id, created_at, updated_at) "
          "VALUES ('series-1', 'Series', 'series', 'publisher-1', 1, 1)",
        );
        await database.customStatement(
          "INSERT INTO issue (id, series_id, display_number, created_at, updated_at) "
          "VALUES ('issue-1', 'series-1', '1', 1, 1)",
        );
      }
      await target.customStatement(
        'INSERT INTO local_comics '
        '(id, source_uri, file_name, file_size, imported_at, page_count, cover_path, sha256) '
        "VALUES ('unmatched-file', 'content://local', 'local.cbz', 100, 1, 1, '/local.jpg', 'local-only-hash')",
      );
      await target.customStatement(
        "INSERT INTO local_file_link "
        "(id, local_comic_id, target_type, target_id, match_confidence, match_source, linked_at) "
        "VALUES ('local-link', 'unmatched-file', 'issue', 'issue-1', 1.0, 'manual', 1)",
      );

      final plan = await planFrom(source, mode: ComicVaultRestoreMode.replace);
      expect(plan.canApply, isTrue);
      await ComicVaultRestoreApplier(database: target).apply(
        plan,
        confirmedMode: ComicVaultRestoreMode.replace,
        userConfirmed: true,
      );

      final link = await target
          .customSelect(
            'SELECT target_id FROM local_file_link WHERE id = ?',
            variables: [Variable.withString('local-link')],
          )
          .getSingle();
      final issue = await target
          .customSelect(
            'SELECT id FROM issue WHERE id = ?',
            variables: [Variable.withString('issue-1')],
          )
          .getSingle();
      expect(link.data['target_id'], 'issue-1');
      expect(issue.data['id'], 'issue-1');
    },
  );

  test(
    'replace preserves retained category details when the backup reuses its ID',
    () async {
      final source = ComicShelfDatabase(NativeDatabase.memory());
      addTearDown(source.close);
      await source.customStatement(
        "INSERT INTO library_categories (id, name, position, created_at) "
        "VALUES ('shared-category', 'Backup category', 5, 1)",
      );
      await target.customStatement(
        'INSERT INTO local_comics '
        '(id, source_uri, file_name, file_size, imported_at, page_count, cover_path, sha256) '
        "VALUES ('unmatched-file', 'content://local', 'local.cbz', 100, 1, 1, '/local.jpg', 'local-only-hash')",
      );
      await target.customStatement(
        "INSERT INTO library_categories (id, name, position, created_at) "
        "VALUES ('shared-category', 'Local category', 2, 2)",
      );
      await target.customStatement(
        "INSERT INTO comic_category_assignments (comic_id, category_id) "
        "VALUES ('unmatched-file', 'shared-category')",
      );

      final plan = await planFrom(source, mode: ComicVaultRestoreMode.replace);
      expect(plan.canApply, isTrue);
      expect(
        plan.operations.where(
          (operation) =>
              operation.table == 'library_categories' &&
              operation.values['id'] == 'shared-category',
        ),
        isEmpty,
      );

      await ComicVaultRestoreApplier(database: target).apply(
        plan,
        confirmedMode: ComicVaultRestoreMode.replace,
        userConfirmed: true,
      );

      final category = await target
          .customSelect(
            'SELECT name, position FROM library_categories WHERE id = ?',
            variables: [Variable.withString('shared-category')],
          )
          .getSingle();
      expect(category.data['name'], 'Local category');
      expect(category.data['position'], 2);
    },
  );

  test('requires explicit confirmation and matching mode', () async {
    final source = ComicShelfDatabase(NativeDatabase.memory());
    addTearDown(source.close);
    final plan = await planFrom(source);
    final applier = ComicVaultRestoreApplier(database: target);

    await expectLater(
      applier.apply(
        plan,
        confirmedMode: ComicVaultRestoreMode.merge,
        userConfirmed: false,
      ),
      throwsA(isA<StateError>()),
    );
    await expectLater(
      applier.apply(
        plan,
        confirmedMode: ComicVaultRestoreMode.replace,
        userConfirmed: true,
      ),
      throwsA(isA<StateError>()),
    );
  });

  test(
    'replace preserves categories assigned to unmatched local files',
    () async {
      final source = ComicShelfDatabase(NativeDatabase.memory());
      addTearDown(source.close);
      await target.customStatement(
        'INSERT INTO local_comics '
        '(id, source_uri, file_name, file_size, imported_at, page_count, cover_path, sha256) '
        "VALUES ('unmatched-file', 'content://local', 'local.cbz', 100, 1, 1, '/local.jpg', 'local-only-hash')",
      );
      await target.customStatement(
        "INSERT INTO library_categories (id, name, position, created_at) "
        "VALUES ('local-category', 'Local category', 0, 1)",
      );
      await target.customStatement(
        "INSERT INTO comic_category_assignments (comic_id, category_id) "
        "VALUES ('unmatched-file', 'local-category')",
      );

      final plan = await planFrom(source, mode: ComicVaultRestoreMode.replace);
      expect(plan.preservedCategoryIds, contains('local-category'));
      await ComicVaultRestoreApplier(database: target).apply(
        plan,
        confirmedMode: ComicVaultRestoreMode.replace,
        userConfirmed: true,
      );

      final category = await target
          .customSelect(
            'SELECT name FROM library_categories WHERE id = ?',
            variables: [Variable.withString('local-category')],
          )
          .getSingle();
      final assignment = await target
          .customSelect(
            'SELECT COUNT(*) AS count FROM comic_category_assignments '
            'WHERE comic_id = ? AND category_id = ?',
            variables: [
              Variable.withString('unmatched-file'),
              Variable.withString('local-category'),
            ],
          )
          .getSingle();
      final file = await target
          .customSelect(
            'SELECT id FROM local_comics WHERE id = ?',
            variables: [Variable.withString('unmatched-file')],
          )
          .getSingle();

      expect(category.data['name'], 'Local category');
      expect(assignment.data['count'], 1);
      expect(file.data['id'], 'unmatched-file');
    },
  );
}
