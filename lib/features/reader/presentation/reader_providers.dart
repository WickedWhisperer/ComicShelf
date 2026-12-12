import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../library/data/android_saf_storage.dart';
import '../../library/presentation/library_providers.dart';
import '../data/local_comic_document_repository.dart';
import '../domain/comic_document.dart';

final comicDocumentRepositoryProvider = Provider<ComicDocumentRepository>((
  ref,
) {
  return LocalComicDocumentRepository(
    databaseProvider: () => ref.read(comicShelfDatabaseProvider.future),
    storage: AndroidSafStorage(),
  );
});
