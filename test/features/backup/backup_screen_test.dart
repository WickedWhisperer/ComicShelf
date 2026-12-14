import 'dart:io';

import 'package:comic_shelf/features/backup/data/comicvault_backup_exporter.dart';
import 'package:comic_shelf/features/backup/presentation/backup_screen.dart';
import 'package:comic_shelf/features/library/data/comic_shelf_database.dart';
import 'package:comic_shelf/features/library/presentation/library_providers.dart';
import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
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
  final directory = await tester.runAsync(
    () => Directory.systemTemp.createTemp('comicvault-widget-'),
  );
  if (directory == null) {
    throw StateError('Could not create the ComicVault widget-test fixture.');
  }
  final backupFile = File('${directory.path}/fixture.comicvault');
  await tester.runAsync(() => backupFile.writeAsBytes(backupBytes));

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
    await tester.runAsync(() => directory.delete(recursive: true));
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

Future<void> _tapText(WidgetTester tester, String text) async {
  final target = find.text(text);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
}

Future<void> _loadPreview(WidgetTester tester) async {
  await _tapText(tester, 'Choose backup');
  await _pumpUntilText(tester, 'Dataset comparison');
}

Future<void> _pumpUntilText(
  WidgetTester tester,
  String text, {
  Duration timeout = const Duration(seconds: 8),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    await tester.pump(const Duration(milliseconds: 16));
    // File reads and the native Drift executor use real asynchronous work.
    // Widget tests run in FakeAsync, so periodically yield through runAsync.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    if (find.textContaining(text).evaluate().isNotEmpty) return;
  }
  fail('Timed out waiting for "$text".');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('merge confirmation can be cancelled without changing data', (
    tester,
  ) async {
    final backup = await _createBackup(
      publisherId: 'backup-publisher',
      publisherName: 'Backup Press',
      publisherSlug: 'backup-press',
    );
    final database = ComicShelfDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    await _pumpBackupScreen(tester, database: database, backupBytes: backup);

    await _loadPreview(tester);
    await _tapText(tester, 'Prepare merge');
    await _pumpUntilText(tester, 'Merge plan');

    await _tapText(tester, 'Confirm merge');
    await tester.pumpAndSettle();
    expect(find.text('Confirm merge restore'), findsOneWidget);
    await _tapText(tester, 'Cancel');
    await tester.pumpAndSettle();

    final rows = await database
        .customSelect('SELECT COUNT(*) AS count FROM publisher')
        .getSingle();
    expect(rows.data['count'], 0);
    expect(find.text('Confirm merge restore'), findsNothing);
  });

  testWidgets('merge conflicts disable the apply action', (tester) async {
    final backup = await _createBackup(
      publisherId: 'backup-publisher',
      publisherName: 'Backup Press',
      publisherSlug: 'shared-slug',
    );
    final database = ComicShelfDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    await database.customStatement(
      "INSERT INTO publisher (id, name, slug, created_at) "
      "VALUES ('local-publisher', 'Local Press', 'shared-slug', 1)",
    );
    await _pumpBackupScreen(tester, database: database, backupBytes: backup);

    await _loadPreview(tester);
    await _tapText(tester, 'Prepare merge');
    await _pumpUntilText(tester, 'conflict(s) must be resolved');
    final applyButton = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Confirm merge'),
    );
    expect(applyButton.onPressed, isNull);
  });

  testWidgets('replace requires confirmation and displays apply success', (
    tester,
  ) async {
    final backup = await _createBackup(
      publisherId: 'backup-publisher',
      publisherName: 'Backup Press',
      publisherSlug: 'backup-press',
    );
    final database = ComicShelfDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    await _pumpBackupScreen(tester, database: database, backupBytes: backup);

    await _loadPreview(tester);
    await _tapText(tester, 'Prepare replace');
    await _pumpUntilText(tester, 'Replace plan');

    await _tapText(tester, 'Confirm replace');
    await tester.pumpAndSettle();
    expect(find.text('Confirm replace restore'), findsOneWidget);
    await _tapText(tester, 'Replace library data');
    await tester.pumpAndSettle();

    expect(find.textContaining('Restore complete · 1 added'), findsOneWidget);
    final rows = await database.customSelect('SELECT id FROM publisher').get();
    expect(rows.single.data['id'], 'backup-publisher');
  });

  testWidgets('stale restore plan displays an apply error', (tester) async {
    final backup = await _createBackup(
      publisherId: 'backup-publisher',
      publisherName: 'Backup Press',
      publisherSlug: 'backup-press',
    );
    final database = ComicShelfDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    await _pumpBackupScreen(tester, database: database, backupBytes: backup);

    await _loadPreview(tester);
    await _tapText(tester, 'Prepare merge');
    await _pumpUntilText(tester, 'Merge plan');
    await database.customStatement(
      "INSERT INTO publisher (id, name, slug, created_at) "
      "VALUES ('concurrent-publisher', 'Concurrent Press', 'concurrent-press', 2)",
    );

    await _tapText(tester, 'Confirm merge');
    await tester.pumpAndSettle();
    await _tapText(tester, 'Merge backup');
    await _pumpUntilText(tester, 'Restore failed:');
    final rows = await database
        .customSelect('SELECT id FROM publisher ORDER BY id')
        .get();
    expect(rows.map((row) => row.data['id']), ['concurrent-publisher']);
  });
}
