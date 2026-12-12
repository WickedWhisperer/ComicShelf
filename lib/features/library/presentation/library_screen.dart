import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/android_saf_storage.dart';
import '../domain/comic_import_candidate.dart';
import '../domain/local_comic.dart';
import 'library_providers.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  bool _isImporting = false;
  bool _cancelRequested = false;
  String? _progressText;

  Future<void> _showImportOptions() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.file_open_outlined),
              title: const Text('Choose comic files'),
              subtitle: const Text('Select one or more CBZ or ZIP archives'),
              onTap: () => Navigator.pop(context, 'files'),
            ),
            ListTile(
              leading: const Icon(Icons.folder_open_outlined),
              title: const Text('Choose a comic folder'),
              subtitle: const Text('Scan subfolders for CBZ and ZIP archives'),
              onTap: () => Navigator.pop(context, 'folder'),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );

    if (choice != null) {
      await _startImport(choice == 'folder');
    }
  }

  Future<void> _startImport(bool chooseFolder) async {
    if (_isImporting) return;
    setState(() {
      _isImporting = true;
      _cancelRequested = false;
      _progressText = 'Preparing import…';
    });

    try {
      final storage = AndroidSafStorage();
      final documents = chooseFolder
          ? await storage.pickComicFolder()
          : await storage.pickComicFiles();
      if (!mounted || documents.isEmpty) return;

      final service = await ref.read(comicImportServiceProvider.future);
      final scan = await service.scanDocuments(
        documents,
        onProgress: (completed, total) {
          if (mounted) {
            setState(() => _progressText = 'Scanning $completed of $total');
          }
        },
        shouldCancel: () => _cancelRequested,
      );
      if (!mounted) {
        await service.discardCandidates(scan.candidates);
        return;
      }

      final shouldImport = await _showImportReview(scan);
      if (!mounted) {
        await service.discardCandidates(scan.candidates);
        return;
      }

      if (shouldImport == true) {
        final imported = await service.importCandidates(scan.candidates);
        ref.invalidate(localLibraryProvider);
        if (mounted) {
          final skipped = scan.candidates.where((item) => item.duplicate).length;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Imported $imported comic${imported == 1 ? '' : 's'}'
                '${skipped == 0 ? '' : ' · $skipped duplicate${skipped == 1 ? '' : 's'} skipped'}'
                '${scan.failures.isEmpty ? '' : ' · ${scan.failures.length} failed'}',
              ),
            ),
          );
          if (scan.failures.isNotEmpty) {
            await _showFailures(scan.failures);
          }
        }
      } else {
        await service.discardCandidates(scan.candidates);
      }
    } on PlatformException catch (error) {
      ref.invalidate(localLibraryProvider);
      if (mounted) {
        _showMessage(error.message ?? 'Android could not open the selected documents.');
      }
    } catch (_) {
      ref.invalidate(localLibraryProvider);
      if (mounted) {
        _showMessage('The import could not be completed. Please try the files again.');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isImporting = false;
          _progressText = null;
          _cancelRequested = false;
        });
      }
    }
  }

  Future<bool?> _showImportReview(ComicImportScanResult scan) {
    final importable = scan.candidates.where((item) => !item.duplicate).length;
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Review import'),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (scan.cancelled)
                  const Text('Scan stopped after the current file. Review the files found so far.'),
                Text(
                  '$importable ready to import · '
                  '${scan.candidates.length - importable} duplicates',
                ),
                const SizedBox(height: 12),
                for (final candidate in scan.candidates)
                  _ImportCandidateTile(candidate: candidate),
                if (scan.failures.isNotEmpty) ...[
                  const Divider(height: 24),
                  Text(
                    '${scan.failures.length} file(s) could not be scanned',
                    style: Theme.of(dialogContext).textTheme.titleSmall,
                  ),
                  for (final failure in scan.failures)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        '${failure.fileName}: ${failure.message}',
                        style: Theme.of(dialogContext).textTheme.bodySmall,
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: importable == 0
                ? null
                : () => Navigator.pop(dialogContext, true),
            child: Text('Import $importable'),
          ),
        ],
      ),
    );
  }

  Future<void> _showFailures(List<ComicImportFailure> failures) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Some files were skipped'),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final failure in failures)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text('${failure.fileName}\n${failure.message}'),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final library = ref.watch(localLibraryProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Library'),
        bottom: _isImporting
            ? const PreferredSize(
                preferredSize: Size.fromHeight(3),
                child: LinearProgressIndicator(),
              )
            : null,
        actions: [
          IconButton(
            tooltip: _isImporting ? 'Stop after current file' : 'Import comics',
            onPressed: _isImporting
                ? () => setState(() => _cancelRequested = true)
                : _showImportOptions,
            icon: Icon(_isImporting ? Icons.close : Icons.add),
          ),
        ],
      ),
      body: library.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => _LibraryError(
          onRetry: () => ref.invalidate(localLibraryProvider),
        ),
        data: (comics) {
          if (comics.isEmpty) {
            return _EmptyLibrary(
              isImporting: _isImporting,
              onImport: _showImportOptions,
            );
          }
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(localLibraryProvider),
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              itemCount: comics.length,
              separatorBuilder: (context, index) =>
                  const Divider(height: 1, indent: 92),
              itemBuilder: (context, index) => _LibraryComicTile(
                comic: comics[index],
              ),
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _isImporting ? null : _showImportOptions,
        icon: _isImporting
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.add),
        label: Text(_isImporting ? (_progressText ?? 'Scanning') : 'Import comics'),
      ),
    );
  }
}

class _EmptyLibrary extends StatelessWidget {
  const _EmptyLibrary({
    required this.isImporting,
    required this.onImport,
  });

  final bool isImporting;
  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.collections_bookmark_outlined,
                size: 56,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: 20),
              Text(
                'Your library starts here',
                style: theme.textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                'Import CBZ or ZIP comics from your device. Your files stay '
                'where they are, and your library works offline.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: isImporting ? null : onImport,
                icon: const Icon(Icons.add),
                label: const Text('Import comics'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LibraryComicTile extends StatelessWidget {
  const _LibraryComicTile({required this.comic});

  final LocalComic comic;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: 8),
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: SizedBox(
          width: 64,
          height: 88,
          child: Image.file(
            File(comic.coverPath),
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => ColoredBox(
              color: theme.colorScheme.surfaceContainerHighest,
              child: const Icon(Icons.menu_book_outlined),
            ),
          ),
        ),
      ),
      title: Text(
        comic.displayTitle,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        [
          if (comic.publisher != null) comic.publisher!,
          '${comic.pageCount} pages',
          comic.fileName,
        ].join(' · '),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

class _ImportCandidateTile extends StatelessWidget {
  const _ImportCandidateTile({required this.candidate});

  final ComicImportCandidate candidate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (candidate.coverPath.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: Image.file(
                File(candidate.coverPath),
                width: 48,
                height: 66,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => const SizedBox(
                  width: 48,
                  height: 66,
                  child: Icon(Icons.menu_book_outlined),
                ),
              ),
            )
          else
            const SizedBox(
              width: 48,
              height: 66,
              child: Icon(Icons.file_present_outlined),
            ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  candidate.displayTitle,
                  style: theme.textTheme.titleSmall,
                ),
                Text(
                  candidate.fileName,
                  style: theme.textTheme.bodySmall,
                ),
                if (candidate.pages.isNotEmpty)
                  Text(
                    '${candidate.pages.length} pages · '
                    '${_formatFileSize(candidate.fileSize)}',
                    style: theme.textTheme.bodySmall,
                  ),
                if (candidate.duplicate)
                  Text(
                    'Already in library — will be skipped',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.secondary,
                    ),
                  ),
                if (candidate.warning != null)
                  Text(
                    candidate.warning!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LibraryError extends StatelessWidget {
  const _LibraryError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Your local library could not be loaded.'),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: onRetry,
            child: const Text('Try again'),
          ),
        ],
      ),
    );
  }
}

String _formatFileSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}
