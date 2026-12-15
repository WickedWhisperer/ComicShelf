import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:comic_shelf/app/dialogs/show_managed_dialog.dart';

import '../../library/presentation/library_providers.dart';
import '../domain/catalogue_models.dart';
import '../domain/event_models.dart';
import 'catalogue_providers.dart';

class StoryArcsScreen extends ConsumerStatefulWidget {
  const StoryArcsScreen({super.key});

  @override
  ConsumerState<StoryArcsScreen> createState() => _StoryArcsScreenState();
}

class _StoryArcsScreenState extends ConsumerState<StoryArcsScreen> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _createArc() async {
    final title = TextEditingController();
    final description = TextEditingController();
    final startYear = TextEditingController();
    final endYear = TextEditingController();
    final saved = await showManagedDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Create story arc'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: title,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Arc title'),
              ),
              TextField(
                controller: description,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'Description'),
              ),
              TextField(
                controller: startYear,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Start year'),
              ),
              TextField(
                controller: endYear,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'End year'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Create'),
          ),
        ],
      ),
    );

    if (saved == true && title.text.trim().isNotEmpty) {
      final database = await ref.read(comicShelfDatabaseProvider.future);
      await database.insertStoryArc(
        StoryArc(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          title: title.text.trim(),
          description: description.text.trim().isEmpty
              ? null
              : description.text.trim(),
          startYear: int.tryParse(startYear.text.trim()),
          endYear: int.tryParse(endYear.text.trim()),
        ),
      );
      if (mounted) ref.invalidate(storyArcsProvider(_query));
    }
    title.dispose();
    description.dispose();
    startYear.dispose();
    endYear.dispose();
  }

  void _openArc(StoryArc arc) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => StoryArcDetailScreen(arc: arc)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final arcs = ref.watch(storyArcsProvider(_query));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Story arcs'),
        actions: [
          IconButton(
            tooltip: 'Create story arc',
            onPressed: _createArc,
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: TextField(
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value.trim()),
              decoration: InputDecoration(
                hintText: 'Search story arcs',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                        icon: const Icon(Icons.close),
                      ),
                border: const OutlineInputBorder(),
              ),
            ),
          ),
          Expanded(
            child: arcs.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stack) => Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Could not load story arcs.'),
                    TextButton(
                      onPressed: () =>
                          ref.invalidate(storyArcsProvider(_query)),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
              data: (items) {
                if (items.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.account_tree_outlined, size: 48),
                          const SizedBox(height: 12),
                          Text(
                            _query.isEmpty
                                ? 'No story arcs yet'
                                : 'No matching story arcs',
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Create a story arc and group issues from one or '
                            'more series. Track its progress independently.',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            onPressed: _createArc,
                            icon: const Icon(Icons.add),
                            label: const Text('Create story arc'),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                return ListView.builder(
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final arc = items[index];
                    final years = [
                      if (arc.startYear != null) arc.startYear.toString(),
                      if (arc.endYear != null) arc.endYear.toString(),
                    ].join('–');
                    return ListTile(
                      leading: const CircleAvatar(
                        child: Icon(Icons.account_tree_outlined),
                      ),
                      title: Text(arc.title),
                      subtitle: Text(
                        [
                          if (years.isNotEmpty) years,
                          if (arc.description?.isNotEmpty == true)
                            arc.description!,
                        ].join(' • '),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _openArc(arc),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class StoryArcDetailScreen extends ConsumerStatefulWidget {
  const StoryArcDetailScreen({required this.arc, super.key});

  final StoryArc arc;

  @override
  ConsumerState<StoryArcDetailScreen> createState() =>
      _StoryArcDetailScreenState();
}

class _StoryArcDetailScreenState extends ConsumerState<StoryArcDetailScreen> {
  Future<void> _addIssue() async {
    final database = await ref.read(comicShelfDatabaseProvider.future);
    final series = await database.searchCatalogueSeries('');
    if (!mounted) return;
    if (series.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add a catalogue series first.')),
      );
      return;
    }

    final existingEntries = await database.getIssuesForStoryArc(widget.arc.id);
    if (!mounted) return;
    final existingIds = existingEntries.map((entry) => entry.issueId).toSet();
    var selectedSeriesId = series.first.id;
    String? selectedIssueId;
    final notes = TextEditingController();
    final saved = await showManagedDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          final selectedSeries = series.firstWhere(
            (item) => item.id == selectedSeriesId,
          );
          return AlertDialog(
            title: const Text('Add issue to story arc'),
            content: SizedBox(
              width: 480,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: selectedSeriesId,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Series'),
                      items: series
                          .map(
                            (item) => DropdownMenuItem(
                              value: item.id,
                              child: Text(
                                item.title,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value == null) return;
                        setDialogState(() {
                          selectedSeriesId = value;
                          selectedIssueId = null;
                        });
                      },
                    ),
                    FutureBuilder<List<ComicIssue>>(
                      future: database.getIssuesForSeries(selectedSeries.id),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState != ConnectionState.done) {
                          return const Padding(
                            padding: EdgeInsets.all(12),
                            child: LinearProgressIndicator(),
                          );
                        }
                        if (snapshot.hasError) {
                          return const ListTile(
                            title: Text('Could not load this series.'),
                          );
                        }
                        final issues = (snapshot.data ?? const <ComicIssue>[])
                            .where((issue) => !existingIds.contains(issue.id))
                            .toList();
                        if (issues.isEmpty) {
                          return const ListTile(
                            title: Text('No unadded issues in this series.'),
                          );
                        }
                        return DropdownButtonFormField<String>(
                          initialValue: selectedIssueId,
                          isExpanded: true,
                          decoration: const InputDecoration(labelText: 'Issue'),
                          items: issues
                              .map(
                                (issue) => DropdownMenuItem(
                                  value: issue.id,
                                  child: Text(
                                    '#${issue.displayNumber}'
                                    '${issue.title == null ? '' : ' · ${issue.title}'}',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (value) =>
                              setDialogState(() => selectedIssueId = value),
                        );
                      },
                    ),
                    TextField(
                      controller: notes,
                      decoration: const InputDecoration(
                        labelText: 'Notes (optional)',
                      ),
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
                onPressed: selectedIssueId == null
                    ? null
                    : () => Navigator.pop(dialogContext, true),
                child: const Text('Add issue'),
              ),
            ],
          );
        },
      ),
    );

    if (saved == true && selectedIssueId != null) {
      await database.addIssueToStoryArc(
        arcId: widget.arc.id,
        issueId: selectedIssueId!,
        position: existingEntries.length,
        notes: notes.text.trim().isEmpty ? null : notes.text.trim(),
      );
      if (mounted) ref.invalidate(storyArcIssuesProvider(widget.arc.id));
    }
    notes.dispose();
  }

  Future<void> _setCompleted(String issueId, bool completed) async {
    final database = await ref.read(comicShelfDatabaseProvider.future);
    await database.setStoryArcIssueCompleted(
      arcId: widget.arc.id,
      issueId: issueId,
      completed: completed,
    );
    if (mounted) ref.invalidate(storyArcIssuesProvider(widget.arc.id));
  }

  @override
  Widget build(BuildContext context) {
    final issues = ref.watch(storyArcIssuesProvider(widget.arc.id));
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.arc.title),
        actions: [
          IconButton(
            tooltip: 'Add issue',
            onPressed: _addIssue,
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: issues.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Could not load this story arc.'),
              TextButton(
                onPressed: () =>
                    ref.invalidate(storyArcIssuesProvider(widget.arc.id)),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
        data: (items) {
          if (items.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.playlist_add, size: 48),
                    const SizedBox(height: 12),
                    const Text('This story arc has no issues yet'),
                    const SizedBox(height: 8),
                    const Text(
                      'Add issues from any catalogue series to build this arc.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _addIssue,
                      icon: const Icon(Icons.add),
                      label: const Text('Add first issue'),
                    ),
                  ],
                ),
              ),
            );
          }
          final completed = items.where((item) => item.isCompleted).length;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.arc.description?.isNotEmpty == true)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Text(widget.arc.description!),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                child: Row(
                  children: [
                    Text('$completed of ${items.length} completed'),
                    const Spacer(),
                    Text('${(completed / items.length * 100).round()}%'),
                  ],
                ),
              ),
              LinearProgressIndicator(value: completed / items.length),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.only(bottom: 24),
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return CheckboxListTile(
                      key: ValueKey(item.issueId),
                      value: item.isCompleted,
                      onChanged: (value) =>
                          _setCompleted(item.issueId, value ?? false),
                      title: Text(
                        '${item.seriesTitle} #${item.displayNumber}',
                        style: TextStyle(
                          decoration: item.isCompleted
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                      subtitle: Text(
                        [
                          if (item.issueTitle?.isNotEmpty == true)
                            item.issueTitle!,
                          'Issue status: ${item.readStatus}',
                          'Ownership: ${item.ownershipStatus}',
                          if (item.notes?.isNotEmpty == true) item.notes!,
                        ].join(' • '),
                      ),
                      secondary: CircleAvatar(child: Text('${index + 1}')),
                      controlAffinity: ListTileControlAffinity.trailing,
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
