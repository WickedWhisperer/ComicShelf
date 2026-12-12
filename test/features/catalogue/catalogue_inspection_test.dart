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
