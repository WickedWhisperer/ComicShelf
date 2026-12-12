import 'package:xml/xml.dart';

import '../domain/comic_info_metadata.dart';

class ComicInfoParser {
  static const int maximumXmlBytes = 1024 * 1024;

  static const Set<String> _knownFields = {
    'Title',
    'Series',
    'Number',
    'Count',
    'Volume',
    'AlternateSeries',
    'AlternateNumber',
    'AlternateCount',
    'Summary',
    'Notes',
    'Year',
    'Month',
    'Day',
    'Writer',
    'Penciller',
    'Inker',
    'Colorist',
    'Letterer',
    'CoverArtist',
    'Editor',
    'Translator',
    'Publisher',
    'Imprint',
    'Genre',
    'Web',
    'PageCount',
    'LanguageISO',
    'Format',
    'BlackAndWhite',
    'Manga',
    'Characters',
    'Teams',
    'Locations',
    'MainCharacterOrTeam',
    'ScanInformation',
    'StoryArc',
    'StoryArcNumber',
    'SeriesGroup',
    'AgeRating',
    'CommunityRating',
    'GTIN',
    'Tags',
  };

  ComicInfoParseResult parse(String xml) {
    if (xml.length > maximumXmlBytes) {
      return const ComicInfoParseResult(
        warning: 'ComicInfo.xml exceeded the 1 MiB metadata limit.',
      );
    }

    final upper = xml.toUpperCase();
    if (upper.contains('<!DOCTYPE') || upper.contains('<!ENTITY')) {
      return const ComicInfoParseResult(
        warning: 'ComicInfo.xml contains a prohibited DTD or entity declaration.',
      );
    }

    try {
      final document = XmlDocument.parse(xml);
      final root = document.rootElement;
      if (root.name.local.toLowerCase() != 'comicinfo') {
        return const ComicInfoParseResult(
          warning: 'ComicInfo.xml has an unexpected root element.',
        );
      }

      final fields = <String, String>{};
      for (final element in root.childElements) {
        final name = element.name.local;
        if (name == 'Pages') continue;
        final value = element.innerText.trim();
        if (value.isNotEmpty) {
          // Preserve unknown fields as well as known schema fields.
          fields[name] = value;
        }
      }

      final pages = <ComicInfoPage>[];
      final pagesElement = root.childElements
          .where((element) => element.name.local == 'Pages')
          .firstOrNull;
      if (pagesElement != null) {
        for (final page in pagesElement.childElements) {
          if (page.name.local != 'Page') continue;
          final imageValue = page.getAttribute('Image');
          final imageIndex = int.tryParse(imageValue ?? '');
          if (imageIndex == null || imageIndex < 0) continue;
          pages.add(
            ComicInfoPage(
              imageIndex: imageIndex,
              type: page.getAttribute('Type'),
              doublePage: _parseBoolean(page.getAttribute('DoublePage')),
            ),
          );
        }
      }

      // The known-field set documents the supported mapping contract. Unknown
      // values intentionally remain in fields for forward compatibility.
      fields.removeWhere((key, _) => key.isEmpty || key == 'Pages');
      return ComicInfoParseResult(
        metadata: ComicInfoMetadata(
          fields: Map.unmodifiable(fields),
          pages: List.unmodifiable(pages),
          rawXml: xml,
        ),
      );
    } on XmlException {
      return const ComicInfoParseResult(
        warning: 'ComicInfo.xml is malformed; the comic can still be imported.',
      );
    } on FormatException {
      return const ComicInfoParseResult(
        warning: 'ComicInfo.xml contains invalid text; the comic can still be imported.',
      );
    }
  }

  bool _parseBoolean(String? value) {
    return value?.toLowerCase() == 'true' || value == '1';
  }
}
