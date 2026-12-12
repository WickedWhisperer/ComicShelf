import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../library/presentation/library_providers.dart';
import '../domain/catalogue_models.dart';

final catalogueSeriesProvider =
    FutureProvider.family<List<ComicSeries>, String>((ref, query) async {
      final database = await ref.watch(comicShelfDatabaseProvider.future);
      return database.searchCatalogueSeries(query);
    });

final catalogueIssuesProvider =
    FutureProvider.family<List<ComicIssue>, String>((ref, seriesId) async {
      final database = await ref.watch(comicShelfDatabaseProvider.future);
      return database.getIssuesForSeries(seriesId);
    });
