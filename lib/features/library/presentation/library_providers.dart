import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/android_saf_storage.dart';
import '../data/comic_import_service.dart';
import '../data/comic_shelf_database.dart';
import '../domain/library_category.dart';
import '../domain/library_query.dart';
import '../domain/local_comic.dart';

final comicShelfDatabaseProvider = FutureProvider<ComicShelfDatabase>((
  ref,
) async {
  final database = await ComicShelfDatabase.open();
  ref.onDispose(database.close);
  return database;
});

final localLibraryProvider = FutureProvider<List<LocalComic>>((ref) async {
  final database = await ref.watch(comicShelfDatabaseProvider.future);
  return database.getLibrary();
});

final libraryQueryProvider =
    FutureProvider.family<List<LocalComic>, LibraryQuery>((ref, query) async {
      final database = await ref.watch(comicShelfDatabaseProvider.future);
      return database.getLibrary(query: query);
    });

final libraryCategoriesProvider = FutureProvider<List<LibraryCategory>>((
  ref,
) async {
  final database = await ref.watch(comicShelfDatabaseProvider.future);
  return database.getCategories();
});

final localComicProvider = FutureProvider.family<LocalComic?, String>((
  ref,
  comicId,
) async {
  final database = await ref.watch(comicShelfDatabaseProvider.future);
  return database.getComicById(comicId);
});

final comicImportServiceProvider = FutureProvider<ComicImportService>((
  ref,
) async {
  final database = await ref.watch(comicShelfDatabaseProvider.future);
  return ComicImportService(storage: AndroidSafStorage(), database: database);
});
