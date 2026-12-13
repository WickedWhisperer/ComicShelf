import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../library/presentation/library_providers.dart';
import '../data/comicvault_backup_exporter.dart';

class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  bool _exporting = false;
  String? _lastBackupAt;
  int? _lastBackupSizeBytes;
  String? _lastBackupScope;
  String? _lastBackupFileName;
  String? _statusError;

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
          _statusError = result.statusSaved
              ? null
              : 'Backup was exported, but its status could not be saved locally.';
        });
      }

      final message = result == null
          ? 'Backup export cancelled.'
          : result.statusSaved
              ? 'Backup saved · ${_formatSize(result.sizeBytes)}'
              : 'Backup saved, but status details could not be saved.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Backup export failed: $error')),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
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

  @override
  Widget build(BuildContext context) {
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
                  Text('Scope: ${_lastBackupScope ?? BackupExportResult.defaultScope}'),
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
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Restore is not available yet. The next backup slice will add '
                'archive validation, a duplicate-aware preview and explicit '
                'merge or replace with transactional rollback.',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
