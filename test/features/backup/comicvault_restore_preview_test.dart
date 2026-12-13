import 'package:comic_shelf/features/backup/data/comicvault_backup_exporter.dart';
import 'package:comic_shelf/features/backup/data/comicvault_backup_validator.dart';
import 'package:comic_shelf/features/backup/data/comicvault_restore_preview.dart';
import 'package:comic_shelf/features/library/data/comic_shelf_database.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late ComicShelfDatabase database;

  setUp(() {
    database = ComicShelfDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await database.close();
  });

  test(
    'matches existing records by stable identity without writing data',
    () async {
      await database.customStatement(
        "INSERT INTO publisher (id, name, slug, created_at) "
        "VALUES ('publisher-1', 'Example Press', 'example-press', 1)",
      );
      await database.customStatement(
        "INSERT INTO series (id, title, sort_title, publisher_id, created_at, updated_at) "
        "VALUES ('series-1', 'Example Series', 'example series', 'publisher-1', 1, 1)",
      );

      final bytes = await ComicVaultBackupExporter(database: database)
          .buildArchive(appVersion: '1.0.0+1');
      final validation = ComicVaultBackupValidator(
        supportedDatabaseSchemaVersion: database.schemaVersion,
      ).validate(bytes);

      final before = await database
          .customSelect('SELECT COUNT(*) AS count FROM publisher')
          .getSingle();
      final preview = await ComicVaultRestorePreviewBuilder(database: database)
          .build(validation);
      final after = await database
          .customSelect('SELECT COUNT(*) AS count FROM publisher')
          .getSingle();

      final publisherPreview = preview.datasets.singleWhere(
        (dataset) => dataset.path == 'data/publishers.json',
      );
      expect(publisherPreview.backupRecords, 1);
      expect(publisherPreview.existingRecords, 1);
      expect(publisherPreview.newRecords, 0);
      expect(preview.existingRecords, greaterThanOrEqualTo(2));
      expect(after.data['count'], before.data['count']);
    },
  );

  test('counts records absent from the current database as new', () async {
    final source = ComicShelfDatabase(NativeDatabase.memory());
    addTearDown(source.close);
    await source.customStatement(
      "INSERT INTO publisher (id, name, slug, created_at) "
      "VALUES ('publisher-new', 'New Press', 'new-press', 1)",
    );
    final bytes = await ComicVaultBackupExporter(database: source)
        .buildArchive(appVersion: '1.0.0+1');
    final validation = ComicVaultBackupValidator(
      supportedDatabaseSchemaVersion: source.schemaVersion,
    ).validate(bytes);

    final preview = await ComicVaultRestorePreviewBuilder(database: database)
        .build(validation);
    final publisherPreview = preview.datasets.singleWhere(
      (dataset) => dataset.path == 'data/publishers.json',
    );

    expect(publisherPreview.backupRecords, 1);
    expect(publisherPreview.existingRecords, 0);
    expect(publisherPreview.newRecords, 1);
  });

  test('rejects duplicate stable identities inside the backup', () async {
    final bytes = await ComicVaultBackupExporter(database: database)
        .buildArchive(appVersion: '1.0.0+1');
    final validation = ComicVaultBackupValidator(
      supportedDatabaseSchemaVersion: database.schemaVersion,
    ).validate(bytes);
    final datasets = Map<String, Object?>.from(validation.datasets);
    final publishers = List<Map<String, Object?>>.from(
      datasets['data/publishers.json']! as List,
    );
    publishers.add({'id': 'duplicate-publisher', 'name': 'First'});
    publishers.add({'id': 'duplicate-publisher', 'name': 'Second'});
    datasets['data/publishers.json'] = publishers;
    final invalidValidation = ComicVaultBackupValidation(
      manifest: validation.manifest,
      datasets: datasets,
      datasetRecordCounts: validation.datasetRecordCounts,
      totalRecords: validation.totalRecords + 2,
    );

    final builder = ComicVaultRestorePreviewBuilder(database: database);
    await expectLater(
      builder.build(invalidValidation),
      throwsA(isA<FormatException>()),
    );
  });
}
