import 'dart:typed_data';

import 'package:comic_shelf/features/sources/domain/comic_source.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeComicSource implements ComicSource {
  @override
  final descriptor = ComicSourceDescriptor(
    id: 'fixture.source',
    name: 'Fixture Source',
    baseUri: Uri.parse('https://fixture.example/'),
    capabilities: {ComicSourceCapability.search, ComicSourceCapability.latest},
  );

  @override
  Future<SourcePage<SourceSeries>> searchSeries(
    String query, {
    String? page,
  }) async => SourcePage(
    items: [
      SourceSeries(
        id: 'series-1',
        sourceId: descriptor.id,
        title: query,
        uri: Uri.parse('https://fixture.example/series/1'),
      ),
    ],
  );

  @override
  Future<SourcePage<SourceSeries>> latestSeries({String? page}) async =>
      const SourcePage(items: []);

  @override
  Future<SourceSeries> getSeries(String seriesId) async => SourceSeries(
    id: seriesId,
    sourceId: descriptor.id,
    title: 'Fixture',
    uri: Uri.parse(seriesId),
  );

  @override
  Future<SourcePage<SourceIssue>> getIssues(
    String seriesId, {
    String? page,
  }) async => const SourcePage(items: []);

  @override
  Future<List<SourcePageDescriptor>> getPages(String issueId) async => const [];

  @override
  Future<Uint8List> downloadPage(SourcePageDescriptor page) async =>
      Uint8List(0);
}

void main() {
  test('fake source implements typed comic series search', () async {
    final source = FakeComicSource();
    final result = await source.searchSeries('Fantastic Four');
    expect(
      source.descriptor.capabilities,
      contains(ComicSourceCapability.search),
    );
    expect(result.items.single.title, 'Fantastic Four');
    expect(result.items.single.sourceId, 'fixture.source');
  });

  test(
    'memory credential store isolates credentials by source identity',
    () async {
      final store = MemorySourceCredentialStore();
      await store.write('source-a', 'bearer', 'secret-a');
      expect(await store.read('source-a', 'bearer'), 'secret-a');
      expect(await store.read('source-b', 'bearer'), isNull);
      await store.delete('source-a', 'bearer');
      expect(await store.read('source-a', 'bearer'), isNull);
    },
  );
}
