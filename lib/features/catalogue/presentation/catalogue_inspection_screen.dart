import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../library/presentation/library_providers.dart';
import '../domain/catalogue_models.dart';

class CatalogueInspectionScreen extends ConsumerStatefulWidget {
  const CatalogueInspectionScreen({super.key});

  @override
  ConsumerState<CatalogueInspectionScreen> createState() =>
      _CatalogueInspectionScreenState();
}

class _CatalogueInspectionScreenState
    extends ConsumerState<CatalogueInspectionScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  final TextEditingController _creatorSearch = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    _creatorSearch.dispose();
    super.dispose();
  }

  Future<void> _createCreator() async {
    final name = TextEditingController();
    final sortName = TextEditingController();
    final biography = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Add creator'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Display name'),
              ),
              TextField(
                controller: sortName,
                decoration: const InputDecoration(
                  labelText: 'Sort name (optional)',
                ),
              ),
              TextField(
                controller: biography,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Biography (optional)',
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
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved == true && name.text.trim().isNotEmpty) {
      final database = await ref.read(comicShelfDatabaseProvider.future);
      await database.insertCreator(
        Creator(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          displayName: name.text.trim(),
          sortName: sortName.text.trim().isEmpty
              ? name.text.trim()
              : sortName.text.trim(),
          biography: biography.text.trim().isEmpty
              ? null
              : biography.text.trim(),
        ),
      );
      if (mounted) setState(() {});
    }
    name.dispose();
    sortName.dispose();
    biography.dispose();
  }

  Future<void> _showCreator(Creator creator) async {
    final database = await ref.read(comicShelfDatabaseProvider.future);
    final credits = await database.getCreatorCredits(creator.id);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(creator.displayName),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (creator.biography?.isNotEmpty == true)
                  Text(creator.biography!),
                if (creator.birthDate != null || creator.deathDate != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      [
                        if (creator.birthDate != null) creator.birthDate!,
                        if (creator.deathDate != null) '– ${creator.deathDate}',
                      ].join(' '),
                    ),
                  ),
                const SizedBox(height: 16),
                Text(
                  'Issue credits (${credits.length})',
                  style: Theme.of(dialogContext).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                if (credits.isEmpty)
                  const Text('No issue credits have been recorded yet.')
                else
                  ...credits.map(
                    (credit) => ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        '${credit['series_title']} #${credit['display_number']}',
                      ),
                      subtitle: Text(
                        [
                          if (credit['issue_title'] != null)
                            credit['issue_title'],
                          credit['role'],
                          if (credit['volume'] != null)
                            'Vol. ${credit['volume']}',
                          if (credit['start_year'] != null)
                            credit['start_year'],
                        ].join(' • '),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Catalogue details'),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'Creators', icon: Icon(Icons.people_outline)),
            Tab(
              text: 'Metadata sources',
              icon: Icon(Icons.fact_check_outlined),
            ),
            Tab(text: 'Conflicts', icon: Icon(Icons.compare_arrows)),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [_buildCreators(), _buildProvenance(), _buildConflicts()],
      ),
    );
  }

  Widget _buildCreators() {
    return FutureBuilder<List<Creator>>(
      future: ref
          .watch(comicShelfDatabaseProvider.future)
          .then((database) => database.searchCreators(_query)),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return const Center(child: Text('Could not load creators.'));
        }
        final creators = snapshot.data ?? const <Creator>[];
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                controller: _creatorSearch,
                onChanged: (value) => setState(() => _query = value.trim()),
                decoration: InputDecoration(
                  hintText: 'Search creators',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          onPressed: () {
                            _creatorSearch.clear();
                            setState(() => _query = '');
                          },
                          icon: const Icon(Icons.close),
                        ),
                ),
              ),
            ),
            Expanded(
              child: creators.isEmpty
                  ? const Center(child: Text('No creators in your catalogue.'))
                  : ListView.builder(
                      itemCount: creators.length,
                      itemBuilder: (context, index) {
                        final creator = creators[index];
                        return ListTile(
                          leading: const CircleAvatar(
                            child: Icon(Icons.person_outline),
                          ),
                          title: Text(creator.displayName),
                          subtitle: Text(creator.sortName),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => _showCreator(creator),
                        );
                      },
                    ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: FilledButton.icon(
                  onPressed: _createCreator,
                  icon: const Icon(Icons.person_add_alt_1),
                  label: const Text('Add creator'),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildConflicts() {
    return FutureBuilder<List<Map<String, Object?>>>(
      future: ref
          .watch(comicShelfDatabaseProvider.future)
          .then((database) => database.getPendingMetadataCandidates()),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return const Center(
            child: Text('Could not load metadata conflicts.'),
          );
        }
        final candidates = snapshot.data ?? const <Map<String, Object?>>[];
        if (candidates.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'No metadata conflicts need review. When multiple providers '
                'supply competing values, compare them here and choose which '
                'value should be kept.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: candidates.length,
          itemBuilder: (context, index) {
            final candidate = candidates[index];
            final retrievedAt = DateTime.fromMillisecondsSinceEpoch(
              candidate['retrieved_at']! as int,
            ).toLocal();
            final current = candidate['current_value']?.toString() ?? '—';
            final proposed = candidate['candidate_value'] as String;
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${candidate['entity_type']} · ${candidate['field_name']}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Text('Current value: $current'),
                    const SizedBox(height: 4),
                    Text('Provider value: $proposed'),
                    const SizedBox(height: 8),
                    Text(
                      [
                        candidate['provider'],
                        if (candidate['attribution'] != null)
                          candidate['attribution'],
                        if (candidate['api_version'] != null)
                          'API ${candidate['api_version']}',
                        if (candidate['mapping_version'] != null)
                          'Map ${candidate['mapping_version']}',
                        if (candidate['license_id'] != null)
                          candidate['license_id'],
                        if (candidate['confidence'] != null)
                          'Confidence ${(candidate['confidence']! as num).toStringAsFixed(2)}',
                        retrievedAt.toString(),
                      ].join(' · '),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (candidate['source_url'] != null) ...[
                      const SizedBox(height: 4),
                      SelectableText(candidate['source_url'] as String),
                    ],
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      children: [
                        FilledButton(
                          onPressed: () async {
                            final database = await ref.read(
                              comicShelfDatabaseProvider.future,
                            );
                            await database.resolveMetadataCandidate(
                              candidate['id']! as String,
                              useCandidate: true,
                            );
                            if (mounted) setState(() {});
                          },
                          child: const Text('Use provider value'),
                        ),
                        TextButton(
                          onPressed: () async {
                            final database = await ref.read(
                              comicShelfDatabaseProvider.future,
                            );
                            await database.resolveMetadataCandidate(
                              candidate['id']! as String,
                              useCandidate: false,
                            );
                            if (mounted) setState(() {});
                          },
                          child: const Text('Keep current value'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildProvenance() {
    return FutureBuilder<List<Map<String, Object?>>>(
      future: ref
          .watch(comicShelfDatabaseProvider.future)
          .then((database) => database.getMetadataProvenance()),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return const Center(child: Text('Could not load metadata sources.'));
        }
        final entries = snapshot.data ?? const <Map<String, Object?>>[];
        if (entries.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'No provider metadata has been imported yet. When provider data '
                'is added, its field, source, retrieval time, license and '
                'confidence will be shown here.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        return ListView.builder(
          itemCount: entries.length,
          itemBuilder: (context, index) {
            final entry = entries[index];
            final retrievedAt = DateTime.fromMillisecondsSinceEpoch(
              entry['retrieved_at']! as int,
            ).toLocal();
            return ListTile(
              leading: const Icon(Icons.source_outlined),
              title: Text('${entry['entity_type']} · ${entry['field_name']}'),
              subtitle: Text(
                [
                  '${entry['provider']}',
                  if (entry['attribution'] != null) entry['attribution'],
                  if (entry['api_version'] != null)
                    'API ${entry['api_version']}',
                  if (entry['mapping_version'] != null)
                    'Map ${entry['mapping_version']}',
                  if (entry['license_id'] != null) entry['license_id'],
                  if (entry['confidence'] != null)
                    'Confidence ${(entry['confidence']! as num).toStringAsFixed(2)}',
                  retrievedAt.toString(),
                  if (entry['source_url'] != null) entry['source_url'],
                ].join(' • '),
              ),
              isThreeLine: true,
            );
          },
        );
      },
    );
  }
}
