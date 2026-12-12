// ignore_for_file: curly_braces_in_flow_control_structures, prefer_interpolation_to_compose_strings

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../catalogue/domain/catalogue_models.dart';
import '../../library/presentation/library_providers.dart';

class ReadingListsScreen extends ConsumerStatefulWidget {
  const ReadingListsScreen({super.key});

  @override
  ConsumerState<ReadingListsScreen> createState() => _ReadingListsScreenState();
}

class _ReadingListsScreenState extends ConsumerState<ReadingListsScreen> {
  late Future<List<Map<String, Object?>>> _lists;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _lists = ref
        .read(comicShelfDatabaseProvider.future)
        .then((db) => db.getReadingLists());
  }

  Future<void> _createList() async {
    final title = TextEditingController();
    final description = TextEditingController();
    var type = 'custom';
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Create a reading list'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: title,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Name'),
              ),
              TextField(
                controller: description,
                decoration: const InputDecoration(labelText: 'Description'),
              ),
              DropdownButtonFormField<String>(
                initialValue: type,
                decoration: const InputDecoration(labelText: 'Type'),
                items: const [
                  DropdownMenuItem(
                    value: 'custom',
                    child: Text('Custom reading order'),
                  ),
                  DropdownMenuItem(
                    value: 'event',
                    child: Text('Story arc / event'),
                  ),
                  DropdownMenuItem(value: 'pull', child: Text('Pull list')),
                  DropdownMenuItem(value: 'wishlist', child: Text('Wishlist')),
                ],
                onChanged: (value) {
                  if (value != null) setDialogState(() => type = value);
                },
              ),
            ],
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
      ),
    );
    if (saved == true && title.text.trim().isNotEmpty) {
      final db = await ref.read(comicShelfDatabaseProvider.future);
      final id = DateTime.now().microsecondsSinceEpoch.toString();
      String? arcId;
      if (type == 'event') {
        arcId = 'arc-$id';
        await db.createStoryArc(
          id: arcId,
          title: title.text.trim(),
          description: description.text.trim().isEmpty
              ? null
              : description.text.trim(),
        );
      }
      await db.createReadingList(
        id: id,
        title: title.text.trim(),
        description: description.text.trim().isEmpty
            ? null
            : description.text.trim(),
        listType: type,
        storyArcId: arcId,
      );
      if (mounted) setState(_reload);
    }
    title.dispose();
    description.dispose();
  }

  Future<void> _open(Map<String, Object?> list) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReadingListDetailScreen(
          listId: list['id']! as String,
          title: list['title']! as String,
          listType: list['list_type']! as String,
        ),
      ),
    );
    if (mounted) setState(_reload);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reading lists')),
      body: FutureBuilder<List<Map<String, Object?>>>(
        future: _lists,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: TextButton(
                onPressed: () => setState(_reload),
                child: const Text('Could not load lists. Retry'),
              ),
            );
          }
          final lists = snapshot.data ?? const <Map<String, Object?>>[];
          if (lists.isEmpty) {
            return const Center(
              child: Text(
                'No lists yet. Create an event, custom order, pull list or wishlist.',
                textAlign: TextAlign.center,
              ),
            );
          }
          return ListView.separated(
            itemCount: lists.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final list = lists[index];
              final total = list['required_count'] as int;
              final read = list['read_count'] as int;
              final missing = list['missing_count'] as int;
              return ListTile(
                leading: Icon(switch (list['list_type']) {
                  'event' => Icons.auto_stories_outlined,
                  'pull' => Icons.shopping_bag_outlined,
                  'wishlist' => Icons.bookmark_border,
                  _ => Icons.format_list_numbered,
                }),
                title: Text(list['title'] as String),
                subtitle: Text(
                  list['list_type'].toString() +
                      ' · ' +
                      read.toString() +
                      '/' +
                      total.toString() +
                      ' required read' +
                      (missing == 0
                          ? ''
                          : ' · ' + missing.toString() + ' missing'),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _open(list),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _createList,
        icon: const Icon(Icons.add),
        label: const Text('New list'),
      ),
    );
  }
}

class ReadingListDetailScreen extends ConsumerStatefulWidget {
  const ReadingListDetailScreen({
    required this.listId,
    required this.title,
    required this.listType,
    super.key,
  });

  final String listId;
  final String title;
  final String listType;

  @override
  ConsumerState<ReadingListDetailScreen> createState() =>
      _ReadingListDetailScreenState();
}

class _ReadingListDetailScreenState
    extends ConsumerState<ReadingListDetailScreen> {
  late Future<List<Map<String, Object?>>> _items;
  late Future<Map<String, int>> _progress;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _items = ref
        .read(comicShelfDatabaseProvider.future)
        .then((db) => db.getReadingListItems(widget.listId));
    _progress = ref
        .read(comicShelfDatabaseProvider.future)
        .then((db) => db.getReadingListProgress(widget.listId));
  }

  Future<void> _addMissing() async {
    final series = TextEditingController();
    final number = TextEditingController();
    final issueTitle = TextEditingController();
    var role = 'main';
    var optional = false;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Add missing issue'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: series,
                  decoration: const InputDecoration(labelText: 'Series title'),
                ),
                TextField(
                  controller: number,
                  decoration: const InputDecoration(labelText: 'Issue number'),
                ),
                TextField(
                  controller: issueTitle,
                  decoration: const InputDecoration(
                    labelText: 'Issue title (optional)',
                  ),
                ),
                DropdownButtonFormField<String>(
                  initialValue: role,
                  decoration: const InputDecoration(labelText: 'Role'),
                  items: const [
                    DropdownMenuItem(
                      value: 'prologue',
                      child: Text('Prologue'),
                    ),
                    DropdownMenuItem(value: 'main', child: Text('Main')),
                    DropdownMenuItem(value: 'tieIn', child: Text('Tie-in')),
                    DropdownMenuItem(
                      value: 'epilogue',
                      child: Text('Epilogue'),
                    ),
                    DropdownMenuItem(value: 'oneShot', child: Text('One-shot')),
                    DropdownMenuItem(value: 'annual', child: Text('Annual')),
                  ],
                  onChanged: (value) {
                    if (value != null) setDialogState(() => role = value);
                  },
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: optional,
                  title: const Text('Optional tie-in'),
                  onChanged: (value) =>
                      setDialogState(() => optional = value ?? false),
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
              child: const Text('Add placeholder'),
            ),
          ],
        ),
      ),
    );
    if (saved == true && number.text.trim().isNotEmpty) {
      final db = await ref.read(comicShelfDatabaseProvider.future);
      await db.addReadingListItem(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        readingListId: widget.listId,
        seriesTitle: series.text.trim().isEmpty ? null : series.text.trim(),
        displayNumber: number.text.trim(),
        issueTitle: issueTitle.text.trim().isEmpty
            ? null
            : issueTitle.text.trim(),
        role: role,
        optional: optional,
      );
      if (mounted) setState(_reload);
    }
    series.dispose();
    number.dispose();
    issueTitle.dispose();
  }

  Future<void> _addCatalogueIssue() async {
    final db = await ref.read(comicShelfDatabaseProvider.future);
    if (!mounted) return;
    final search = TextEditingController();
    var results = db.searchCatalogueSeries('');
    final selectedSeries = await showDialog<ComicSeries>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Choose a series'),
          content: SizedBox(
            width: 440,
            height: 420,
            child: Column(
              children: [
                TextField(
                  controller: search,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Search catalogue',
                  ),
                  onChanged: (value) => setDialogState(() {
                    results = db.searchCatalogueSeries(value);
                  }),
                ),
                Expanded(
                  child: FutureBuilder<List<ComicSeries>>(
                    future: results,
                    builder: (context, snapshot) {
                      if (!snapshot.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final series = snapshot.data!;
                      if (series.isEmpty) {
                        return const Center(child: Text('No matching series.'));
                      }
                      return ListView.builder(
                        itemCount: series.length,
                        itemBuilder: (context, index) {
                          final item = series[index];
                          return ListTile(
                            title: Text(item.title),
                            subtitle: Text(
                              [
                                if (item.volume != null) 'Vol. ' + item.volume!,
                                if (item.startYear != null)
                                  item.startYear.toString(),
                              ].join(' · '),
                            ),
                            onTap: () => Navigator.pop(dialogContext, item),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
          ],
        ),
      ),
    );
    search.dispose();
    if (selectedSeries == null || !mounted) return;
    final issues = await db.getIssuesForSeries(selectedSeries.id);
    if (!mounted) return;
    if (issues.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This series has no catalogue issues yet.'),
        ),
      );
      return;
    }
    final selectedIssue = await showDialog<ComicIssue>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(selectedSeries.title),
        content: SizedBox(
          width: 420,
          height: 420,
          child: ListView.builder(
            itemCount: issues.length,
            itemBuilder: (context, index) {
              final issue = issues[index];
              return ListTile(
                title: Text('#${issue.displayNumber}'),
                subtitle: Text(issue.title ?? ''),
                onTap: () => Navigator.pop(dialogContext, issue),
              );
            },
          ),
        ),
      ),
    );
    if (selectedIssue == null) return;
    await db.addReadingListItem(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      readingListId: widget.listId,
      issueId: selectedIssue.id,
    );
    if (mounted) setState(_reload);
  }

  Future<void> _continue() async {
    final db = await ref.read(comicShelfDatabaseProvider.future);
    final next = await db.getNextUnreadReadingListItem(widget.listId);
    if (next == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('All available required issues are read.'),
          ),
        );
      }
      return;
    }
    final issueId = next['issue_id'] as String;
    final comicId = await db.getLocalComicIdForIssue(issueId);
    if (!mounted) return;
    if (comicId != null) {
      context.push('/reader/' + comicId);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Next issue: #${next['display_number_snapshot'] ?? ''}. No local file is linked yet.',
          ),
        ),
      );
    }
  }

  Future<void> _toggleRead(Map<String, Object?> item) async {
    final issueId = item['issue_id'] as String?;
    if (issueId == null) {
      return;
    }
    final isRead = item['read_status'] == 'read';
    final db = await ref.read(comicShelfDatabaseProvider.future);
    await db.setIssueReadStatus(
      issueId,
      isRead ? IssueReadingStatus.unread : IssueReadingStatus.read,
    );
    if (mounted) setState(_reload);
  }

  Future<void> _reorder(
    List<Map<String, Object?>> items,
    int oldIndex,
    int newIndex,
  ) async {
    final ordered = [...items];
    final moved = ordered.removeAt(oldIndex);
    ordered.insert(newIndex, moved);
    final ids = ordered.map((item) => item['id']! as String).toList();
    final db = await ref.read(comicShelfDatabaseProvider.future);
    await db.reorderReadingList(widget.listId, ids);
    if (mounted) setState(_reload);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            tooltip: 'Continue with next unread issue',
            onPressed: _continue,
            icon: const Icon(Icons.play_arrow),
          ),
        ],
      ),
      body: Column(
        children: [
          FutureBuilder<Map<String, int>>(
            future: _progress,
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const SizedBox.shrink();
              final data = snapshot.data!;
              final total = data['requiredTotal'] ?? 0;
              final read = data['readRequired'] ?? 0;
              final missing = data['missingRequired'] ?? 0;
              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      read.toString() +
                          ' of ' +
                          total.toString() +
                          ' required issues read · ' +
                          missing.toString() +
                          ' missing',
                    ),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: total == 0 ? 0 : read / total,
                    ),
                  ],
                ),
              );
            },
          ),
          Expanded(
            child: FutureBuilder<List<Map<String, Object?>>>(
              future: _items,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done)
                  return const Center(child: CircularProgressIndicator());
                if (snapshot.hasError)
                  return const Center(child: Text('Could not load this list.'));
                final items = snapshot.data ?? const <Map<String, Object?>>[];
                if (items.isEmpty) {
                  return const Center(
                    child: Text(
                      'Add catalogue issues or missing-issue placeholders.',
                    ),
                  );
                }
                return ReorderableListView.builder(
                  itemCount: items.length,
                  onReorderItem: (oldIndex, newIndex) =>
                      _reorder(items, oldIndex, newIndex),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    final missing = item['is_missing'] == 1;
                    final isRead = item['read_status'] == 'read';
                    final optional = item['is_optional'] == 1;
                    final subtitle = [
                      if (item['issue_title'] != null) item['issue_title'],
                      item['role'],
                      if (optional) 'Optional',
                      if (missing) 'Missing issue placeholder',
                      if (item['notes'] != null) item['notes'],
                    ].join(' · ');
                    return ListTile(
                      key: ValueKey(item['id']),
                      leading: CircleAvatar(
                        child: Text((index + 1).toString()),
                      ),
                      title: Text(
                        (item['series_title'] ?? 'Missing issue').toString() +
                            ' #' +
                            (item['display_number'] ?? '?').toString(),
                      ),
                      subtitle: Text(subtitle),
                      trailing: missing
                          ? const Chip(label: Text('Missing'))
                          : IconButton(
                              tooltip: isRead ? 'Mark unread' : 'Mark read',
                              onPressed: () => _toggleRead(item),
                              icon: Icon(
                                isRead
                                    ? Icons.check_circle
                                    : Icons.radio_button_unchecked,
                              ),
                            ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => showModalBottomSheet<void>(
          context: context,
          builder: (context) => SafeArea(
            child: Wrap(
              children: [
                if (widget.listType != 'pull' && widget.listType != 'wishlist')
                  ListTile(
                    leading: const Icon(Icons.search),
                    title: const Text('Add catalogue issue'),
                    onTap: () {
                      Navigator.pop(context);
                      _addCatalogueIssue();
                    },
                  ),
                ListTile(
                  leading: const Icon(Icons.playlist_add),
                  title: const Text('Add missing issue placeholder'),
                  onTap: () {
                    Navigator.pop(context);
                    _addMissing();
                  },
                ),
              ],
            ),
          ),
        ),
        child: const Icon(Icons.add),
      ),
    );
  }
}
