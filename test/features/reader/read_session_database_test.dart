import 'package:comic_shelf/features/library/data/comic_shelf_database.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late ComicShelfDatabase database;

  setUp(() {
    database = ComicShelfDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await database.close();
  });

  Future<void> insertLinkedComic() async {
    await database.customStatement(
      "INSERT INTO publisher (id, name, slug, created_at) "
      "VALUES ('publisher-1', 'Press', 'press', 1)",
    );
    await database.customStatement(
      "INSERT INTO series "
      "(id, title, sort_title, publisher_id, created_at, updated_at) "
      "VALUES ('series-1', 'Series', 'series', 'publisher-1', 1, 1)",
    );
    await database.customStatement(
      "INSERT INTO issue "
      "(id, series_id, display_number, created_at, updated_at) "
      "VALUES ('issue-1', 'series-1', '1', 1, 1)",
    );
    await database.customStatement(
      "INSERT INTO local_comics "
      "(id, source_uri, file_name, file_size, imported_at, page_count, cover_path, sha256) "
      "VALUES ('comic-1', 'content://comic-1', 'comic.cbz', 100, 1, 3, '/cover.jpg', 'hash-1')",
    );
    await database.customStatement(
      "INSERT INTO local_file_link "
      "(id, local_comic_id, target_type, target_id, match_confidence, match_source, linked_at) "
      "VALUES ('link-1', 'comic-1', 'issue', 'issue-1', 1.0, 'manual', 1)",
    );
  }

  test('resolves the issue for one uniquely linked local comic', () async {
    await insertLinkedComic();

    expect(
      await database.getUniqueIssueIdForLocalComic('comic-1'),
      'issue-1',
    );
  });

  test(
    'does not attribute a session when issue links are ambiguous',
    () async {
    await insertLinkedComic();
    await database.customStatement(
      "INSERT INTO issue "
      "(id, series_id, display_number, created_at, updated_at) "
      "VALUES ('issue-2', 'series-1', '2', 1, 1)",
    );
    await database.customStatement(
      "INSERT INTO local_file_link "
      "(id, local_comic_id, target_type, target_id, match_confidence, match_source, linked_at) "
      "VALUES ('link-2', 'comic-1', 'issue', 'issue-2', 1.0, 'manual', 2)",
    );

      expect(await database.getUniqueIssueIdForLocalComic('comic-1'), isNull);
    },
  );

  test(
    'persists and closes a reading session with its final page and duration',
    () async {
      await insertLinkedComic();
      final startedAt = DateTime.utc(2026, 12, 14, 10);
      final endedAt = startedAt.add(const Duration(seconds: 95));

      await database.startReadSession(
        id: 'session-1',
        issueId: 'issue-1',
        startedAt: startedAt,
        startPage: 2,
      );
      await database.finishReadSession(
        id: 'session-1',
        endedAt: endedAt,
        endPage: 5,
        durationSeconds: endedAt.difference(startedAt).inSeconds,
      );

      final row = await database
          .customSelect(
            'SELECT started_at, ended_at, start_page, end_page, duration_seconds '
            'FROM read_session WHERE id = ?',
            variables: [Variable.withString('session-1')],
          )
          .getSingle();

      expect(row.data['started_at'], startedAt.millisecondsSinceEpoch);
      expect(row.data['ended_at'], endedAt.millisecondsSinceEpoch);
      expect(row.data['start_page'], 2);
      expect(row.data['end_page'], 5);
      expect(row.data['duration_seconds'], 95);
    },
  );
}
