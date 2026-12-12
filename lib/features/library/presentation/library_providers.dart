import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/android_saf_storage.dart';
import '../data/comic_import_service.dart';
import '../data/comic_shelf_database.dart';
import '../domain/local_comic.dart';

final comicShelfDatabaseProvider = FutureProvider<ComicShelfDatabase>((ref) async {
  final database = await ComicShelfDatabase.open();
  ref.onDispose(database.close);
  return database;
});

final localLibraryProvider = FutureProvider<List<LocalComic>>((ref) async {
  final database = await ref.watch(comicShelfDatabaseProvider.future);
  return database.getLibrary();
});

final comicImportServiceProvider = FutureProvider<ComicImportService>((ref) async {
  final database = await ref.watch(comicShelfDatabaseProvider.future);
  return ComicImportService(
    storage: AndroidSafStorage(),
    database: database,
  );
});
