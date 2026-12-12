// ComicVault files are metadata-only; comic archive bytes are never included.
import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart' as crypto;

class ComicVaultSnapshot {
  const ComicVaultSnapshot({
    required this.createdAt,
    required this.appVersion,
    required this.sections,
  });

  final DateTime createdAt;
  final String appVersion;
  final Map<String, List<Map<String, Object?>>> sections;
}

class ComicVaultBackupPreview {
  const ComicVaultBackupPreview({
    required this.snapshot,
    required this.sectionCounts,
    required this.archiveBytes,
  });

  final ComicVaultSnapshot snapshot;
  final Map<String, int> sectionCounts;
  final int archiveBytes;
}

class ComicVaultBackupCodec {
  const ComicVaultBackupCodec();

  static const String formatName = 'comicvault';
  static const int formatVersion = 1;
  static const int maximumArchiveBytes = 64 * 1024 * 1024;
  static const int maximumExpandedBytes = 128 * 1024 * 1024;
  static const int maximumSectionBytes = 32 * 1024 * 1024;
  static const int maximumSections = 12;
  static const int maximumRowsPerSection = 50000;

  static const Map<String, Set<String>> _allowedFields = {
    'categories': {'id', 'name', 'position', 'isHidden', 'createdAt'},
    'readingProgress': {'comicFingerprint', 'pageIndex', 'updatedAt'},
    'bookmarks': {'comicFingerprint', 'pageIndex', 'label', 'createdAt'},
    'seriesState': {
      'seriesExternalIds',
      'readingStatus',
      'startedAt',
      'completedAt',
      'rating',
      'notes',
      'isInLibrary',
      'addedAt',
      'updatedAt',
    },
    'issueState': {
      'issueExternalIds',
      'readStatus',
      'currentPage',
      'progress',
      'readAt',
      'rating',
      'notes',
      'ownershipStatus',
      'ownedFormat',
      'condition',
      'grade',
      'purchasePriceMinor',
      'purchaseCurrency',
      'purchaseStore',
      'purchaseDate',
      'isInCollection',
      'updatedAt',
    },
    'readingLists': {
      'listKey',
      'title',
      'description',
      'createdAt',
      'updatedAt',
    },
    'readingListItems': {'listKey', 'issueExternalIds', 'position', 'notes'},
    'metadataOverrides': {
      'comicFingerprint',
      'title',
      'series',
      'issueNumber',
      'volume',
      'publisher',
      'summary',
      'year',
      'updatedAt',
    },
    'readSessions': {
      'issueExternalIds',
      'startedAt',
      'endedAt',
      'startPage',
      'endPage',
      'durationSeconds',
    },
  };

  Uint8List encode(ComicVaultSnapshot snapshot) {
    _validateSnapshot(snapshot);

    final archive = Archive();
    final sectionManifest = <Map<String, Object?>>[];

    final sectionNames = snapshot.sections.keys.toList()..sort();
    for (final sectionName in sectionNames) {
      final rows = snapshot.sections[sectionName]!;
      final path = 'data/$sectionName.json';
      final bytes = Uint8List.fromList(utf8.encode(jsonEncode(rows)));
      if (bytes.length > maximumSectionBytes) {
        throw const FormatException('A backup section exceeds the size limit.');
      }
      archive.addFile(ArchiveFile(path, bytes.length, bytes));
      sectionManifest.add({
        'name': sectionName,
        'file': path,
        'count': rows.length,
        'sha256': crypto.sha256.convert(bytes).toString(),
      });
    }

    final manifest = {
      'format': formatName,
      'formatVersion': formatVersion,
      'createdAt': snapshot.createdAt.toUtc().toIso8601String(),
      'appVersion': snapshot.appVersion,
      'sections': sectionManifest,
    };
    final manifestBytes = Uint8List.fromList(utf8.encode(jsonEncode(manifest)));
    archive.addFile(
      ArchiveFile('manifest.json', manifestBytes.length, manifestBytes),
    );

    final encoded = ZipEncoder().encode(archive);
    if (encoded == null || encoded.length > maximumArchiveBytes) {
      throw const FormatException(
        'The ComicVault backup exceeds the archive limit.',
      );
    }
    return Uint8List.fromList(encoded);
  }

  ComicVaultBackupPreview inspect(Uint8List bytes) {
    if (bytes.isEmpty || bytes.length > maximumArchiveBytes) {
      throw const FormatException(
        'The selected ComicVault file is empty or too large.',
      );
    }

    late Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes);
    } catch (_) {
      throw const FormatException('The ComicVault archive is corrupt.');
    }
    if (archive.files.isEmpty || archive.files.length > maximumSections + 1) {
      throw const FormatException(
        'The ComicVault archive has an invalid file count.',
      );
    }

    var expandedBytes = 0;
    final files = <String, Uint8List>{};
    for (final entry in archive.files) {
      final path = entry.name.replaceAll('\\', '/');
      if (!entry.isFile ||
          path.startsWith('/') ||
          path.split('/').any((part) => part == '..') ||
          path.contains('\u0000') ||
          files.containsKey(path)) {
        throw const FormatException(
          'The ComicVault archive contains an unsafe entry.',
        );
      }
      if (entry.size < 0 ||
          entry.size > maximumSectionBytes ||
          expandedBytes + entry.size > maximumExpandedBytes) {
        throw const FormatException(
          'The ComicVault archive expands beyond its size limit.',
        );
      }
      final content = entry.readBytes();
      if (content == null) {
        throw const FormatException(
          'A ComicVault archive entry could not be read.',
        );
      }
      expandedBytes += content.length;
      if (content.length > maximumSectionBytes ||
          expandedBytes > maximumExpandedBytes) {
        throw const FormatException(
          'The ComicVault archive expands beyond its size limit.',
        );
      }
      files[path] = Uint8List.fromList(content);
    }

    final manifestBytes = files['manifest.json'];
    if (manifestBytes == null || manifestBytes.length > 1024 * 1024) {
      throw const FormatException(
        'The ComicVault manifest is missing or too large.',
      );
    }
    final manifestValue = jsonDecode(utf8.decode(manifestBytes));
    if (manifestValue is! Map<String, dynamic> ||
        manifestValue['format'] != formatName ||
        manifestValue['formatVersion'] != formatVersion) {
      throw const FormatException(
        'The ComicVault format version is unsupported.',
      );
    }

    final createdAt = DateTime.tryParse(
      manifestValue['createdAt']?.toString() ?? '',
    );
    final appVersion = manifestValue['appVersion']?.toString().trim() ?? '';
    final rawSections = manifestValue['sections'];
    if (createdAt == null ||
        appVersion.isEmpty ||
        rawSections is! List ||
        rawSections.length > maximumSections) {
      throw const FormatException('The ComicVault manifest is invalid.');
    }

    final sections = <String, List<Map<String, Object?>>>{};
    final counts = <String, int>{};
    final expectedPaths = <String>{'manifest.json'};
    for (final rawSection in rawSections) {
      if (rawSection is! Map<String, dynamic>) {
        throw const FormatException(
          'A ComicVault section descriptor is invalid.',
        );
      }
      final name = rawSection['name']?.toString() ?? '';
      final path = rawSection['file']?.toString() ?? '';
      final count = rawSection['count'];
      final checksum = rawSection['sha256']?.toString() ?? '';
      if (!_allowedFields.containsKey(name) ||
          path != 'data/$name.json' ||
          count is! int ||
          count < 0 ||
          count > maximumRowsPerSection ||
          !expectedPaths.add(path)) {
        throw const FormatException(
          'A ComicVault section descriptor is invalid.',
        );
      }

      final sectionBytes = files[path];
      if (sectionBytes == null ||
          crypto.sha256.convert(sectionBytes).toString() != checksum) {
        throw const FormatException(
          'A ComicVault section failed checksum validation.',
        );
      }
      final decodedRows = jsonDecode(utf8.decode(sectionBytes));
      if (decodedRows is! List || decodedRows.length != count) {
        throw const FormatException(
          'A ComicVault section has an invalid row count.',
        );
      }
      final rows = <Map<String, Object?>>[];
      for (final decodedRow in decodedRows) {
        if (decodedRow is! Map) {
          throw const FormatException('A ComicVault row is not a JSON object.');
        }
        final row = Map<String, Object?>.from(decodedRow);
        _validateRow(name, row);
        rows.add(row);
      }
      sections[name] = List.unmodifiable(rows);
      counts[name] = rows.length;
    }

    if (files.keys.toSet().difference(expectedPaths).isNotEmpty) {
      throw const FormatException(
        'The ComicVault archive contains unexpected files.',
      );
    }

    final snapshot = ComicVaultSnapshot(
      createdAt: createdAt.toUtc(),
      appVersion: appVersion,
      sections: Map.unmodifiable(sections),
    );
    return ComicVaultBackupPreview(
      snapshot: snapshot,
      sectionCounts: Map.unmodifiable(counts),
      archiveBytes: bytes.length,
    );
  }

  void _validateSnapshot(ComicVaultSnapshot snapshot) {
    if (snapshot.appVersion.trim().isEmpty ||
        snapshot.sections.length > maximumSections) {
      throw const FormatException('The ComicVault snapshot is invalid.');
    }
    for (final entry in snapshot.sections.entries) {
      if (entry.value.length > maximumRowsPerSection) {
        throw const FormatException(
          'A ComicVault section contains too many rows.',
        );
      }
      for (final row in entry.value) {
        _validateRow(entry.key, row);
      }
    }
  }

  void _validateRow(String sectionName, Map<String, Object?> row) {
    final allowed = _allowedFields[sectionName];
    if (allowed == null || row.keys.any((key) => !allowed.contains(key))) {
      throw const FormatException(
        'A ComicVault row contains unsupported fields.',
      );
    }
    _validateJsonValue(row);
  }

  void _validateJsonValue(Object? value) {
    if (value == null || value is String || value is num || value is bool) {
      return;
    }
    if (value is List) {
      for (final item in value) {
        _validateJsonValue(item);
      }
      return;
    }
    if (value is Map<String, Object?>) {
      for (final item in value.values) {
        _validateJsonValue(item);
      }
      return;
    }
    throw const FormatException('A ComicVault row contains a non-JSON value.');
  }
}
