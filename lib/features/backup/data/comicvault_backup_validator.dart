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

    _preflightZipDirectory(bytes);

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

  static const maximumCompressionRatio = 200;

  /// Inspects ZIP metadata without inflating entry contents.
  ///
  /// This runs before archive's decoder so declared expanded sizes, entry
  /// counts, compression ratios and local-data boundaries are bounded before
  /// any decompression work can occur.
  void _preflightZipDirectory(Uint8List bytes) {
    final data = ByteData.sublistView(bytes);
    const eocdSignature = 0x06054b50;
    const centralSignature = 0x02014b50;
    const localSignature = 0x04034b50;

    int? eocdOffset;
    final searchStart = bytes.length > 65557 ? bytes.length - 65557 : 0;
    for (var offset = bytes.length - 22; offset >= searchStart; offset--) {
      if (data.getUint32(offset, Endian.little) == eocdSignature) {
        final commentLength = data.getUint16(offset + 20, Endian.little);
        if (offset + 22 + commentLength == bytes.length) {
          eocdOffset = offset;
          break;
        }
      }
    }
    if (eocdOffset == null) {
      throw const FormatException(
        'The ZIP end directory is missing or invalid.',
      );
    }

    final end = eocdOffset;
    final diskNumber = data.getUint16(end + 4, Endian.little);
    final centralDisk = data.getUint16(end + 6, Endian.little);
    final diskEntries = data.getUint16(end + 8, Endian.little);
    final entryCount = data.getUint16(end + 10, Endian.little);
    final centralSize = data.getUint32(end + 12, Endian.little);
    final centralOffset = data.getUint32(end + 16, Endian.little);

    if (diskNumber != 0 ||
        centralDisk != 0 ||
        diskEntries != entryCount ||
        entryCount == 0 ||
        entryCount > maximumEntries ||
        entryCount == 0xffff ||
        centralSize == 0xffffffff ||
        centralOffset == 0xffffffff ||
        centralOffset + centralSize != end) {
      throw const FormatException(
        'Multi-disk, ZIP64 or malformed backup archives are not supported.',
      );
    }

    final ranges = <({int start, int end})>[];
    final names = <String>{};
    var cursor = centralOffset;
    var expandedTotal = 0;

    for (var index = 0; index < entryCount; index++) {
      if (cursor + 46 > end ||
          data.getUint32(cursor, Endian.little) != centralSignature) {
        throw const FormatException('The ZIP central directory is malformed.');
      }

      final madeBy = data.getUint16(cursor + 4, Endian.little);
      final flags = data.getUint16(cursor + 8, Endian.little);
      final method = data.getUint16(cursor + 10, Endian.little);
      final compressedSize = data.getUint32(cursor + 20, Endian.little);
      final expandedSize = data.getUint32(cursor + 24, Endian.little);
      final nameLength = data.getUint16(cursor + 28, Endian.little);
      final extraLength = data.getUint16(cursor + 30, Endian.little);
      final commentLength = data.getUint16(cursor + 32, Endian.little);
      final diskStart = data.getUint16(cursor + 34, Endian.little);
      final externalAttributes = data.getUint32(cursor + 38, Endian.little);
      final localOffset = data.getUint32(cursor + 42, Endian.little);
      final recordEnd = cursor + 46 + nameLength + extraLength + commentLength;

      if (recordEnd > end ||
          nameLength == 0 ||
          diskStart != 0 ||
          compressedSize == 0xffffffff ||
          expandedSize == 0xffffffff ||
          localOffset == 0xffffffff ||
          (flags & 0x0001) != 0 ||
          (flags & 0x0040) != 0 ||
          (flags & 0x2000) != 0 ||
          (flags & ~0x080e) != 0 ||
          (method != 0 && method != 8)) {
        throw const FormatException(
          'The backup contains an encrypted, unsupported or malformed ZIP entry.',
        );
      }

      final nameBytes = bytes.sublist(cursor + 46, cursor + 46 + nameLength);
      final String path;
      try {
        path = utf8.decode(nameBytes, allowMalformed: false);
      } on FormatException {
        throw const FormatException('A ZIP entry name is not valid UTF-8.');
      }
      if (path.isEmpty ||
          path.startsWith('/') ||
          path.contains('\\') ||
          path.endsWith('/') ||
          path
              .split('/')
              .any((part) => part.isEmpty || part == '.' || part == '..') ||
          !names.add(path)) {
        throw const FormatException(
          'The backup contains an unsafe or duplicate ZIP entry.',
        );
      }
      if (path != 'manifest.json' && !supportedDatasetPaths.contains(path)) {
        throw FormatException('Unsupported backup entry: $path');
      }

      // Reject ZIP64 extra fields even when the 32-bit size fields look valid.
      var extraCursor = cursor + 46 + nameLength;
      final extraEnd = extraCursor + extraLength;
      while (extraCursor < extraEnd) {
        if (extraCursor + 4 > extraEnd) {
          throw const FormatException('A ZIP extra field is malformed.');
        }
        final extraId = data.getUint16(extraCursor, Endian.little);
        final extraSize = data.getUint16(extraCursor + 2, Endian.little);
        extraCursor += 4;
        if (extraCursor + extraSize > extraEnd || extraId == 0x0001) {
          throw const FormatException(
            'ZIP64 or malformed ZIP extra fields are not supported.',
          );
        }
        extraCursor += extraSize;
      }

      final hostSystem = madeBy >> 8;
      final unixMode = (externalAttributes >> 16) & 0xffff;
      final fileType = unixMode & 0xf000;
      final dosAttributes = externalAttributes & 0xffff;
      if ((hostSystem == 3 && fileType != 0 && fileType != 0x8000) ||
          (dosAttributes & 0x10) != 0) {
        throw const FormatException(
          'The backup contains a directory or non-regular ZIP entry.',
        );
      }

      if (expandedSize > maximumUncompressedBytes ||
          compressedSize > maximumArchiveBytes) {
        throw const FormatException(
          'A backup entry exceeds the archive size limits.',
        );
      }
      expandedTotal += expandedSize;
      if (expandedTotal > maximumUncompressedBytes) {
        throw const FormatException(
          'The backup exceeds the 64 MiB uncompressed size limit.',
        );
      }
      if (expandedSize > 0 &&
          (compressedSize == 0 ||
              expandedSize > compressedSize * maximumCompressionRatio)) {
        throw const FormatException(
          'The backup contains an implausible compression ratio.',
        );
      }

      if (localOffset + 30 > centralOffset ||
          data.getUint32(localOffset, Endian.little) != localSignature) {
        throw const FormatException('A ZIP local file header is invalid.');
      }
      final localFlags = data.getUint16(localOffset + 6, Endian.little);
      final localMethod = data.getUint16(localOffset + 8, Endian.little);
      final localCompressed = data.getUint32(localOffset + 18, Endian.little);
      final localExpanded = data.getUint32(localOffset + 22, Endian.little);
      final localNameLength = data.getUint16(localOffset + 26, Endian.little);
      final localExtraLength = data.getUint16(localOffset + 28, Endian.little);
      final localDataStart =
          localOffset + 30 + localNameLength + localExtraLength;
      final localDataEnd = localDataStart + compressedSize;

      if (localDataStart > centralOffset ||
          localDataEnd > centralOffset ||
          localFlags != flags ||
          localMethod != method ||
          localNameLength != nameLength ||
          !_bytesEqual(bytes, localOffset + 30, nameBytes) ||
          ((flags & 0x0008) == 0 &&
              (localCompressed != compressedSize ||
                  localExpanded != expandedSize)) ||
          ((flags & 0x0008) != 0 &&
              ((localCompressed != 0 && localCompressed != compressedSize) ||
                  (localExpanded != 0 && localExpanded != expandedSize)))) {
        throw const FormatException(
          'A ZIP local header does not match its central directory entry.',
        );
      }

      var occupiedEnd = localDataEnd;
      if ((flags & 0x0008) != 0) {
        // Data descriptors may be present after compressed bytes. They must
        // remain inside the file-data area and not overlap the central index.
        if (occupiedEnd + 12 > centralOffset) {
          throw const FormatException('A ZIP data descriptor is truncated.');
        }
        if (data.getUint32(occupiedEnd, Endian.little) == 0x08074b50) {
          occupiedEnd += 4;
        }
        if (occupiedEnd + 12 > centralOffset) {
          throw const FormatException('A ZIP data descriptor is truncated.');
        }
        occupiedEnd += 12;
      }
      ranges.add((start: localOffset, end: occupiedEnd));

      cursor = recordEnd;
    }

    if (cursor != end) {
      throw const FormatException(
        'The ZIP central directory has trailing data.',
      );
    }

    ranges.sort((a, b) => a.start.compareTo(b.start));
    for (var index = 1; index < ranges.length; index++) {
      if (ranges[index].start < ranges[index - 1].end) {
        throw const FormatException('ZIP entries overlap in the archive.');
      }
    }
  }

  bool _bytesEqual(Uint8List source, int offset, List<int> expected) {
    if (offset < 0 || offset + expected.length > source.length) return false;
    for (var index = 0; index < expected.length; index++) {
      if (source[offset + index] != expected[index]) return false;
    }
    return true;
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
Formatted 1 file (1 changed) in 0.01 seconds.
##[group]Run 
