// ComicVault files are metadata-only; comic archive bytes are never included.
// The manifest stays compatible with the versioned project backup contract.
import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart' as crypto;

class ComicVaultSnapshot {
  const ComicVaultSnapshot({
    required this.createdAt,
    required this.appVersion,
    required this.databaseSchemaVersion,
    required this.sections,
  });

  final DateTime createdAt;
  final String appVersion;
  final int databaseSchemaVersion;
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

  static const String formatName = 'comicvault-backup';
  static const int formatVersion = 1;
  static const int maximumArchiveBytes = 64 * 1024 * 1024;
  static const int maximumExpandedBytes = 128 * 1024 * 1024;
  static const int maximumSectionBytes = 32 * 1024 * 1024;
  static const int maximumSections = 10;
  static const int maximumRowsPerSection = 50000;

  static const List<String> excludedData = [
    'comicFiles',
    'sourceCredentials',
    'oauthTokens',
  ];

  static const Map<String, Set<String>> _allowedFields = {
    'publishers': {
      'id',
      'name',
      'sortName',
      'websiteUrl',
      'description',
      'externalIds',
      'createdAt',
      'updatedAt',
    },
    'series': {
      'id',
      'title',
      'sortTitle',
      'publisherId',
      'imprint',
      'yearStart',
      'yearEnd',
      'volume',
      'description',
      'externalIds',
      'createdAt',
      'updatedAt',
    },
    'issues': {
      'id',
      'seriesId',
      'issueNumber',
      'variantTitle',
      'coverDate',
      'description',
      'barcode',
      'externalIds',
      'pageCount',
      'format',
      'createdAt',
      'updatedAt',
    },
    'user_library': {
      'seriesExternalIds',
      'issueExternalIds',
      'categoryId',
      'sortOrder',
      'isPinned',
      'addedAt',
    },
    'tracking': {
      'seriesExternalIds',
      'issueExternalIds',
      'readingStatus',
      'readStatus',
      'currentPage',
      'progress',
      'readAt',
      'rating',
      'ownershipStatus',
      'ownedFormat',
      'condition',
      'grade',
      'purchasePriceMinor',
      'purchaseCurrency',
      'purchaseStore',
      'purchaseDate',
      'notes',
      'startedAt',
      'completedAt',
      'updatedAt',
    },
    'read_sessions': {
      'issueExternalIds',
      'startedAt',
      'endedAt',
      'startPage',
      'endPage',
      'durationSeconds',
    },
    'bookmarks': {
      'issueExternalIds',
      'comicFingerprint',
      'pageIndex',
      'label',
      'createdAt',
    },
    'lists': {'listKey', 'title', 'description', 'createdAt', 'updatedAt'},
    'settings': {'key', 'value', 'updatedAt'},
    'source_repositories': {
      'repositoryId',
      'name',
      'url',
      'enabled',
      'createdAt',
      'updatedAt',
    },
  };

  static const Set<String> _allowedSettingKeys = {
    'appearance.themeMode',
    'appearance.accentColor',
    'reader.defaultDirection',
    'reader.defaultPageMode',
    'reader.doublePage',
    'reader.background',
    'reader.zoomMode',
    'reader.volumeKeys',
    'reader.keepScreenOn',
    'library.defaultView',
    'library.sortOrder',
    'library.showUnreadCount',
    'tracking.completionThreshold',
  };

  Uint8List encode(ComicVaultSnapshot snapshot) {
    _validateSnapshot(snapshot);

    final archive = Archive();
    final checksums = <String, String>{};
    final rowCounts = <String, int>{};
    final sectionNames = snapshot.sections.keys.toList()..sort();

    for (final sectionName in sectionNames) {
      final rows = snapshot.sections[sectionName]!;
      final path = 'data/$sectionName.json';
      final bytes = Uint8List.fromList(utf8.encode(jsonEncode(rows)));
      if (bytes.length > maximumSectionBytes) {
        throw const FormatException('A backup section exceeds the size limit.');
      }
      archive.addFile(ArchiveFile(path, bytes.length, bytes));
      checksums[path] = crypto.sha256.convert(bytes).toString();
      rowCounts[path] = rows.length;
    }

    final manifest = {
      'format': formatName,
      'formatVersion': formatVersion,
      'createdAt': snapshot.createdAt.toUtc().toIso8601String(),
      'appVersion': snapshot.appVersion,
      'databaseSchemaVersion': snapshot.databaseSchemaVersion,
      'includes': _includedGroups(snapshot.sections.keys),
      'excludes': excludedData,
      'checksums': checksums,
      'rowCounts': rowCounts,
    };
    final manifestBytes = Uint8List.fromList(utf8.encode(jsonEncode(manifest)));
    archive.addFile(
      ArchiveFile('manifest.json', manifestBytes.length, manifestBytes),
    );

    final encoded = ZipEncoder().encode(archive);
    if (encoded.length > maximumArchiveBytes) {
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
    final schemaVersion = manifestValue['databaseSchemaVersion'];
    final includes = manifestValue['includes'];
    final excludes = manifestValue['excludes'];
    final checksums = manifestValue['checksums'];
    final rowCounts = manifestValue['rowCounts'];

    if (createdAt == null ||
        appVersion.isEmpty ||
        schemaVersion is! int ||
        schemaVersion < 1 ||
        includes is! List ||
        excludes is! List ||
        excludes.map((value) => value.toString()).toList().join('|') !=
            excludedData.join('|') ||
        checksums is! Map<String, dynamic> ||
        rowCounts is! Map<String, dynamic>) {
      throw const FormatException('The ComicVault manifest is invalid.');
    }

    final sections = <String, List<Map<String, Object?>>>{};
    final counts = <String, int>{};
    final expectedPaths = <String>{'manifest.json'};
    for (final entry in checksums.entries) {
      final path = entry.key;
      final name = _sectionNameForPath(path);
      final checksum = entry.value?.toString() ?? '';
      final count = rowCounts[path];
      if (name == null ||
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

    if (rowCounts.length != checksums.length ||
        files.keys.toSet().difference(expectedPaths).isNotEmpty ||
        _includedGroups(sections.keys).join('|') !=
            includes.map((value) => value.toString()).toList().join('|')) {
      throw const FormatException(
        'The ComicVault archive contents do not match its manifest.',
      );
    }

    final snapshot = ComicVaultSnapshot(
      createdAt: createdAt.toUtc(),
      appVersion: appVersion,
      databaseSchemaVersion: schemaVersion,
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
        snapshot.databaseSchemaVersion < 1 ||
        snapshot.sections.length > maximumSections) {
      throw const FormatException('The ComicVault snapshot is invalid.');
    }
    for (final entry in snapshot.sections.entries) {
      if (!_allowedFields.containsKey(entry.key) ||
          entry.value.length > maximumRowsPerSection) {
        throw const FormatException(
          'The ComicVault snapshot contains an unsupported section.',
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
    if (sectionName == 'settings') {
      final key = row['key'];
      if (key is! String || !_allowedSettingKeys.contains(key)) {
        throw const FormatException(
          'A ComicVault backup contains an unsupported setting.',
        );
      }
    }
    if (sectionName == 'source_repositories') {
      final rawUrl = row['url'];
      final uri = rawUrl is String ? Uri.tryParse(rawUrl) : null;
      if (uri == null ||
          uri.scheme != 'https' ||
          uri.host.isEmpty ||
          uri.userInfo.isNotEmpty ||
          uri.hasQuery ||
          uri.hasFragment) {
        throw const FormatException(
          'A source repository URL is not safe to back up.',
        );
      }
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

  String? _sectionNameForPath(String path) {
    if (!path.startsWith('data/') || !path.endsWith('.json')) return null;
    final name = path.substring(5, path.length - 5);
    return _allowedFields.containsKey(name) ? name : null;
  }

  List<String> _includedGroups(Iterable<String> sectionNames) {
    final sections = sectionNames.toSet();
    final groups = <String>[];
    if (sections.any(
      (name) =>
          {'publishers', 'series', 'issues', 'user_library'}.contains(name),
    )) {
      groups.add('library');
    }
    if (sections.contains('tracking') || sections.contains('read_sessions')) {
      groups.add('tracking');
    }
    if (sections.contains('bookmarks')) groups.add('bookmarks');
    if (sections.contains('lists')) groups.add('lists');
    if (sections.contains('settings')) groups.add('settings');
    if (sections.contains('source_repositories')) {
      groups.add('sourceRepositories');
    }
    return groups;
  }
}
