import '../domain/catalogue_models.dart';

/// Maps the currently documented GCD REST v1 payload shape.
///
/// GCD explicitly describes its API fields and response format as unstable.
/// Keep these field names isolated here and update the adapter version when
/// upstream changes are reviewed. This mapper performs no network requests.
class GcdMetadataAdapter {
  const GcdMetadataAdapter();

  static const adapterVersion = 'gcd-rest-v1-mapping-1';
  static const provider = 'gcd';
  static const licenseId = 'CC-BY-SA-4.0';

  GcdMappedSeries mapSeries(
    Map<String, dynamic> json, {
    required String localId,
  }) {
    final name = _requiredText(json, 'name');
    final externalId = _externalId(json);
    final publisher = _textOrNamedValue(json['publisher']);
    final startYear = _integer(json['year_began']);
    final endYear = _integer(json['year_ended']);

    return GcdMappedSeries(
      publisherName: publisher,
      series: ComicSeries(
        id: localId,
        title: name,
        sortTitle: name,
        startYear: startYear,
        endYear: endYear,
        publicationStatus: endYear == null ? 'unknown' : 'ended',
      ),
      externalId: externalId,
      sourceUrl: _optionalText(json['api_url']),
      licenseId: licenseId,
      adapterVersion: adapterVersion,
    );
  }

  GcdMappedIssue mapIssue(
    Map<String, dynamic> json, {
    required String localId,
    required String localSeriesId,
  }) {
    final displayNumber = _requiredText(json, 'number');
    final externalId = _externalId(json);
    final barcode = _optionalText(json['barcode']);
    final isbn = _optionalText(json['isbn']);

    return GcdMappedIssue(
      issue: ComicIssue(
        id: localId,
        seriesId: localSeriesId,
        displayNumber: displayNumber,
        title: _optionalText(json['title']),
        coverDate: _optionalText(json['publication_date']),
        storeDate: _optionalText(json['on_sale_date']),
        releaseDate: _optionalText(json['key_date']),
        pageCount: _integer(json['page_count']),
        barcode: barcode ?? isbn,
      ),
      externalId: externalId,
      sourceUrl: _optionalText(json['api_url']),
      licenseId: licenseId,
      adapterVersion: adapterVersion,
    );
  }

  String _requiredText(Map<String, dynamic> json, String key) {
    final value = _optionalText(json[key]);
    if (value == null) {
      throw FormatException('GCD payload is missing required field: $key');
    }
    return value;
  }

  String _externalId(Map<String, dynamic> json) {
    final explicitId = _optionalText(json['id']);
    if (explicitId != null) return explicitId;
    final url = _optionalText(json['api_url']);
    if (url != null) {
      final match = RegExp(r'/(\d+)/?$').firstMatch(url);
      if (match != null) return match.group(1)!;
    }
    throw const FormatException('GCD payload has no usable record ID.');
  }

  String? _textOrNamedValue(Object? value) {
    if (value is String) return value;
    if (value is Map<String, dynamic>) return _optionalText(value['name']);
    return null;
  }

  String? _optionalText(Object? value) {
    if (value is String && value.trim().isNotEmpty) return value.trim();
    if (value is num) return value.toString();
    return null;
  }

  int? _integer(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }
}

class GcdMappedSeries {
  const GcdMappedSeries({
    required this.series,
    this.publisherName,
    required this.externalId,
    required this.licenseId,
    required this.adapterVersion,
    this.sourceUrl,
  });

  final ComicSeries series;
  final String? publisherName;
  final String externalId;
  final String licenseId;
  final String adapterVersion;
  final String? sourceUrl;
}

class GcdMappedIssue {
  const GcdMappedIssue({
    required this.issue,
    required this.externalId,
    required this.licenseId,
    required this.adapterVersion,
    this.sourceUrl,
  });

  final ComicIssue issue;
  final String externalId;
  final String licenseId;
  final String adapterVersion;
  final String? sourceUrl;
}
