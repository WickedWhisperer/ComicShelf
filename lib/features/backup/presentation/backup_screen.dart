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

  Future<void> _exportBackup() async {
    setState(() => _exporting = true);
    try {
      final database = await ref.read(comicShelfDatabaseProvider.future);
      final saved = await ComicVaultBackupExporter(database: database)
          .exportToUserSelectedFile(appVersion: '1.0.0+1');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            saved
                ? 'ComicShelf backup exported successfully.'
                : 'Backup export cancelled.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Backup export failed: $error')));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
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
