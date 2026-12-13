import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';

/// A fully validated, metadata-only ComicVault archive.
///
/// This class does not mutate the database. Validation must complete before a
/// restore preview or any database write is allowed to begin.
class ComicVaultBackupValidation {
  const ComicVaultBackupValidation({
    required this.manifest,
    required this.datasets,
    required this.datasetRecordCounts,
    required this.totalRecords,
  });

  final Map<String, Object?> manifest;
  final Map<String, Object?> datasets;
  final Map<String, int> datasetRecordCounts;
  final int totalRecords;

  DateTime get createdAt =>
      DateTime.parse(manifest['createdAt']! as String).toUtc();

  String get appVersion => manifest['appVersion']! as String;

  int get databaseSchemaVersion => manifest['databaseSchemaVersion']! as int;
}

/// Validates the complete ZIP, manifest and every JSON dataset before restore.
///
/// The accepted paths deliberately match the version-1 ComicVault exporter.
/// Unknown entries are rejected rather than ignored, preventing hidden or
/// ambiguous payloads from being smuggled into a backup.
class ComicVaultBackupValidator {
  ComicVaultBackupValidator({required this.supportedDatabaseSchemaVersion});

  static const formatName = 'comicvault-backup';
  static const formatVersion = 1;
  static const maximumArchiveBytes = 64 * 1024 * 1024;
  static const maximumUncompressedBytes = 64 * 1024 * 1024;
  static const maximumEntries = 32;
  static const maximumRowsPerDataset = 200000;

  static const supportedDatasetPaths = <String>{
    'data/publishers.json',
    'data/imprints.json',
    'data/creators.json',
    'data/series.json',
    'data/issues.json',
    'data/issue_variants.json',
    'data/editions.json',
    'data/edition_issues.json',
    'data/issue_credits.json',
    'data/external_identifiers.json',
    'data/story_arcs.json',
    'data/story_arc_issues.json',
    'data/read_sessions.json',
    'data/bookmarks.json',
    'data/user_library.json',
    'data/tracking.json',
    'data/lists.json',
    'data/settings.json',
    'data/source_repositories.json',
  };

  final int supportedDatabaseSchemaVersion;

  ComicVaultBackupValidation validate(Uint8List bytes) {
    if (bytes.isEmpty || bytes.length > maximumArchiveBytes) {
      throw const FormatException(
        'The backup must be between 1 byte and 64 MiB.',
      );
    }

    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes, verify: true);
    } on Object {
      throw const FormatException(
        'The selected file is not a valid ComicVault ZIP archive.',
      );
    }

    if (archive.files.isEmpty || archive.files.length > maximumEntries) {
      throw const FormatException(
        'The backup contains an invalid number of archive entries.',
      );
    }

    final files = <String, ArchiveFile>{};
    var uncompressedBytes = 0;
    for (final file in archive.files) {
      final path = file.name;
      if (!file.isFile ||
          path.startsWith('/') ||
          path.contains('\\') ||
          path.split('/').any((part) => part == '..' || part == '.') ||
          files.containsKey(path)) {
        throw const FormatException(
          'The backup contains an unsafe, duplicate or unsupported ZIP entry.',
        );
      }
      if (path != 'manifest.json' && !supportedDatasetPaths.contains(path)) {
        throw FormatException('Unsupported backup entry: $path');
      }
      if (file.size < 0 || file.size > maximumUncompressedBytes) {
        throw const FormatException(
          'A backup entry exceeds the uncompressed size limit.',
        );
      }
      uncompressedBytes += file.size;
      if (uncompressedBytes > maximumUncompressedBytes) {
        throw const FormatException(
          'The backup exceeds the 64 MiB uncompressed size limit.',
        );
      }
      files[path] = file;
    }

    final manifestFile = files['manifest.json'];
    if (manifestFile == null) {
      throw const FormatException('The backup manifest is missing.');
    }

    final manifest = _decodeObject(manifestFile, 'manifest.json');
    if (manifest['format'] != formatName) {
      throw const FormatException('This is not a ComicVault backup.');
    }
    if (manifest['formatVersion'] != formatVersion) {
      throw const FormatException(
        'This ComicVault backup format version is not supported.',
      );
    }

    final schemaVersion = manifest['databaseSchemaVersion'];
    if (schemaVersion is! int ||
        schemaVersion != supportedDatabaseSchemaVersion) {
      throw FormatException(
        'Backup database schema $schemaVersion is not compatible with '
        'this app (schema $supportedDatabaseSchemaVersion).',
      );
    }

    final createdAt = manifest['createdAt'];
    if (createdAt is! String || DateTime.tryParse(createdAt) == null) {
      throw const FormatException('The backup creation date is invalid.');
    }
    if (manifest['appVersion'] is! String ||
        (manifest['appVersion'] as String).trim().isEmpty) {
      throw const FormatException('The backup app version is missing.');
    }
    if (manifest['includes'] is! List || manifest['excludes'] is! List) {
      throw const FormatException('The backup scope declaration is invalid.');
    }

    final checksums = manifest['checksums'];
    if (checksums is! Map<String, dynamic>) {
      throw const FormatException('The backup checksum manifest is invalid.');
    }
    final checksumPaths = checksums.keys.toSet();
    if (checksumPaths.length != supportedDatasetPaths.length ||
        !checksumPaths.containsAll(supportedDatasetPaths)) {
      throw const FormatException(
        'The backup is missing required datasets or declares unknown datasets.',
      );
    }

    final expectedArchivePaths = <String>{
      'manifest.json',
      ...supportedDatasetPaths,
    };
    final actualArchivePaths = files.keys.toSet();
    if (actualArchivePaths.length != expectedArchivePaths.length ||
        !actualArchivePaths.containsAll(expectedArchivePaths) ||
        !expectedArchivePaths.containsAll(actualArchivePaths)) {
      throw const FormatException(
        'The backup archive is incomplete or contains unexpected entries.',
      );
    }

    final datasets = <String, Object?>{};
    final counts = <String, int>{};
    var totalRecords = 0;

    for (final path in supportedDatasetPaths) {
      final file = files[path]!;
      final expectedHash = checksums[path];
      if (expectedHash is! String ||
          !RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(expectedHash)) {
        throw FormatException('The checksum for $path is invalid.');
      }

      final rawBytes = _fileBytes(file, path);
      final actualHash = sha256.convert(rawBytes).toString();
      if (actualHash.toLowerCase() != expectedHash.toLowerCase()) {
        throw FormatException('The checksum for $path does not match.');
      }

      final Object? decoded;
      try {
        decoded = jsonDecode(utf8.decode(rawBytes));
      } on Object {
        throw FormatException('$path is not valid UTF-8 JSON.');
      }
      if (!_hasValidDatasetShape(path, decoded)) {
        throw FormatException(
          '$path does not match the version-1 dataset shape.',
        );
      }

      final recordCount = _countRecords(decoded);
      if (recordCount > maximumRowsPerDataset) {
        throw FormatException('$path exceeds the dataset row limit.');
      }
      datasets[path] = decoded;
      counts[path] = recordCount;
      totalRecords += recordCount;
    }

    return ComicVaultBackupValidation(
      manifest: Map<String, Object?>.unmodifiable(manifest),
      datasets: Map<String, Object?>.unmodifiable(datasets),
      datasetRecordCounts: Map<String, int>.unmodifiable(counts),
      totalRecords: totalRecords,
    );
  }

  Map<String, dynamic> _decodeObject(ArchiveFile file, String path) {
    try {
      final decoded = jsonDecode(utf8.decode(_fileBytes(file, path)));
      if (decoded is Map<String, dynamic>) return decoded;
    } on Object {
      // A single consistent error is returned below for malformed manifests.
    }
    throw const FormatException('The backup manifest is not valid JSON.');
  }

  List<int> _fileBytes(ArchiveFile file, String path) => file.content;

  bool _hasValidDatasetShape(String path, Object? value) {
    const groupedShapes = <String, Set<String>>{
      'data/user_library.json': {
        'categories',
        'series',
        'issues',
        'localComics',
        'localCategoryAssignments',
        'localFileLinks',
      },
      'data/tracking.json': {'series', 'issues', 'localReadingProgress'},
      'data/lists.json': {'lists', 'items'},
      'data/settings.json': {
        'preferences',
        'metadataProviders',
        'savedSourceSearches',
      },
    };

    final expectedKeys = groupedShapes[path];
    if (expectedKeys == null) {
      return value is List && value.every((row) => row is Map<String, dynamic>);
    }
    if (value is! Map<String, dynamic>) {
      return false;
    }
    final actualKeys = value.keys.toSet();
    if (actualKeys.length != expectedKeys.length ||
        !actualKeys.containsAll(expectedKeys) ||
        !expectedKeys.containsAll(actualKeys)) {
      return false;
    }
    return value.values.every(
      (rows) =>
          rows is List && rows.every((row) => row is Map<String, dynamic>),
    );
  }

  int _countRecords(Object? value) {
    if (value is List) {
      if (value.length > maximumRowsPerDataset) {
        throw const FormatException('A backup dataset exceeds its row limit.');
      }
      var count = 0;
      for (final item in value) {
        if (item is Map) count++;
        count += _countRecords(item);
      }
      return count;
    }
    if (value is Map) {
      var count = 0;
      for (final item in value.values) {
        count += _countRecords(item);
      }
      return count;
    }
    return 0;
  }
}
