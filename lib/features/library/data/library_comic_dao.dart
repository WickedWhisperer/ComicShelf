import 'package:drift/drift.dart';

import '../domain/library_query.dart';
import '../domain/local_comic.dart';
import 'comic_shelf_database.dart';

/// Owns read/query operations for the local comic library.
///
/// The database remains the single connection, schema and migration owner.
/// This accessor keeps library filtering, sorting and row mapping within the
/// library feature's persistence boundary.
class LibraryComicDao extends DatabaseAccessor<ComicShelfDatabase> {
  LibraryComicDao(super.db);

    Future<List<LocalComic>> getLibrary({
      LibraryQuery query = const LibraryQuery(),
    }) async {
      final clauses = <String>[];
      final variables = <Variable>[];
  
      if (query.categoryId != null) {
        clauses.add('''
          EXISTS (
            SELECT 1 FROM comic_category_assignments a
            WHERE a.comic_id = c.id AND a.category_id = ?
          )
        ''');
        variables.add(Variable.withString(query.categoryId!));
      }
      final search = query.search?.trim();
      if (search != null && search.isNotEmpty) {
        clauses.add('''
          (
            instr(lower(coalesce(c.title_override, c.title, '')), lower(?)) > 0 OR
            instr(lower(coalesce(c.series_override, c.series, '')), lower(?)) > 0 OR
            instr(lower(coalesce(c.issue_number_override, c.issue_number, '')), lower(?)) > 0 OR
            instr(lower(coalesce(c.publisher_override, c.publisher, '')), lower(?)) > 0 OR
            instr(lower(c.file_name), lower(?)) > 0
          )
        ''');
        for (var i = 0; i < 5; i++) {
          variables.add(Variable.withString(search));
        }
      }
      if (query.publisher != null && query.publisher!.trim().isNotEmpty) {
        clauses.add(
          """lower(coalesce(c.publisher_override, c.publisher, '')) = lower(?)""",
        );
        variables.add(Variable.withString(query.publisher!.trim()));
      }
      if (query.year != null && query.year!.trim().isNotEmpty) {
        clauses.add("""coalesce(c.year_override, c.year, '') = ?""");
        variables.add(Variable.withString(query.year!.trim()));
      }
      if (query.hasMetadata != null) {
        const metadataExpression = '''
          (
            nullif(trim(coalesce(c.series_override, c.series, '')), '') IS NOT NULL OR
            nullif(trim(coalesce(c.title_override, c.title, '')), '') IS NOT NULL OR
            nullif(trim(coalesce(c.publisher_override, c.publisher, '')), '') IS NOT NULL OR
            nullif(trim(coalesce(c.issue_number_override, c.issue_number, '')), '') IS NOT NULL
          )
        ''';
        clauses.add(
          query.hasMetadata! ? metadataExpression : 'NOT $metadataExpression',
        );
      }
  
      final orderBy = switch (query.sort) {
        LibrarySort.title => "coalesce(c.series_override, c.series, c.title_override, c.title, c.file_name) COLLATE NOCASE",
        LibrarySort.dateAdded => 'c.imported_at',
        LibrarySort.publisher =>
          "coalesce(c.publisher_override, c.publisher, '') COLLATE NOCASE",
        LibrarySort.series => "coalesce(c.series_override, c.series, c.title_override, c.title, c.file_name) COLLATE NOCASE",
        LibrarySort.issueNumber =>
          "coalesce(c.issue_number_override, c.issue_number, '') COLLATE NOCASE",
        LibrarySort.year => "coalesce(c.year_override, c.year, '')",
        LibrarySort.fileSize => 'c.file_size',
      };
      final direction = query.descending ? 'DESC' : 'ASC';
      final where = clauses.isEmpty ? '' : 'WHERE ${clauses.join(' AND ')}';
      final rows = await customSelect(
        'SELECT c.* FROM local_comics c $where ORDER BY $orderBy $direction, c.file_name COLLATE NOCASE',
        variables: variables,
      ).get();
      return rows.map(_mapComic).toList(growable: false);
    }
  
    Future<LocalComic?> getComicById(String id) async {
      final rows = await customSelect(
        'SELECT * FROM local_comics WHERE id = ? LIMIT 1',
        variables: [Variable.withString(id)],
      ).get();
      return rows.isEmpty ? null : _mapComic(rows.single);
    }
  
    LocalComic _mapComic(QueryRow row) {
      final data = row.data;
      return LocalComic(
        id: data['id'] as String,
        sourceUri: data['source_uri'] as String,
        fileName: data['file_name'] as String,
        fileSize: data['file_size'] as int,
        importedAt: DateTime.fromMillisecondsSinceEpoch(
          data['imported_at'] as int,
        ),
        pageCount: data['page_count'] as int,
        coverPath: data['cover_path'] as String,
        sha256: data['sha256'] as String?,
        series: data['series'] as String?,
        title: data['title'] as String?,
        issueNumber: data['issue_number'] as String?,
        volume: data['volume'] as String?,
        publisher: data['publisher'] as String?,
        summary: data['summary'] as String?,
        year: data['year'] as String?,
        titleOverride: data['title_override'] as String?,
        seriesOverride: data['series_override'] as String?,
        issueNumberOverride: data['issue_number_override'] as String?,
        volumeOverride: data['volume_override'] as String?,
        publisherOverride: data['publisher_override'] as String?,
        summaryOverride: data['summary_override'] as String?,
        yearOverride: data['year_override'] as String?,
      );
    }
}
