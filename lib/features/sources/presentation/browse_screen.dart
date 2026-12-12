import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../catalogue/presentation/catalogue_screen.dart';
import '../../catalogue/presentation/metadata_providers_tab.dart';
import '../../library/presentation/library_providers.dart';
import '../data/source_credential_store.dart';
import '../domain/source_record.dart';
import 'source_providers.dart';
import 'extension_manager_tab.dart';
import 'remote_libraries_tab.dart';

class BrowseScreen extends StatelessWidget {
  const BrowseScreen({super.key});

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 6,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Browse'),
        bottom: const TabBar(
          isScrollable: true,
          tabs: [
            Tab(text: 'Catalogue'),
            Tab(text: 'Metadata'),
            Tab(text: 'Sources'),
            Tab(text: 'Feed'),
            Tab(text: 'Remote'),
            Tab(text: 'Extensions'),
          ],
        ),
      ),
      body: const TabBarView(
        children: [
          CatalogueScreen(showAppBar: false),
          MetadataProvidersTab(),
          SourcesTab(),
          SourceFeedTab(),
          RemoteLibrariesTab(),
          ExtensionManagerTab(),
        ],
      ),
    ),
  );
}

class SourcesTab extends ConsumerStatefulWidget {
  const SourcesTab({super.key});
  @override
  ConsumerState<SourcesTab> createState() => _SourcesTabState();
}

class _SourcesTabState extends ConsumerState<SourcesTab> {
  final _queries = <String, String>{};
  final _controllers = <String, TextEditingController>{};

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _addSource() async {
    final name = TextEditingController();
    final url = TextEditingController();
    final token = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Add OPDS source'),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                decoration: const InputDecoration(labelText: 'Source name'),
              ),
              TextField(
                controller: url,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'OPDS feed URL (HTTPS)',
                ),
              ),
              TextField(
                controller: token,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Bearer token (optional)',
                  helperText:
                      'Stored per source using Android Keystore encryption.',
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
            child: const Text('Add'),
          ),
        ],
      ),
    );
    if (saved == true) {
      final uri = Uri.tryParse(url.text.trim());
      if (uri == null ||
          uri.scheme != 'https' ||
          uri.host.isEmpty ||
          uri.userInfo.isNotEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Enter a valid HTTPS OPDS feed URL.')),
          );
        }
      } else if (name.text.trim().isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Enter a source name.')));
        }
      } else {
        final id = 'opds-\${DateTime.now().microsecondsSinceEpoch}';
        final database = await ref.read(comicShelfDatabaseProvider.future);
        final savedId = await database.addSourceRecord(
          id: id,
          name: name.text.trim(),
          kind: 'opds',
          baseUri: uri.toString(),
        );
        if (token.text.trim().isNotEmpty) {
          await AndroidSourceCredentialStore().write(
            savedId,
            'bearer',
            token.text.trim(),
          );
        }
        ref.invalidate(sourceRecordsProvider);
      }
    }
    name.dispose();
    url.dispose();
    token.dispose();
  }

  Future<void> _deleteSource(SourceRecord source) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove source?'),
        content: Text(
          'Remove \${source.name} and its saved searches? This does not delete local comics.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    final database = await ref.read(comicShelfDatabaseProvider.future);
    await database.deleteSourceRecord(source.id);
    await AndroidSourceCredentialStore().delete(source.id, 'bearer');
    ref.invalidate(sourceRecordsProvider);
    ref.invalidate(savedSourceSearchesProvider);
  }

  @override
  Widget build(BuildContext context) {
    final sources = ref.watch(sourceRecordsProvider);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Sources',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              IconButton(
                onPressed: _addSource,
                icon: const Icon(Icons.add),
                tooltip: 'Add OPDS source',
              ),
            ],
          ),
        ),
        Expanded(
          child: sources.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stack) =>
                Center(child: Text('Could not load sources: $error')),
            data: (items) {
              final opdsSources = items
                  .where((item) => item.kind == 'opds')
                  .toList();
              return opdsSources.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.travel_explore, size: 48),
                            SizedBox(height: 12),
                            Text('No sources configured'),
                            SizedBox(height: 8),
                            Text(
                              'Add an OPDS catalogue. Your local library and reader work without any remote source.',
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView(
                      children: [
                        for (final source in opdsSources)
                          ExpansionTile(
                            key: ValueKey(source.id),
                            leading: const Icon(Icons.rss_feed),
                            title: Text(source.name),
                            subtitle: Text(
                              source.baseUri,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: IconButton(
                              tooltip: 'Remove source',
                              onPressed: () => _deleteSource(source),
                              icon: const Icon(Icons.delete_outline),
                            ),
                            children: [
                              SwitchListTile(
                                title: const Text('Enabled'),
                                value: source.isEnabled,
                                onChanged: (enabled) async {
                                  final db = await ref.read(
                                    comicShelfDatabaseProvider.future,
                                  );
                                  await db.setSourceEnabled(source.id, enabled);
                                  ref.invalidate(sourceRecordsProvider);
                                },
                              ),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  0,
                                  16,
                                  12,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: TextField(
                                        controller: _controllers.putIfAbsent(
                                          source.id,
                                          TextEditingController.new,
                                        ),
                                        decoration: const InputDecoration(
                                          labelText: 'Search this source',
                                        ),
                                        onChanged: (value) =>
                                            _queries[source.id] = value,
                                        onSubmitted: (_) => setState(() {}),
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: () async {
                                        final query =
                                            _queries[source.id]?.trim() ?? '';
                                        if (query.isEmpty) return;
                                        final db = await ref.read(
                                          comicShelfDatabaseProvider.future,
                                        );
                                        await db.saveSourceSearch(
                                          id: 'saved-\${DateTime.now().microsecondsSinceEpoch}',
                                          sourceId: source.id,
                                          query: query,
                                        );
                                        ref.invalidate(
                                          savedSourceSearchesProvider,
                                        );
                                        setState(() {});
                                      },
                                      icon: const Icon(Icons.search),
                                    ),
                                  ],
                                ),
                              ),
                              if ((_queries[source.id] ?? '').trim().isNotEmpty)
                                _SourceSearchResults(
                                  sourceId: source.id,
                                  query: _queries[source.id]!.trim(),
                                ),
                            ],
                          ),
                      ],
                    );
            },
          ),
        ),
      ],
    );
  }
}

class _SourceSearchResults extends ConsumerWidget {
  const _SourceSearchResults({required this.sourceId, required this.query});
  final String sourceId;
  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = ref.watch(
      sourceSearchProvider((sourceId: sourceId, query: query)),
    );
    return result.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(16),
        child: LinearProgressIndicator(),
      ),
      error: (error, stack) => Padding(
        padding: const EdgeInsets.all(16),
        child: Text('Source search failed: $error'),
      ),
      data: (page) => Column(
        children: [
          for (final series in page.items)
            ListTile(
              leading: const Icon(Icons.menu_book_outlined),
              title: Text(series.title),
              subtitle: Text(
                series.description ?? series.uri.toString(),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          if (page.items.isEmpty)
            const ListTile(title: Text('No results from this source.')),
        ],
      ),
    );
  }
}

class SourceFeedTab extends ConsumerWidget {
  const SourceFeedTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sources = ref.watch(sourceRecordsProvider);
    final searches = ref.watch(savedSourceSearchesProvider);
    final savedSearches = searches.value;
    return sources.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stack) =>
          Center(child: Text('Could not load source feed: $error')),
      data: (items) => ListView(
        children: [
          if (savedSearches?.isNotEmpty ?? false) ...[
            const ListTile(title: Text('Saved searches')),
            for (final search in savedSearches!)
              ExpansionTile(
                leading: const Icon(Icons.bookmark_outline),
                title: Text(search.query),
                subtitle: Text(search.sourceName),
                trailing: IconButton(
                  tooltip: 'Remove saved search',
                  icon: const Icon(Icons.close),
                  onPressed: () async {
                    final db = await ref.read(
                      comicShelfDatabaseProvider.future,
                    );
                    await db.deleteSavedSourceSearch(search.id);
                    ref.invalidate(savedSourceSearchesProvider);
                  },
                ),
                children: [
                  _SourceSearchResults(
                    sourceId: search.sourceId,
                    query: search.query,
                  ),
                ],
              ),
          ],
          const ListTile(title: Text('Latest from sources')),
          for (final source in items.where(
            (item) => item.isEnabled && item.kind == 'opds',
          ))
            _LatestSourceSection(sourceId: source.id, sourceName: source.name),
          if (items.where((item) => item.kind == 'opds').isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Add sources to see their latest catalogue entries here.',
                textAlign: TextAlign.center,
              ),
            ),
        ],
      ),
    );
  }
}

class _LatestSourceSection extends ConsumerWidget {
  const _LatestSourceSection({
    required this.sourceId,
    required this.sourceName,
  });
  final String sourceId;
  final String sourceName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final latest = ref.watch(sourceLatestProvider(sourceId));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          title: Text(sourceName),
          trailing: IconButton(
            tooltip: 'Refresh',
            onPressed: () => ref.invalidate(sourceLatestProvider(sourceId)),
            icon: const Icon(Icons.refresh),
          ),
        ),
        latest.when(
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: LinearProgressIndicator(),
          ),
          error: (error, stack) => Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Text('Unavailable: $error'),
          ),
          data: (page) => Column(
            children: [
              for (final item in page.items.take(8))
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.auto_stories_outlined),
                  title: Text(item.title),
                  subtitle: Text(
                    item.description ?? item.uri.toString(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              if (page.items.isEmpty)
                const ListTile(title: Text('No latest entries.')),
            ],
          ),
        ),
      ],
    );
  }
}
