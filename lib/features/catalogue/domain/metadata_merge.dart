enum MetadataSourceKind {
  secondaryProvider,
  primaryProvider,
  comicInfo,
  userOverride,
}

class MetadataValue<T> {
  const MetadataValue({
    required this.value,
    required this.source,
    this.quality = 1,
  });

  final T value;
  final MetadataSourceKind source;
  final double quality;
}

class MetadataMergeResult<T> {
  const MetadataMergeResult({
    required this.value,
    required this.changed,
  });

  final MetadataValue<T>? value;
  final bool changed;
}

MetadataMergeResult<T> mergeMetadataField<T>({
  required MetadataValue<T>? current,
  required MetadataValue<T>? incoming,
}) {
  if (incoming == null) {
    return MetadataMergeResult(value: current, changed: false);
  }
  if (current == null) {
    return MetadataMergeResult(value: incoming, changed: true);
  }

  final currentPriority = current.source.index;
  final incomingPriority = incoming.source.index;
  if (incomingPriority > currentPriority ||
      (incomingPriority == currentPriority &&
          incoming.quality > current.quality)) {
    return MetadataMergeResult(value: incoming, changed: true);
  }
  return MetadataMergeResult(value: current, changed: false);
}
