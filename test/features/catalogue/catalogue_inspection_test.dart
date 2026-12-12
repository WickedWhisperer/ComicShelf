import 'package:comic_shelf/features/catalogue/domain/catalogue_models.dart';
import 'package:comic_shelf/features/library/data/comic_shelf_database.dart';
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

  test('creator directory returns issue credits with series context', () async {
    await database.insertSeries(
      const ComicSeries(
        id: 'series-1',
        title: 'Daredevil',
        sortTitle: 'Daredevil',
        startYear: 2019,
      ),
    );
    await database.insertIssue(
      const ComicIssue(
        id: 'issue-1',
        seriesId: 'series-1',
        displayNumber: '1',
        title: 'Know Fear',
      ),
    );
    await database.insertCreator(
      const Creator(
        id: 'creator-1',
        displayName: 'Chip Zdarsky',
        sortName: 'Zdarsky, Chip',
        biography: 'Writer and artist.',
      ),
    );
    await database.addIssueCredit(
      issueId: 'issue-1',
      creatorId: 'creator-1',
      role: CreatorCreditRole.writer,
    );
    await database.addIssueCredit(
      issueId: 'issue-1',
      creatorId: 'creator-1',
      role: CreatorCreditRole.writer,
    );

    final creators = await database.searchCreators('chip');
    expect(creators, hasLength(1));
    expect(creators.single.displayName, 'Chip Zdarsky');

    final credits = await database.getCreatorCredits('creator-1');
    expect(credits, hasLength(1));
    expect(credits.single['series_title'], 'Daredevil');
    expect(credits.single['display_number'], '1');
    expect(credits.single['role'], 'writer');

    final issueCredits = await database.getIssueCredits('issue-1');
    expect(issueCredits.single['display_name'], 'Chip Zdarsky');
  });

  test(
    'provider candidates can be reviewed without losing field provenance',
    () async {
      await database.insertSeries(
        const ComicSeries(
          id: 'series-conflict',
          title: 'Batman',
          sortTitle: 'Batman',
          startYear: 2016,
        ),
      );
      await database.saveMetadataCandidate(
        id: 'candidate-1',
        entityType: 'series',
        entityId: 'series-conflict',
        fieldName: 'title',
        provider: 'gcd',
        candidateValue: 'Batman: Rebirth',
        retrievedAt: DateTime.utc(2026, 12, 12),
        licenseId: 'CC-BY-SA-4.0',
        sourceUrl: 'https://www.comics.org/api/series/7096/',
        confidence: 0.92,
      );
      await database.saveMetadataCandidate(
        id: 'candidate-2',
        entityType: 'series',
        entityId: 'series-conflict',
        fieldName: 'title',
        provider: 'metron',
        candidateValue: 'Batman (2016)',
        retrievedAt: DateTime.utc(2026, 12, 12),
        confidence: 0.88,
      );

      final pending = await database.getPendingMetadataCandidates();
      expect(pending, hasLength(2));
      expect(pending.first['current_value'], 'Batman');

      await database.resolveMetadataCandidate(
        'candidate-1',
        useCandidate: true,
      );

      final selected = await database
          .customSelect("SELECT title FROM series WHERE id = 'series-conflict'")
          .getSingle();
      expect(selected.data['title'], 'Batman: Rebirth');

      final remaining = await database.getPendingMetadataCandidates();
      expect(remaining, isEmpty);

      final statuses = await database
          .customSelect(
            "SELECT id, status FROM metadata_field_candidate ORDER BY id",
          )
          .get();
      expect(statuses.map((row) => row.data['status']).toList(), [
        'selected',
        'superseded',
      ]);
    },
  );

  test(
    'candidate dismissal keeps the current catalogue field unchanged',
    () async {
      await database.insertSeries(
        const ComicSeries(
          id: 'series-dismiss',
          title: 'Superman',
          sortTitle: 'Superman',
        ),
      );
      await database.saveMetadataCandidate(
        id: 'candidate-dismiss',
        entityType: 'series',
        entityId: 'series-dismiss',
        fieldName: 'title',
        provider: 'gcd',
        candidateValue: 'Superman (2025)',
        retrievedAt: DateTime.utc(2026, 12, 12),
      );

      await database.resolveMetadataCandidate(
        'candidate-dismiss',
        useCandidate: false,
      );

      final row = await database
          .customSelect("SELECT title FROM series WHERE id = 'series-dismiss'")
          .getSingle();
      expect(row.data['title'], 'Superman');
      expect(await database.getPendingMetadataCandidates(), isEmpty);
    },
  );

  test('metadata provenance can be inspected by entity', () async {
    await database.recordMetadataProvenance(
      id: 'provenance-1',
      entityType: 'series',
      entityId: 'series-1',
      fieldName: 'title',
      provider: 'gcd',
      retrievedAt: DateTime.utc(2026, 12, 12),
      licenseId: 'CC-BY-SA-4.0',
      sourceUrl: 'https://www.comics.org/api/series/1/',
      confidence: 0.98,
      payloadHash: 'sha256:fixture',
    );

    final entries = await database.getMetadataProvenance(
      entityType: 'series',
      entityId: 'series-1',
    );
    expect(entries, hasLength(1));
    expect(entries.single['provider'], 'gcd');
    expect(entries.single['license_id'], 'CC-BY-SA-4.0');
    expect(entries.single['confidence'], 0.98);
  });
}
