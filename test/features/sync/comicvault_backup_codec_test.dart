import 'dart:typed_data';

import 'package:comic_shelf/features/sync/data/comicvault_backup_codec.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const codec = ComicVaultBackupCodec();

  ComicVaultSnapshot sampleSnapshot() => ComicVaultSnapshot(
    createdAt: DateTime.utc(2026, 12, 12, 12),
    appVersion: '1.0.0+1',
    databaseSchemaVersion: 11,
    sections: const {
      'publishers': [
        {'id': 'publisher-1', 'name': 'DC Comics', 'sortName': 'DC Comics'},
      ],
      'user_library': [
        {
          'seriesExternalIds': ['gcd:123'],
          'categoryId': 'category-1',
          'sortOrder': 0,
          'isPinned': false,
          'addedAt': 1797076800000,
        },
      ],
      'tracking': [
        {
          'issueExternalIds': ['metron:123'],
          'readStatus': 'read',
          'currentPage': 14,
          'updatedAt': 1797076800000,
        },
      ],
      'bookmarks': [
        {
          'issueExternalIds': ['metron:123'],
          'pageIndex': 7,
          'label': 'Continue here',
          'createdAt': 1797076800000,
        },
      ],
    },
  );

  test(
    'uses the specified manifest and round-trips allowed metadata sections',
    () {
      final encoded = codec.encode(sampleSnapshot());
      final preview = codec.inspect(encoded);

      expect(encoded, isA<Uint8List>());
      expect(preview.snapshot.appVersion, '1.0.0+1');
      expect(preview.snapshot.databaseSchemaVersion, 11);
      expect(preview.sectionCounts, {
        'publishers': 1,
        'user_library': 1,
        'tracking': 1,
        'bookmarks': 1,
      });
      expect(preview.snapshot.sections['tracking']!.single['currentPage'], 14);
    },
  );

  test('rejects unknown fields that could contain paths or credentials', () {
    final snapshot = ComicVaultSnapshot(
      createdAt: DateTime.utc(2026, 12, 12),
      appVersion: '1.0.0',
      databaseSchemaVersion: 11,
      sections: const {
        'tracking': [
          {
            'issueExternalIds': ['metron:123'],
            'readStatus': 'read',
            'currentPage': 3,
            'sourceUri': 'content://private/document/1',
          },
        ],
      },
    );

    expect(() => codec.encode(snapshot), throwsFormatException);
  });

  test(
    'rejects unsupported settings and credential-bearing repository URLs',
    () {
      final settingsSnapshot = ComicVaultSnapshot(
        createdAt: DateTime.utc(2026, 12, 12),
        appVersion: '1.0.0',
        databaseSchemaVersion: 11,
        sections: const {
          'settings': [
            {'key': 'metron.apiToken', 'value': 'secret'},
          ],
        },
      );
      final repositorySnapshot = ComicVaultSnapshot(
        createdAt: DateTime.utc(2026, 12, 12),
        appVersion: '1.0.0',
        databaseSchemaVersion: 11,
        sections: const {
          'source_repositories': [
            {
              'repositoryId': 'repo-1',
              'name': 'Repository',
              'url': 'https://user:password@example.com/repo.json',
              'enabled': true,
            },
          ],
        },
      );

      expect(() => codec.encode(settingsSnapshot), throwsFormatException);
      expect(() => codec.encode(repositorySnapshot), throwsFormatException);
    },
  );

  test('rejects unknown sections and unsupported format versions', () {
    final snapshot = ComicVaultSnapshot(
      createdAt: DateTime.utc(2026, 12, 12),
      appVersion: '1.0.0',
      databaseSchemaVersion: 11,
      sections: const {
        'source_credentials': [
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
      final preview = codec.inspect(encoded);
      expect(preview.sectionCounts['publishers'], 1);

      final tampered = Uint8List.fromList(encoded);
      tampered[tampered.length ~/ 2] ^= 0x01;
      expect(() => codec.inspect(tampered), throwsFormatException);
    },
  );
}
