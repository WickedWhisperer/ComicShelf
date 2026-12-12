import 'dart:io';

import 'package:comic_shelf/features/catalogue/domain/catalogue_models.dart';
import 'package:comic_shelf/features/library/data/comic_shelf_database.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'upgrades schema v4 to v10 without replacing local comic records',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'comic-shelf-v4-',
      );
      final database = ComicShelfDatabase(
        NativeDatabase(
          File('${directory.path}/comic-shelf.sqlite'),
          setup: (db) {
            db.execute(
              'CREATE TABLE local_comics (id TEXT PRIMARY KEY NOT NULL)',
            );
            db.execute(
              "INSERT INTO local_comics (id) VALUES ('local-comic-1')",
            );
            db.execute('PRAGMA user_version = 4');
          },
        ),
      );

      try {
        final version = await database
            .customSelect('PRAGMA user_version')
            .getSingle();
        expect(version.data['user_version'], 10);

        final candidates = await database
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'metadata_field_candidate'",
            )
            .get();
        expect(candidates, hasLength(1));

        final readingOrderTables = await database
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'table' AND name IN ('story_arc', 'story_arc_issue', 'reading_list', 'reading_list_item')",
            )
            .get();
        expect(readingOrderTables, hasLength(4));

        final sourceTables = await database
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'table' AND name IN ('comic_sources', 'source_saved_searches')",
            )
            .get();
        expect(sourceTables, hasLength(2));
        final savedSourceId = await database.addSourceRecord(
          id: 'source-1',
          name: 'Example OPDS',
          kind: 'opds',
          baseUri: 'https://catalog.example/opds',
        );
        final duplicateSourceId = await database.addSourceRecord(
          id: 'source-2',
          name: 'Example OPDS Updated',
          kind: 'opds',
          baseUri: 'https://catalog.example/opds',
        );
        expect(duplicateSourceId, savedSourceId);
        await database.saveSourceSearch(
          id: 'search-1',
          sourceId: savedSourceId,
          query: 'Batman',
        );
        expect(await database.getSourceRecords(), hasLength(1));
        expect(await database.getSavedSourceSearches(), hasLength(1));
        await database.deleteSourceRecord(savedSourceId);
        expect(await database.getSavedSourceSearches(), isEmpty);

        final metadataProviderTable = await database
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'metadata_provider_config'",
            )
            .get();
        expect(metadataProviderTable, hasLength(1));
        await database.ensureMetadataProviderConfig(
          id: 'metron',
          displayName: 'Metron',
        );
        expect(await database.getMetadataProviderConfigs(), hasLength(1));
        await database.setMetadataProviderEnabled('metron', true);
        final providerConfig = await database.getMetadataProviderConfigs();
        expect(providerConfig.single['is_enabled'], 1);

        final provenanceColumns = await database
            .customSelect('PRAGMA table_info(metadata_field_provenance)')
            .get();
        final candidateColumns = await database
            .customSelect('PRAGMA table_info(metadata_field_candidate)')
            .get();
        for (final column in [
          'api_version',
          'mapping_version',
          'attribution',
        ]) {
          expect(
            provenanceColumns.map((row) => row.data['name']),
            contains(column),
          );
          expect(
            candidateColumns.map((row) => row.data['name']),
            contains(column),
          );
        }
        await database.insertSeries(
          const ComicSeries(
            id: 'series-local-1',
            title: 'Local Series',
            sortTitle: 'Local Series',
          ),
        );
        await database.saveMetadataCandidate(
          id: 'candidate-gcd-1',
          entityType: 'series',
          entityId: 'series-local-1',
          fieldName: 'title',
          provider: 'gcd',
          candidateValue: 'Provider Series',
          retrievedAt: DateTime.utc(2026, 12, 12),
          licenseId: 'CC-BY-SA-4.0',
          sourceUrl: 'https://www.comics.org/series/1/',
          apiVersion: 'unversioned-public-api',
          mappingVersion: 'gcd-series-v1',
          attribution: 'Grand Comics Database',
        );
        await database.resolveMetadataCandidate(
          'candidate-gcd-1',
          useCandidate: true,
        );
        final provenance = await database.getMetadataProvenance(
          entityType: 'series',
          entityId: 'series-local-1',
        );
        expect(provenance.single['provider'], 'gcd');
        expect(provenance.single['api_version'], 'unversioned-public-api');
        expect(provenance.single['mapping_version'], 'gcd-series-v1');
        expect(provenance.single['attribution'], 'Grand Comics Database');

        final local = await database
            .customSelect(
              "SELECT id FROM local_comics WHERE id = 'local-comic-1'",
            )
            .getSingle();
        expect(local.data['id'], 'local-comic-1');

        await database.insertSeries(
          const ComicSeries(
            id: 'series-1',
            title: 'Amazing Spider-Man',
            sortTitle: 'Amazing Spider-Man',
            startYear: 1963,
          ),
        );
        await database.insertIssue(
          const ComicIssue(
            id: 'issue-1',
            seriesId: 'series-1',
            displayNumber: '1/2',
          ),
        );
        expect(await database.getIssuesForSeries('series-1'), hasLength(1));
      } finally {
        await database.close();
        await directory.delete(recursive: true);
      }
    },
  );
}
