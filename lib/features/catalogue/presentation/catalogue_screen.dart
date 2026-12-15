import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:comic_shelf/app/dialogs/show_managed_dialog.dart';

import '../../library/presentation/library_providers.dart';
import '../domain/catalogue_models.dart';
import 'catalogue_inspection_screen.dart';
import 'catalogue_providers.dart';
import 'reading_orders_screen.dart';
import 'comic_events_screen.dart';
import 'story_arcs_screen.dart';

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
    final result = await showManagedDialog<bool>(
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
    final result = await showManagedDialog<bool>(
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

  Future<void> _editIssueDetails(ComicIssue issue) async {
    final database = await ref.read(comicShelfDatabaseProvider.future);
    final current = await database.getIssueTrackingState(issue.id);
    if (!mounted) return;

    final rating = TextEditingController(
      text: current.rating?.toString() ?? '',
    );
    final notes = TextEditingController(text: current.notes ?? '');
    final condition = TextEditingController(text: current.condition ?? '');
    final grade = TextEditingController(text: current.grade ?? '');
    final price = TextEditingController(
      text: current.purchasePriceMinor?.toString() ?? '',
    );
    final currency = TextEditingController(
      text: current.purchaseCurrency ?? '',
    );
    final store = TextEditingController(text: current.purchaseStore ?? '');
    final result = await showManagedDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Issue #${issue.displayNumber} details'),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: rating,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Rating (0–10)'),
                ),
                TextField(
                  controller: notes,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Personal notes',
                  ),
                ),
                TextField(
                  controller: condition,
                  decoration: const InputDecoration(
                    labelText: 'Physical condition (optional)',
                  ),
                ),
                TextField(
                  controller: grade,
                  decoration: const InputDecoration(
                    labelText: 'Grade (optional)',
                  ),
                ),
                TextField(
                  controller: price,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Purchase price in minor units (optional)',
                  ),
                ),
                TextField(
                  controller: currency,
                  decoration: const InputDecoration(
                    labelText: 'Currency code (optional)',
                  ),
                ),
                TextField(
                  controller: store,
                  decoration: const InputDecoration(
                    labelText: 'Purchase store (optional)',
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (!mounted) return;
    if (result == true) {
      final parsedRating = double.tryParse(rating.text.trim());
      final parsedPrice = int.tryParse(price.text.trim());
      if (parsedRating != null && (parsedRating < 0 || parsedRating > 10)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Rating must be between 0 and 10.')),
        );
      } else {
        await database.saveIssueTrackingState(
          IssueTrackingState(
            issueId: issue.id,
            readStatus: current.readStatus,
            currentPage: current.currentPage,
            progress: current.progress,
            readAt: current.readAt,
            rating: parsedRating,
            notes: notes.text.trim().isEmpty ? null : notes.text.trim(),
            ownershipStatus: current.ownershipStatus,
            ownedFormat: current.ownedFormat,
            condition: condition.text.trim().isEmpty
                ? null
                : condition.text.trim(),
            grade: grade.text.trim().isEmpty ? null : grade.text.trim(),
            purchasePriceMinor: parsedPrice,
            purchaseCurrency: currency.text.trim().isEmpty
                ? null
                : currency.text.trim().toUpperCase(),
            purchaseStore: store.text.trim().isEmpty ? null : store.text.trim(),
            purchaseDate: current.purchaseDate,
          ),
        );
        ref.invalidate(catalogueIssuesProvider(issue.seriesId));
      }
    }

    rating.dispose();
    notes.dispose();
    condition.dispose();
    grade.dispose();
    price.dispose();
    currency.dispose();
    store.dispose();
  }

  Future<void> _manageIssueCredits(ComicIssue issue) async {
    final name = TextEditingController();
    var role = CreatorCreditRole.writer;
    final saved = await showManagedDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text('Add credit to issue #${issue.displayNumber}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Creator display name',
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<CreatorCreditRole>(
                initialValue: role,
                decoration: const InputDecoration(labelText: 'Credit role'),
                items: CreatorCreditRole.values
                    .map(
                      (item) =>
                          DropdownMenuItem(value: item, child: Text(item.name)),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) setDialogState(() => role = value);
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
              child: const Text('Add credit'),
            ),
          ],
        ),
      ),
    );
    if (saved == true && name.text.trim().isNotEmpty) {
      final database = await ref.read(comicShelfDatabaseProvider.future);
      final existing = await database.searchCreators(name.text.trim());
      final matched = existing.where(
        (creator) =>
            creator.displayName.toLowerCase() == name.text.trim().toLowerCase(),
      );
      final creatorId = matched.isNotEmpty
          ? matched.first.id
          : DateTime.now().microsecondsSinceEpoch.toString();
      if (matched.isEmpty) {
        await database.insertCreator(
          Creator(
            id: creatorId,
            displayName: name.text.trim(),
            sortName: name.text.trim(),
          ),
        );
      }
      await database.addIssueCredit(
        issueId: issue.id,
        creatorId: creatorId,
        role: role,
      );
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Added ${role.name} credit.')));
      }
    }
    name.dispose();
  }

  void _openCatalogueDetails() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const CatalogueInspectionScreen(),
      ),
    );
  }

  void _openReadingOrders() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const ReadingOrdersScreen()),
    );
  }

  void _openEvents() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const ComicEventsScreen()));
  }

  void _openStoryArcs() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const StoryArcsScreen()));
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
            tooltip: 'Reading orders',
            onPressed: _openReadingOrders,
            icon: const Icon(Icons.format_list_numbered),
          ),
          IconButton(
            tooltip: 'Story arcs',
            onPressed: _openStoryArcs,
            icon: const Icon(Icons.account_tree_outlined),
          ),
          IconButton(
            tooltip: 'Comic events',
            onPressed: _openEvents,
            icon: const Icon(Icons.event_note_outlined),
          ),
          IconButton(
            tooltip: 'Creators and metadata sources',
            onPressed: _openCatalogueDetails,
            icon: const Icon(Icons.people_alt_outlined),
          ),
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
                      onEditIssue: _editIssueDetails,
                      onManageCredits: _manageIssueCredits,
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
    required this.onEditIssue,
    required this.onManageCredits,
  });

  final ComicSeries series;
  final VoidCallback onAddIssue;
  final VoidCallback onAddToLibrary;
  final ValueChanged<SeriesReadingStatus> onStatusChanged;
  final Future<void> Function(ComicIssue, IssueReadingStatus) onIssueReadStatus;
  final Future<void> Function(ComicIssue, IssueOwnershipStatus)
  onIssueOwnership;
  final ValueChanged<ComicIssue> onEditIssue;
  final Future<void> Function(ComicIssue) onManageCredits;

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
                            case 'details':
                              onEditIssue(issue);
                              break;
                            case 'credits':
                              onManageCredits(issue);
                              break;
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
                            value: 'details',
                            child: Text('Edit issue details'),
                          ),
                          PopupMenuItem(
                            value: 'credits',
                            child: Text('Add creator credit'),
                          ),
                          PopupMenuDivider(),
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
