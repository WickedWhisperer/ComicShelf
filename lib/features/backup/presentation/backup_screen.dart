import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../library/data/android_saf_storage.dart';
import '../../library/presentation/library_providers.dart';
import '../data/comicvault_backup_exporter.dart';
import '../data/comicvault_backup_validator.dart';
import '../data/comicvault_restore_applier.dart';
import '../data/comicvault_restore_plan.dart';
import '../data/comicvault_restore_preview.dart';

class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  bool _exporting = false;
  bool _loadingPreview = false;
  bool _planningRestore = false;
  bool _restoring = false;
  String? _lastBackupAt;
  int? _lastBackupSizeBytes;
  String? _lastBackupScope;
  String? _lastBackupFileName;
  String? _statusError;
  String? _restoreError;
  ComicVaultRestorePreview? _preview;
  ComicVaultRestorePlan? _restorePlan;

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
      _restorePlan = null;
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

  Future<void> _prepareRestore(ComicVaultRestoreMode mode) async {
    final preview = _preview;
    if (preview == null) return;
    setState(() {
      _planningRestore = true;
      _restoreError = null;
      _restorePlan = null;
    });
    try {
      final database = await ref.read(comicShelfDatabaseProvider.future);
      final plan = await ComicVaultRestorePlanner(database: database)
          .build(preview, mode: mode);
      if (!mounted) return;
      setState(() => _restorePlan = plan);
    } catch (error) {
      if (!mounted) return;
      setState(() => _restoreError = 'Could not prepare restore: $error');
    } finally {
      if (mounted) setState(() => _planningRestore = false);
    }
  }

  Future<void> _confirmAndApplyRestore() async {
    final plan = _restorePlan;
    if (plan == null || !plan.canApply) return;
    final isReplace = plan.mode == ComicVaultRestoreMode.replace;
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          isReplace ? 'Confirm replace restore' : 'Confirm merge restore',
        ),
        content: Text(
          isReplace
              ? 'Replace the backup-managed catalogue, tracking, reading lists, source definitions and settings. Local comic files and page data will not be deleted. Unmatched local comics and their file-specific state will be preserved. For files matched by SHA-256, backup overrides, reading progress, bookmarks and links replace the current values.'
              : 'Add records that are missing from this device. Existing records with the same stable identity will be kept as they are.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(isReplace ? 'Replace library data' : 'Merge backup'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _restoring = true;
      _restoreError = null;
    });
    try {
      final database = await ref.read(comicShelfDatabaseProvider.future);
      final result = await ComicVaultRestoreApplier(database: database)
          .apply(plan, confirmedMode: plan.mode, userConfirmed: true);
      if (!mounted) return;
      setState(() {
        _preview = null;
        _restorePlan = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Restore complete · ${result.insertedRecords} added · '
            '${result.updatedRecords} updated',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _restoreError = 'Restore failed: $error');
    } finally {
      if (mounted) setState(() => _restoring = false);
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
                    onPressed: _exporting || _planningRestore || _restoring
                        ? null
                        : _exportBackup,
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
                    onPressed: _loadingPreview || _planningRestore || _restoring
                        ? null
                        : _selectAndPreviewBackup,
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

                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.tonalIcon(
                          onPressed:
                              _planningRestore || _restoring || _loadingPreview
                              ? null
                              : () => _prepareRestore(
                                  ComicVaultRestoreMode.merge,
                                ),
                          icon: _planningRestore
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.merge_type),
                          label: const Text('Prepare merge'),
                        ),
                        OutlinedButton.icon(
                          onPressed:
                              _planningRestore || _restoring || _loadingPreview
                              ? null
                              : () => _prepareRestore(
                                  ComicVaultRestoreMode.replace,
                                ),
                          icon: const Icon(Icons.swap_horiz),
                          label: const Text('Prepare replace'),
                        ),
                      ],
                    ),
                    if (_restorePlan != null) ...[
                      const SizedBox(height: 16),
                      _RestorePlanSummary(
                        plan: _restorePlan!,
                        onApply: _restoring ? null : _confirmAndApplyRestore,
                        restoring: _restoring,
                      ),
                    ],
                    const SizedBox(height: 8),
                    const Text(
                      'No data changes occur until you prepare a restore and '
                      'confirm the selected action.',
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

class _RestorePlanSummary extends StatelessWidget {
  const _RestorePlanSummary({
    required this.plan,
    required this.onApply,
    required this.restoring,
  });

  final ComicVaultRestorePlan plan;
  final VoidCallback? onApply;
  final bool restoring;

  @override
  Widget build(BuildContext context) {
    final isReplace = plan.mode == ComicVaultRestoreMode.replace;
    final errorColor = Theme.of(context).colorScheme.error;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).dividerColor),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isReplace ? 'Replace plan' : 'Merge plan',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(
            '${plan.insertCount} records to add · '
            '${plan.updateCount} local file records to update',
          ),
          if (isReplace && plan.deleteCount > 0)
            Text(
              '${plan.deleteCount} existing records will be replaced or removed.',
            ),
          if (isReplace && plan.preservedLocalFileCount > 0)
            Text(
              '${plan.preservedLocalFileCount} local comic files and their '
              'file-specific state will be preserved.',
            ),
          if (plan.unmatchedFileRecords > 0)
            Text(
              '${plan.unmatchedFileRecords} file-specific records will be skipped because their files are not on this device.',
            ),
          if (isReplace && plan.preservedCategoryIds.isNotEmpty)
            Text(
              '${plan.preservedCategoryIds.length} categories are retained for unmatched local comics.',
            ),
          if (plan.ambiguousFileRecords > 0) ...[
            const SizedBox(height: 8),
            Text(
              '${plan.ambiguousFileRecords} file records have ambiguous SHA-256 matches. Restore is blocked until those matches are resolved.',
              style: TextStyle(color: errorColor),
            ),
          ],
          if (plan.conflicts.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              '${plan.conflicts.length} conflict(s) must be resolved before restore:',
              style: TextStyle(color: errorColor),
            ),
            for (final conflict in plan.conflicts.take(6))
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  '• ${conflict.dataset}: ${conflict.reason}',
                  style: TextStyle(color: errorColor),
                ),
              ),
            if (plan.conflicts.length > 6)
              Text(
                'And ${plan.conflicts.length - 6} more conflict(s).',
                style: TextStyle(color: errorColor),
              ),
          ],
          if (!plan.canApply &&
              plan.conflicts.isEmpty &&
              plan.ambiguousFileRecords == 0)
            Text(
              'This plan cannot be applied. Prepare a new plan after resolving the issue.',
              style: TextStyle(color: errorColor),
            ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: plan.canApply ? onApply : null,
            icon: restoring
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.restore),
            label: Text(
              restoring
                  ? 'Restoring…'
                  : isReplace
                  ? 'Confirm replace'
                  : 'Confirm merge',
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
