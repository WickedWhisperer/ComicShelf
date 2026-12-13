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
    SyncAccountLinkChoice.uploadLocalAndMerge => 'Preserve local records and merge them with the account when sync is enabled.',
    SyncAccountLinkChoice.downloadCloud =>
      'Use the account library on this device when sync is enabled.',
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
