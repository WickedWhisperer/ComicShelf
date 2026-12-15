import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:comic_shelf/app/dialogs/show_managed_dialog.dart';

import '../../library/presentation/library_providers.dart';
import '../domain/catalogue_models.dart';
import '../domain/event_models.dart';
import 'catalogue_providers.dart';

class ComicEventsScreen extends ConsumerStatefulWidget {
  const ComicEventsScreen({super.key});

  @override
  ConsumerState<ComicEventsScreen> createState() => _ComicEventsScreenState();
}

class _ComicEventsScreenState extends ConsumerState<ComicEventsScreen> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _createEvent() async {
    final title = TextEditingController();
    final description = TextEditingController();
    final startYear = TextEditingController();
    final endYear = TextEditingController();
    final saved = await showManagedDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Create event'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: title,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Event title'),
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
      await database.insertComicEvent(
        ComicEvent(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          title: title.text.trim(),
          description: description.text.trim().isEmpty
              ? null
              : description.text.trim(),
          startYear: int.tryParse(startYear.text.trim()),
          endYear: int.tryParse(endYear.text.trim()),
        ),
      );
      ref.invalidate(comicEventsProvider(_query));
    }
    title.dispose();
    description.dispose();
    startYear.dispose();
    endYear.dispose();
  }

  void _openEvent(ComicEvent event) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ComicEventDetailScreen(event: event),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final events = ref.watch(comicEventsProvider(_query));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Comic events'),
        actions: [
          IconButton(
            tooltip: 'Create event',
            onPressed: _createEvent,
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
                hintText: 'Search events',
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
            child: events.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stack) => Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Could not load events.'),
                    TextButton(
                      onPressed: () =>
                          ref.invalidate(comicEventsProvider(_query)),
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
                          const Icon(Icons.event_note_outlined, size: 48),
                          const SizedBox(height: 12),
                          Text(
                            _query.isEmpty
                                ? 'No events yet'
                                : 'No matching events',
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Create a local event and add catalogue issues '
                            'from different series.',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            onPressed: _createEvent,
                            icon: const Icon(Icons.add),
                            label: const Text('Create event'),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                return ListView.builder(
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final event = items[index];
                    final years = [
                      if (event.startYear != null) event.startYear.toString(),
                      if (event.endYear != null) event.endYear.toString(),
                    ].join('–');
                    return ListTile(
                      leading: const CircleAvatar(
                        child: Icon(Icons.auto_stories_outlined),
                      ),
                      title: Text(event.title),
                      subtitle: Text(
                        [
                          if (years.isNotEmpty) years,
                          if (event.description?.isNotEmpty == true)
                            event.description!,
                        ].join(' • '),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _openEvent(event),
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

class ComicEventDetailScreen extends ConsumerStatefulWidget {
  const ComicEventDetailScreen({required this.event, super.key});

  final ComicEvent event;

  @override
  ConsumerState<ComicEventDetailScreen> createState() =>
      _ComicEventDetailScreenState();
}

class _ComicEventDetailScreenState
    extends ConsumerState<ComicEventDetailScreen> {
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

    final existingEntries = await database.getIssuesForComicEvent(
      widget.event.id,
    );
    final existingIssueIds = existingEntries
        .map((entry) => entry.issueId)
        .toSet();
    var selectedSeriesId = series.first.id;
    String? selectedIssueId;
    var role = EventIssueRole.main;
    final notes = TextEditingController();
    final saved = await showManagedDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          final selectedSeries = series.firstWhere(
            (item) => item.id == selectedSeriesId,
          );
          return AlertDialog(
            title: const Text('Add issue to event'),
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
                        if (snapshot.connectionState !=
                            ConnectionState.done) {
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
                        final issues =
                            (snapshot.data ?? const <ComicIssue>[])
                                .where(
                                  (issue) =>
                                      !existingIssueIds.contains(issue.id),
                                )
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
                    DropdownButtonFormField<EventIssueRole>(
                      initialValue: role,
                      decoration: const InputDecoration(labelText: 'Role'),
                      items: EventIssueRole.values
                          .map(
                            (item) => DropdownMenuItem(
                              value: item,
                              child: Text(_eventRoleLabel(item)),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) setDialogState(() => role = value);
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
      await database.addIssueToComicEvent(
        eventId: widget.event.id,
        issueId: selectedIssueId!,
        position: existingEntries.length,
        role: role,
        notes: notes.text.trim().isEmpty ? null : notes.text.trim(),
      );
      ref.invalidate(comicEventIssuesProvider(widget.event.id));
    }
    notes.dispose();
  }

  Future<void> _setCompleted(String issueId, bool completed) async {
    final database = await ref.read(comicShelfDatabaseProvider.future);
    await database.setComicEventIssueCompleted(
      eventId: widget.event.id,
      issueId: issueId,
      completed: completed,
    );
    ref.invalidate(comicEventIssuesProvider(widget.event.id));
  }

  @override
  Widget build(BuildContext context) {
    final issues = ref.watch(comicEventIssuesProvider(widget.event.id));
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.event.title),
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
              const Text('Could not load this event.'),
              TextButton(
                onPressed: () =>
                    ref.invalidate(comicEventIssuesProvider(widget.event.id)),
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
                    const Text('This event has no issues yet'),
                    const SizedBox(height: 8),
                    const Text(
                      'Add required issues and optional tie-ins from any '
                      'series in your catalogue.',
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
          final completedCount = items.where((item) => item.isCompleted).length;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.event.description?.isNotEmpty == true)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Text(widget.event.description!),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                child: Row(
                  children: [
                    Text('$completedCount of ${items.length} completed'),
                    const Spacer(),
                    Text('${(completedCount / items.length * 100).round()}%'),
                  ],
                ),
              ),
              LinearProgressIndicator(value: completedCount / items.length),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.only(bottom: 24),
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final item = items[index];
                    final isCompleted = item.isCompleted;
                    return CheckboxListTile(
                      key: ValueKey(item.issueId),
                      value: isCompleted,
                      onChanged: (value) =>
                          _setCompleted(item.issueId, value ?? false),
                      title: Text(
                        '${item.seriesTitle} #${item.displayNumber}',
                        style: TextStyle(
                          decoration: isCompleted
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                      subtitle: Text(
                        [
                          if (item.issueTitle?.isNotEmpty == true)
                            item.issueTitle!,
                          _eventRoleLabel(item.role),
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

String _eventRoleLabel(EventIssueRole role) {
  switch (role) {
    case EventIssueRole.main:
      return 'Main';
    case EventIssueRole.tieIn:
      return 'Tie-in';
    case EventIssueRole.prologue:
      return 'Prologue';
    case EventIssueRole.epilogue:
      return 'Epilogue';
    case EventIssueRole.recap:
      return 'Recap';
    case EventIssueRole.optional:
      return 'Optional';
    case EventIssueRole.alternatePath:
      return 'Alternate path';
  }
}
