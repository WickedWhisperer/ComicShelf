import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../library/presentation/library_providers.dart';
import '../domain/catalogue_models.dart';
import '../domain/event_models.dart';

final catalogueSeriesProvider =
    FutureProvider.family<List<ComicSeries>, String>((ref, query) async {
      final database = await ref.watch(comicShelfDatabaseProvider.future);
      return database.searchCatalogueSeries(query);
    });

final catalogueIssuesProvider = FutureProvider.family<List<ComicIssue>, String>(
  (ref, seriesId) async {
    final database = await ref.watch(comicShelfDatabaseProvider.future);
    return database.getIssuesForSeries(seriesId);
  },
);

final comicEventsProvider = FutureProvider.family<List<ComicEvent>, String>((
  ref,
  query,
) async {
  final database = await ref.watch(comicShelfDatabaseProvider.future);
  return database.searchComicEvents(query);
});

final comicEventIssuesProvider =
    FutureProvider.family<List<ComicEventIssueDisplay>, String>((
      ref,
      eventId,
    ) async {
      final database = await ref.watch(comicShelfDatabaseProvider.future);
      return database.getComicEventIssueDisplays(eventId);
    });

final comicEventProgressProvider =
    FutureProvider.family<Set<String>, String>((ref, eventId) async {
      final database = await ref.watch(comicShelfDatabaseProvider.future);
      return database.getCompletedComicEventIssueIds(eventId);
    });
