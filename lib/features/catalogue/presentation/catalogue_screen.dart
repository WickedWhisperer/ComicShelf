import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../library/presentation/library_providers.dart';
import '../domain/catalogue_models.dart';
import 'catalogue_providers.dart';

class CatalogueScreen extends ConsumerStatefulWidget {
  const CatalogueScreen({super.key});

  @override
  ConsumerState<CatalogueScreen> createState() => _CatalogueScreenState();
}

class _CatalogueScreenState extends ConsumerState<CatalogueScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _createSeries() async {
    final title = TextEditingController();
    final volume = TextEditingController();
    final year = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add series'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: title,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Series title'),
            ),
            TextField(
              controller: volume,
              decoration: const InputDecoration(
                labelText: 'Volume / run identifier (optional)',
              ),
            ),
            TextField(
              controller: year,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Start year (optional)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Create'),
          ),
        ],
      ),
    );

    if (result == true && title.text.trim().isNotEmpty) {
      final database = await ref.read(comicShelfDatabaseProvider.future);
      final id = DateTime.now().microsecondsSinceEpoch.toString();
      await database.insertSeries(
        ComicSeries(
          id: id,
          title: title.text.trim(),
          sortTitle: title.text.trim(),
          volume: volume.text.trim().isEmpty ? null : volume.text.trim(),
          startYear: int.tryParse(year.text.trim()),
        ),
      );
      ref.invalidate(catalogueSeriesProvider(_query));
    }
    title.dispose();
    volume.dispose();
    year.dispose();
  }

  Future<void> _createIssue(ComicSeries series) async {
    final number = TextEditingController();
    final title = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Add issue to ${series.title}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: number,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Issue number (e.g. 1, 1A, Annual 2)',
              ),
            ),
            TextField(
              controller: title,
              decoration: const InputDecoration(labelText: 'Issue title'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Create'),
          ),
        ],
      ),
    );

    if (result == true && number.text.trim().isNotEmpty) {
      final database = await ref.read(comicShelfDatabaseProvider.future);
      final id = DateTime.now().microsecondsSinceEpoch.toString();
      await database.insertIssue(
        ComicIssue(
          id: id,
          seriesId: series.id,
          displayNumber: number.text.trim(),
          title: title.text.trim().isEmpty ? null : title.text.trim(),
        ),
      );
      ref.invalidate(catalogueIssuesProvider(series.id));
    }
    number.dispose();
    title.dispose();
  }

  Future<void> _addToLibrary(ComicSeries series) async {
    final database = await ref.read(comicShelfDatabaseProvider.future);
    await database.addSeriesToLibrary(
      DateTime.now().microsecondsSinceEpoch.toString(),
      series.id,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('${series.title} added to Library')));
  }

  Future<void> _setSeriesStatus(
    ComicSeries series,
    SeriesReadingStatus status,
  ) async {
    final database = await ref.read(comicShelfDatabaseProvider.future);
    await database.setSeriesReadingStatus(series.id, status);
  }

  Future<void> _setIssueReadStatus(
    ComicIssue issue,
    IssueReadingStatus status,
  ) async {
    final database = await ref.read(comicShelfDatabaseProvider.future);
    await database.setIssueReadStatus(issue.id, status);
    if (mounted) setState(() {});
  }

  Future<void> _setIssueOwnership(
    ComicIssue issue,
    IssueOwnershipStatus status,
  ) async {
    final database = await ref.read(comicShelfDatabaseProvider.future);
    await database.setIssueOwnershipStatus(issue.id, status);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final seriesAsync = ref.watch(catalogueSeriesProvider(_query));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Comic catalogue'),
        actions: [
          IconButton(
            tooltip: 'Add series',
            onPressed: _createSeries,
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
                hintText: 'Search your catalogue',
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
            child: seriesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stack) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Could not load the catalogue.'),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () =>
                            ref.invalidate(catalogueSeriesProvider(_query)),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),
              data: (series) {
                if (series.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.auto_stories_outlined, size: 48),
                          const SizedBox(height: 12),
                          Text(
                            _query.isEmpty
                                ? 'Your catalogue is empty'
                                : 'No matching series',
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Add a series manually. Catalogue records do not '
                            'need a local comic file.',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            onPressed: _createSeries,
                            icon: const Icon(Icons.add),
                            label: const Text('Add series'),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                return ListView.builder(
                  itemCount: series.length,
                  itemBuilder: (context, index) {
                    final item = series[index];
                    return _SeriesTile(
                      series: item,
                      onAddIssue: () => _createIssue(item),
                      onAddToLibrary: () => _addToLibrary(item),
                      onStatusChanged: (status) =>
                          _setSeriesStatus(item, status),
                      onIssueReadStatus: _setIssueReadStatus,
                      onIssueOwnership: _setIssueOwnership,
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

class _SeriesTile extends ConsumerWidget {
  const _SeriesTile({
    required this.series,
    required this.onAddIssue,
    required this.onAddToLibrary,
    required this.onStatusChanged,
    required this.onIssueReadStatus,
    required this.onIssueOwnership,
  });

  final ComicSeries series;
  final VoidCallback onAddIssue;
  final VoidCallback onAddToLibrary;
  final ValueChanged<SeriesReadingStatus> onStatusChanged;
  final Future<void> Function(ComicIssue, IssueReadingStatus) onIssueReadStatus;
  final Future<void> Function(ComicIssue, IssueOwnershipStatus)
  onIssueOwnership;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final issues = ref.watch(catalogueIssuesProvider(series.id));
    final subtitleParts = <String>[
      if (series.volume != null && series.volume!.isNotEmpty)
        'Volume ${series.volume}',
      if (series.startYear != null) series.startYear.toString(),
      if (series.endYear != null) '– ${series.endYear}',
    ];
    return ExpansionTile(
      key: ValueKey(series.id),
      leading: const Icon(Icons.menu_book_outlined),
      title: Text(series.title),
      subtitle: Text(
        subtitleParts.isEmpty ? 'Series / run' : subtitleParts.join(' • '),
      ),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(
            spacing: 8,
            children: [
              TextButton.icon(
                onPressed: onAddToLibrary,
                icon: const Icon(Icons.bookmark_add_outlined),
                label: const Text('Add to Library'),
              ),
              TextButton.icon(
                onPressed: onAddIssue,
                icon: const Icon(Icons.add),
                label: const Text('Add issue'),
              ),
              PopupMenuButton<SeriesReadingStatus>(
                tooltip: 'Series tracking status',
                onSelected: onStatusChanged,
                itemBuilder: (context) => SeriesReadingStatus.values
                    .map(
                      (status) => PopupMenuItem(
                        value: status,
                        child: Text(status.name),
                      ),
                    )
                    .toList(),
                child: const Padding(
                  padding: EdgeInsets.all(8),
                  child: Text('Set status'),
                ),
              ),
            ],
          ),
        ),
        issues.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(16),
            child: LinearProgressIndicator(),
          ),
          error: (error, stack) =>
              const ListTile(title: Text('Could not load issues')),
          data: (items) {
            if (items.isEmpty) {
              return const ListTile(title: Text('No issues yet'), dense: true);
            }
            return Column(
              children: items.map((issue) {
                return FutureBuilder<Map<String, String>>(
                  future: ref
                      .read(comicShelfDatabaseProvider.future)
                      .then((db) => db.getIssueTrackingLabels(issue.id)),
                  builder: (context, snapshot) {
                    final state =
                        snapshot.data ??
                        const {'read': 'unread', 'ownership': 'notOwned'};
                    return ListTile(
                      dense: true,
                      title: Text('#${issue.displayNumber}'),
                      subtitle: Text(
                        [
                          if (issue.title != null) issue.title!,
                          state['read']!,
                          state['ownership']!,
                        ].join(' • '),
                      ),
                      trailing: PopupMenuButton<String>(
                        tooltip: 'Update issue',
                        onSelected: (action) {
                          switch (action) {
                            case 'read':
                              onIssueReadStatus(issue, IssueReadingStatus.read);
                              break;
                            case 'unread':
                              onIssueReadStatus(
                                issue,
                                IssueReadingStatus.unread,
                              );
                              break;
                            case 'inProgress':
                              onIssueReadStatus(
                                issue,
                                IssueReadingStatus.inProgress,
                              );
                              break;
                            case 'owned':
                              onIssueOwnership(
                                issue,
                                IssueOwnershipStatus.owned,
                              );
                              break;
                            case 'wanted':
                              onIssueOwnership(
                                issue,
                                IssueOwnershipStatus.wanted,
                              );
                              break;
                            case 'borrowed':
                              onIssueOwnership(
                                issue,
                                IssueOwnershipStatus.borrowed,
                              );
                              break;
                            case 'notOwned':
                              onIssueOwnership(
                                issue,
                                IssueOwnershipStatus.notOwned,
                              );
                              break;
                          }
                        },
                        itemBuilder: (context) => const [
                          PopupMenuItem(
                            value: 'read',
                            child: Text('Mark read'),
                          ),
                          PopupMenuItem(
                            value: 'inProgress',
                            child: Text('In progress'),
                          ),
                          PopupMenuItem(
                            value: 'unread',
                            child: Text('Mark unread'),
                          ),
                          PopupMenuDivider(),
                          PopupMenuItem(value: 'owned', child: Text('Owned')),
                          PopupMenuItem(value: 'wanted', child: Text('Wanted')),
                          PopupMenuItem(
                            value: 'borrowed',
                            child: Text('Borrowed'),
                          ),
                          PopupMenuItem(
                            value: 'notOwned',
                            child: Text('Not owned'),
                          ),
                        ],
                      ),
                    );
                  },
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }
}
