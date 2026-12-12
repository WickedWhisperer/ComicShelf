import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/local_comic.dart';
import 'library_providers.dart';

class ComicDetailScreen extends ConsumerWidget {
  const ComicDetailScreen({super.key, required this.comicId});

  final String comicId;

  Future<void> _editMetadata(
    BuildContext context,
    WidgetRef ref,
    LocalComic comic,
  ) async {
    final title = TextEditingController(text: comic.effectiveTitle ?? '');
    final series = TextEditingController(text: comic.effectiveSeries ?? '');
    final issue = TextEditingController(text: comic.effectiveIssueNumber ?? '');
    final volume = TextEditingController(text: comic.effectiveVolume ?? '');
    final publisher = TextEditingController(
      text: comic.effectivePublisher ?? '',
    );
    final year = TextEditingController(text: comic.effectiveYear ?? '');
    final summary = TextEditingController(text: comic.effectiveSummary ?? '');
    final save = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit comic metadata'),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: series,
                  decoration: const InputDecoration(labelText: 'Series'),
                ),
                TextField(
                  controller: title,
                  decoration: const InputDecoration(labelText: 'Title'),
                ),
                TextField(
                  controller: issue,
                  decoration: const InputDecoration(labelText: 'Issue number'),
                ),
                TextField(
                  controller: volume,
                  decoration: const InputDecoration(labelText: 'Volume'),
                ),
                TextField(
                  controller: publisher,
                  decoration: const InputDecoration(labelText: 'Publisher'),
                ),
                TextField(
                  controller: year,
                  decoration: const InputDecoration(labelText: 'Year'),
                ),
                TextField(
                  controller: summary,
                  minLines: 2,
                  maxLines: 5,
                  decoration: const InputDecoration(labelText: 'Summary'),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Edits are saved as user overrides. Embedded ComicInfo.xml values are preserved.',
                ),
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
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (save == true) {
      final database = await ref.read(comicShelfDatabaseProvider.future);
      await database.updateMetadataOverrides(
        comicId: comic.id,
        title: title.text,
        series: series.text,
        issueNumber: issue.text,
        volume: volume.text,
        publisher: publisher.text,
        summary: summary.text,
        year: year.text,
      );
      ref.invalidate(localComicProvider(comic.id));
      ref.invalidate(libraryQueryProvider);
      ref.invalidate(localLibraryProvider);
    }
    title.dispose();
    series.dispose();
    issue.dispose();
    volume.dispose();
    publisher.dispose();
    year.dispose();
    summary.dispose();
  }

  Future<void> _matchToCatalogue(
    BuildContext context,
    WidgetRef ref,
    LocalComic comic,
  ) async {
    final database = await ref.read(comicShelfDatabaseProvider.future);
    if (!context.mounted) return;
    final series = await database.searchCatalogueSeries('');
    if (!context.mounted) return;
    if (series.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Add a catalogue series first.')),
        );
      }
      return;
    }

    final seriesId = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Choose a series'),
        content: SizedBox(
          width: 420,
          height: 360,
          child: ListView.builder(
            itemCount: series.length,
            itemBuilder: (context, index) {
              final item = series[index];
              final run = [
                if (item.volume != null) 'Vol. ${item.volume}',
                if (item.startYear != null) item.startYear.toString(),
              ].join(' • ');
              return ListTile(
                title: Text(item.title),
                subtitle: run.isEmpty ? null : Text(run),
                onTap: () => Navigator.pop(dialogContext, item.id),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
    if (seriesId == null) return;

    final issues = await database.getIssuesForSeries(seriesId);
    if (!context.mounted) return;
    if (issues.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('This series has no issues yet.')),
        );
      }
      return;
    }

    final issueId = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Choose an issue'),
        content: SizedBox(
          width: 420,
          height: 360,
          child: ListView.builder(
            itemCount: issues.length,
            itemBuilder: (context, index) {
              final issue = issues[index];
              return ListTile(
                title: Text('#${issue.displayNumber}'),
                subtitle: issue.title == null ? null : Text(issue.title!),
                onTap: () => Navigator.pop(dialogContext, issue.id),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
    if (issueId == null) return;

    await database.linkLocalComicToIssue(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      localComicId: comic.id,
      issueId: issueId,
      confidence: 1,
      source: 'manual',
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Local file linked to catalogue issue.')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final comic = ref.watch(localComicProvider(comicId));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Comic details'),
        actions: [
          IconButton(
            tooltip: 'Edit metadata',
            onPressed: comic.asData?.value == null
                ? null
                : () => _editMetadata(context, ref, comic.asData!.value!),
            icon: const Icon(Icons.edit_outlined),
          ),
        ],
      ),
      body: comic.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) =>
            const Center(child: Text('Comic details could not be loaded.')),
        data: (item) {
          if (item == null) {
            return const Center(
              child: Text('This comic is no longer in the library.'),
            );
          }
          final theme = Theme.of(context);
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: 240,
                    maxHeight: 340,
                  ),
                  child: Image.file(
                    File(item.coverPath),
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) =>
                        const Icon(Icons.menu_book, size: 80),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(item.displayTitle, style: theme.textTheme.headlineSmall),
              if (item.effectivePublisher != null)
                Text(item.effectivePublisher!),
              if (item.effectiveYear != null) Text(item.effectiveYear!),
              if (item.effectiveSummary != null) ...[
                const SizedBox(height: 12),
                Text(item.effectiveSummary!),
              ],
              FilledButton.icon(
                onPressed: () => context.push('/reader/${item.id}'),
                icon: const Icon(Icons.menu_book_outlined),
                label: const Text('Read comic'),
              ),
              OutlinedButton.icon(
                onPressed: () => _matchToCatalogue(context, ref, item),
                icon: const Icon(Icons.link),
                label: const Text('Match to catalogue issue'),
              ),
              const Divider(height: 32),
              Text('Comic metadata', style: theme.textTheme.titleMedium),
              _DetailRow(label: 'Series', value: item.effectiveSeries),
              _DetailRow(
                label: 'Issue number',
                value: item.effectiveIssueNumber,
              ),
              _DetailRow(label: 'Volume', value: item.effectiveVolume),
              _DetailRow(label: 'Publisher', value: item.effectivePublisher),
              _DetailRow(label: 'Year', value: item.effectiveYear),
              const Divider(height: 32),
              Text('Local file', style: theme.textTheme.titleMedium),
              _DetailRow(label: 'File name', value: item.fileName),
              _DetailRow(label: 'Pages', value: item.pageCount.toString()),
              _DetailRow(label: 'File size', value: '${item.fileSize} bytes'),
              _DetailRow(
                label: 'Imported',
                value: item.importedAt.toLocal().toString(),
              ),
              _DetailRow(label: 'SHA-256', value: item.sha256),
              const SizedBox(height: 12),
              Text(
                'The original archive remains in its selected storage location. Removing a library entry never deletes that archive.',
                style: theme.textTheme.bodySmall,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) {
    if (value == null || value!.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(label, style: Theme.of(context).textTheme.bodySmall),
          ),
          Expanded(child: Text(value!)),
        ],
      ),
    );
  }
}
