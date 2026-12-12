import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../library/presentation/library_providers.dart';
import '../data/opds_comic_source.dart';
import '../data/safe_source_http_client.dart';
import '../data/source_credential_store.dart';
import '../domain/comic_source.dart';
import '../domain/source_record.dart';

final sourceRecordsProvider = FutureProvider<List<SourceRecord>>((ref) async {
  final database = await ref.watch(comicShelfDatabaseProvider.future);
  return database.getSourceRecords();
});

final savedSourceSearchesProvider = FutureProvider<List<SavedSourceSearch>>((
  ref,
) async {
  final database = await ref.watch(comicShelfDatabaseProvider.future);
  return database.getSavedSourceSearches();
});

final sourceLatestProvider =
    FutureProvider.family<SourcePage<SourceSeries>, String>((
      ref,
      sourceId,
    ) async {
      final records = await ref.watch(sourceRecordsProvider.future);
      final record = records.where((item) => item.id == sourceId).firstOrNull;
      if (record == null || !record.isEnabled || record.kind != 'opds') {
        throw StateError('This source is disabled or no longer installed.');
      }
      final uri = Uri.parse(record.baseUri);
      final token = await AndroidSourceCredentialStore().read(
        record.id,
        'bearer',
      );
      final client = SafeSourceHttpClient(
        allowedHosts: {uri.host.toLowerCase()},
      );
      ref.onDispose(client.close);
      final source = OpdsComicSource(
        descriptor: ComicSourceDescriptor(
          id: record.id,
          name: record.name,
          baseUri: uri,
          capabilities: const {
            ComicSourceCapability.search,
            ComicSourceCapability.latest,
            ComicSourceCapability.issues,
            ComicSourceCapability.pages,
            ComicSourceCapability.pagination,
          },
        ),
        rootUri: uri,
        client: client,
        headers: token == null || token.isEmpty
            ? const {}
            : {'Authorization': 'Bearer $token'},
      );
      return source.latestSeries();
    });

typedef SourceSearchKey = ({String sourceId, String query});

final sourceSearchProvider =
    FutureProvider.family<SourcePage<SourceSeries>, SourceSearchKey>((
      ref,
      key,
    ) async {
      final records = await ref.watch(sourceRecordsProvider.future);
      final record = records
          .where((item) => item.id == key.sourceId)
          .firstOrNull;
      if (record == null || !record.isEnabled || record.kind != 'opds') {
        throw StateError('Source is unavailable.');
      }
      final uri = Uri.parse(record.baseUri);
      final token = await AndroidSourceCredentialStore().read(
        record.id,
        'bearer',
      );
      final client = SafeSourceHttpClient(
        allowedHosts: {uri.host.toLowerCase()},
      );
      ref.onDispose(client.close);
      final source = OpdsComicSource(
        descriptor: ComicSourceDescriptor(
          id: record.id,
          name: record.name,
          baseUri: uri,
          capabilities: const {
            ComicSourceCapability.search,
            ComicSourceCapability.latest,
          },
        ),
        rootUri: uri,
        client: client,
        headers: token == null || token.isEmpty
            ? const {}
            : {'Authorization': 'Bearer $token'},
      );
      return source.searchSeries(key.query);
    });
