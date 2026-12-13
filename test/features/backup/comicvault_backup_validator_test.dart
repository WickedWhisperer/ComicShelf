import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:comic_shelf/features/backup/data/comicvault_backup_validator.dart';

void main() {
  const schemaVersion = 15;

  late ComicVaultBackupValidator validator;

  setUp(() {
    validator = ComicVaultBackupValidator(
      supportedDatabaseSchemaVersion: schemaVersion,
    );
  });

  test('validates the version-1 archive and reports dataset record counts', () {
    final result = validator.validate(_buildArchive());

    expect(result.appVersion, '1.0.0+1');
    expect(result.databaseSchemaVersion, schemaVersion);
    expect(result.createdAt, DateTime.utc(2026, 12, 12));
    expect(
      result.datasets.keys.toSet(),
      ComicVaultBackupValidator.supportedDatasetPaths,
    );
    expect(result.datasetRecordCounts['data/publishers.json'], 1);
    expect(result.datasetRecordCounts['data/series.json'], 1);
    expect(result.datasetRecordCounts['data/user_library.json'], 1);
    expect(result.totalRecords, greaterThan(2));
  });

  test('rejects bytes that are not a ZIP archive', () {
    expect(
      () => validator.validate(Uint8List.fromList([1, 2, 3, 4])),
      throwsA(isA<FormatException>()),
    );
  });

  test('rejects a missing manifest', () {
    expect(
      () => validator.validate(_buildArchive(includeManifest: false)),
      throwsA(isA<FormatException>()),
    );
  });

  test('rejects an unsupported backup format version', () {
    expect(
      () => validator.validate(
        _buildArchive(manifestOverrides: {'formatVersion': 2}),
      ),
      throwsA(isA<FormatException>()),
    );
  });

  test('rejects an incompatible database schema version', () {
    expect(
      () => validator.validate(
        _buildArchive(manifestOverrides: {'databaseSchemaVersion': 14}),
      ),
      throwsA(isA<FormatException>()),
    );
  });

  test('rejects a dataset whose checksum does not match', () {
    expect(
      () => validator.validate(
        _buildArchive(checksumOverrides: {'data/issues.json': '0' * 64}),
      ),
      throwsA(isA<FormatException>()),
    );
  });

  test('rejects missing required datasets', () {
    expect(
      () =>
          validator.validate(_buildArchive(omittedPaths: {'data/issues.json'})),
      throwsA(isA<FormatException>()),
    );
  });

  test('rejects path traversal entries', () {
    expect(
      () => validator.validate(_buildArchive(includeUnsafeEntry: true)),
      throwsA(isA<FormatException>()),
    );
  });


  test('rejects declared expansion above the limit before ZIP decoding', () {
    final archive = _buildArchive();
    final centralSignature = [0x50, 0x4b, 0x01, 0x02];
    var centralOffset = -1;
    for (var index = 0; index <= archive.length - 4; index++) {
      if (archive[index] == centralSignature[0] &&
          archive[index + 1] == centralSignature[1] &&
          archive[index + 2] == centralSignature[2] &&
          archive[index + 3] == centralSignature[3]) {
        centralOffset = index;
        break;
      }
    }
    expect(centralOffset, isNonNegative);
    final mutated = Uint8List.fromList(archive);
    final expandedSize = ComicVaultBackupValidator.maximumUncompressedBytes + 1;
    for (var byte = 0; byte < 4; byte++) {
      mutated[centralOffset + 24 + byte] =
          (expandedSize >> (byte * 8)) & 0xff;
    }

    expect(
      () => validator.validate(mutated),
      throwsA(isA<FormatException>()),
    );
  });

  test('rejects an implausible compression ratio', () {
    final repetitiveMetadata = List.filled(500000, 'x').join();
    expect(
      () => validator.validate(
        _buildArchive(
          datasetOverrides: {
            'data/publishers.json': [
              {'id': 'publisher-1', 'name': repetitiveMetadata},
            ],
          },
        ),
      ),
      throwsA(isA<FormatException>()),
    );
  });

  test('rejects a dataset above the row limit', () {
    final tooManyRows = List<Map<String, Object?>>.generate(
      ComicVaultBackupValidator.maximumRowsPerDataset + 1,
      (index) => {'id': '$index'},
      growable: false,
    );

    expect(
      () => validator.validate(
        _buildArchive(datasetOverrides: {'data/publishers.json': tooManyRows}),
      ),
      throwsA(isA<FormatException>()),
    );
  });
}

Uint8List _buildArchive({
  bool includeManifest = true,
  bool includeUnsafeEntry = false,
  Set<String> omittedPaths = const {},
  Map<String, Object?> manifestOverrides = const {},
  Map<String, String> checksumOverrides = const {},
  Map<String, Object?> datasetOverrides = const {},
}) {
  final datasets = <String, Object?>{
    for (final path in ComicVaultBackupValidator.supportedDatasetPaths)
      path: _emptyDataset(path),
    'data/publishers.json': [
      {'id': 'publisher-1', 'name': 'Example Comics'},
    ],
    'data/series.json': [
      {'id': 'series-1', 'title': 'Example Series'},
    ],
    'data/user_library.json': {
      'categories': [
        {'id': 'category-1', 'name': 'Favorites'},
      ],
      'series': [],
      'issues': [],
      'localComics': [],
      'localCategoryAssignments': [],
      'localFileLinks': [],
    },
    ...datasetOverrides,
  };

  final datasetBytes = <String, List<int>>{};
  final checksums = <String, String>{};
  for (final entry in datasets.entries) {
    if (omittedPaths.contains(entry.key)) continue;
    final bytes = utf8.encode(jsonEncode(entry.value));
    datasetBytes[entry.key] = bytes;
    checksums[entry.key] = sha256.convert(bytes).toString();
  }
  checksums.addAll(checksumOverrides);

  final manifest = <String, Object?>{
    'format': 'comicvault-backup',
    'formatVersion': 1,
    'createdAt': '2026-12-12T00:00:00Z',
    'appVersion': '1.0.0+1',
    'databaseSchemaVersion': 15,
    'includes': ['catalogue', 'library', 'tracking'],
    'excludes': ['comicFiles', 'sourceCredentials', 'oauthTokens'],
    'checksums': checksums,
    ...manifestOverrides,
  };

  final archive = Archive();
  if (includeManifest) {
    archive.addFile(
      ArchiveFile.bytes('manifest.json', utf8.encode(jsonEncode(manifest))),
    );
  }
  for (final entry in datasetBytes.entries) {
    archive.addFile(ArchiveFile.bytes(entry.key, entry.value));
  }
  if (includeUnsafeEntry) {
    archive.addFile(
      ArchiveFile.bytes('../payload.txt', utf8.encode('unexpected')),
    );
  }

  return Uint8List.fromList(ZipEncoder().encode(archive));
}

Object _emptyDataset(String path) {
  switch (path) {
    case 'data/user_library.json':
      return {
        'categories': [],
        'series': [],
        'issues': [],
        'localComics': [],
        'localCategoryAssignments': [],
        'localFileLinks': [],
      };
    case 'data/tracking.json':
      return {'series': [], 'issues': [], 'localReadingProgress': []};
    case 'data/lists.json':
      return {'lists': [], 'items': []};
    case 'data/settings.json':
      return {
        'preferences': [],
        'metadataProviders': [],
        'savedSourceSearches': [],
      };
    default:
      return <Object?>[];
  }
}
