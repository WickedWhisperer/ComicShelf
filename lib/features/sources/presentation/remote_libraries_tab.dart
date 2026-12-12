import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../library/presentation/library_providers.dart';
import '../../sources/data/source_credential_store.dart';
import '../../sources/data/remote_library_connectors.dart';
import '../../sources/domain/source_record.dart';
import '../../sources/presentation/source_providers.dart';

typedef RemoteSearchKey = ({String sourceId, String query});

final remoteLibrarySearchProvider =
    FutureProvider.family<List<RemoteLibraryItem>, RemoteSearchKey>((
      ref,
      key,
    ) async {
      final records = await ref.watch(sourceRecordsProvider.future);
      final source = records
          .where((item) => item.id == key.sourceId)
          .firstOrNull;
      if (source == null || !source.isEnabled) {
        throw StateError('This remote library is disabled or unavailable.');
      }
      if (source.kind != 'remote_komga' && source.kind != 'remote_kavita') {
        throw StateError('Unsupported remote library type.');
      }
      final apiKey = await AndroidSourceCredentialStore().read(
        source.id,
        'api_key',
      );
      final connector = source.kind == 'remote_komga'
          ? KomgaConnector(
              serverUri: Uri.parse(source.baseUri),
              apiKey: apiKey ?? '',
            )
          : KavitaConnector(
              serverUri: Uri.parse(source.baseUri),
              apiKey: apiKey ?? '',
            );
      try {
        return await connector.search(key.query);
      } finally {
        if (connector is KomgaConnector) connector.close();
        if (connector is KavitaConnector) connector.close();
      }
    });

class RemoteLibrariesTab extends ConsumerStatefulWidget {
  const RemoteLibrariesTab({super.key});

  @override
  ConsumerState<RemoteLibrariesTab> createState() => _RemoteLibrariesTabState();
}

class _RemoteLibrariesTabState extends ConsumerState<RemoteLibrariesTab> {
  final Map<String, String> _queries = {};
  final Map<String, TextEditingController> _controllers = {};

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _addServer() async {
    final name = TextEditingController();
    final url = TextEditingController();
    final key = TextEditingController();
    var kind = 'komga';
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Connect a remote library'),
          content: SizedBox(
            width: 480,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: kind,
                  decoration: const InputDecoration(labelText: 'Server type'),
                  items: const [
                    DropdownMenuItem(value: 'komga', child: Text('Komga')),
                    DropdownMenuItem(value: 'kavita', child: Text('Kavita')),
                  ],
                  onChanged: (value) {
                    if (value != null) setDialogState(() => kind = value);
                  },
                ),
                TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Display name'),
                ),
                TextField(
                  controller: url,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'Server base URL (HTTPS)',
                    hintText: 'https://comics.example.com',
                  ),
                ),
                TextField(
                  controller: key,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: kind == 'komga'
                        ? 'Komga API key'
                        : 'Kavita auth key',
                    helperText: 'Encrypted with Android Keystore. Never stored in SQLite.',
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
              child: const Text('Connect'),
            ),
          ],
        ),
      ),
    );

    if (saved == true) {
      final uri = Uri.tryParse(url.text.trim());
      if (name.text.trim().isEmpty ||
          key.text.trim().isEmpty ||
          uri == null ||
          uri.scheme != 'https' ||
          uri.host.isEmpty ||
          uri.userInfo.isNotEmpty ||
          uri.hasQuery ||
          uri.hasFragment) {
        _showMessage('Enter a name, API key and valid HTTPS server URL.');
      } else {
        final serverUri = uri.path.endsWith('/')
            ? uri
            : uri.replace(path: uri.path + '/');
        final connector = kind == 'komga'
            ? KomgaConnector(serverUri: serverUri, apiKey: key.text.trim())
            : KavitaConnector(serverUri: serverUri, apiKey: key.text.trim());
        try {
          await connector.testConnection();
          final database = await ref.read(comicShelfDatabaseProvider.future);
          final sourceId = await database.addSourceRecord(
            id: 'remote-' + DateTime.now().microsecondsSinceEpoch.toString(),
            name: name.text.trim(),
            kind: 'remote_' + kind,
            baseUri: serverUri.toString(),
          );
          await AndroidSourceCredentialStore().write(
            sourceId,
            'api_key',
            key.text.trim(),
          );
          ref.invalidate(sourceRecordsProvider);
          _showMessage('Connected to ' + name.text.trim() + '.');
        } catch (error) {
          _showMessage('Could not connect: ' + error.toString());
        } finally {
          if (connector is KomgaConnector) connector.close();
          if (connector is KavitaConnector) connector.close();
        }
      }
    }
    name.dispose();
    url.dispose();
    key.dispose();
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _removeServer(SourceRecord source) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove remote library?'),
        content: Text(
          'Remove ' +
              source.name +
              ' from ComicShelf? This does not delete anything on the server.',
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
    if (confirmed != true) return;
    final database = await ref.read(comicShelfDatabaseProvider.future);
    await database.deleteSourceRecord(source.id);
    await AndroidSourceCredentialStore().delete(source.id, 'api_key');
    ref.invalidate(sourceRecordsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final records = ref.watch(sourceRecordsProvider);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Remote libraries',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              IconButton(
                onPressed: _addServer,
                tooltip: 'Connect server',
                icon: const Icon(Icons.add),
              ),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'Connect to your own Komga or Kavita server. Remote libraries remain separate from the local catalogue; this connection does not copy comic files.',
          ),
        ),
        Expanded(
          child: records.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stack) =>
                Center(child: Text('Could not load servers: $error')),
            data: (items) {
              final servers = items
                  .where(
                    (item) =>
                        item.kind == 'remote_komga' ||
                        item.kind == 'remote_kavita',
                  )
                  .toList();
              if (servers.isEmpty) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('No remote libraries connected yet.'),
                  ),
                );
              }
              return ListView(
                children: [
                  for (final server in servers)
                    ExpansionTile(
                      key: ValueKey(server.id),
                      leading: Icon(
                        server.kind == 'remote_komga'
                            ? Icons.auto_stories_outlined
                            : Icons.library_books_outlined,
                      ),
                      title: Text(server.name),
                      subtitle: Text(server.baseUri),
                      trailing: IconButton(
                        tooltip: 'Remove server',
                        onPressed: () => _removeServer(server),
                        icon: const Icon(Icons.delete_outline),
                      ),
                      children: [
                        SwitchListTile(
                          title: const Text('Enabled'),
                          value: server.isEnabled,
                          onChanged: (enabled) async {
                            final db = await ref.read(
                              comicShelfDatabaseProvider.future,
                            );
                            await db.setSourceEnabled(server.id, enabled);
                            ref.invalidate(sourceRecordsProvider);
                          },
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                          child: TextField(
                            controller: _controllers.putIfAbsent(
                              server.id,
                              TextEditingController.new,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Search remote series',
                              suffixIcon: Icon(Icons.search),
                            ),
                            onChanged: (value) => _queries[server.id] = value,
                            onSubmitted: (_) => setState(() {}),
                          ),
                        ),
                        if ((_queries[server.id] ?? '').trim().isNotEmpty)
                          _RemoteSearchResults(
                            sourceId: server.id,
                            query: _queries[server.id]!.trim(),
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

class _RemoteSearchResults extends ConsumerWidget {
  const _RemoteSearchResults({required this.sourceId, required this.query});

  final String sourceId;
  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final results = ref.watch(
      remoteLibrarySearchProvider((sourceId: sourceId, query: query)),
    );
    return results.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(16),
        child: LinearProgressIndicator(),
      ),
      error: (error, stack) => Padding(
        padding: const EdgeInsets.all(16),
        child: Text('Remote search failed: ' + error.toString()),
      ),
      data: (items) => Column(
        children: [
          for (final item in items)
            ListTile(
              dense: true,
              leading: const Icon(Icons.menu_book_outlined),
              title: Text(item.title),
              subtitle: Text(item.subtitle ?? item.sourceUrl),
            ),
          if (items.isEmpty)
            const ListTile(title: Text('No matching series on this server.')),
        ],
      ),
    );
  }
}
