import '../../library/data/comic_shelf_database.dart';
import 'supabase_auth_client.dart';
import 'sync_database_extension.dart';

enum SyncAccountLinkChoice {
  uploadLocalAndMerge,
  downloadCloud,
  keepSeparate;

  String get label => switch (this) {
    SyncAccountLinkChoice.uploadLocalAndMerge => 'Upload local and merge',
    SyncAccountLinkChoice.downloadCloud => 'Download cloud library',
    SyncAccountLinkChoice.keepSeparate => 'Keep profiles separate',
  };

  String get description => switch (this) {
    SyncAccountLinkChoice.uploadLocalAndMerge =>
      'Preserve local records and merge them with the account when sync is enabled.',
    SyncAccountLinkChoice.downloadCloud =>
      'Download cloud data after safe restore and merge preview are available.',
    SyncAccountLinkChoice.keepSeparate =>
      'Do not link this local profile to the signed-in account.',
  };

  static SyncAccountLinkChoice? fromStorage(String? value) {
    for (final choice in values) {
      if (choice.name == value) return choice;
    }
    return null;
  }
}

class SyncAccountLinkPreview {
  const SyncAccountLinkPreview({
    required this.localCounts,
    required this.cloudEventCount,
  });

  final Map<String, int> localCounts;
  final int cloudEventCount;

  int get localRecordCount =>
      localCounts.values.fold(0, (total, count) => total + count);
}

class SyncAccountLinkRequiredException implements Exception {
  const SyncAccountLinkRequiredException();

  @override
  String toString() =>
      'Choose a first-sync option before syncing this account.';
}

class SyncAccountLinkSeparateException implements Exception {
  const SyncAccountLinkSeparateException();

  @override
  String toString() =>
      'This local profile is configured to stay separate.';
}

class SyncAccountLinkModeUnavailableException implements Exception {
  const SyncAccountLinkModeUnavailableException();

  @override
  String toString() =>
      'Downloading the cloud library is unavailable until safe restore and merge preview are implemented.';
}

/// Enforces the first-link decision before any transport request is made.
class SyncAccountLinkPolicy {
  const SyncAccountLinkPolicy._();

  static SyncAccountLinkChoice requireTransportPermission(
    String? storedChoice,
  ) {
    final choice = SyncAccountLinkChoice.fromStorage(storedChoice);
    if (choice == null) {
      throw const SyncAccountLinkRequiredException();
    }

    switch (choice) {
      case SyncAccountLinkChoice.uploadLocalAndMerge:
        return choice;
      case SyncAccountLinkChoice.downloadCloud:
        throw const SyncAccountLinkModeUnavailableException();
      case SyncAccountLinkChoice.keepSeparate:
        throw const SyncAccountLinkSeparateException();
    }
  }
}

class SyncAccountLinkService {
  const SyncAccountLinkService({
    required this.database,
    required this.authClient,
  });

  final ComicShelfDatabase database;
  final SupabaseAuthClient authClient;

  Future<SyncAccountLinkPreview> loadPreview() async {
    final localCounts = await database.getSyncableLocalRecordCounts();
    final cloudEventCount = await authClient.fetchCloudEventCount();
    return SyncAccountLinkPreview(
      localCounts: localCounts,
      cloudEventCount: cloudEventCount,
    );
  }

  Future<SyncAccountLinkChoice?> getSavedChoice(String userId) async {
    final value = await database.getSyncAccountLinkChoice(userId);
    return SyncAccountLinkChoice.fromStorage(value);
  }

  Future<void> saveChoice({
    required String userId,
    required SyncAccountLinkChoice choice,
  }) {
    return database.saveSyncAccountLinkChoice(
      userId: userId,
      choice: choice.name,
    );
  }
}
