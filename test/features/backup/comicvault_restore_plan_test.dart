import 'package:comic_shelf/features/backup/data/comicvault_backup_exporter.dart';
import 'package:comic_shelf/features/backup/data/comicvault_backup_validator.dart';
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

  Future<ComicVaultRestorePreview> previewFrom(
    ComicShelfDatabase source,
  ) async {
    final bytes = await ComicVaultBackupExporter(database: source)
        .buildArchive(appVersion: '1.0.0+1');
    final validation = ComicVaultBackupValidator(
      supportedDatabaseSchemaVersion: target.schemaVersion,
    ).validate(bytes);
    return ComicVaultRestorePreviewBuilder(database: target).build(validation);
  }

  test('stages new catalogue rows without mutating the database', () async {
    final source = ComicShelfDatabase(NativeDatabase.memory());
    addTearDown(source.close);
    await source.customStatement(
      "INSERT INTO publisher (id, name, slug, created_at) "
      "VALUES ('backup-publisher', 'Backup Press', 'backup-press', 1)",
    );

    final preview = await previewFrom(source);
    final before = await target
        .customSelect('SELECT COUNT(*) AS count FROM publisher')
        .getSingle();
    final plan = await ComicVaultRestorePlanner(database: target)
        .build(preview, mode: ComicVaultRestoreMode.merge);
    final after = await target
        .customSelect('SELECT COUNT(*) AS count FROM publisher')
        .getSingle();

    expect(plan.canApply, isTrue);
    expect(plan.insertCount, 1);
    expect(plan.updateCount, 0);
    expect(plan.operations.single.table, 'publisher');
    expect(after.data['count'], before.data['count']);
  });

  test(
    'blocks merge when a secondary unique key is already occupied',
    () async {
      final source = ComicShelfDatabase(NativeDatabase.memory());
      addTearDown(source.close);
      await source.customStatement(
        "INSERT INTO publisher (id, name, slug, created_at) "
        "VALUES ('backup-publisher', 'Backup Press', 'shared-slug', 1)",
      );
      await target.customStatement(
        "INSERT INTO publisher (id, name, slug, created_at) "
        "VALUES ('local-publisher', 'Local Press', 'shared-slug', 2)",
      );

      final preview = await previewFrom(source);
      final plan = await ComicVaultRestorePlanner(database: target)
          .build(preview, mode: ComicVaultRestoreMode.merge);

      expect(plan.canApply, isFalse);
      expect(
        plan.conflicts.any(
          (conflict) => conflict.reason.contains('unique index'),
        ),
        isTrue,
      );
    },
  );

  test(
    'does not stage an already-present stable identity in merge mode',
    () async {
      final source = ComicShelfDatabase(NativeDatabase.memory());
      addTearDown(source.close);
      await source.customStatement(
        "INSERT INTO publisher (id, name, slug, created_at) "
        "VALUES ('same-publisher', 'Backup Name', 'backup-name', 1)",
      );
      await target.customStatement(
        "INSERT INTO publisher (id, name, slug, created_at) "
        "VALUES ('same-publisher', 'Local Name', 'local-name', 2)",
      );

      final preview = await previewFrom(source);
      final plan = await ComicVaultRestorePlanner(database: target)
          .build(preview, mode: ComicVaultRestoreMode.merge);

      expect(plan.canApply, isTrue);
      expect(plan.operations, isEmpty);
      final local = await target
          .customSelect(
            'SELECT name FROM publisher WHERE id = ?',
            variables: [Variable.withString('same-publisher')],
          )
          .getSingle();
      expect(local.data['name'], 'Local Name');
    },
  );

  test(
    'blocks replace when unmatched local comics link to replaceable catalogue rows',
    () async {
      final source = ComicShelfDatabase(NativeDatabase.memory());
      addTearDown(source.close);
      await target.customStatement(
        'INSERT INTO local_comics '
        '(id, source_uri, file_name, file_size, imported_at, page_count, cover_path, sha256) '
        "VALUES ('unmatched-file', 'content://local', 'local.cbz', 100, 1, 1, '/local.jpg', 'local-only-hash')",
      );
      await target.customStatement(
        "INSERT INTO publisher (id, name, slug, created_at) "
        "VALUES ('local-publisher', 'Local Press', 'local-press', 1)",
      );
      await target.customStatement(
        "INSERT INTO series (id, title, sort_title, publisher_id, created_at, updated_at) "
        "VALUES ('local-series', 'Local Series', 'local series', 'local-publisher', 1, 1)",
      );
      await target.customStatement(
        "INSERT INTO issue (id, series_id, display_number, created_at, updated_at) "
        "VALUES ('local-issue', 'local-series', '1', 1, 1)",
      );
      await target.customStatement(
        "INSERT INTO local_file_link "
        "(id, local_comic_id, target_type, target_id, match_confidence, match_source, linked_at) "
        "VALUES ('local-link', 'unmatched-file', 'issue', 'local-issue', 1.0, 'manual', 1)",
      );

      final preview = await previewFrom(source);
      final plan = await ComicVaultRestorePlanner(database: target)
          .build(preview, mode: ComicVaultRestoreMode.replace);

      expect(plan.canApply, isFalse);
      expect(
        plan.conflicts.any(
          (conflict) =>
              conflict.reason.contains('unmatched local comic') &&
              conflict.dataset == 'local file links',
        ),
        isTrue,
      );
    },
  );;

  test(
    'blocks replace when a backup category collides with a retained local category name',
    () async {
      final source = ComicShelfDatabase(NativeDatabase.memory());
      addTearDown(source.close);
      await source.customStatement(
        "INSERT INTO library_categories (id, name, position, created_at) "
        "VALUES ('shared-category', 'Backup renamed', 0, 1)",
      );
      await source.customStatement(
        "INSERT INTO library_categories (id, name, position, created_at) "
        "VALUES ('other-category', 'Local category', 1, 1)",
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

      final preview = await previewFrom(source);
      final plan = await ComicVaultRestorePlanner(database: target)
          .build(preview, mode: ComicVaultRestoreMode.replace);

      expect(plan.canApply, isFalse);
      expect(
        plan.conflicts.any(
          (conflict) =>
              conflict.dataset == 'library categories' &&
              conflict.reason.contains('collide with a category retained'),
        ),
        isTrue,
      );
    },
  );

  test('reports replace deletions and preserved local files', () async {
    final source = ComicShelfDatabase(NativeDatabase.memory());
    addTearDown(source.close);
    await target.customStatement(
      'INSERT INTO local_comics '
      '(id, source_uri, file_name, file_size, imported_at, page_count, cover_path, sha256) '
      "VALUES ('unmatched-file', 'content://local', 'local.cbz', 100, 1, 1, '/local.jpg', 'local-only-hash')",
    );
    await target.customStatement(
      "INSERT INTO publisher (id, name, slug, created_at) "
      "VALUES ('local-publisher', 'Local Press', 'local-press', 1)",
    );
    await target.customStatement(
      "INSERT INTO series (id, title, sort_title, publisher_id, created_at, updated_at) "
      "VALUES ('local-series', 'Local Series', 'local series', 'local-publisher', 1, 1)",
    );
    await target.customStatement(
      "INSERT INTO issue (id, series_id, display_number, created_at, updated_at) "
      "VALUES ('local-issue', 'local-series', '1', 1, 1)",
    );

    final preview = await previewFrom(source);
    final plan = await ComicVaultRestorePlanner(database: target)
        .build(preview, mode: ComicVaultRestoreMode.replace);

    expect(plan.canApply, isTrue);
    expect(plan.deleteCounts['publisher'], 1);
    expect(plan.deleteCounts['series'], 1);
    expect(plan.deleteCounts['issue'], 1);
    expect(plan.deleteCount, greaterThanOrEqualTo(3));
    expect(plan.preservedLocalFileCount, 1);
  });

  test('blocks local file links to missing catalogue records', () async {
    final source = ComicShelfDatabase(NativeDatabase.memory());
    addTearDown(source.close);
    await source.customStatement(
      'INSERT INTO local_comics '
      '(id, source_uri, file_name, file_size, imported_at, page_count, cover_path, sha256) '
      "VALUES ('source-file', 'content://source', 'source.cbz', 100, 1, 1, '/source.jpg', 'shared-hash')",
    );
    await source.customStatement(
      'INSERT INTO local_file_link '
      '(id, local_comic_id, target_type, target_id, match_confidence, match_source, linked_at) '
      "VALUES ('source-link', 'source-file', 'issue', 'missing-issue', 0.9, 'manual', 1)",
    );
    await target.customStatement(
      'INSERT INTO local_comics '
      '(id, source_uri, file_name, file_size, imported_at, page_count, cover_path, sha256) '
      "VALUES ('target-file', 'content://target', 'target.cbz', 100, 2, 1, '/target.jpg', 'shared-hash')",
    );

    final preview = await previewFrom(source);
    final plan = await ComicVaultRestorePlanner(database: target)
        .build(preview, mode: ComicVaultRestoreMode.merge);

    expect(plan.canApply, isFalse);
    expect(
      plan.conflicts.any(
        (conflict) =>
            conflict.reason.contains('linked issue record is missing'),
      ),
      isTrue,
    );
  });

  test(
    'allows replace when backup retains a catalogue target linked by an unmatched comic',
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

      final preview = await previewFrom(source);
      final plan = await ComicVaultRestorePlanner(database: target)
          .build(preview, mode: ComicVaultRestoreMode.replace);

      expect(plan.canApply, isTrue);
      expect(
        plan.conflicts.where(
          (conflict) => conflict.dataset == 'local file links',
        ),
        isEmpty,
      );
    },
  );;
}
