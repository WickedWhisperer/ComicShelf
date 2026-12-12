import 'package:comic_shelf/features/catalogue/domain/metadata_merge.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('user edits always win over provider refreshes', () {
    const current = MetadataValue(
      value: 'User corrected title',
      source: MetadataSourceKind.userOverride,
    );
    const incoming = MetadataValue(
      value: 'Provider title',
      source: MetadataSourceKind.primaryProvider,
    );

    final result = mergeMetadataField(current: current, incoming: incoming);

    expect(result.value?.value, 'User corrected title');
    expect(result.changed, isFalse);
  });

  test('ComicInfo outranks provider metadata when no user override exists', () {
    const current = MetadataValue(
      value: 'Provider summary',
      source: MetadataSourceKind.primaryProvider,
    );
    const incoming = MetadataValue(
      value: 'Embedded ComicInfo summary',
      source: MetadataSourceKind.comicInfo,
    );

    final result = mergeMetadataField(current: current, incoming: incoming);

    expect(result.value?.value, 'Embedded ComicInfo summary');
    expect(result.changed, isTrue);
  });

  test('secondary providers only fill missing fields', () {
    const current = MetadataValue(
      value: 'Primary publisher',
      source: MetadataSourceKind.primaryProvider,
    );
    const incoming = MetadataValue(
      value: 'Secondary publisher',
      source: MetadataSourceKind.secondaryProvider,
    );

    final result = mergeMetadataField(current: current, incoming: incoming);

    expect(result.value?.value, 'Primary publisher');
    expect(result.changed, isFalse);
  });
}
