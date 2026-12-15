import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';

import '../domain/comic_import_candidate.dart';
import '../../catalogue/domain/catalogue_models.dart';
import '../../catalogue/domain/issue_number_sort.dart';
import '../../catalogue/domain/issue_matcher.dart';
import '../../catalogue/domain/event_models.dart';
import '../../catalogue/domain/reading_order_models.dart';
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
  int get schemaVersion => 11;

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
      await _createMetadataCandidateTable();
      await _createEventTables();
      await _createComicEventProgressTable();
      await _createStoryArcProgressTable();
      await _createReadingOrderTables();
      await _createReadingOrderProgressTable();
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
      if (from < 6) {
        await _createMetadataCandidateTable();
      }
      if (from < 7) {
        await _createEventTables();
      }
      if (from < 8) {
        await _createReadingOrderTables();
      }
      if (from < 9) {
        await _createReadingOrderProgressTable();
      }
      if (from < 10) {
        await _createComicEventProgressTable();
      }
      if (from < 11) {
        await _createStoryArcProgressTable();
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
    await customStatement('CREATE INDEX issue_barcode ON issue(barcode)');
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
        ownership_status TEXT NOT NULL DEFAULT 'notOwned',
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

  Future<void> _createMetadataCandidateTable() async {
    await customStatement('''
      CREATE TABLE metadata_field_candidate (
        id TEXT PRIMARY KEY NOT NULL,
        entity_type TEXT NOT NULL,
        entity_id TEXT NOT NULL,
        field_name TEXT NOT NULL,
        provider TEXT NOT NULL,
        candidate_value TEXT NOT NULL,
        retrieved_at INTEGER NOT NULL,
        license_id TEXT,
        source_url TEXT,
        confidence REAL,
        status TEXT NOT NULL DEFAULT 'pending',
        resolved_at INTEGER,
        UNIQUE(entity_type, entity_id, field_name, provider, candidate_value)
      )
    ''');
    await customStatement(
      'CREATE INDEX metadata_candidate_pending ON metadata_field_candidate(status, entity_type, entity_id, field_name)',
    );
  }

  Future<void> _createEventTables() async {
    await customStatement('''
      CREATE TABLE story_arc (
        id TEXT PRIMARY KEY NOT NULL,
        title TEXT NOT NULL,
        description TEXT,
        start_year INTEGER,
        end_year INTEGER,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    await customStatement(
      'CREATE INDEX story_arc_title ON story_arc(title COLLATE NOCASE)',
    );
    await customStatement('''
      CREATE TABLE comic_event (
        id TEXT PRIMARY KEY NOT NULL,
        title TEXT NOT NULL,
        description TEXT,
        start_year INTEGER,
        end_year INTEGER,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    await customStatement(
      'CREATE INDEX comic_event_title ON comic_event(title COLLATE NOCASE)',
    );
    await customStatement('''
      CREATE TABLE story_arc_issue (
        arc_id TEXT NOT NULL REFERENCES story_arc(id) ON DELETE CASCADE,
        issue_id TEXT NOT NULL REFERENCES issue(id) ON DELETE CASCADE,
        position INTEGER NOT NULL DEFAULT 0 CHECK(position >= 0),
        notes TEXT,
        PRIMARY KEY(arc_id, issue_id)
      )
    ''');
    await customStatement(
      'CREATE INDEX story_arc_issue_order ON story_arc_issue(arc_id, position, issue_id)',
    );
    await customStatement('''
      CREATE TABLE comic_event_issue (
        event_id TEXT NOT NULL REFERENCES comic_event(id) ON DELETE CASCADE,
        issue_id TEXT NOT NULL REFERENCES issue(id) ON DELETE CASCADE,
        position INTEGER NOT NULL DEFAULT 0 CHECK(position >= 0),
        role TEXT NOT NULL CHECK(role IN (
          'main', 'tieIn', 'prologue', 'epilogue', 'recap', 'optional', 'alternatePath'
        )),
        notes TEXT,
        PRIMARY KEY(event_id, issue_id)
      )
    ''');
    await customStatement(
      'CREATE INDEX comic_event_issue_order ON comic_event_issue(event_id, position, issue_id)',
    );
  }

  Future<void> _createComicEventProgressTable() async {
    await customStatement('''
      CREATE TABLE comic_event_issue_progress (
        event_id TEXT NOT NULL,
        issue_id TEXT NOT NULL,
        completed_at INTEGER NOT NULL,
        PRIMARY KEY(event_id, issue_id),
        FOREIGN KEY(event_id, issue_id)
          REFERENCES comic_event_issue(event_id, issue_id) ON DELETE CASCADE
      )
    ''');
  }

  Future<void> _createStoryArcProgressTable() async {
    await customStatement('''
      CREATE TABLE story_arc_issue_progress (
        arc_id TEXT NOT NULL,
        issue_id TEXT NOT NULL,
        completed_at INTEGER NOT NULL,
        PRIMARY KEY(arc_id, issue_id),
        FOREIGN KEY(arc_id, issue_id)
          REFERENCES story_arc_issue(arc_id, issue_id) ON DELETE CASCADE
      )
    ''');
  }

  Future<void> insertStoryArc(StoryArc arc) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await customInsert(
      '''INSERT INTO story_arc (
        id, title, description, start_year, end_year, created_at, updated_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?)''',
      variables: [
        Variable.withString(arc.id),
        Variable.withString(arc.title.trim()),
        Variable<String>(arc.description),
        Variable<int>(arc.startYear),
        Variable<int>(arc.endYear),
        Variable.withInt(now),
        Variable.withInt(now),
      ],
    );
  }

  Future<void> setStoryArcIssueCompleted({
    required String arcId,
    required String issueId,
    required bool completed,
  }) async {
    final membership = await customSelect(
      '''SELECT 1 FROM story_arc_issue
      WHERE arc_id = ? AND issue_id = ?''',
      variables: [Variable.withString(arcId), Variable.withString(issueId)],
    ).get();
    if (membership.isEmpty) {
      throw ArgumentError.value(
        issueId,
        'issueId',
        'Issue is not part of this story arc.',
      );
    }

    if (completed) {
      await customInsert(
        '''INSERT INTO story_arc_issue_progress (arc_id, issue_id, completed_at)
        VALUES (?, ?, ?)
        ON CONFLICT(arc_id, issue_id) DO UPDATE SET
          completed_at = excluded.completed_at''',
        variables: [
          Variable.withString(arcId),
          Variable.withString(issueId),
          Variable.withInt(DateTime.now().millisecondsSinceEpoch),
        ],
      );
    } else {
      await customStatement(
        'DELETE FROM story_arc_issue_progress WHERE arc_id = ? AND issue_id = ?',
        [arcId, issueId],
      );
    }
  }

  Future<Set<String>> getCompletedStoryArcIssueIds(String arcId) async {
    final rows = await customSelect(
      '''SELECT issue_id FROM story_arc_issue_progress
      WHERE arc_id = ? ORDER BY completed_at, issue_id''',
      variables: [Variable.withString(arcId)],
    ).get();
    return rows.map((row) => row.data['issue_id'] as String).toSet();
  }

  Future<List<StoryArcIssueDisplay>> getStoryArcIssueDisplays(
    String arcId,
  ) async {
    final rows = await customSelect(
      '''SELECT sai.arc_id, sai.issue_id, sai.position, sai.notes,
        i.display_number, i.title AS issue_title, s.title AS series_title,
        coalesce(uis.read_status, 'unread') AS read_status,
        coalesce(uis.ownership_status, 'notOwned') AS ownership_status,
        CASE WHEN progress.issue_id IS NULL THEN 0 ELSE 1 END AS arc_completed
      FROM story_arc_issue sai
      INNER JOIN issue i ON i.id = sai.issue_id
      INNER JOIN series s ON s.id = i.series_id
      LEFT JOIN user_issue_state uis ON uis.issue_id = sai.issue_id
      LEFT JOIN story_arc_issue_progress progress
        ON progress.arc_id = sai.arc_id AND progress.issue_id = sai.issue_id
      WHERE sai.arc_id = ?
      ORDER BY sai.position, sai.issue_id''',
      variables: [Variable.withString(arcId)],
    ).get();

    return rows
        .map((row) {
          final data = row.data;
          return StoryArcIssueDisplay(
            arcId: data['arc_id'] as String,
            issueId: data['issue_id'] as String,
            position: data['position'] as int,
            notes: data['notes'] as String?,
            displayNumber: data['display_number'] as String,
            issueTitle: data['issue_title'] as String?,
            seriesTitle: data['series_title'] as String,
            readStatus: data['read_status'] as String,
            ownershipStatus: data['ownership_status'] as String,
            isCompleted: (data['arc_completed'] as int) == 1,
          );
        })
        .toList(growable: false);
  }

  Future<List<StoryArc>> searchStoryArcs(String query) async {
    final normalized = query.trim();
    final rows = await customSelect(
      '''SELECT id, title, description, start_year, end_year
      FROM story_arc
      WHERE ? = '' OR instr(lower(title), lower(?)) > 0
      ORDER BY coalesce(start_year, 999999), title COLLATE NOCASE''',
      variables: [
        Variable.withString(normalized),
        Variable.withString(normalized),
      ],
    ).get();
    return rows
        .map(
          (row) => StoryArc(
            id: row.data['id'] as String,
            title: row.data['title'] as String,
            description: row.data['description'] as String?,
            startYear: row.data['start_year'] as int?,
            endYear: row.data['end_year'] as int?,
          ),
        )
        .toList(growable: false);
  }

  Future<void> insertComicEvent(ComicEvent event) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await customInsert(
      '''INSERT INTO comic_event (
        id, title, description, start_year, end_year, created_at, updated_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?)''',
      variables: [
        Variable.withString(event.id),
        Variable.withString(event.title.trim()),
        Variable<String>(event.description),
        Variable<int>(event.startYear),
        Variable<int>(event.endYear),
        Variable.withInt(now),
        Variable.withInt(now),
      ],
    );
  }

  Future<void> addIssueToStoryArc({
    required String arcId,
    required String issueId,
    int position = 0,
    String? notes,
  }) async {
    if (position < 0) {
      throw ArgumentError.value(position, 'position', 'Must not be negative.');
    }
    await customInsert(
      '''INSERT INTO story_arc_issue (arc_id, issue_id, position, notes)
      VALUES (?, ?, ?, ?)''',
      variables: [
        Variable.withString(arcId),
        Variable.withString(issueId),
        Variable.withInt(position),
        Variable<String>(notes),
      ],
    );
  }

  Future<void> addIssueToComicEvent({
    required String eventId,
    required String issueId,
    int position = 0,
    EventIssueRole role = EventIssueRole.main,
    String? notes,
  }) async {
    if (position < 0) {
      throw ArgumentError.value(position, 'position', 'Must not be negative.');
    }
    await customInsert(
      '''INSERT INTO comic_event_issue (
        event_id, issue_id, position, role, notes
      ) VALUES (?, ?, ?, ?, ?)''',
      variables: [
        Variable.withString(eventId),
        Variable.withString(issueId),
        Variable.withInt(position),
        Variable.withString(role.name),
        Variable<String>(notes),
      ],
    );
  }

  Future<List<StoryArcIssue>> getIssuesForStoryArc(String arcId) async {
    final rows = await customSelect(
      '''SELECT arc_id, issue_id, position, notes
      FROM story_arc_issue WHERE arc_id = ?
      ORDER BY position, issue_id''',
      variables: [Variable.withString(arcId)],
    ).get();
    return rows
        .map(
          (row) => StoryArcIssue(
            arcId: row.data['arc_id'] as String,
            issueId: row.data['issue_id'] as String,
            position: row.data['position'] as int,
            notes: row.data['notes'] as String?,
          ),
        )
        .toList(growable: false);
  }

  Future<List<ComicEventIssue>> getIssuesForComicEvent(String eventId) async {
    final rows = await customSelect(
      '''SELECT event_id, issue_id, position, role, notes
      FROM comic_event_issue WHERE event_id = ?
      ORDER BY position, issue_id''',
      variables: [Variable.withString(eventId)],
    ).get();
    return rows
        .map(
          (row) => ComicEventIssue(
            eventId: row.data['event_id'] as String,
            issueId: row.data['issue_id'] as String,
            position: row.data['position'] as int,
            role: EventIssueRole.values.byName(row.data['role'] as String),
            notes: row.data['notes'] as String?,
          ),
        )
        .toList(growable: false);
  }

  Future<void> setComicEventIssueCompleted({
    required String eventId,
    required String issueId,
    required bool completed,
  }) async {
    final membership = await customSelect(
      '''SELECT 1 FROM comic_event_issue
      WHERE event_id = ? AND issue_id = ?''',
      variables: [Variable.withString(eventId), Variable.withString(issueId)],
    ).get();
    if (membership.isEmpty) {
      throw ArgumentError.value(
        issueId,
        'issueId',
        'Issue is not part of this event.',
      );
    }

    if (completed) {
      await customInsert(
        '''INSERT INTO comic_event_issue_progress (event_id, issue_id, completed_at)
        VALUES (?, ?, ?)
        ON CONFLICT(event_id, issue_id) DO UPDATE SET
          completed_at = excluded.completed_at''',
        variables: [
          Variable.withString(eventId),
          Variable.withString(issueId),
          Variable.withInt(DateTime.now().millisecondsSinceEpoch),
        ],
      );
    } else {
      await customStatement(
        'DELETE FROM comic_event_issue_progress WHERE event_id = ? AND issue_id = ?',
        [eventId, issueId],
      );
    }
  }

  Future<Set<String>> getCompletedComicEventIssueIds(String eventId) async {
    final rows = await customSelect(
      '''SELECT issue_id FROM comic_event_issue_progress
      WHERE event_id = ? ORDER BY completed_at, issue_id''',
      variables: [Variable.withString(eventId)],
    ).get();
    return rows.map((row) => row.data['issue_id'] as String).toSet();
  }

  Future<List<ComicEventIssueDisplay>> getComicEventIssueDisplays(
    String eventId,
  ) async {
    final rows = await customSelect(
      '''SELECT cei.event_id, cei.issue_id, cei.position, cei.role, cei.notes,
        i.display_number, i.title AS issue_title, s.title AS series_title,
        coalesce(uis.read_status, 'unread') AS read_status,
        coalesce(uis.ownership_status, 'notOwned') AS ownership_status,
        CASE WHEN progress.issue_id IS NULL THEN 0 ELSE 1 END AS event_completed
      FROM comic_event_issue cei
      INNER JOIN issue i ON i.id = cei.issue_id
      INNER JOIN series s ON s.id = i.series_id
      LEFT JOIN user_issue_state uis ON uis.issue_id = cei.issue_id
      LEFT JOIN comic_event_issue_progress progress
        ON progress.event_id = cei.event_id AND progress.issue_id = cei.issue_id
      WHERE cei.event_id = ?
      ORDER BY cei.position, cei.issue_id''',
      variables: [Variable.withString(eventId)],
    ).get();

    return rows
        .map((row) {
          final data = row.data;
          return ComicEventIssueDisplay(
            eventId: data['event_id'] as String,
            issueId: data['issue_id'] as String,
            position: data['position'] as int,
            role: EventIssueRole.values.byName(data['role'] as String),
            notes: data['notes'] as String?,
            displayNumber: data['display_number'] as String,
            issueTitle: data['issue_title'] as String?,
            seriesTitle: data['series_title'] as String,
            readStatus: data['read_status'] as String,
            ownershipStatus: data['ownership_status'] as String,
            isCompleted: (data['event_completed'] as int) == 1,
          );
        })
        .toList(growable: false);
  }

  Future<List<ComicEvent>> searchComicEvents(String query) async {
    final normalized = query.trim();
    final rows = await customSelect(
      '''SELECT id, title, description, start_year, end_year
      FROM comic_event
      WHERE ? = '' OR instr(lower(title), lower(?)) > 0
      ORDER BY coalesce(start_year, 999999), title COLLATE NOCASE''',
      variables: [
        Variable.withString(normalized),
        Variable.withString(normalized),
      ],
    ).get();
    return rows
        .map(
          (row) => ComicEvent(
            id: row.data['id'] as String,
            title: row.data['title'] as String,
            description: row.data['description'] as String?,
            startYear: row.data['start_year'] as int?,
            endYear: row.data['end_year'] as int?,
          ),
        )
        .toList(growable: false);
  }

  Future<void> _createReadingOrderTables() async {
    await customStatement('''
      CREATE TABLE reading_order (
        id TEXT PRIMARY KEY NOT NULL,
        title TEXT NOT NULL,
        description TEXT,
        source_name TEXT NOT NULL DEFAULT 'Manual',
        source_version TEXT,
        attribution TEXT,
        source_url TEXT,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    await customStatement(
      'CREATE INDEX reading_order_title ON reading_order(title COLLATE NOCASE)',
    );
    await customStatement('''
      CREATE TABLE reading_order_entry (
        id TEXT PRIMARY KEY NOT NULL,
        reading_order_id TEXT NOT NULL REFERENCES reading_order(id) ON DELETE CASCADE,
        issue_id TEXT REFERENCES issue(id) ON DELETE SET NULL,
        position INTEGER NOT NULL CHECK(position >= 0),
        role TEXT NOT NULL CHECK(role IN (
          'main', 'tieIn', 'prologue', 'epilogue', 'recap', 'optional', 'alternatePath'
        )),
        display_label TEXT NOT NULL,
        notes TEXT,
        UNIQUE(reading_order_id, position)
      )
    ''');
    await customStatement(
      'CREATE INDEX reading_order_entry_order ON reading_order_entry(reading_order_id, position)',
    );
    await customStatement(
      'CREATE INDEX reading_order_entry_issue ON reading_order_entry(issue_id)',
    );
  }

  Future<void> _createReadingOrderProgressTable() async {
    await customStatement('''
      CREATE TABLE reading_order_entry_progress (
        reading_order_entry_id TEXT PRIMARY KEY NOT NULL
          REFERENCES reading_order_entry(id) ON DELETE CASCADE,
        completed_at INTEGER NOT NULL
      )
    ''');
  }

  Future<void> setReadingOrderEntryCompleted({
    required String readingOrderId,
    required String entryId,
    required bool completed,
  }) async {
    final rows = await customSelect(
      '''SELECT issue_id FROM reading_order_entry
      WHERE id = ? AND reading_order_id = ?''',
      variables: [
        Variable.withString(entryId),
        Variable.withString(readingOrderId),
      ],
    ).get();

    if (rows.isEmpty) {
      throw ArgumentError.value(
        entryId,
        'entryId',
        'Entry does not belong to this reading order.',
      );
    }
    if (completed && rows.single.data['issue_id'] == null) {
      throw ArgumentError.value(
        entryId,
        'entryId',
        'An unmatched entry cannot be completed as read.',
      );
    }

    if (completed) {
      await customInsert(
        '''INSERT INTO reading_order_entry_progress (
          reading_order_entry_id, completed_at
        ) VALUES (?, ?)
        ON CONFLICT(reading_order_entry_id) DO UPDATE SET
          completed_at = excluded.completed_at''',
        variables: [
          Variable.withString(entryId),
          Variable.withInt(DateTime.now().millisecondsSinceEpoch),
        ],
      );
    } else {
      await customStatement(
        'DELETE FROM reading_order_entry_progress WHERE reading_order_entry_id = ?',
        [entryId],
      );
    }
  }

  Future<List<ReadingOrderEntryProgress>> getReadingOrderProgress(
    String readingOrderId,
  ) async {
    final rows = await customSelect(
      '''SELECT p.reading_order_entry_id, p.completed_at
      FROM reading_order_entry_progress p
      INNER JOIN reading_order_entry e
        ON e.id = p.reading_order_entry_id
      WHERE e.reading_order_id = ?
      ORDER BY e.position, e.id''',
      variables: [Variable.withString(readingOrderId)],
    ).get();

    return rows
        .map(
          (row) => ReadingOrderEntryProgress(
            entryId: row.data['reading_order_entry_id'] as String,
            completedAt: DateTime.fromMillisecondsSinceEpoch(
              row.data['completed_at'] as int,
            ),
          ),
        )
        .toList(growable: false);
  }

  Future<ReadingOrderEntry?> getNextReadingOrderEntry(
    String readingOrderId, {
    String? afterEntryId,
    bool includeOptional = true,
  }) async {
    var afterPosition = -1;
    if (afterEntryId != null) {
      final current = await customSelect(
        '''SELECT position FROM reading_order_entry
        WHERE id = ? AND reading_order_id = ?''',
        variables: [
          Variable.withString(afterEntryId),
          Variable.withString(readingOrderId),
        ],
      ).get();
      if (current.isEmpty) return null;
      afterPosition = current.single.data['position'] as int;
    }

    final rows = await customSelect(
      '''SELECT e.id, e.reading_order_id, e.issue_id, e.position,
        e.role, e.display_label, e.notes
      FROM reading_order_entry e
      LEFT JOIN reading_order_entry_progress p
        ON p.reading_order_entry_id = e.id
      WHERE e.reading_order_id = ?
        AND e.position > ?
        AND e.issue_id IS NOT NULL
        AND p.reading_order_entry_id IS NULL
        AND (? = 1 OR e.role NOT IN ('optional', 'alternatePath'))
      ORDER BY e.position, e.id
      LIMIT 1''',
      variables: [
        Variable.withString(readingOrderId),
        Variable.withInt(afterPosition),
        Variable.withInt(includeOptional ? 1 : 0),
      ],
    ).get();

    if (rows.isEmpty) return null;
    final row = rows.single.data;
    return ReadingOrderEntry(
      id: row['id'] as String,
      readingOrderId: row['reading_order_id'] as String,
      issueId: row['issue_id'] as String?,
      position: row['position'] as int,
      role: EventIssueRole.values.byName(row['role'] as String),
      displayLabel: row['display_label'] as String,
      notes: row['notes'] as String?,
    );
  }

  Future<void> insertReadingOrder(ReadingOrder order) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final title = order.title.trim();
    if (title.isEmpty) {
      throw ArgumentError.value(order.title, 'title', 'Must not be empty.');
    }
    await customInsert(
      '''INSERT INTO reading_order (
        id, title, description, source_name, source_version, attribution,
        source_url, created_at, updated_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)''',
      variables: [
        Variable.withString(order.id),
        Variable.withString(title),
        Variable<String>(order.description),
        Variable.withString(
          order.sourceName.trim().isEmpty ? 'Manual' : order.sourceName.trim(),
        ),
        Variable<String>(order.sourceVersion),
        Variable<String>(order.attribution),
        Variable<String>(order.sourceUrl),
        Variable.withInt(now),
        Variable.withInt(now),
      ],
    );
  }

  Future<void> addReadingOrderEntry(ReadingOrderEntry entry) async {
    if (entry.position < 0) {
      throw ArgumentError.value(
        entry.position,
        'position',
        'Must not be negative.',
      );
    }
    final label = entry.displayLabel.trim();
    if (label.isEmpty) {
      throw ArgumentError.value(
        entry.displayLabel,
        'displayLabel',
        'Must not be empty.',
      );
    }
    await customInsert(
      '''INSERT INTO reading_order_entry (
        id, reading_order_id, issue_id, position, role, display_label, notes
      ) VALUES (?, ?, ?, ?, ?, ?, ?)''',
      variables: [
        Variable.withString(entry.id),
        Variable.withString(entry.readingOrderId),
        Variable<String>(entry.issueId),
        Variable.withInt(entry.position),
        Variable.withString(entry.role.name),
        Variable.withString(label),
        Variable<String>(entry.notes),
      ],
    );
  }

  Future<void> reorderReadingOrderEntries({
    required String readingOrderId,
    required List<String> orderedEntryIds,
  }) async {
    await transaction(() async {
      final rows = await customSelect(
        '''SELECT id, position FROM reading_order_entry
        WHERE reading_order_id = ? ORDER BY position, id''',
        variables: [Variable.withString(readingOrderId)],
      ).get();
      final existingIds = rows.map((row) => row.data['id'] as String).toSet();
      final requestedIds = orderedEntryIds.toSet();
      if (orderedEntryIds.length != rows.length ||
          requestedIds.length != orderedEntryIds.length ||
          !requestedIds.containsAll(existingIds) ||
          !existingIds.containsAll(requestedIds)) {
        throw ArgumentError.value(
          orderedEntryIds,
          'orderedEntryIds',
          'Must contain every entry in this reading order exactly once.',
        );
      }
      if (orderedEntryIds.isEmpty) return;

      var maxPosition = 0;
      for (final row in rows) {
        final position = row.data['position'] as int;
        if (position > maxPosition) maxPosition = position;
      }
      final offset = maxPosition + rows.length + 1;

      // Move every row out of the target range before assigning dense positions.
      // This avoids collisions with UNIQUE(reading_order_id, position).
      await customStatement(
        'UPDATE reading_order_entry SET position = position + ? '
        'WHERE reading_order_id = ?',
        [offset, readingOrderId],
      );
      for (var index = 0; index < orderedEntryIds.length; index++) {
        await customStatement(
          'UPDATE reading_order_entry SET position = ? '
          'WHERE id = ? AND reading_order_id = ?',
          [index, orderedEntryIds[index], readingOrderId],
        );
      }
      await customStatement(
        'UPDATE reading_order SET updated_at = ? WHERE id = ?',
        [DateTime.now().millisecondsSinceEpoch, readingOrderId],
      );
    });
  }

  Future<ReadingOrder?> getReadingOrder(String id) async {
    final rows = await customSelect(
      '''SELECT id, title, description, source_name, source_version,
        attribution, source_url, updated_at
      FROM reading_order WHERE id = ?''',
      variables: [Variable.withString(id)],
    ).get();
    if (rows.isEmpty) return null;
    final row = rows.single.data;
    return ReadingOrder(
      id: row['id'] as String,
      title: row['title'] as String,
      description: row['description'] as String?,
      sourceName: row['source_name'] as String,
      sourceVersion: row['source_version'] as String?,
      attribution: row['attribution'] as String?,
      sourceUrl: row['source_url'] as String?,
      updatedAt: DateTime.fromMillisecondsSinceEpoch(row['updated_at'] as int),
    );
  }

  Future<List<ReadingOrderEntry>> getReadingOrderEntries(
    String readingOrderId,
  ) async {
    final rows = await customSelect(
      '''SELECT id, reading_order_id, issue_id, position, role, display_label, notes
      FROM reading_order_entry WHERE reading_order_id = ?
      ORDER BY position, id''',
      variables: [Variable.withString(readingOrderId)],
    ).get();
    return rows
        .map(
          (row) => ReadingOrderEntry(
            id: row.data['id'] as String,
            readingOrderId: row.data['reading_order_id'] as String,
            issueId: row.data['issue_id'] as String?,
            position: row.data['position'] as int,
            role: EventIssueRole.values.byName(row.data['role'] as String),
            displayLabel: row.data['display_label'] as String,
            notes: row.data['notes'] as String?,
          ),
        )
        .toList(growable: false);
  }

  Future<List<ReadingOrder>> searchReadingOrders(String query) async {
    final normalized = query.trim();
    final rows = await customSelect(
      '''SELECT id, title, description, source_name, source_version,
        attribution, source_url, updated_at
      FROM reading_order
      WHERE ? = '' OR instr(lower(title), lower(?)) > 0
      ORDER BY title COLLATE NOCASE, id''',
      variables: [
        Variable.withString(normalized),
        Variable.withString(normalized),
      ],
    ).get();
    return rows
        .map(
          (row) => ReadingOrder(
            id: row.data['id'] as String,
            title: row.data['title'] as String,
            description: row.data['description'] as String?,
            sourceName: row.data['source_name'] as String,
            sourceVersion: row.data['source_version'] as String?,
            attribution: row.data['attribution'] as String?,
            sourceUrl: row.data['source_url'] as String?,
            updatedAt: DateTime.fromMillisecondsSinceEpoch(
              row.data['updated_at'] as int,
            ),
          ),
        )
        .toList(growable: false);
  }

  Future<void> insertPublisher(Publisher publisher) async {
    await customInsert(
      'INSERT INTO publisher (id, name, slug, country, website, created_at) VALUES (?, ?, ?, ?, ?, ?)',
      variables: [
        Variable.withString(publisher.id),
        Variable.withString(publisher.name.trim()),
        Variable.withString(publisher.slug.trim()),
        Variable<String>(publisher.country),
        Variable<String>(publisher.website),
        Variable.withInt(DateTime.now().millisecondsSinceEpoch),
      ],
    );
  }

  Future<void> insertImprint(Imprint imprint) async {
    await customInsert(
      'INSERT INTO imprint (id, publisher_id, name, start_year, end_year) VALUES (?, ?, ?, ?, ?)',
      variables: [
        Variable.withString(imprint.id),
        Variable.withString(imprint.publisherId),
        Variable.withString(imprint.name.trim()),
        Variable<int>(imprint.startYear),
        Variable<int>(imprint.endYear),
      ],
    );
  }

  Future<void> insertCreator(Creator creator) async {
    await customInsert(
      'INSERT INTO creator (id, display_name, sort_name, biography, birth_date, death_date) VALUES (?, ?, ?, ?, ?, ?)',
      variables: [
        Variable.withString(creator.id),
        Variable.withString(creator.displayName.trim()),
        Variable.withString(creator.sortName.trim()),
        Variable<String>(creator.biography),
        Variable<String>(creator.birthDate),
        Variable<String>(creator.deathDate),
      ],
    );
  }

  Future<void> insertSeries(ComicSeries series) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await customInsert(
      '''INSERT INTO series (
        id, title, sort_title, publisher_id, imprint_id, volume, start_year,
        end_year, series_type, publication_status, description, created_at, updated_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)''',
      variables: [
        Variable.withString(series.id),
        Variable.withString(series.title.trim()),
        Variable.withString(series.sortTitle.trim()),
        Variable<String>(series.publisherId),
        Variable<String>(series.imprintId),
        Variable<String>(series.volume),
        Variable<int>(series.startYear),
        Variable<int>(series.endYear),
        Variable.withString(series.seriesType),
        Variable.withString(series.publicationStatus),
        Variable<String>(series.description),
        Variable.withInt(now),
        Variable.withInt(now),
      ],
    );
  }

  Future<void> insertIssue(ComicIssue issue) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await customInsert(
      '''INSERT INTO issue (
        id, series_id, display_number, number_sort, title, cover_date, store_date,
        release_date, volume, barcode, description, page_count, publication_status,
        created_at, updated_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)''',
      variables: [
        Variable.withString(issue.id),
        Variable.withString(issue.seriesId),
        Variable.withString(issue.displayNumber),
        Variable<double>(
          issue.numberSort ?? issueNumberSortValue(issue.displayNumber),
        ),
        Variable<String>(issue.title),
        Variable<String>(issue.coverDate),
        Variable<String>(issue.storeDate),
        Variable<String>(issue.releaseDate),
        Variable<String>(issue.volume),
        Variable<String>(issue.barcode),
        Variable<String>(issue.description),
        Variable<int>(issue.pageCount),
        Variable.withString(issue.publicationStatus),
        Variable.withInt(now),
        Variable.withInt(now),
      ],
    );
  }

  Future<void> insertIssueVariant(IssueVariant variant) async {
    await customInsert(
      '''INSERT INTO issue_variant (
        id, base_issue_id, variant_issue_id, variant_code, cover_description, ratio, printing
      ) VALUES (?, ?, ?, ?, ?, ?, ?)''',
      variables: [
        Variable.withString(variant.id),
        Variable.withString(variant.baseIssueId),
        Variable.withString(variant.variantIssueId),
        Variable<String>(variant.variantCode),
        Variable<String>(variant.coverDescription),
        Variable<String>(variant.ratio),
        Variable<int>(variant.printing),
      ],
    );
  }

  Future<void> insertEdition(ComicEdition edition) async {
    await customInsert(
      '''INSERT INTO edition (
        id, title, publisher_id, isbn, upc, format, release_date, page_count,
        description, created_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)''',
      variables: [
        Variable.withString(edition.id),
        Variable.withString(edition.title.trim()),
        Variable<String>(edition.publisherId),
        Variable<String>(edition.isbn),
        Variable<String>(edition.upc),
        Variable.withString(edition.format),
        Variable<String>(edition.releaseDate),
        Variable<int>(edition.pageCount),
        Variable<String>(edition.description),
        Variable.withInt(DateTime.now().millisecondsSinceEpoch),
      ],
    );
  }

  Future<void> addIssueToEdition({
    required String editionId,
    required String issueId,
    int? sequenceNumber,
    String? notes,
  }) async {
    await customInsert(
      'INSERT INTO edition_issue (edition_id, issue_id, sequence_number, notes) VALUES (?, ?, ?, ?)',
      variables: [
        Variable.withString(editionId),
        Variable.withString(issueId),
        Variable<int>(sequenceNumber),
        Variable<String>(notes),
      ],
    );
  }

  Future<void> addIssueCredit({
    required String issueId,
    required String creatorId,
    required CreatorCreditRole role,
    int displayOrder = 0,
  }) async {
    await customInsert(
      'INSERT INTO issue_credit (issue_id, creator_id, role, display_order) VALUES (?, ?, ?, ?) ON CONFLICT(issue_id, creator_id, role) DO NOTHING',
      variables: [
        Variable.withString(issueId),
        Variable.withString(creatorId),
        Variable.withString(role.name),
        Variable.withInt(displayOrder),
      ],
    );
  }

  Future<void> addExternalIdentifier({
    required String id,
    required String entityType,
    required String entityId,
    required String provider,
    required String externalId,
    String? canonicalUrl,
  }) async {
    await customInsert(
      'INSERT INTO external_identifier (id, entity_type, entity_id, provider, external_id, canonical_url) VALUES (?, ?, ?, ?, ?, ?)',
      variables: [
        Variable.withString(id),
        Variable.withString(entityType),
        Variable.withString(entityId),
        Variable.withString(provider),
        Variable.withString(externalId),
        Variable<String>(canonicalUrl),
      ],
    );
  }

  Future<void> recordMetadataProvenance({
    required String id,
    required String entityType,
    required String entityId,
    required String fieldName,
    required String provider,
    required DateTime retrievedAt,
    String? licenseId,
    String? sourceUrl,
    double? confidence,
    String? payloadHash,
  }) async {
    await customInsert(
      '''INSERT INTO metadata_field_provenance (
        id, entity_type, entity_id, field_name, provider, retrieved_at,
        license_id, source_url, confidence, payload_hash
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)''',
      variables: [
        Variable.withString(id),
        Variable.withString(entityType),
        Variable.withString(entityId),
        Variable.withString(fieldName),
        Variable.withString(provider),
        Variable.withInt(retrievedAt.millisecondsSinceEpoch),
        Variable<String>(licenseId),
        Variable<String>(sourceUrl),
        Variable<double>(confidence),
        Variable<String>(payloadHash),
      ],
    );
  }

  Future<void> saveMetadataCandidate({
    required String id,
    required String entityType,
    required String entityId,
    required String fieldName,
    required String provider,
    required String candidateValue,
    required DateTime retrievedAt,
    String? licenseId,
    String? sourceUrl,
    double? confidence,
  }) async {
    const fields = {
      'series': {
        'title',
        'sort_title',
        'volume',
        'start_year',
        'end_year',
        'description',
        'series_type',
        'publication_status',
      },
      'issue': {
        'display_number',
        'title',
        'cover_date',
        'store_date',
        'release_date',
        'volume',
        'barcode',
        'description',
        'page_count',
        'publication_status',
      },
    };
    if (!(fields[entityType]?.contains(fieldName) ?? false)) {
      throw ArgumentError('Unsupported metadata field: $entityType.$fieldName');
    }
    if (candidateValue.trim().isEmpty) {
      throw ArgumentError('Metadata candidate cannot be empty.');
    }
    await customInsert(
      '''INSERT INTO metadata_field_candidate (
        id, entity_type, entity_id, field_name, provider, candidate_value,
        retrieved_at, license_id, source_url, confidence, status
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'pending')
      ON CONFLICT(entity_type, entity_id, field_name, provider, candidate_value)
      DO UPDATE SET retrieved_at = excluded.retrieved_at,
        license_id = excluded.license_id, source_url = excluded.source_url,
        confidence = excluded.confidence, status = 'pending', resolved_at = NULL''',
      variables: [
        Variable.withString(id),
        Variable.withString(entityType),
        Variable.withString(entityId),
        Variable.withString(fieldName),
        Variable.withString(provider),
        Variable.withString(candidateValue.trim()),
        Variable.withInt(retrievedAt.millisecondsSinceEpoch),
        Variable<String>(licenseId),
        Variable<String>(sourceUrl),
        Variable<double>(confidence),
      ],
    );
  }

  Future<Object?> _readMetadataField(
    String entityType,
    String entityId,
    String fieldName,
  ) async {
    const fields = {
      'series': {
        'title',
        'sort_title',
        'volume',
        'start_year',
        'end_year',
        'description',
        'series_type',
        'publication_status',
      },
      'issue': {
        'display_number',
        'title',
        'cover_date',
        'store_date',
        'release_date',
        'volume',
        'barcode',
        'description',
        'page_count',
        'publication_status',
      },
    };
    if (!(fields[entityType]?.contains(fieldName) ?? false)) {
      throw ArgumentError('Unsupported metadata field: $entityType.$fieldName');
    }
    final rows = await customSelect(
      'SELECT $fieldName AS current_value FROM $entityType WHERE id = ?',
      variables: [Variable.withString(entityId)],
    ).get();
    return rows.isEmpty ? null : rows.single.data['current_value'];
  }

  Future<List<Map<String, Object?>>> getPendingMetadataCandidates() async {
    final rows = await customSelect('''
      SELECT * FROM metadata_field_candidate
      WHERE status = 'pending'
      ORDER BY entity_type, entity_id, field_name, retrieved_at DESC
    ''').get();
    final result = <Map<String, Object?>>[];
    for (final row in rows) {
      final data = Map<String, Object?>.from(row.data);
      data['current_value'] = await _readMetadataField(
        data['entity_type']! as String,
        data['entity_id']! as String,
        data['field_name']! as String,
      );
      result.add(data);
    }
    return result;
  }

  Future<void> resolveMetadataCandidate(
    String candidateId, {
    required bool useCandidate,
  }) async {
    await transaction(() async {
      final rows = await customSelect(
        "SELECT * FROM metadata_field_candidate WHERE id = ? AND status = 'pending'",
        variables: [Variable.withString(candidateId)],
      ).get();
      if (rows.isEmpty) return;
      final candidate = rows.single.data;
      final entityType = candidate['entity_type'] as String;
      final entityId = candidate['entity_id'] as String;
      final fieldName = candidate['field_name'] as String;
      if (useCandidate) {
        const fields = {
          'series': {
            'title',
            'sort_title',
            'volume',
            'start_year',
            'end_year',
            'description',
            'series_type',
            'publication_status',
          },
          'issue': {
            'display_number',
            'title',
            'cover_date',
            'store_date',
            'release_date',
            'volume',
            'barcode',
            'description',
            'page_count',
            'publication_status',
          },
        };
        if (!(fields[entityType]?.contains(fieldName) ?? false)) {
          throw ArgumentError(
            'Unsupported metadata field: $entityType.$fieldName',
          );
        }
        final value = candidate['candidate_value'] as String;
        final numeric =
            fieldName == 'start_year' ||
            fieldName == 'end_year' ||
            fieldName == 'page_count';
        final parsed = numeric ? int.tryParse(value) : null;
        if (numeric && parsed == null) {
          throw FormatException('Expected an integer for $fieldName.');
        }
        await customStatement(
          'UPDATE $entityType SET $fieldName = ? WHERE id = ?',
          [numeric ? parsed : value, entityId],
        );
      }
      final now = DateTime.now().millisecondsSinceEpoch;
      await customStatement(
        'UPDATE metadata_field_candidate SET status = ?, resolved_at = ? WHERE id = ?',
        [useCandidate ? 'selected' : 'dismissed', now, candidateId],
      );
      if (useCandidate) {
        await customStatement(
          '''UPDATE metadata_field_candidate
          SET status = 'superseded', resolved_at = ?
          WHERE entity_type = ? AND entity_id = ? AND field_name = ?
            AND id <> ? AND status = 'pending' ''',
          [now, entityType, entityId, fieldName, candidateId],
        );
      }
    });
  }

  Future<List<Creator>> searchCreators(String query) async {
    final normalized = query.trim();
    final rows = await customSelect(
      '''SELECT id, display_name, sort_name, biography, birth_date, death_date
      FROM creator
      WHERE ? = '' OR instr(lower(display_name), lower(?)) > 0
      ORDER BY sort_name COLLATE NOCASE LIMIT 100''',
      variables: [
        Variable.withString(normalized),
        Variable.withString(normalized),
      ],
    ).get();
    return rows
        .map((row) {
          final data = row.data;
          return Creator(
            id: data['id'] as String,
            displayName: data['display_name'] as String,
            sortName: data['sort_name'] as String,
            biography: data['biography'] as String?,
            birthDate: data['birth_date'] as String?,
            deathDate: data['death_date'] as String?,
          );
        })
        .toList(growable: false);
  }

  Future<List<Map<String, Object?>>> getCreatorCredits(String creatorId) async {
    final rows = await customSelect(
      '''SELECT ic.role, ic.display_order, i.id AS issue_id,
        i.display_number, i.title AS issue_title, s.id AS series_id,
        s.title AS series_title, s.volume, s.start_year
      FROM issue_credit ic
      INNER JOIN issue i ON i.id = ic.issue_id
      INNER JOIN series s ON s.id = i.series_id
      WHERE ic.creator_id = ?
      ORDER BY s.title COLLATE NOCASE, coalesce(i.number_sort, 1e9),
        ic.display_order''',
      variables: [Variable.withString(creatorId)],
    ).get();
    return rows
        .map((row) => Map<String, Object?>.from(row.data))
        .toList(growable: false);
  }

  Future<List<Map<String, Object?>>> getIssueCredits(String issueId) async {
    final rows = await customSelect(
      '''SELECT c.id AS creator_id, c.display_name, c.sort_name,
        c.biography, c.birth_date, c.death_date, ic.role, ic.display_order
      FROM issue_credit ic
      INNER JOIN creator c ON c.id = ic.creator_id
      WHERE ic.issue_id = ?
      ORDER BY ic.display_order, c.sort_name COLLATE NOCASE''',
      variables: [Variable.withString(issueId)],
    ).get();
    return rows
        .map((row) => Map<String, Object?>.from(row.data))
        .toList(growable: false);
  }

  Future<List<Map<String, Object?>>> getMetadataProvenance({
    String? entityType,
    String? entityId,
  }) async {
    final clauses = <String>[];
    final variables = <Variable<Object>>[];
    if (entityType != null) {
      clauses.add('entity_type = ?');
      variables.add(Variable.withString(entityType));
    }
    if (entityId != null) {
      clauses.add('entity_id = ?');
      variables.add(Variable.withString(entityId));
    }
    final where = clauses.isEmpty ? '' : 'WHERE ${clauses.join(' AND ')}';
    final rows = await customSelect(
      '''SELECT entity_type, entity_id, field_name, provider, retrieved_at,
        license_id, source_url, confidence, payload_hash
      FROM metadata_field_provenance
      $where
      ORDER BY retrieved_at DESC, entity_type, entity_id, field_name''',
      variables: variables,
    ).get();
    return rows
        .map((row) => Map<String, Object?>.from(row.data))
        .toList(growable: false);
  }

  Future<void> removeIssueCredit({
    required String issueId,
    required String creatorId,
    required CreatorCreditRole role,
  }) async {
    await customStatement(
      'DELETE FROM issue_credit WHERE issue_id = ? AND creator_id = ? AND role = ?',
      [issueId, creatorId, role.name],
    );
  }

  Future<void> addSeriesToLibrary(String id, String seriesId) async {
    await customInsert(
      'INSERT INTO library_series (id, series_id, added_at) VALUES (?, ?, ?) ON CONFLICT(series_id) DO NOTHING',
      variables: [
        Variable.withString(id),
        Variable.withString(seriesId),
        Variable.withInt(DateTime.now().millisecondsSinceEpoch),
      ],
    );
  }

  Future<void> saveSeriesTrackingState(SeriesTrackingState state) async {
    if (state.rating != null && (state.rating! < 0 || state.rating! > 10)) {
      throw ArgumentError.value(
        state.rating,
        'rating',
        'Must be between 0 and 10.',
      );
    }
    await customInsert(
      '''INSERT INTO user_series_state (
        series_id, reading_status, started_at, completed_at, rating, notes, updated_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(series_id) DO UPDATE SET
        reading_status = excluded.reading_status,
        started_at = excluded.started_at,
        completed_at = excluded.completed_at,
        rating = excluded.rating,
        notes = excluded.notes,
        updated_at = excluded.updated_at''',
      variables: [
        Variable.withString(state.seriesId),
        Variable.withString(state.status.name),
        Variable<int>(state.startedAt?.millisecondsSinceEpoch),
        Variable<int>(state.completedAt?.millisecondsSinceEpoch),
        Variable<double>(state.rating),
        Variable<String>(state.notes),
        Variable.withInt(DateTime.now().millisecondsSinceEpoch),
      ],
    );
  }

  Future<void> saveIssueTrackingState(IssueTrackingState state) async {
    if (state.progress < 0 || state.progress > 1) {
      throw ArgumentError.value(
        state.progress,
        'progress',
        'Must be between 0 and 1.',
      );
    }
    if (state.rating != null && (state.rating! < 0 || state.rating! > 10)) {
      throw ArgumentError.value(
        state.rating,
        'rating',
        'Must be between 0 and 10.',
      );
    }
    await customInsert(
      '''INSERT INTO user_issue_state (
        issue_id, read_status, current_page, progress, read_at, rating, notes,
        ownership_status, owned_format, condition, grade, purchase_price_minor,
        purchase_currency, purchase_store, purchase_date, updated_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(issue_id) DO UPDATE SET
        read_status = excluded.read_status,
        current_page = excluded.current_page,
        progress = excluded.progress,
        read_at = excluded.read_at,
        rating = excluded.rating,
        notes = excluded.notes,
        ownership_status = excluded.ownership_status,
        owned_format = excluded.owned_format,
        condition = excluded.condition,
        grade = excluded.grade,
        purchase_price_minor = excluded.purchase_price_minor,
        purchase_currency = excluded.purchase_currency,
        purchase_store = excluded.purchase_store,
        purchase_date = excluded.purchase_date,
        updated_at = excluded.updated_at''',
      variables: [
        Variable.withString(state.issueId),
        Variable.withString(state.readStatus.name),
        Variable.withInt(state.currentPage),
        Variable<double>(state.progress),
        Variable<int>(state.readAt?.millisecondsSinceEpoch),
        Variable<double>(state.rating),
        Variable<String>(state.notes),
        Variable.withString(state.ownershipStatus.name),
        Variable<String>(state.ownedFormat?.name),
        Variable<String>(state.condition),
        Variable<String>(state.grade),
        Variable<int>(state.purchasePriceMinor),
        Variable<String>(state.purchaseCurrency),
        Variable<String>(state.purchaseStore),
        Variable<String>(state.purchaseDate?.toIso8601String()),
        Variable.withInt(DateTime.now().millisecondsSinceEpoch),
      ],
    );
  }

  Future<void> linkLocalComicToIssue({
    required String id,
    required String localComicId,
    required String issueId,
    required double confidence,
    required String source,
  }) async {
    if (confidence < 0 || confidence > 1) {
      throw ArgumentError.value(
        confidence,
        'confidence',
        'Must be between 0 and 1.',
      );
    }
    await customInsert(
      '''INSERT INTO local_file_link (
        id, local_comic_id, target_type, target_id, match_confidence, match_source, linked_at
      ) VALUES (?, ?, 'issue', ?, ?, ?, ?)
      ON CONFLICT(local_comic_id, target_type, target_id) DO UPDATE SET
        match_confidence = excluded.match_confidence,
        match_source = excluded.match_source,
        linked_at = excluded.linked_at''',
      variables: [
        Variable.withString(id),
        Variable.withString(localComicId),
        Variable.withString(issueId),
        Variable.withReal(confidence),
        Variable.withString(source),
        Variable.withInt(DateTime.now().millisecondsSinceEpoch),
      ],
    );
  }

  Future<List<ComicSeries>> searchCatalogueSeries(String query) async {
    final normalized = query.trim();
    final rows = await customSelect(
      '''SELECT * FROM series
      WHERE ? = '' OR instr(lower(title), lower(?)) > 0
      ORDER BY title COLLATE NOCASE LIMIT 100''',
      variables: [
        Variable.withString(normalized),
        Variable.withString(normalized),
      ],
    ).get();
    return rows
        .map((row) {
          final data = row.data;
          return ComicSeries(
            id: data['id'] as String,
            title: data['title'] as String,
            sortTitle: data['sort_title'] as String,
            publisherId: data['publisher_id'] as String?,
            imprintId: data['imprint_id'] as String?,
            volume: data['volume'] as String?,
            startYear: data['start_year'] as int?,
            endYear: data['end_year'] as int?,
            seriesType: data['series_type'] as String,
            publicationStatus: data['publication_status'] as String,
            description: data['description'] as String?,
          );
        })
        .toList(growable: false);
  }

  Future<List<ComicIssue>> getIssuesForSeries(String seriesId) async {
    final rows = await customSelect(
      'SELECT * FROM issue WHERE series_id = ? ORDER BY coalesce(number_sort, 1e9), display_number COLLATE NOCASE',
      variables: [Variable.withString(seriesId)],
    ).get();
    return rows
        .map((row) {
          final data = row.data;
          return ComicIssue(
            id: data['id'] as String,
            seriesId: data['series_id'] as String,
            displayNumber: data['display_number'] as String,
            numberSort: (data['number_sort'] as num?)?.toDouble(),
            title: data['title'] as String?,
            coverDate: data['cover_date'] as String?,
            storeDate: data['store_date'] as String?,
            releaseDate: data['release_date'] as String?,
            volume: data['volume'] as String?,
            barcode: data['barcode'] as String?,
            description: data['description'] as String?,
            pageCount: data['page_count'] as int?,
            publicationStatus: data['publication_status'] as String,
          );
        })
        .toList(growable: false);
  }

  Future<void> setSeriesReadingStatus(
    String seriesId,
    SeriesReadingStatus status,
  ) async {
    await customInsert(
      '''INSERT INTO user_series_state (series_id, reading_status, updated_at)
      VALUES (?, ?, ?)
      ON CONFLICT(series_id) DO UPDATE SET
        reading_status = excluded.reading_status,
        updated_at = excluded.updated_at''',
      variables: [
        Variable.withString(seriesId),
        Variable.withString(status.name),
        Variable.withInt(DateTime.now().millisecondsSinceEpoch),
      ],
    );
  }

  Future<void> setIssueReadStatus(
    String issueId,
    IssueReadingStatus status,
  ) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await customInsert(
      '''INSERT INTO user_issue_state (issue_id, read_status, read_at, updated_at)
      VALUES (?, ?, ?, ?)
      ON CONFLICT(issue_id) DO UPDATE SET
        read_status = excluded.read_status,
        read_at = excluded.read_at,
        updated_at = excluded.updated_at''',
      variables: [
        Variable.withString(issueId),
        Variable.withString(status.name),
        Variable<int>(status == IssueReadingStatus.read ? now : null),
        Variable.withInt(now),
      ],
    );
  }

  Future<void> setIssueOwnershipStatus(
    String issueId,
    IssueOwnershipStatus status,
  ) async {
    await customInsert(
      '''INSERT INTO user_issue_state (issue_id, ownership_status, updated_at)
      VALUES (?, ?, ?)
      ON CONFLICT(issue_id) DO UPDATE SET
        ownership_status = excluded.ownership_status,
        updated_at = excluded.updated_at''',
      variables: [
        Variable.withString(issueId),
        Variable.withString(status.name),
        Variable.withInt(DateTime.now().millisecondsSinceEpoch),
      ],
    );
  }

  Future<Map<String, String>> getIssueTrackingLabels(String issueId) async {
    final rows = await customSelect(
      'SELECT read_status, ownership_status FROM user_issue_state WHERE issue_id = ?',
      variables: [Variable.withString(issueId)],
    ).get();
    if (rows.isEmpty) {
      return const {'read': 'unread', 'ownership': 'notOwned'};
    }
    return {
      'read': rows.single.data['read_status'] as String,
      'ownership': rows.single.data['ownership_status'] as String,
    };
  }

  Future<List<String>> getLocalComicIssueLinks(String comicId) async {
    final rows = await customSelect(
      "SELECT target_id FROM local_file_link WHERE local_comic_id = ? AND target_type = 'issue'",
      variables: [Variable.withString(comicId)],
    ).get();
    return rows.map((row) => row.data['target_id'] as String).toList();
  }

  Future<List<CatalogueIssueCandidate>> getCatalogueIssueCandidates() async {
    final rows = await customSelect('''
      SELECT
        i.*,
        s.title AS series_title,
        s.sort_title AS series_sort_title,
        s.publisher_id AS series_publisher_id,
        s.imprint_id AS series_imprint_id,
        s.volume AS series_volume,
        s.start_year AS series_start_year,
        s.end_year AS series_end_year,
        s.series_type AS series_type,
        s.publication_status AS series_publication_status,
        s.description AS series_description,
        p.name AS publisher_name,
        im.name AS imprint_name
      FROM issue i
      INNER JOIN series s ON s.id = i.series_id
      LEFT JOIN publisher p ON p.id = s.publisher_id
      LEFT JOIN imprint im ON im.id = s.imprint_id
      ORDER BY s.title COLLATE NOCASE, i.number_sort, i.display_number COLLATE NOCASE
    ''').get();

    final candidates = <CatalogueIssueCandidate>[];
    for (final row in rows) {
      final data = row.data;
      final issueId = data['id'] as String;
      final seriesId = data['series_id'] as String;
      final identifiers = await customSelect(
        "SELECT provider, external_id FROM external_identifier WHERE entity_type = 'issue' AND entity_id = ?",
        variables: [Variable.withString(issueId)],
      ).get();
      final credits = await customSelect(
        '''SELECT c.sort_name FROM issue_credit ic
        INNER JOIN creator c ON c.id = ic.creator_id
        WHERE ic.issue_id = ?''',
        variables: [Variable.withString(issueId)],
      ).get();

      final issue = ComicIssue(
        id: issueId,
        seriesId: seriesId,
        displayNumber: data['display_number'] as String,
        numberSort: (data['number_sort'] as num?)?.toDouble(),
        title: data['title'] as String?,
        coverDate: data['cover_date'] as String?,
        storeDate: data['store_date'] as String?,
        releaseDate: data['release_date'] as String?,
        volume: data['volume'] as String?,
        barcode: data['barcode'] as String?,
        description: data['description'] as String?,
        pageCount: data['page_count'] as int?,
        publicationStatus: data['publication_status'] as String,
      );
      final series = ComicSeries(
        id: seriesId,
        title: data['series_title'] as String,
        sortTitle: data['series_sort_title'] as String,
        publisherId: data['series_publisher_id'] as String?,
        imprintId: data['series_imprint_id'] as String?,
        volume: data['series_volume'] as String?,
        startYear: data['series_start_year'] as int?,
        endYear: data['series_end_year'] as int?,
        seriesType: data['series_type'] as String,
        publicationStatus: data['series_publication_status'] as String,
        description: data['series_description'] as String?,
      );
      candidates.add(
        CatalogueIssueCandidate(
          issue: issue,
          series: series,
          barcode: issue.barcode,
          publisher: data['publisher_name'] as String?,
          imprint: data['imprint_name'] as String?,
          creators: credits
              .map(
                (credit) => (credit.data['sort_name'] as String).toLowerCase(),
              )
              .toSet(),
          providerIds: {
            for (final identifier in identifiers)
              identifier.data['provider'] as String:
                  identifier.data['external_id'] as String,
          },
        ),
      );
    }
    return candidates;
  }

  Future<IssueTrackingState> getIssueTrackingState(String issueId) async {
    final rows = await customSelect(
      'SELECT * FROM user_issue_state WHERE issue_id = ?',
      variables: [Variable.withString(issueId)],
    ).get();
    if (rows.isEmpty) {
      return IssueTrackingState(
        issueId: issueId,
        readStatus: IssueReadingStatus.unread,
      );
    }

    final data = rows.single.data;
    T enumValue<T extends Enum>(List<T> values, Object? value, T fallback) {
      return values.firstWhere(
        (item) => item.name == value,
        orElse: () => fallback,
      );
    }

    final readAt = data['read_at'] as int?;
    final purchaseDate = data['purchase_date'] as String?;
    return IssueTrackingState(
      issueId: issueId,
      readStatus: enumValue(
        IssueReadingStatus.values,
        data['read_status'],
        IssueReadingStatus.unread,
      ),
      currentPage: data['current_page'] as int? ?? 0,
      progress: (data['progress'] as num?)?.toDouble() ?? 0,
      readAt: readAt == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(readAt),
      rating: (data['rating'] as num?)?.toDouble(),
      notes: data['notes'] as String?,
      ownershipStatus: enumValue(
        IssueOwnershipStatus.values,
        data['ownership_status'],
        IssueOwnershipStatus.notOwned,
      ),
      ownedFormat: data['owned_format'] == null
          ? null
          : enumValue(
              OwnedIssueFormat.values,
              data['owned_format'],
              OwnedIssueFormat.custom,
            ),
      condition: data['condition'] as String?,
      grade: data['grade'] as String?,
      purchasePriceMinor: data['purchase_price_minor'] as int?,
      purchaseCurrency: data['purchase_currency'] as String?,
      purchaseStore: data['purchase_store'] as String?,
      purchaseDate: purchaseDate == null
          ? null
          : DateTime.tryParse(purchaseDate),
    );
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
        variables: [
          Variable.withString(normalized),
          Variable.withString(id),
        ],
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
