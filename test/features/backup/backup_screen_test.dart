import 'dart:io';
import 'dart:typed_data';

import 'package:comic_shelf/features/backup/data/comicvault_backup_exporter.dart';
import 'package:comic_shelf/features/backup/presentation/backup_screen.dart';
import 'package:comic_shelf/features/library/data/comic_shelf_database.dart';
import 'package:comic_shelf/features/library/presentation/library_providers.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _storageChannel = MethodChannel('com.comicshelf/storage');

Future<Uint8List> _createBackup({
  required String publisherId,
  required String publisherName,
  required String publisherSlug,
}) async {
  final source = ComicShelfDatabase(NativeDatabase.memory());
  try {
    await source.customStatement(
      'INSERT INTO publisher (id, name, slug, created_at) VALUES (?, ?, ?, 1)',
      [publisherId, publisherName, publisherSlug],
    );
    return await ComicVaultBackupExporter(database: source)
        .buildArchive(appVersion: '1.0.0+1');
  } finally {
    await source.close();
  }
}

Future<void> _pumpBackupScreen(
  WidgetTester tester, {
  required ComicShelfDatabase database,
  required Uint8List backupBytes,
}) async {
  final directory = await Directory.systemTemp.createTemp('comicvault-widget-');
  final backupFile = File('${directory.path}/fixture.comicvault');
  await backupFile.writeAsBytes(backupBytes);

  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_storageChannel, (call) async {
        switch (call.method) {
          case 'pickComicFiles':
            return [
              {
                'uri': 'content://backup/fixture',
                'name': 'fixture.comicvault',
                'size': backupBytes.length,
                'lastModified': 1,
                'persisted': false,
              },
            ];
          case 'copyUriToCache':
            return {
              'path': backupFile.path,
              'name': 'fixture.comicvault',
              'size': backupBytes.length,
            };
          case 'deleteCachedFile':
            return null;
          default:
            throw MissingPluginException('Unexpected method: ${call.method}');
        }
      });

  addTearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_storageChannel, null);
    await directory.delete(recursive: true);
  });

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        comicShelfDatabaseProvider.overrideWith((ref) async => database),
      ],
      child: const MaterialApp(home: BackupScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _loadPreview(WidgetTester tester) async {
  await tester.tap(find.text('Choose backup'));
  await tester.pumpAndSettle();
  expect(find.text('Dataset comparison'), findsOneWidget);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('merge confirmation can be cancelled without changing data', (
    tester,
  ) async {
    final database = ComicShelfDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final backup = await _createBackup(
      publisherId: 'backup-publisher',
      publisherName: 'Backup Press',
      publisherSlug: 'backup-press',
    );
    await _pumpBackupScreen(
      tester,
      database: database,
      backupBytes: backup,
    );

    await _loadPreview(tester);
    await tester.tap(find.text('Prepare merge'));
    await tester.pumpAndSettle();
    expect(find.text('Merge plan'), findsOneWidget);

    await tester.tap(find.text('Confirm merge'));
    await tester.pumpAndSettle();
    expect(find.text('Confirm merge restore'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    final rows = await database
        .customSelect('SELECT COUNT(*) AS count FROM publisher')
        .getSingle();
    expect(rows.data['count'], 0);
    expect(find.text('Confirm merge restore'), findsNothing);
  });

  testWidgets('merge conflicts disable the apply action', (tester) async {
    final database = ComicShelfDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    await database.customStatement(
      "INSERT INTO publisher (id, name, slug, created_at) "
      "VALUES ('local-publisher', 'Local Press', 'shared-slug', 1)",
    );
    final backup = await _createBackup(
      publisherId: 'backup-publisher',
      publisherName: 'Backup Press',
      publisherSlug: 'shared-slug',
    );
    await _pumpBackupScreen(
      tester,
      database: database,
      backupBytes: backup,
    );

    await _loadPreview(tester);
    await tester.tap(find.text('Prepare merge'));
    await tester.pumpAndSettle();

    expect(find.textContaining('conflict(s) must be resolved'), findsOneWidget);
    final applyButton = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Confirm merge'),
    );
    expect(applyButton.onPressed, isNull);
  });

  testWidgets('replace requires confirmation and displays apply success', (
    tester,
  ) async {
    final database = ComicShelfDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final backup = await _createBackup(
      publisherId: 'backup-publisher',
      publisherName: 'Backup Press',
      publisherSlug: 'backup-press',
    );
    await _pumpBackupScreen(
      tester,
      database: database,
      backupBytes: backup,
    );

    await _loadPreview(tester);
    await tester.tap(find.text('Prepare replace'));
    await tester.pumpAndSettle();
    expect(find.text('Replace plan'), findsOneWidget);

    await tester.tap(find.text('Confirm replace'));
    await tester.pumpAndSettle();
    expect(find.text('Confirm replace restore'), findsOneWidget);
    await tester.tap(find.text('Replace library data'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Restore complete · 1 added'), findsOneWidget);
    final rows = await database
        .customSelect('SELECT id FROM publisher')
        .get();
    expect(rows.single.data['id'], 'backup-publisher');
  });

  testWidgets('stale restore plan displays an apply error', (tester) async {
    final database = ComicShelfDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final backup = await _createBackup(
      publisherId: 'backup-publisher',
      publisherName: 'Backup Press',
      publisherSlug: 'backup-press',
    );
    await _pumpBackupScreen(
      tester,
      database: database,
      backupBytes: backup,
    );

    await _loadPreview(tester);
    await tester.tap(find.text('Prepare merge'));
    await tester.pumpAndSettle();
    await database.customStatement(
      "INSERT INTO publisher (id, name, slug, created_at) "
      "VALUES ('concurrent-publisher', 'Concurrent Press', 'concurrent-press', 2)",
    );

    await tester.tap(find.text('Confirm merge'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Merge backup'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Restore failed:'), findsOneWidget);
    final rows = await database
        .customSelect('SELECT id FROM publisher ORDER BY id')
        .get();
    expect(rows.map((row) => row.data['id']), ['concurrent-publisher']);
  });
}
