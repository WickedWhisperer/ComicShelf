import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:comic_shelf/app/dialogs/show_managed_dialog.dart';

import '../../library/presentation/library_providers.dart';
import '../domain/catalogue_models.dart';
import '../domain/event_models.dart';
import '../domain/reading_order_models.dart';

class ReadingOrdersScreen extends ConsumerStatefulWidget {
  const ReadingOrdersScreen({super.key});

  @override
  ConsumerState<ReadingOrdersScreen> createState() =>
      _ReadingOrdersScreenState();
}

class _ReadingOrdersScreenState extends ConsumerState<ReadingOrdersScreen> {
  Future<List<ReadingOrder>> _loadOrders() async {
    final database = await ref.read(comicShelfDatabaseProvider.future);
    return database.searchReadingOrders('');
  }

  Future<void> _createOrder() async {
    final title = TextEditingController();
    final description = TextEditingController();
    final saved = await showManagedDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Create reading order'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: title,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Order title'),
              ),
              TextField(
                controller: description,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Description (optional)',
                ),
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
      final order = ReadingOrder(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        title: title.text.trim(),
        description: description.text.trim().isEmpty
            ? null
            : description.text.trim(),
      );
      await database.insertReadingOrder(order);
      if (mounted) setState(() {});
    }
    title.dispose();
    description.dispose();
  }

  void _openOrder(ReadingOrder order) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReadingOrderDetailScreen(orderId: order.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Reading orders'),
        actions: [
          IconButton(
            tooltip: 'Create reading order',
            onPressed: _createOrder,
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: FutureBuilder<List<ReadingOrder>>(
        future: _loadOrders(),
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _LoadError(
              message: 'Could not load reading orders.',
              onRetry: () => setState(() {}),
            );
          }
          final orders = snapshot.data ?? const <ReadingOrder>[];
          if (orders.isEmpty) {
            return _EmptyState(
              icon: Icons.format_list_numbered,
              title: 'No reading orders yet',
              message:
                  'Create a reading order to organize issues across multiple '
                  'series in the sequence you want to read them.',
              actionLabel: 'Create reading order',
              onAction: _createOrder,
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: orders.length,
            separatorBuilder: (_, index) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final order = orders[index];
              return FutureBuilder<List<ReadingOrderEntry>>(
                future: ref
                    .read(comicShelfDatabaseProvider.future)
                    .then((db) => db.getReadingOrderEntries(order.id)),
                builder: (context, entrySnapshot) {
                  final count = entrySnapshot.data?.length;
                  return ListTile(
                    leading: const CircleAvatar(
                      child: Icon(Icons.format_list_numbered),
                    ),
                    title: Text(order.title),
                    subtitle: Text(
                      [
                        order.sourceName,
                        if (count != null) '$count entries',
                        if (order.description?.isNotEmpty == true)
                          order.description!,
                      ].join(' • '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _openOrder(order),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}

class ReadingOrderDetailScreen extends ConsumerStatefulWidget {
  const ReadingOrderDetailScreen({required this.orderId, super.key});

  final String orderId;

  @override
  ConsumerState<ReadingOrderDetailScreen> createState() =>
      _ReadingOrderDetailScreenState();
}

class _ReadingOrderDetailScreenState
    extends ConsumerState<ReadingOrderDetailScreen> {
  Future<ReadingOrder?> _loadOrder() async {
    final database = await ref.read(comicShelfDatabaseProvider.future);
    return database.getReadingOrder(widget.orderId);
  }

  Future<void> _addEntry(ReadingOrder order) async {
    final database = await ref.read(comicShelfDatabaseProvider.future);
    final series = await database.searchCatalogueSeries('');
    if (!mounted) return;

    final label = TextEditingController();
    String? selectedSeriesId;
    ComicIssue? selectedIssue;
    var role = EventIssueRole.main;
    final saved = await showManagedDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          ComicSeries? selectedSeries;
          for (final item in series) {
            if (item.id == selectedSeriesId) selectedSeries = item;
          }
          final seriesForSelection = selectedSeries;
          return AlertDialog(
            title: const Text('Add reading-order entry'),
            content: SizedBox(
              width: 480,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: selectedSeriesId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Catalogue series (optional)',
                      ),
                      items: [
                        const DropdownMenuItem<String>(
                          value: null,
                          child: Text('Unmatched / not in catalogue'),
                        ),
                        ...series.map(
                          (item) => DropdownMenuItem(
                            value: item.id,
                            child: Text(
                              item.title,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                      onChanged: (value) {
                        setDialogState(() {
                          selectedSeriesId = value;
                          selectedIssue = null;
                        });
                      },
                    ),
                    if (seriesForSelection != null)
                      FutureBuilder<List<ComicIssue>>(
                        future: database.getIssuesForSeries(
                          seriesForSelection.id,
                        ),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState !=
                              ConnectionState.done) {
                            return const Padding(
                              padding: EdgeInsets.all(12),
                              child: LinearProgressIndicator(),
                            );
                          }
                          final issues = snapshot.data ?? const <ComicIssue>[];
                          return DropdownButtonFormField<String>(
                            initialValue: selectedIssue?.id,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Link catalogue issue (optional)',
                            ),
                            items: [
                              const DropdownMenuItem<String>(
                                value: null,
                                child: Text('Keep as unmatched entry'),
                              ),
                              ...issues.map(
                                (issue) => DropdownMenuItem(
                                  value: issue.id,
                                  child: Text(
                                    '#${issue.displayNumber}'
                                    '${issue.title == null ? '' : ' · ${issue.title}'}',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                            ],
                            onChanged: (value) {
                              setDialogState(() {
                                selectedIssue = null;
                                for (final issue in issues) {
                                  if (issue.id == value) selectedIssue = issue;
                                }
                                if (selectedIssue != null &&
                                    label.text.trim().isEmpty) {
                                  label.text =
                                      '${seriesForSelection.title} #${selectedIssue!.displayNumber}';
                                }
                              });
                            },
                          );
                        },
                      ),
                    TextField(
                      controller: label,
                      decoration: const InputDecoration(
                        labelText: 'Display label',
                        hintText: 'e.g. Amazing Spider-Man #1',
                      ),
                    ),
                    DropdownButtonFormField<EventIssueRole>(
                      initialValue: role,
                      decoration: const InputDecoration(labelText: 'Role'),
                      items: EventIssueRole.values
                          .map(
                            (item) => DropdownMenuItem(
                              value: item,
                              child: Text(_roleLabel(item)),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() => role = value);
                        }
                      },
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
                child: const Text('Add entry'),
              ),
            ],
          );
        },
      ),
    );

    if (saved == true && label.text.trim().isNotEmpty) {
      final entries = await database.getReadingOrderEntries(order.id);
      await database.addReadingOrderEntry(
        ReadingOrderEntry(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          readingOrderId: order.id,
          issueId: selectedIssue?.id,
          position: entries.length,
          role: role,
          displayLabel: label.text.trim(),
        ),
      );
      if (mounted) setState(() {});
    }
    label.dispose();
  }

  Future<void> _reorderEntries(
    List<ReadingOrderEntry> entries,
    int oldIndex,
    int newIndex,
  ) async {
    if (newIndex > oldIndex) newIndex -= 1;
    if (oldIndex == newIndex) return;

    final reordered = List<ReadingOrderEntry>.of(entries);
    final moved = reordered.removeAt(oldIndex);
    reordered.insert(newIndex, moved);
    final database = await ref.read(comicShelfDatabaseProvider.future);
    await database.reorderReadingOrderEntries(
      readingOrderId: widget.orderId,
      orderedEntryIds: reordered.map((entry) => entry.id).toList(),
    );
    if (mounted) setState(() {});
  }

  Future<void> _setCompleted(String entryId, bool completed) async {
    final database = await ref.read(comicShelfDatabaseProvider.future);
    await database.setReadingOrderEntryCompleted(
      readingOrderId: widget.orderId,
      entryId: entryId,
      completed: completed,
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ReadingOrder?>(
      future: _loadOrder(),
      builder: (context, orderSnapshot) {
        if (orderSnapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final order = orderSnapshot.data;
        if (orderSnapshot.hasError || order == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Reading order')),
            body: const Center(child: Text('Reading order is unavailable.')),
          );
        }
        return Scaffold(
          appBar: AppBar(
            title: Text(order.title),
            actions: [
              IconButton(
                tooltip: 'Add entry',
                onPressed: () => _addEntry(order),
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          body: FutureBuilder<List<ReadingOrderEntry>>(
            future: ref
                .read(comicShelfDatabaseProvider.future)
                .then((db) => db.getReadingOrderEntries(order.id)),
            builder: (context, entriesSnapshot) {
              if (entriesSnapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (entriesSnapshot.hasError) {
                return const Center(
                  child: Text('Could not load this reading order.'),
                );
              }
              final entries =
                  entriesSnapshot.data ?? const <ReadingOrderEntry>[];
              return FutureBuilder<List<ReadingOrderEntryProgress>>(
                future: ref
                    .read(comicShelfDatabaseProvider.future)
                    .then((db) => db.getReadingOrderProgress(order.id)),
                builder: (context, progressSnapshot) {
                  if (progressSnapshot.connectionState !=
                      ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (progressSnapshot.hasError) {
                    return const Center(
                      child: Text('Could not load reading progress.'),
                    );
                  }
                  final completedIds = (progressSnapshot.data ?? [])
                      .map((item) => item.entryId)
                      .toSet();
                  return _buildOrderBody(order, entries, completedIds);
                },
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildOrderBody(
    ReadingOrder order,
    List<ReadingOrderEntry> entries,
    Set<String> completedIds,
  ) {
    return Column(
      children: [
        if (order.description?.isNotEmpty == true)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(order.description!),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FutureBuilder<ReadingOrderEntry?>(
            future: ref
                .read(comicShelfDatabaseProvider.future)
                .then((db) => db.getNextReadingOrderEntry(order.id)),
            builder: (context, snapshot) {
              final next = snapshot.data;
              if (snapshot.connectionState != ConnectionState.done ||
                  next == null) {
                return const SizedBox.shrink();
              }
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.play_arrow_rounded),
                  title: const Text('Next in this order'),
                  subtitle: Text(next.displayLabel),
                  trailing: Text(_roleLabel(next.role)),
                ),
              );
            },
          ),
        ),
        if (entries.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: [
                Text(
                  '${completedIds.length} of ${entries.length} completed',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const Spacer(),
                Text(
                  '${entries.isEmpty ? 0 : (completedIds.length / entries.length * 100).round()}%',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ],
            ),
          ),
        if (entries.isNotEmpty)
          LinearProgressIndicator(
            value: entries.isEmpty ? 0 : completedIds.length / entries.length,
          ),
        Expanded(
          child: entries.isEmpty
              ? _EmptyState(
                  icon: Icons.playlist_add,
                  title: 'This order is empty',
                  message:
                      'Add catalogue issues or preserve an unavailable issue '
                      'as an unmatched entry.',
                  actionLabel: 'Add first entry',
                  onAction: () => _addEntry(order),
                )
              : ReorderableListView.builder(
                  buildDefaultDragHandles: false,
                  onReorder: (oldIndex, newIndex) =>
                      _reorderEntries(entries, oldIndex, newIndex),
                  padding: const EdgeInsets.only(bottom: 24),
                  itemCount: entries.length,
                  itemBuilder: (context, index) {
                    final entry = entries[index];
                    final isCompleted = completedIds.contains(entry.id);
                    return ListTile(
                      key: ValueKey(entry.id),
                      leading: SizedBox(
                        width: 72,
                        child: Row(
                          children: [
                            ReorderableDragStartListener(
                              index: index,
                              child: const Icon(Icons.drag_handle),
                            ),
                            const SizedBox(width: 4),
                            CircleAvatar(
                              radius: 14,
                              child: Text('${index + 1}'),
                            ),
                          ],
                        ),
                      ),
                      title: Text(
                        entry.displayLabel,
                        style: TextStyle(
                          decoration: isCompleted
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                      subtitle: Text(
                        [
                          _roleLabel(entry.role),
                          if (entry.isUnmatched) 'Not in catalogue',
                          if (isCompleted) 'Completed',
                        ].join(' • '),
                      ),
                      trailing: entry.isUnmatched
                          ? const Tooltip(
                              message:
                                  'Link this entry to a catalogue issue before '
                                  'marking it complete.',
                              child: Icon(Icons.link_off_outlined),
                            )
                          : Checkbox(
                              value: isCompleted,
                              onChanged: (value) =>
                                  _setCompleted(entry.id, value ?? false),
                            ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 16),
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.add),
              label: Text(actionLabel),
            ),
          ],
        ),
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

String _roleLabel(EventIssueRole role) {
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
