import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';

import '../domain/comic_import_candidate.dart';
import '../domain/library_category.dart';
import '../domain/library_query.dart';
import '../domain/local_comic.dart';
import '../../reader/domain/reader_progress.dart';
import '../../reader/domain/reader_bookmark.dart';

class ComicShelfDatabase extends GeneratedDatabase {
  ComicShelfDatabase(super.executor);

  static Future<ComicShelfDatabase> open() async {
    final directory = await getApplicationSupportDirectory();
    final databaseFile = File('${directory.path}/comic_shelf.sqlite');
    return ComicShelfDatabase(NativeDatabase.createInBackground(databaseFile));
  }

  @override
  int get schemaVersion => 5;

  @override
  Iterable<TableInfo<Table, dynamic>> get allTables => const [];

  @override
  Iterable<DatabaseSchemaEntity> get allSchemaEntities => const [];

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (migrator) async {
      await customStatement('''
            CREATE TABLE local_comics (
              id TEXT PRIMARY KEY NOT NULL,
              source_uri TEXT NOT NULL UNIQUE,
              file_name TEXT NOT NULL,
              file_size INTEGER NOT NULL,
              imported_at INTEGER NOT NULL,
              page_count INTEGER NOT NULL,
              cover_path TEXT NOT NULL,
              sha256 TEXT NOT NULL,
              series TEXT,
              title TEXT,
              issue_number TEXT,
              volume TEXT,
              publisher TEXT,
              summary TEXT,
              year TEXT,
              comicinfo_xml TEXT,
              metadata_warning TEXT,
              title_override TEXT,
              series_override TEXT,
              issue_number_override TEXT,
              volume_override TEXT,
              publisher_override TEXT,
              summary_override TEXT,
              year_override TEXT
            )
          ''');
      await customStatement('''
            CREATE TABLE comic_pages (
              id TEXT PRIMARY KEY NOT NULL,
              comic_id TEXT NOT NULL REFERENCES local_comics(id) ON DELETE CASCADE,
              page_index INTEGER NOT NULL,
              archive_path TEXT NOT NULL,
              uncompressed_size INTEGER NOT NULL,
              compressed_size INTEGER NOT NULL,
              crc32 INTEGER NOT NULL,
              role TEXT,
              double_page INTEGER NOT NULL DEFAULT 0,
              UNIQUE(comic_id, page_index)
            )
          ''');
      await customStatement(
        'CREATE INDEX comic_pages_comic_order ON comic_pages(comic_id, page_index)',
      );
      await customStatement(
        'CREATE INDEX local_comics_imported_at ON local_comics(imported_at DESC)',
      );
      await customStatement(
        'CREATE INDEX local_comics_sha256 ON local_comics(sha256)',
      );
      await customStatement('''
            CREATE TABLE library_categories (
              id TEXT PRIMARY KEY NOT NULL,
              name TEXT NOT NULL,
              position INTEGER NOT NULL,
              is_hidden INTEGER NOT NULL DEFAULT 0,
              created_at INTEGER NOT NULL
            )
          ''');
      await customStatement(
        'CREATE UNIQUE INDEX library_categories_name ON library_categories(lower(name))',
      );
      await customStatement('''
            CREATE TABLE comic_category_assignments (
              comic_id TEXT NOT NULL REFERENCES local_comics(id) ON DELETE CASCADE,
              category_id TEXT NOT NULL REFERENCES library_categories(id) ON DELETE CASCADE,
              PRIMARY KEY(comic_id, category_id)
            )
          ''');
      await customStatement('''
            CREATE TABLE library_preferences (
              preference_key TEXT PRIMARY KEY NOT NULL,
              preference_value TEXT NOT NULL
            )
          ''');
      await customStatement('''
            CREATE TABLE comic_reader_progress (
              comic_id TEXT PRIMARY KEY NOT NULL REFERENCES local_comics(id) ON DELETE CASCADE,
              current_page_index INTEGER NOT NULL DEFAULT 0,
              updated_at INTEGER NOT NULL
            )
          ''');
      await customStatement('''
            CREATE TABLE comic_reader_bookmarks (
              id TEXT PRIMARY KEY NOT NULL,
              comic_id TEXT NOT NULL REFERENCES local_comics(id) ON DELETE CASCADE,
              page_index INTEGER NOT NULL,
              label TEXT NOT NULL,
              created_at INTEGER NOT NULL,
              UNIQUE(comic_id, page_index)
            )
          ''');
      await customStatement(
        'CREATE INDEX comic_reader_bookmarks_comic ON comic_reader_bookmarks(comic_id, page_index)',
      );
      await _createCatalogueTables();
    },
    onUpgrade: (migrator, from, to) async {
      if (from < 2) {
        await customStatement(
          'ALTER TABLE local_comics ADD COLUMN title_override TEXT',
        );
        await customStatement(
          'ALTER TABLE local_comics ADD COLUMN series_override TEXT',
        );
        await customStatement(
          'ALTER TABLE local_comics ADD COLUMN issue_number_override TEXT',
        );
        await customStatement(
          'ALTER TABLE local_comics ADD COLUMN volume_override TEXT',
        );
        await customStatement(
          'ALTER TABLE local_comics ADD COLUMN publisher_override TEXT',
        );
        await customStatement(
          'ALTER TABLE local_comics ADD COLUMN summary_override TEXT',
        );
        await customStatement(
          'ALTER TABLE local_comics ADD COLUMN year_override TEXT',
        );
        await customStatement('''
              CREATE TABLE library_categories (
                id TEXT PRIMARY KEY NOT NULL,
                name TEXT NOT NULL,
                position INTEGER NOT NULL,
                is_hidden INTEGER NOT NULL DEFAULT 0,
                created_at INTEGER NOT NULL
              )
            ''');
        await customStatement(
          'CREATE UNIQUE INDEX library_categories_name ON library_categories(lower(name))',
        );
        await customStatement('''
              CREATE TABLE comic_category_assignments (
                comic_id TEXT NOT NULL REFERENCES local_comics(id) ON DELETE CASCADE,
                category_id TEXT NOT NULL REFERENCES library_categories(id) ON DELETE CASCADE,
                PRIMARY KEY(comic_id, category_id)
              )
            ''');
        await customStatement('''
              CREATE TABLE library_preferences (
                preference_key TEXT PRIMARY KEY NOT NULL,
                preference_value TEXT NOT NULL
              )
            ''');
      }
      if (from < 3) {
        await customStatement('''
              CREATE TABLE comic_reader_progress (
                comic_id TEXT PRIMARY KEY NOT NULL REFERENCES local_comics(id) ON DELETE CASCADE,
                current_page_index INTEGER NOT NULL DEFAULT 0,
                updated_at INTEGER NOT NULL
              )
            ''');
      }
      if (from < 4) {
        await customStatement('''
              CREATE TABLE comic_reader_bookmarks (
                id TEXT PRIMARY KEY NOT NULL,
                comic_id TEXT NOT NULL REFERENCES local_comics(id) ON DELETE CASCADE,
                page_index INTEGER NOT NULL,
                label TEXT NOT NULL,
                created_at INTEGER NOT NULL,
                UNIQUE(comic_id, page_index)
              )
            ''');
        await customStatement(
          'CREATE INDEX comic_reader_bookmarks_comic ON comic_reader_bookmarks(comic_id, page_index)',
        );
      }
      if (from < 5) {
        await _createCatalogueTables();
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
      await customStatement('PRAGMA journal_mode = WAL');
    },
  );

  Future<void> _createCatalogueTables() async {
    await customStatement('''
      CREATE TABLE publisher (
        id TEXT PRIMARY KEY NOT NULL,
        name TEXT NOT NULL,
        slug TEXT NOT NULL COLLATE NOCASE UNIQUE,
        country TEXT,
        website TEXT,
        created_at INTEGER NOT NULL
      )
    ''');
    await customStatement('''
      CREATE TABLE imprint (
        id TEXT PRIMARY KEY NOT NULL,
        publisher_id TEXT NOT NULL REFERENCES publisher(id) ON DELETE CASCADE,
        name TEXT NOT NULL,
        start_year INTEGER,
        end_year INTEGER,
        UNIQUE(publisher_id, name)
      )
    ''');
    await customStatement('''
      CREATE TABLE creator (
        id TEXT PRIMARY KEY NOT NULL,
        display_name TEXT NOT NULL,
        sort_name TEXT NOT NULL,
        biography TEXT,
        birth_date TEXT,
        death_date TEXT
      )
    ''');
    await customStatement('''
      CREATE TABLE series (
        id TEXT PRIMARY KEY NOT NULL,
        title TEXT NOT NULL,
        sort_title TEXT NOT NULL,
        publisher_id TEXT REFERENCES publisher(id) ON DELETE SET NULL,
        imprint_id TEXT REFERENCES imprint(id) ON DELETE SET NULL,
        volume TEXT,
        start_year INTEGER,
        end_year INTEGER,
        series_type TEXT NOT NULL DEFAULT 'ongoing',
        publication_status TEXT NOT NULL DEFAULT 'unknown',
        description TEXT,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    await customStatement(
      'CREATE INDEX series_title_search ON series(title COLLATE NOCASE)',
    );
    await customStatement(
      'CREATE INDEX series_publisher_year ON series(publisher_id, start_year)',
    );
    await customStatement('''
      CREATE TABLE issue (
        id TEXT PRIMARY KEY NOT NULL,
        series_id TEXT NOT NULL REFERENCES series(id) ON DELETE CASCADE,
        display_number TEXT NOT NULL,
        number_sort REAL,
        title TEXT,
        cover_date TEXT,
        store_date TEXT,
        release_date TEXT,
        volume TEXT,
        barcode TEXT,
        description TEXT,
        page_count INTEGER,
        publication_status TEXT NOT NULL DEFAULT 'unknown',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    await customStatement(
      'CREATE INDEX issue_series_number ON issue(series_id, number_sort, display_number)',
    );
    await customStatement(
      'CREATE INDEX issue_barcode ON issue(barcode)',
    );
    await customStatement('''
      CREATE TABLE issue_variant (
        id TEXT PRIMARY KEY NOT NULL,
        base_issue_id TEXT NOT NULL REFERENCES issue(id) ON DELETE CASCADE,
        variant_issue_id TEXT NOT NULL REFERENCES issue(id) ON DELETE CASCADE,
        variant_code TEXT,
        cover_description TEXT,
        ratio TEXT,
        printing INTEGER,
        CHECK(base_issue_id <> variant_issue_id),
        UNIQUE(base_issue_id, variant_issue_id)
      )
    ''');
    await customStatement('''
      CREATE TABLE edition (
        id TEXT PRIMARY KEY NOT NULL,
        title TEXT NOT NULL,
        publisher_id TEXT REFERENCES publisher(id) ON DELETE SET NULL,
        isbn TEXT,
        upc TEXT,
        format TEXT NOT NULL,
        release_date TEXT,
        page_count INTEGER,
        description TEXT,
        created_at INTEGER NOT NULL
      )
    ''');
    await customStatement('CREATE INDEX edition_isbn ON edition(isbn)');
    await customStatement('''
      CREATE TABLE edition_issue (
        edition_id TEXT NOT NULL REFERENCES edition(id) ON DELETE CASCADE,
        issue_id TEXT NOT NULL REFERENCES issue(id) ON DELETE CASCADE,
        sequence_number INTEGER,
        notes TEXT,
        PRIMARY KEY(edition_id, issue_id)
      )
    ''');
    await customStatement('''
      CREATE TABLE issue_credit (
        issue_id TEXT NOT NULL REFERENCES issue(id) ON DELETE CASCADE,
        creator_id TEXT NOT NULL REFERENCES creator(id) ON DELETE CASCADE,
        role TEXT NOT NULL,
        display_order INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY(issue_id, creator_id, role)
      )
    ''');
    await customStatement('''
      CREATE TABLE external_identifier (
        id TEXT PRIMARY KEY NOT NULL,
        entity_type TEXT NOT NULL,
        entity_id TEXT NOT NULL,
        provider TEXT NOT NULL,
        external_id TEXT NOT NULL,
        canonical_url TEXT,
        UNIQUE(provider, external_id)
      )
    ''');
    await customStatement(
      'CREATE INDEX external_identifier_entity ON external_identifier(entity_type, entity_id)',
    );
    await customStatement('''
      CREATE TABLE metadata_field_provenance (
        id TEXT PRIMARY KEY NOT NULL,
        entity_type TEXT NOT NULL,
        entity_id TEXT NOT NULL,
        field_name TEXT NOT NULL,
        provider TEXT NOT NULL,
        retrieved_at INTEGER NOT NULL,
        license_id TEXT,
        source_url TEXT,
        confidence REAL,
        payload_hash TEXT,
        UNIQUE(entity_type, entity_id, field_name, provider)
      )
    ''');
    await customStatement('''
      CREATE TABLE local_file_link (
        id TEXT PRIMARY KEY NOT NULL,
        local_comic_id TEXT NOT NULL REFERENCES local_comics(id) ON DELETE CASCADE,
        target_type TEXT NOT NULL,
        target_id TEXT NOT NULL,
        match_confidence REAL NOT NULL,
        match_source TEXT NOT NULL,
        linked_at INTEGER NOT NULL,
        UNIQUE(local_comic_id, target_type, target_id)
      )
    ''');
    await customStatement(
      'CREATE INDEX local_file_link_target ON local_file_link(target_type, target_id)',
    );
    await customStatement('''
      CREATE TABLE library_series (
        id TEXT PRIMARY KEY NOT NULL,
        series_id TEXT NOT NULL REFERENCES series(id) ON DELETE CASCADE,
        category_id TEXT REFERENCES library_categories(id) ON DELETE SET NULL,
        added_at INTEGER NOT NULL,
        sort_order INTEGER NOT NULL DEFAULT 0,
        pinned INTEGER NOT NULL DEFAULT 0,
        UNIQUE(series_id)
      )
    ''');
    await customStatement('''
      CREATE TABLE library_issue (
        id TEXT PRIMARY KEY NOT NULL,
        issue_id TEXT NOT NULL REFERENCES issue(id) ON DELETE CASCADE,
        added_at INTEGER NOT NULL,
        personal_tags TEXT,
        UNIQUE(issue_id)
      )
    ''');
    await customStatement('''
      CREATE TABLE user_series_state (
        series_id TEXT PRIMARY KEY NOT NULL REFERENCES series(id) ON DELETE CASCADE,
        reading_status TEXT NOT NULL DEFAULT 'planned',
        started_at INTEGER,
        completed_at INTEGER,
        rating REAL,
        notes TEXT,
        updated_at INTEGER NOT NULL,
        CHECK(rating IS NULL OR (rating >= 0 AND rating <= 10))
      )
    ''');
    await customStatement('''
      CREATE TABLE user_issue_state (
        issue_id TEXT PRIMARY KEY NOT NULL REFERENCES issue(id) ON DELETE CASCADE,
        read_status TEXT NOT NULL DEFAULT 'unread',
        current_page INTEGER NOT NULL DEFAULT 0,
        progress REAL NOT NULL DEFAULT 0,
        read_at INTEGER,
        rating REAL,
        notes TEXT,
        ownership_status TEXT NOT NULL DEFAULT 'not_owned',
        owned_format TEXT,
        condition TEXT,
        grade TEXT,
        purchase_price_minor INTEGER,
        purchase_currency TEXT,
        purchase_store TEXT,
        purchase_date TEXT,
        updated_at INTEGER NOT NULL,
        CHECK(progress >= 0 AND progress <= 1),
        CHECK(rating IS NULL OR (rating >= 0 AND rating <= 10))
      )
    ''');
    await customStatement('''
      CREATE TABLE read_session (
        id TEXT PRIMARY KEY NOT NULL,
        issue_id TEXT NOT NULL REFERENCES issue(id) ON DELETE CASCADE,
        started_at INTEGER NOT NULL,
        ended_at INTEGER,
        start_page INTEGER NOT NULL DEFAULT 0,
        end_page INTEGER,
        duration_seconds INTEGER
      )
    ''');
  }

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
  }

  Future<void> renameCategory(String id, String name) async {
    final normalized = name.trim();
    if (normalized.isEmpty) {
      throw ArgumentError('Category name cannot be empty.');
    }
    await customUpdate(
      'UPDATE library_categories SET name = ? WHERE id = ?',
      variables: [Variable.withString(normalized), Variable.withString(id)],
    );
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

  Future<void> updateMetadataOverrides({
    required String comicId,
    required String? title,
    required String? series,
    required String? issueNumber,
    required String? volume,
    required String? publisher,
    required String? summary,
    required String? year,
  }) async {
    await customUpdate(
      '''
        UPDATE local_comics SET
          title_override = ?, series_override = ?, issue_number_override = ?,
          volume_override = ?, publisher_override = ?, summary_override = ?,
          year_override = ?
        WHERE id = ?
      ''',
      variables: [
        Variable<String>(title?.trim().isEmpty == true ? null : title?.trim()),
        Variable<String>(
          series?.trim().isEmpty == true ? null : series?.trim(),
        ),
        Variable<String>(
          issueNumber?.trim().isEmpty == true ? null : issueNumber?.trim(),
        ),
        Variable<String>(
          volume?.trim().isEmpty == true ? null : volume?.trim(),
        ),
        Variable<String>(
          publisher?.trim().isEmpty == true ? null : publisher?.trim(),
        ),
        Variable<String>(
          summary?.trim().isEmpty == true ? null : summary?.trim(),
        ),
        Variable<String>(year?.trim().isEmpty == true ? null : year?.trim()),
        Variable.withString(comicId),
      ],
    );
  }

  Future<List<String>> removeComicsFromLibrary(List<String> comicIds) async {
    if (comicIds.isEmpty) {
      return const [];
    }
    final placeholders = List.filled(comicIds.length, '?').join(', ');
    return transaction(() async {
      final rows = await customSelect(
        'SELECT cover_path FROM local_comics WHERE id IN ($placeholders)',
        variables: comicIds.map((id) => Variable.withString(id)).toList(),
      ).get();
      await customStatement(
        'DELETE FROM local_comics WHERE id IN ($placeholders)',
        comicIds,
      );
      return rows.map((row) => row.data['cover_path'] as String).toList();
    });
  }

  Future<void> saveLibraryPreference(String key, String value) async {
    await customInsert(
      '''
        INSERT INTO library_preferences (preference_key, preference_value)
        VALUES (?, ?)
        ON CONFLICT(preference_key) DO UPDATE SET preference_value = excluded.preference_value
      ''',
      variables: [Variable.withString(key), Variable.withString(value)],
    );
  }

  Future<String?> getLibraryPreference(String key) async {
    final rows = await customSelect(
      'SELECT preference_value FROM library_preferences WHERE preference_key = ?',
      variables: [Variable.withString(key)],
    ).get();
    return rows.isEmpty ? null : rows.single.data['preference_value'] as String;
  }

  Future<bool> containsSourceUri(String uri) async {
    final rows = await customSelect(
      'SELECT 1 AS found FROM local_comics WHERE source_uri = ? LIMIT 1',
      variables: [Variable.withString(uri)],
    ).get();
    return rows.isNotEmpty;
  }

  Future<bool> containsHash(String hash) async {
    final rows = await customSelect(
      'SELECT 1 AS found FROM local_comics WHERE sha256 = ? LIMIT 1',
      variables: [Variable.withString(hash)],
    ).get();
    return rows.isNotEmpty;
  }

  Future<void> insertImportedComic(ComicImportCandidate candidate) async {
    await transaction(() async {
      final metadata = candidate.metadata;
      await customInsert(
        '''
          INSERT INTO local_comics (
            id, source_uri, file_name, file_size, imported_at, page_count,
            cover_path, sha256, series, title, issue_number, volume,
            publisher, summary, year, comicinfo_xml, metadata_warning
          ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ''',
        variables: [
          Variable.withString(candidate.id),
          Variable.withString(candidate.sourceUri),
          Variable.withString(candidate.fileName),
          Variable.withInt(candidate.fileSize),
          Variable.withInt(candidate.importedAt.millisecondsSinceEpoch),
          Variable.withInt(candidate.pages.length),
          Variable.withString(candidate.coverPath),
          Variable.withString(candidate.sha256),
          Variable<String>(metadata?.series),
          Variable<String>(metadata?.title),
          Variable<String>(metadata?.issueNumber),
          Variable<String>(metadata?.volume),
          Variable<String>(metadata?.publisher),
          Variable<String>(metadata?.summary),
          Variable<String>(metadata?.year),
          Variable<String>(metadata?.rawXml),
          Variable<String>(candidate.warning),
        ],
      );

      for (final page in candidate.pages) {
        await customInsert(
          '''
            INSERT INTO comic_pages (
              id, comic_id, page_index, archive_path, uncompressed_size,
              compressed_size, crc32, role, double_page
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
          ''',
          variables: [
            Variable.withString(page.stableKey),
            Variable.withString(candidate.id),
            Variable.withInt(page.index),
            Variable.withString(page.archivePath),
            Variable.withInt(page.uncompressedSize),
            Variable.withInt(page.compressedSize),
            Variable.withInt(page.crc32),
            Variable<String>(page.role),
            Variable.withInt(page.doublePage ? 1 : 0),
          ],
        );
      }
    });
  }

  Future<List<ComicPageIndexEntry>> getComicPages(String comicId) async {
    final rows = await customSelect(
      'SELECT * FROM comic_pages WHERE comic_id = ? ORDER BY page_index ASC',
      variables: [Variable.withString(comicId)],
    ).get();
    return rows
        .map(
          (row) => ComicPageIndexEntry(
            index: row.data['page_index'] as int,
            archivePath: row.data['archive_path'] as String,
            uncompressedSize: row.data['uncompressed_size'] as int,
            compressedSize: row.data['compressed_size'] as int,
            crc32: row.data['crc32'] as int,
            stableKey: row.data['id'] as String,
            role: row.data['role'] as String?,
            doublePage: (row.data['double_page'] as int) == 1,
          ),
        )
        .toList(growable: false);
  }

  Future<ReaderProgress> getReaderProgress(String comicId) async {
    final rows = await customSelect(
      'SELECT current_page_index, updated_at FROM comic_reader_progress WHERE comic_id = ? LIMIT 1',
      variables: [Variable.withString(comicId)],
    ).get();
    if (rows.isEmpty) {
      return ReaderProgress(
        comicId: comicId,
        currentPageIndex: 0,
        updatedAt: DateTime.fromMillisecondsSinceEpoch(0),
      );
    }
    return ReaderProgress(
      comicId: comicId,
      currentPageIndex: rows.single.data['current_page_index'] as int,
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        rows.single.data['updated_at'] as int,
      ),
    );
  }

  Future<void> saveReaderProgress({
    required String comicId,
    required int currentPageIndex,
    required int pageCount,
  }) async {
    final safeIndex = pageCount <= 0
        ? 0
        : currentPageIndex.clamp(0, pageCount - 1).toInt();
    await customInsert(
      '''
        INSERT INTO comic_reader_progress (comic_id, current_page_index, updated_at)
        VALUES (?, ?, ?)
        ON CONFLICT(comic_id) DO UPDATE SET
          current_page_index = excluded.current_page_index,
          updated_at = excluded.updated_at
      ''',
      variables: [
        Variable.withString(comicId),
        Variable.withInt(safeIndex),
        Variable.withInt(DateTime.now().millisecondsSinceEpoch),
      ],
    );
  }

  Future<List<ReaderBookmark>> getReaderBookmarks(String comicId) async {
    final rows = await customSelect(
      'SELECT id, comic_id, page_index, label, created_at FROM comic_reader_bookmarks WHERE comic_id = ? ORDER BY page_index ASC',
      variables: [Variable.withString(comicId)],
    ).get();
    return rows
        .map(
          (row) => ReaderBookmark(
            id: row.data['id'] as String,
            comicId: row.data['comic_id'] as String,
            pageIndex: row.data['page_index'] as int,
            label: row.data['label'] as String,
            createdAt: DateTime.fromMillisecondsSinceEpoch(
              row.data['created_at'] as int,
            ),
          ),
        )
        .toList(growable: false);
  }

  Future<void> addReaderBookmark({
    required String id,
    required String comicId,
    required int pageIndex,
    required String label,
  }) async {
    await customInsert(
      '''
        INSERT INTO comic_reader_bookmarks (id, comic_id, page_index, label, created_at)
        VALUES (?, ?, ?, ?, ?)
        ON CONFLICT(comic_id, page_index) DO UPDATE SET label = excluded.label
      ''',
      variables: [
        Variable.withString(id),
        Variable.withString(comicId),
        Variable.withInt(pageIndex),
        Variable.withString(
          label.trim().isEmpty ? 'Page ${pageIndex + 1}' : label.trim(),
        ),
        Variable.withInt(DateTime.now().millisecondsSinceEpoch),
      ],
    );
  }

  Future<void> deleteReaderBookmark(String id) async {
    await customStatement('DELETE FROM comic_reader_bookmarks WHERE id = ?', [
      id,
    ]);
  }

  Future<void> updateComicSourceUri(String comicId, String sourceUri) async {
    await customUpdate(
      'UPDATE local_comics SET source_uri = ? WHERE id = ?',
      variables: [Variable.withString(sourceUri), Variable.withString(comicId)],
    );
  }

  Future<int> countComics() async {
    final row = await customSelect('SELECT COUNT(*) AS total FROM local_comics')
        .getSingle();
    return row.data['total'] as int;
  }
}
