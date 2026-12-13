import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../library/data/android_saf_storage.dart';
import '../../library/presentation/library_providers.dart';
import '../data/comicvault_backup_exporter.dart';
import '../data/comicvault_backup_validator.dart';
import '../data/comicvault_restore_preview.dart';

class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  bool _exporting = false;
  bool _loadingPreview = false;
  String? _lastBackupAt;
  int? _lastBackupSizeBytes;
  String? _lastBackupScope;
  String? _lastBackupFileName;
  String? _statusError;
  String? _restoreError;
  ComicVaultRestorePreview? _preview;

  @override
  void initState() {
    super.initState();
    _loadBackupStatus();
  }

  Future<void> _loadBackupStatus() async {
    try {
      final database = await ref.read(comicShelfDatabaseProvider.future);
      final values = await Future.wait<String?>([
        database.getLibraryPreference('backup.lastExportAt'),
        database.getLibraryPreference('backup.lastExportSizeBytes'),
        database.getLibraryPreference('backup.lastExportScope'),
        database.getLibraryPreference('backup.lastExportFileName'),
      ]);
      if (!mounted) return;
      setState(() {
        _lastBackupAt = values[0];
        _lastBackupSizeBytes = int.tryParse(values[1] ?? '');
        _lastBackupScope = values[2];
        _lastBackupFileName = values[3];
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _statusError = 'Could not load backup status: $error');
    }
  }

  Future<void> _exportBackup() async {
    setState(() => _exporting = true);
    try {
      final database = await ref.read(comicShelfDatabaseProvider.future);
      final result = await ComicVaultBackupExporter(database: database)
          .exportToUserSelectedFile(appVersion: '1.0.0+1');
      if (!mounted) return;

      if (result != null) {
        setState(() {
          _lastBackupAt = result.createdAt.toIso8601String();
          _lastBackupSizeBytes = result.sizeBytes;
          _lastBackupScope = result.scope;
          _lastBackupFileName = result.fileName;
          _statusError = result.statusSaved ? null : 'Backup was exported, but its status could not be saved locally.';
        });
      }

      final message = result == null
          ? 'Backup export cancelled.'
          : result.statusSaved
          ? 'Backup saved · ${_formatSize(result.sizeBytes)}'
          : 'Backup saved, but status details could not be saved.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Backup export failed: $error')));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _selectAndPreviewBackup() async {
    setState(() {
      _loadingPreview = true;
      _restoreError = null;
      _preview = null;
    });
    CachedSafDocument? cached;
    final storage = AndroidSafStorage();
    try {
      final documents = await storage.pickComicFiles();
      if (documents.isEmpty) return;
      final candidates = documents
          .where(
            (document) => document.name.toLowerCase().endsWith('.comicvault'),
          )
          .toList(growable: false);
      if (candidates.isEmpty) {
        throw const FormatException(
          'Select a .comicvault backup file to continue.',
        );
      }
      if (candidates.length > 1) {
        throw const FormatException('Select one .comicvault file at a time.');
      }

      cached = await storage.copyToCache(
        candidates.single,
        maximumBytes: ComicVaultBackupValidator.maximumArchiveBytes,
      );
      final bytes = await File(cached.path).readAsBytes();
      final database = await ref.read(comicShelfDatabaseProvider.future);
      final validation = ComicVaultBackupValidator(
        supportedDatabaseSchemaVersion: database.schemaVersion,
      ).validate(bytes);
      final preview = await ComicVaultRestorePreviewBuilder(database: database)
          .build(validation);
      if (!mounted) return;
      setState(() => _preview = preview);
    } catch (error) {
      if (!mounted) return;
      setState(() => _restoreError = 'Could not preview backup: $error');
    } finally {
      if (cached != null) {
        try {
          await storage.deleteCachedFile(cached.path);
        } catch (_) {
          // A failed cache cleanup must not change the validation result.
        }
      }
      if (mounted) setState(() => _loadingPreview = false);
    }
  }

  String _formatDate(String value) {
    final date = DateTime.tryParse(value);
    if (date == null) return value;
    return date.toLocal().toString().split('.').first;
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  String _datasetLabel(String path) {
    final name = path.split('#').last.split('/').last.replaceAll('.json', '');
    return name
        .replaceAllMapped(
          RegExp(r'([a-z])([A-Z])'),
          (match) => '${match[1]} ${match[2]}',
        )
        .replaceAll('_', ' ');
  }

  @override
  Widget build(BuildContext context) {
    final preview = _preview;
    return Scaffold(
      appBar: AppBar(title: const Text('Backup & restore')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.backup_outlined, size: 32),
                  const SizedBox(height: 12),
                  Text(
                    'Manual backup',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Export your catalogue, library, tracking, reading lists, '
                    'bookmarks, settings and source repository definitions to '
                    'a versioned .comicvault file.',
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Comic archives and page images are not included. File paths, '
                    'SAF permissions, source credentials, account tokens and '
                    'sync transport data are excluded. Re-import your comic files '
                    'separately on another device.',
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: _exporting ? null : _exportBackup,
                    icon: _exporting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.file_upload_outlined),
                    label: Text(
                      _exporting ? 'Preparing backup…' : 'Export backup',
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Backup status',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _lastBackupAt == null
                        ? 'No successful backup yet.'
                        : 'Last backup: ${_formatDate(_lastBackupAt!)}',
                  ),
                  if (_lastBackupSizeBytes != null)
                    Text('File size: ${_formatSize(_lastBackupSizeBytes!)}'),
                  if (_lastBackupFileName != null)
                    Text('File: $_lastBackupFileName'),
                  Text(
                    'Scope: ${_lastBackupScope ?? BackupExportResult.defaultScope}',
                  ),
                  if (_statusError != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _statusError!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Restore preview',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Choose a .comicvault file to validate it and compare its '
                    'records with this device. Previewing never changes your library.',
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _loadingPreview ? null : _selectAndPreviewBackup,
                    icon: _loadingPreview
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.file_open_outlined),
                    label: Text(
                      _loadingPreview ? 'Validating backup…' : 'Choose backup',
                    ),
                  ),
                  if (_restoreError != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _restoreError!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                  if (preview != null) ...[
                    const Divider(height: 28),
                    Text(
                      'Backup created: ${_formatDate(preview.validation.createdAt.toIso8601String())}',
                    ),
                    Text(
                      'Created with app version ${preview.validation.appVersion}',
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _PreviewTotal(
                            label: 'Records',
                            value: preview.backupRecords,
                          ),
                        ),
                        Expanded(
                          child: _PreviewTotal(
                            label: 'Already here',
                            value: preview.existingRecords,
                          ),
                        ),
                        Expanded(
                          child: _PreviewTotal(
                            label: 'New',
                            value: preview.newRecords,
                          ),
                        ),
                        Expanded(
                          child: _PreviewTotal(
                            label: 'Ambiguous',
                            value: preview.ambiguousRecords,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Dataset comparison',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    for (final dataset in preview.datasets)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(_datasetLabel(dataset.path)),
                        subtitle: Text(
                          '${dataset.existingRecords} already present · '
                          '${dataset.newRecords} new',
                        ),
                        trailing: Text('${dataset.backupRecords}'),
                      ),
                    if (preview.unmatchedFileRecords > 0) ...[
                      const SizedBox(height: 8),
                      Text(
                        '${preview.unmatchedFileRecords} file-specific records '
                        'have no matching local comic. They will not create '
                        'local comic entries.',
                      ),
                    ],
                    if (preview.hasAmbiguousFileMatches) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Some backup file records match multiple local files '
                        'with the same SHA-256. Restore is blocked for these '
                        'records until the ambiguity is resolved.',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    const Text(
                      'This is a read-only preview. No records have been '
                      'imported, replaced or modified.',
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewTotal extends StatelessWidget {
  const _PreviewTotal({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value.toString(), style: Theme.of(context).textTheme.titleLarge),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
