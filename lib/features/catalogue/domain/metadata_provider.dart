enum MetadataRecordKind { series, issue, collectedEdition }

class ArtworkProvenance {
  const ArtworkProvenance({
    required this.source,
    required this.sourceUrl,
    this.licenseId,
    this.attribution,
    this.cachePolicy,
  });

  final String source;
  final String sourceUrl;
  final String? licenseId;
  final String? attribution;
  final String? cachePolicy;
}

class ExternalMetadataCandidate {
  const ExternalMetadataCandidate({
    required this.providerId,
    required this.externalId,
    required this.kind,
    required this.title,
    required this.sourceUrl,
    required this.retrievedAt,
    this.attribution,
    this.apiVersion,
    this.mappingVersion,
    this.artworkProvenance,
    this.relatedExternalIds = const {},
    this.publisher,
    this.volume,
    this.startYear,
    this.endYear,
    this.displayNumber,
    this.isbn,
    this.publicationDate,
    this.pageCount,
    this.format,
    this.licenseId,
    this.description,
  });

  final String providerId;
  final String externalId;
  final MetadataRecordKind kind;
  final String title;
  final String sourceUrl;
  final DateTime retrievedAt;
  final String? attribution;
  final String? apiVersion;
  final String? mappingVersion;
  final ArtworkProvenance? artworkProvenance;
  final Map<String, String> relatedExternalIds;
  final String? publisher;
  final String? volume;
  final int? startYear;
  final int? endYear;
  final String? displayNumber;
  final String? isbn;
  final String? publicationDate;
  final int? pageCount;
  final String? format;
  final String? licenseId;
  final String? description;
}

abstract interface class ExternalMetadataProvider {
  String get id;
  String get displayName;
  bool get isEnabled;
  set isEnabled(bool value);
  Future<List<ExternalMetadataCandidate>> search(String query);
}

class MetadataSearchBatch {
  const MetadataSearchBatch({
    required this.candidates,
    required this.errors,
  });

  final List<ExternalMetadataCandidate> candidates;
  final Map<String, String> errors;
}

class MetadataProviderRegistry {
  MetadataProviderRegistry(Iterable<ExternalMetadataProvider> providers)
    : _providers = {for (final provider in providers) provider.id: provider};

  final Map<String, ExternalMetadataProvider> _providers;

  List<ExternalMetadataProvider> get providers =>
      List.unmodifiable(_providers.values);

  ExternalMetadataProvider? operator [](String id) => _providers[id];

  Future<List<ExternalMetadataCandidate>> searchEnabled(String query) async {
    final batch = await searchEnabledWithErrors(query);
    return batch.candidates;
  }

  Future<MetadataSearchBatch> searchEnabledWithErrors(String query) async {
    final normalized = query.trim();
    if (normalized.isEmpty) {
      return const MetadataSearchBatch(candidates: [], errors: {});
    }
    final enabled = _providers.values.where((provider) => provider.isEnabled);
    final outcomes = await Future.wait(
      enabled.map((provider) async {
        try {
          return (
            providerId: provider.id,
            candidates: await provider.search(normalized),
            error: null as String?,
          );
        } catch (error) {
          return (
            providerId: provider.id,
            candidates: const <ExternalMetadataCandidate>[],
            error: error.toString(),
          );
        }
      }),
    );
    return MetadataSearchBatch(
      candidates: outcomes
          .expand((outcome) => outcome.candidates)
          .toList(growable: false),
      errors: {
        for (final outcome in outcomes)
          if (outcome.error != null) outcome.providerId: outcome.error!,
      },
    );
  }}
