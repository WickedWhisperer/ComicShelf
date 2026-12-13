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
}
