import 'package:comic_shelf/features/catalogue/domain/catalogue_models.dart';
import 'package:comic_shelf/features/library/data/comic_shelf_database.dart';
import 'package:drift/drift.dart' as drift;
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

  test('creates schema v12 and keeps issue display numbers as text', () async {
    final version = await database
        .customSelect('PRAGMA user_version')
        .getSingle();
    expect(version.data['user_version'], 12);

    await database.insertPublisher(
      const Publisher(id: 'dc', name: 'DC Comics', slug: 'dc-comics'),
    );
    await database.insertSeries(
      const ComicSeries(
        id: 'batman-2016',
        title: 'Batman',
        sortTitle: 'Batman',
        publisherId: 'dc',
        volume: '3',
        startYear: 2016,
      ),
    );
    await database.insertIssue(
      const ComicIssue(
        id: 'batman-2016-1',
        seriesId: 'batman-2016',
        displayNumber: '1A',
      ),
    );
    await database.insertIssue(
      const ComicIssue(
        id: 'batman-2016-annual-1',
        seriesId: 'batman-2016',
        displayNumber: 'Annual 1',
      ),
    );

    final rows = await database
        .customSelect('SELECT display_number FROM issue ORDER BY id')
        .get();
    expect(rows.map((row) => row.data['display_number']).toSet(), {
      'Annual 1',
      '1A',
    });
  });

  test(
    'keeps series status, issue reading and ownership independent',
    () async {
      await database.insertSeries(
        const ComicSeries(
          id: 'series-1',
          title: 'Example',
          sortTitle: 'Example',
        ),
      );
      await database.insertIssue(
        const ComicIssue(
          id: 'issue-1',
          seriesId: 'series-1',
          displayNumber: '1',
        ),
      );

      await database.saveSeriesTrackingState(
        const SeriesTrackingState(
          seriesId: 'series-1',
          status: SeriesReadingStatus.reading,
        ),
      );
      await database.saveIssueTrackingState(
        const IssueTrackingState(
          issueId: 'issue-1',
          readStatus: IssueReadingStatus.unread,
          ownershipStatus: IssueOwnershipStatus.owned,
          ownedFormat: OwnedIssueFormat.physicalSingleIssue,
          rating: 8.5,
          notes: 'First printing',
        ),
      );

      final series = await database
          .customSelect(
            "SELECT reading_status FROM user_series_state WHERE series_id = 'series-1'",
          )
          .getSingle();
      final issue = await database
          .customSelect(
            "SELECT read_status, ownership_status, owned_format, rating, notes FROM user_issue_state WHERE issue_id = 'issue-1'",
          )
          .getSingle();

      expect(series.data['reading_status'], 'reading');
      expect(issue.data['read_status'], 'unread');
      expect(issue.data['ownership_status'], 'owned');
      expect(issue.data['owned_format'], 'physicalSingleIssue');
      expect(issue.data['rating'], 8.5);
      expect(issue.data['notes'], 'First printing');
      final loaded = await database.getIssueTrackingState('issue-1');
      expect(loaded.readStatus, IssueReadingStatus.unread);
      expect(loaded.ownershipStatus, IssueOwnershipStatus.owned);
      expect(loaded.rating, 8.5);
    },
  );

  test(
    'builds match candidates with publisher and provider identity',
    () async {
      await database.insertPublisher(
        const Publisher(id: 'publisher-1', name: 'DC Comics', slug: 'dc'),
      );
      await database.insertSeries(
        const ComicSeries(
          id: 'series-1',
          title: 'Batman',
          sortTitle: 'Batman',
          publisherId: 'publisher-1',
          startYear: 2016,
          volume: '3',
        ),
      );
      await database.insertIssue(
        const ComicIssue(
          id: 'issue-1',
          seriesId: 'series-1',
          displayNumber: '1A',
          barcode: '123456789',
        ),
      );
      await database.addExternalIdentifier(
        id: 'external-1',
        entityType: 'issue',
        entityId: 'issue-1',
        provider: 'gcd',
        externalId: '7096',
      );

      final candidates = await database.getCatalogueIssueCandidates();

      expect(candidates, hasLength(1));
      expect(candidates.single.series.title, 'Batman');
      expect(candidates.single.publisher, 'DC Comics');
      expect(candidates.single.providerIds['gcd'], '7096');
      expect(candidates.single.issue.displayNumber, '1A');
    },
  );

  test('keeps duplicate issue numbers and collected-edition contents distinct', () async {
    await database.insertPublisher(
      const Publisher(
        id: 'publisher-1',
        name: 'Example Press',
        slug: 'example',
      ),
    );
    await database.insertSeries(
      const ComicSeries(id: 'series-1', title: 'Example', sortTitle: 'Example'),
    );
    await database.insertIssue(
      const ComicIssue(id: 'issue-a', seriesId: 'series-1', displayNumber: '1'),
    );
    await database.insertIssue(
      const ComicIssue(id: 'issue-b', seriesId: 'series-1', displayNumber: '1'),
    );
    await database.insertIssueVariant(
      const IssueVariant(
        id: 'variant-1',
        baseIssueId: 'issue-a',
        variantIssueId: 'issue-b',
        variantCode: 'B',
        coverDescription: 'Variant cover',
      ),
    );
    await database.insertEdition(
      const ComicEdition(
        id: 'edition-1',
        title: 'Example: Volume One',
        format: 'tradePaperback',
        publisherId: 'publisher-1',
      ),
    );
    await database.addIssueToEdition(
      editionId: 'edition-1',
      issueId: 'issue-a',
      sequenceNumber: 1,
    );

    final issueCount = await database
        .customSelect(
          "SELECT COUNT(*) AS count FROM issue WHERE series_id = 'series-1'",
        )
        .getSingle();
    final editionCount = await database
        .customSelect(
          "SELECT COUNT(*) AS count FROM edition_issue WHERE edition_id = 'edition-1'",
        )
        .getSingle();
    final variantCount = await database
        .customSelect(
          "SELECT COUNT(*) AS count FROM issue_variant WHERE id = 'variant-1'",
        )
        .getSingle();

    expect(issueCount.data['count'], 2);
    expect(editionCount.data['count'], 1);
    expect(variantCount.data['count'], 1);
  });

  test('links local files without requiring a catalogue match', () async {
    await database.customInsert(
      '''INSERT INTO local_comics (
        id, source_uri, file_name, file_size, imported_at, page_count,
        cover_path, sha256
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)''',
      variables: [
        drift.Variable.withString('local-1'),
        drift.Variable.withString('content://provider/comic'),
        drift.Variable.withString('local.cbz'),
        drift.Variable.withInt(100),
        drift.Variable.withInt(1),
        drift.Variable.withInt(1),
        drift.Variable.withString('/covers/local.jpg'),
        drift.Variable.withString('hash'),
      ],
    );

    final links = await database
        .customSelect('SELECT COUNT(*) AS count FROM local_file_link')
        .getSingle();
    expect(links.data['count'], 0);
  });
}
