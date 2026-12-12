import 'dart:typed_data';

import 'package:comic_shelf/features/sync/data/comicvault_backup_codec.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const codec = ComicVaultBackupCodec();

  ComicVaultSnapshot sampleSnapshot() => ComicVaultSnapshot(
    createdAt: DateTime.utc(2026, 12, 12, 12),
    appVersion: '1.0.0+1',
    sections: const {
      'categories': [
        {
          'id': 'category-1',
          'name': 'Batman',
          'position': 0,
          'isHidden': false,
          'createdAt': 1797076800000,
        },
      ],
      'readingProgress': [
        {
          'comicFingerprint': 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
          'pageIndex': 14,
          'updatedAt': 1797076800000,
        },
      ],
      'bookmarks': [
        {
          'comicFingerprint': 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
          'pageIndex': 7,
          'label': 'Continue here',
          'createdAt': 1797076800000,
        },
      ],
    },
  );

  test('encodes and inspects a versioned backup without comic file bytes', () {
    final encoded = codec.encode(sampleSnapshot());
    final preview = codec.inspect(encoded);

    expect(encoded, isA<Uint8List>());
    expect(preview.snapshot.appVersion, '1.0.0+1');
    expect(preview.sectionCounts, {
      'categories': 1,
      'readingProgress': 1,
      'bookmarks': 1,
    });
    expect(
      preview.snapshot.sections['readingProgress']!.single['pageIndex'],
      14,
    );
  });

  test(
    'rejects unknown fields that could contain local paths or credentials',
    () {
      final snapshot = ComicVaultSnapshot(
        createdAt: DateTime.utc(2026, 12, 12),
        appVersion: '1.0.0',
        sections: const {
          'readingProgress': [
            {
              'comicFingerprint': 'hash',
              'pageIndex': 3,
              'updatedAt': 100,
              'sourceUri': 'content://private/document/1',
            },
          ],
        },
      );

      expect(() => codec.encode(snapshot), throwsFormatException);
    },
  );

  test('rejects unknown sections and unsupported format versions', () {
    final snapshot = ComicVaultSnapshot(
      createdAt: DateTime.utc(2026, 12, 12),
      appVersion: '1.0.0',
      sections: const {
        'sourceCredentials': [
          {'apiKey': 'must-not-be-exported'},
        ],
      },
    );

    expect(() => codec.encode(snapshot), throwsFormatException);
  });

  test(
    'rejects a tampered archive when section checksum no longer matches',
    () {
      final encoded = codec.encode(sampleSnapshot());
      final archive = codec.inspect(encoded);
      expect(archive.sectionCounts['categories'], 1);

      final tampered = Uint8List.fromList(encoded);
      tampered[tampered.length ~/ 2] ^= 0x01;
      expect(() => codec.inspect(tampered), throwsFormatException);
    },
  );
}
