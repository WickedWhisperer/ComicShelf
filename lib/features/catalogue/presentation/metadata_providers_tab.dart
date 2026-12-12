import 'package:drift/drift.dart' hide Column;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../library/data/comic_shelf_database.dart';
import '../../library/presentation/library_providers.dart';
import '../domain/catalogue_models.dart';
import '../../sources/data/source_credential_store.dart';
import '../data/external_metadata_providers.dart';
import '../domain/metadata_provider.dart';

const _metadataProviders = <({String id, String name})>[
  (id: 'gcd', name: 'Grand Comics Database'),
  (id: 'metron', name: 'Metron'),
  (id: 'openlibrary', name: 'Open Library editions'),
];

final metadataProviderRecordsProvider =
    FutureProvider<List<Map<String, Object?>>>((ref) async {
      final database = await ref.watch(comicShelfDatabaseProvider.future);
      for (final provider in _metadataProviders) {
        await database.ensureMetadataProviderConfig(
          id: provider.id,
          displayName: provider.name,
        );
      }
      return database.getMetadataProviderConfigs();
    });

final metadataLookupProvider =
    FutureProvider.family<MetadataSearchBatch, String>((ref, query) async {
      final records = await ref.watch(metadataProviderRecordsProvider.future);
      final credentials = AndroidSourceCredentialStore();
      bool enabled(String id) {
        final record = records.where((item) => item['id'] == id).firstOrNull;
        return record != null && (record['is_enabled'] as int) == 1;
      }

      final metronToken = await credentials.read(
        'metadata-metron',
        'api_token',
      );
      final contactEmail = await credentials.read(
        'metadata-openlibrary',
        'contact_email',
      );

      final providers = <ExternalMetadataProvider>[
        if (enabled('gcd')) GcdApiProvider(enabled: true),
        if (enabled('metron') && (metronToken?.isNotEmpty ?? false))
          MetronApiProvider(apiToken: metronToken!, enabled: true),
        if (enabled('openlibrary') && (contactEmail?.contains('@') ?? false))
          OpenLibraryEditionProvider(
            contactEmail: contactEmail!,
            enabled: true,
          ),
      ];
      final registry = MetadataProviderRegistry(providers);
      try {
        return await registry.searchEnabledWithErrors(query);
      } finally {
        for (final provider in providers) {
          if (provider is GcdApiProvider) provider.close();
          if (provider is MetronApiProvider) provider.close();
          if (provider is OpenLibraryEditionProvider) provider.close();
        }
      }
    });

class MetadataProvidersTab extends ConsumerStatefulWidget {
  const MetadataProvidersTab({super.key});

  @override
  ConsumerState<MetadataProvidersTab> createState() =>
      _MetadataProvidersTabState();
}

class _MetadataProvidersTabState extends ConsumerState<MetadataProvidersTab> {
  final _query = TextEditingController();
  String? _activeQuery;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _configure(String providerId) async {
    final credentialStore = AndroidSourceCredentialStore();
    final isMetron = providerId == 'metron';
    final key = isMetron ? 'api_token' : 'contact_email';
    final storeId = 'metadata-' + providerId;
    final storedCredential = await credentialStore.read(storeId, key);
    if (!mounted) return;
    final controller = TextEditingController(text: storedCredential ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          isMetron ? 'Metron API token' : 'Open Library contact email',
        ),
        content: TextField(
          controller: controller,
          obscureText: isMetron,
          keyboardType: isMetron
              ? TextInputType.text
              : TextInputType.emailAddress,
          decoration: InputDecoration(
            labelText: isMetron ? 'User-generated API token' : 'Contact email',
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
    if (!mounted) {
      controller.dispose();
      return;
    }
    if (saved == true) {
      if (controller.text.trim().isEmpty) {
        await credentialStore.delete(storeId, key);
      } else {
        await credentialStore.write(storeId, key, controller.text.trim());
      }
      final activeQuery = _activeQuery;
      if (activeQuery != null) {
        ref.invalidate(metadataLookupProvider(activeQuery));
      }
    }
    controller.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final records = ref.watch(metadataProviderRecordsProvider);
    return ListView(
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text(
            'External metadata',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'Providers are optional and independent. Results are suggestions, not canonical records; review identifiers, provenance and licensing before importing metadata. Cover artwork is not fetched by these adapters.',
          ),
        ),
        records.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (error, stack) => Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'Could not load provider settings: ' + error.toString(),
            ),
          ),
          data: (items) => Column(
            children: [
              for (final record in items)
                ListTile(
                  title: Text(record['display_name'] as String),
                  subtitle: Text(_description(record['id'] as String)),
                  leading: const Icon(Icons.travel_explore),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (record['id'] != 'gcd')
                        IconButton(
                          tooltip: 'Configure credentials',
                          onPressed: () => _configure(record['id'] as String),
                          icon: const Icon(Icons.key_outlined),
                        ),
                      Switch(
                        value: (record['is_enabled'] as int) == 1,
                        onChanged: (enabled) async {
                          final db = await ref.read(
                            comicShelfDatabaseProvider.future,
                          );
                          await db.setMetadataProviderEnabled(
                            record['id'] as String,
                            enabled,
                          );
                          ref.invalidate(metadataProviderRecordsProvider);
                          final activeQuery = _activeQuery;
                          if (activeQuery != null) {
                            ref.invalidate(metadataLookupProvider(activeQuery));
                          }
                        },
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const Divider(),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _query,
                  decoration: const InputDecoration(
                    labelText: 'Search series or collected editions',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onSubmitted: _search,
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Search enabled providers',
                onPressed: () => _search(_query.text),
                icon: const Icon(Icons.arrow_forward),
              ),
            ],
          ),
        ),
        if (_activeQuery != null) _MetadataSearchResults(query: _activeQuery!),
      ],
    );
  }

  void _search(String value) {
    final query = value.trim();
    if (query.isEmpty) return;
    setState(() => _activeQuery = query);
  }

  String _description(String id) {
    switch (id) {
      case 'gcd':
        return 'Experimental API · limited anonymous quota · CC BY-SA 4.0 metadata';
      case 'metron':
        return 'Authenticated read-only comic metadata · user token required';
      default:
        return 'Collected-edition lookup · low-volume API · contact email required';
    }
  }
}

class _MetadataSearchResults extends ConsumerWidget {
  const _MetadataSearchResults({required this.query});
  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final results = ref.watch(metadataLookupProvider(query));
    return results.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(16),
        child: LinearProgressIndicator(),
      ),
      error: (error, stack) => Padding(
        padding: const EdgeInsets.all(16),
        child: Text('Metadata lookup failed: ' + error.toString()),
      ),
      data: (batch) => Column(
        children: [
          for (final entry in batch.errors.entries)
            ListTile(
              leading: const Icon(Icons.warning_amber_outlined),
              title: Text(entry.key + ' lookup failed'),
              subtitle: Text(entry.value),
            ),
          for (final item in batch.candidates)
            ListTile(
              title: Text(item.title),
              subtitle: Text(
                [
                  item.providerId,
                  if (item.publisher != null) item.publisher!,
                  if (item.startYear != null) item.startYear.toString(),
                  if (item.displayNumber != null) '#' + item.displayNumber!,
                  if (item.isbn != null) 'ISBN ' + item.isbn!,
                  if (item.publicationDate != null) item.publicationDate!,
                  if (item.pageCount != null)
                    item.pageCount.toString() + ' pages',
                  if (item.licenseId != null) item.licenseId!,
                ].join(' · '),
              ),
              isThreeLine: true,
              onTap: () => showDialog<void>(
                context: context,
                builder: (dialogContext) => AlertDialog(
                  title: Text(item.title),
                  content: SelectableText(
                    'Provider: ' +
                        item.providerId +
                        '\nExternal ID: ' +
                        item.externalId +
                        '\nSource: ' +
                        item.sourceUrl +
                        '\nLicense: ' +
                        (item.licenseId ?? 'Not specified') +
                        '\nAttribution: ' +
                        (item.attribution ?? item.providerId) +
                        '\nRetrieved: ' +
                        item.retrievedAt.toIso8601String() +
                        '\nAPI/mapping: ' +
                        (item.apiVersion ?? 'unspecified') +
                        ' / ' +
                        (item.mappingVersion ?? 'unspecified') +
                        '\nPublication date: ' +
                        (item.publicationDate ?? 'Not supplied') +
                        '\nPage count: ' +
                        (item.pageCount?.toString() ?? 'Not supplied') +
                        '\nArtwork: ' +
                        (item.artworkProvenance == null
                            ? 'No external artwork supplied; use a local archive cover or separately licensed image.'
                            : item.artworkProvenance!.source) +
                        '\n\nThis is a lookup candidate only. It has not been imported or assigned a local catalogue ID.',
                  ),
                  actions: [
                    if (item.kind == MetadataRecordKind.collectedEdition)
                      TextButton(
                        onPressed: () async {
                          Navigator.pop(dialogContext);
                          await _createEditionRecord(context, ref, item);
                        },
                        child: const Text('Create edition record'),
                      ),
                    if (item.kind == MetadataRecordKind.series)
                      TextButton(
                        onPressed: () async {
                          Navigator.pop(dialogContext);
                          await _queueMetadataCandidate(context, ref, item);
                        },
                        child: const Text('Add to review queue'),
                      ),
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: const Text('Close'),
                    ),
                  ],
                ),
              ),
            ),
          if (batch.candidates.isEmpty && batch.errors.isEmpty)
            const ListTile(
              title: Text('No results from enabled and configured providers.'),
            ),
        ],
      ),
    );
  }
}

Future<void> _queueMetadataCandidate(
  BuildContext context,
  WidgetRef ref,
  ExternalMetadataCandidate candidate,
) async {
  final database = await ref.read(comicShelfDatabaseProvider.future);
  if (!context.mounted) return;
  final selectedSeries = await showDialog<ComicSeries>(
    context: context,
    builder: (context) => const _MetadataSeriesPickerDialog(),
  );
  if (!context.mounted || selectedSeries == null) return;

  final fields = <String, String>{
    'title': candidate.title,
    if (candidate.volume != null && candidate.volume!.trim().isNotEmpty)
      'volume': candidate.volume!,
    if (candidate.startYear != null)
      'start_year': candidate.startYear.toString(),
    if (candidate.endYear != null) 'end_year': candidate.endYear.toString(),
    if (candidate.description != null &&
        candidate.description!.trim().isNotEmpty)
      'description': candidate.description!,
  };
  final timestamp = candidate.retrievedAt;
  try {
    await _linkProviderIdentifier(
      database,
      entityType: 'series',
      entityId: selectedSeries.id,
      provider: candidate.providerId,
      externalId: candidate.externalId,
      canonicalUrl: candidate.sourceUrl,
    );
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.toString())));
    }
    return;
  }
  for (final related in candidate.relatedExternalIds.entries) {
    try {
      await _linkProviderIdentifier(
        database,
        entityType: 'series',
        entityId: selectedSeries.id,
        provider: related.key,
        externalId: related.value,
        canonicalUrl: related.key == 'gcd'
            ? 'https://www.comics.org/series/' + related.value + '/'
            : candidate.sourceUrl,
      );
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.toString())));
      }
      return;
    }
  }
  for (final entry in fields.entries) {
    final recordId =
        'metadata-' +
        DateTime.now().microsecondsSinceEpoch.toString() +
        '-' +
        entry.key;
    await database.saveMetadataCandidate(
      id: recordId,
      entityType: 'series',
      entityId: selectedSeries.id,
      fieldName: entry.key,
      provider: candidate.providerId,
      candidateValue: entry.value,
      retrievedAt: timestamp,
      licenseId: candidate.licenseId,
      sourceUrl: candidate.sourceUrl,
      apiVersion: candidate.apiVersion,
      mappingVersion: candidate.mappingVersion,
      attribution: candidate.attribution,
    );
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Added ' +
              fields.length.toString() +
              ' metadata field(s) to review for ' +
              selectedSeries.title +
              '.',
        ),
      ),
    );
  }
}

class _MetadataSeriesPickerDialog extends ConsumerStatefulWidget {
  const _MetadataSeriesPickerDialog();

  @override
  ConsumerState<_MetadataSeriesPickerDialog> createState() =>
      _MetadataSeriesPickerDialogState();
}

class _MetadataSeriesPickerDialogState
    extends ConsumerState<_MetadataSeriesPickerDialog> {
  final _query = TextEditingController();
  late Future<List<ComicSeries>> _results;

  @override
  void initState() {
    super.initState();
    _results = _search('');
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<List<ComicSeries>> _search(String query) async {
    final database = await ref.read(comicShelfDatabaseProvider.future);
    return database.searchCatalogueSeries(query);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Choose a local series'),
      content: SizedBox(
        width: 480,
        height: 420,
        child: Column(
          children: [
            TextField(
              controller: _query,
              decoration: const InputDecoration(
                labelText: 'Find local series',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (value) => setState(() => _results = _search(value)),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: FutureBuilder<List<ComicSeries>>(
                future: _results,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return Text(
                      'Could not load local series: ' +
                          snapshot.error.toString(),
                    );
                  }
                  final series = snapshot.data ?? const <ComicSeries>[];
                  if (series.isEmpty) {
                    return const Center(
                      child: Text('Create a local series in Catalogue first.'),
                    );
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
                        onTap: () => Navigator.pop(context, item),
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
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}

Future<void> _createEditionRecord(
  BuildContext context,
  WidgetRef ref,
  ExternalMetadataCandidate candidate,
) async {
  final database = await ref.read(comicShelfDatabaseProvider.future);
  final existing = await database
      .customSelect(
        'SELECT entity_id FROM external_identifier WHERE provider = ? AND external_id = ?',
        variables: [
          Variable.withString(candidate.providerId),
          Variable.withString(candidate.externalId),
        ],
      )
      .get();
  if (existing.isNotEmpty) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This Open Library edition is already linked.'),
        ),
      );
    }
    return;
  }
  final editionId =
      'edition-' + DateTime.now().microsecondsSinceEpoch.toString();
  await database.insertEdition(
    ComicEdition(
      id: editionId,
      title: candidate.title,
      format: candidate.format ?? 'open_library_edition',
      isbn: candidate.isbn,
      releaseDate: candidate.publicationDate,
      pageCount: candidate.pageCount,
    ),
  );
  await _linkProviderIdentifier(
    database,
    entityType: 'edition',
    entityId: editionId,
    provider: candidate.providerId,
    externalId: candidate.externalId,
    canonicalUrl: candidate.sourceUrl,
  );
  final provenanceFields = <String>[
    'title',
    if (candidate.isbn != null) 'isbn',
    if (candidate.publicationDate != null) 'release_date',
    if (candidate.pageCount != null) 'page_count',
  ];
  for (final field in provenanceFields) {
    await database.recordMetadataProvenance(
      id: 'edition-provenance-' + editionId + '-' + field,
      entityType: 'edition',
      entityId: editionId,
      fieldName: field,
      provider: candidate.providerId,
      retrievedAt: candidate.retrievedAt,
      licenseId: candidate.licenseId,
      sourceUrl: candidate.sourceUrl,
      apiVersion: candidate.apiVersion,
      mappingVersion: candidate.mappingVersion,
      attribution: candidate.attribution,
    );
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Added collected edition: ' + candidate.title)),
    );
  }
}

Future<void> _linkProviderIdentifier(
  ComicShelfDatabase database, {
  required String entityType,
  required String entityId,
  required String provider,
  required String externalId,
  required String canonicalUrl,
}) async {
  final existing = await database
      .customSelect(
        'SELECT entity_type, entity_id FROM external_identifier WHERE provider = ? AND external_id = ?',
        variables: [
          Variable.withString(provider),
          Variable.withString(externalId),
        ],
      )
      .get();
  if (existing.isNotEmpty) {
    final row = existing.single.data;
    if (row['entity_type'] != entityType || row['entity_id'] != entityId) {
      throw StateError(
        'This provider record is already linked to a different local record.',
      );
    }
    return;
  }
  await database.addExternalIdentifier(
    id: 'external-' + provider + '-' + externalId,
    entityType: entityType,
    entityId: entityId,
    provider: provider,
    externalId: externalId,
    canonicalUrl: canonicalUrl,
  );
}
