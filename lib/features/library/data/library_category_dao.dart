import 'package:drift/drift.dart';

import '../domain/library_category.dart';
import 'comic_shelf_database.dart';

/// Owns persistence operations for library categories and comic assignments.
///
/// The database remains the single connection, schema and migration owner;
/// this accessor isolates category queries and transaction boundaries from
/// the rest of the database API.
class LibraryCategoryDao extends DatabaseAccessor<ComicShelfDatabase> {
  LibraryCategoryDao(ComicShelfDatabase db) : super(db);

  Future<List<LibraryCategory>> getCategories() async {
    final rows = await customSelect('''
      SELECT c.id, c.name, c.position, c.is_hidden, COUNT(a.comic_id) AS item_count
      FROM library_categories c
      LEFT JOIN comic_category_assignments a ON a.category_id = c.id
      GROUP BY c.id
      ORDER BY c.position ASC, c.name COLLATE NOCASE ASC
    ''').get();
    return rows
        .map(
          (row) => LibraryCategory(
            id: row.data['id'] as String,
            name: row.data['name'] as String,
            position: row.data['position'] as int,
            hidden: (row.data['is_hidden'] as int) == 1,
            itemCount: row.data['item_count'] as int,
          ),
        )
        .toList(growable: false);
  }

  Future<String> createCategory(String name) async {
    final normalized = name.trim();
    if (normalized.isEmpty) {
      throw ArgumentError('Category name cannot be empty.');
    }

    return transaction(() async {
      final existing = await customSelect(
        'SELECT id FROM library_categories WHERE lower(name) = lower(?) LIMIT 1',
        variables: [Variable.withString(normalized)],
      ).get();
      if (existing.isNotEmpty) {
        throw CategoryNameAlreadyExistsException(normalized);
      }
      final row = await customSelect(
        'SELECT coalesce(max(position), -1) + 1 AS next_position FROM library_categories',
      ).getSingle();
      final id = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
      await customInsert(
        'INSERT INTO library_categories (id, name, position, created_at) VALUES (?, ?, ?, ?)',
        variables: [
          Variable.withString(id),
          Variable.withString(normalized),
          Variable.withInt(row.data['next_position'] as int),
          Variable.withInt(DateTime.now().millisecondsSinceEpoch),
        ],
      );
      return id;
    });
  }

  Future<void> renameCategory(String id, String name) async {
    final normalized = name.trim();
    if (normalized.isEmpty) {
      throw ArgumentError('Category name cannot be empty.');
    }
    await transaction(() async {
      final existing = await customSelect(
        'SELECT id FROM library_categories WHERE lower(name) = lower(?) AND id <> ? LIMIT 1',
        variables: [Variable.withString(normalized), Variable.withString(id)],
      ).get();
      if (existing.isNotEmpty) {
        throw CategoryNameAlreadyExistsException(normalized);
      }
      await customUpdate(
        'UPDATE library_categories SET name = ? WHERE id = ?',
        variables: [Variable.withString(normalized), Variable.withString(id)],
      );
    });
  }

  Future<void> setCategoryHidden(String id, bool hidden) async {
    await customUpdate(
      'UPDATE library_categories SET is_hidden = ? WHERE id = ?',
      variables: [Variable.withInt(hidden ? 1 : 0), Variable.withString(id)],
    );
  }

  Future<void> deleteCategory(String id) async {
    await customStatement('DELETE FROM library_categories WHERE id = ?', [id]);
  }

  Future<void> updateComicCategories(
    String comicId,
    List<String> categoryIds,
  ) async {
    await transaction(() async {
      await customStatement(
        'DELETE FROM comic_category_assignments WHERE comic_id = ?',
        [comicId],
      );
      for (final categoryId in categoryIds.toSet()) {
        await customInsert(
          'INSERT INTO comic_category_assignments (comic_id, category_id) VALUES (?, ?)',
          variables: [
            Variable.withString(comicId),
            Variable.withString(categoryId),
          ],
        );
      }
    });
  }

  Future<void> addCategoryToComics(
    List<String> comicIds,
    String categoryId,
  ) async {
    await transaction(() async {
      for (final comicId in comicIds) {
        await customInsert(
          'INSERT INTO comic_category_assignments (comic_id, category_id) VALUES (?, ?) ON CONFLICT(comic_id, category_id) DO NOTHING',
          variables: [
            Variable.withString(comicId),
            Variable.withString(categoryId),
          ],
        );
      }
    });
  }

  Future<void> removeCategoryFromComics(
    List<String> comicIds,
    String categoryId,
  ) async {
    if (comicIds.isEmpty) {
      return;
    }
    final placeholders = List.filled(comicIds.length, '?').join(', ');
    await customStatement(
      'DELETE FROM comic_category_assignments WHERE category_id = ? AND comic_id IN ($placeholders)',
      [categoryId, ...comicIds],
    );
  }
}
