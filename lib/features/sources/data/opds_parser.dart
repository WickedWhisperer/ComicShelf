import 'package:xml/xml.dart';

import 'opds_catalog.dart';

class OpdsParser {
  const OpdsParser();

  Uri parseSearchTemplate(String xml, Uri descriptionUri, String query) {
    if (xml.length > 256 * 1024) {
      throw const FormatException('OpenSearch description exceeds 256 KiB.');
    }
    final document = XmlDocument.parse(xml);
    final url = document.descendants
        .whereType<XmlElement>()
        .where((element) => element.localName == 'Url')
        .where(
          (element) =>
              (element.getAttribute('type') ?? '').contains('atom+xml'),
        )
        .firstOrNull;
    final template = url?.getAttribute('template');
    if (template == null || template.isEmpty) {
      throw const FormatException(
        'OpenSearch description has no Atom URL template.',
      );
    }
    final expanded = template
        .replaceAll('{searchTerms}', Uri.encodeQueryComponent(query))
        .replaceAll('{startIndex}', '1')
        .replaceAll('{count}', '20');
    final target = descriptionUri.resolve(expanded);
    if (target.scheme != 'https' ||
        target.host != descriptionUri.host ||
        target.userInfo.isNotEmpty ||
        target.hasFragment) {
      throw const FormatException(
        'OpenSearch template resolves outside the source host.',
      );
    }
    return target;
  }

  OpdsCatalog parse(String xml, Uri documentUri) {
    if (xml.length > 2 * 1024 * 1024) {
      throw const FormatException('OPDS document exceeds the 2 MiB limit.');
    }
    final document = XmlDocument.parse(xml);
    final root = document.rootElement;
    if (root.localName != 'feed') {
      throw const FormatException('The OPDS document is not an Atom feed.');
    }

    String? textOf(XmlElement element, String name) {
      for (final child in element.childElements) {
        if (child.localName == name) return child.innerText.trim();
      }
      return null;
    }

    DateTime? dateOf(String? value) =>
        value == null ? null : DateTime.tryParse(value);

    Uri? linkUri(String? href) {
      if (href == null || href.trim().isEmpty) return null;
      final resolved = documentUri.resolve(href.trim());
      if (resolved.scheme != 'https' && resolved.scheme != 'http') return null;
      return resolved;
    }

    OpdsLink? parseLink(XmlElement element) {
      final href = linkUri(element.getAttribute('href'));
      if (href == null) return null;
      final length = int.tryParse(element.getAttribute('length') ?? '');
      return OpdsLink(
        href: href,
        rel: element.getAttribute('rel') ?? 'alternate',
        mediaType: element.getAttribute('type'),
        title: element.getAttribute('title'),
        length: length != null && length >= 0 ? length : null,
      );
    }

    final links = root.childElements
        .where((element) => element.localName == 'link')
        .map(parseLink)
        .whereType<OpdsLink>()
        .toList(growable: false);

    final entries = <OpdsEntry>[];
    for (final element in root.childElements.where(
      (element) => element.localName == 'entry',
    )) {
      final id = textOf(element, 'id');
      final title = textOf(element, 'title');
      if (id == null || id.isEmpty || title == null || title.isEmpty) continue;
      final entryLinks = element.childElements
          .where((child) => child.localName == 'link')
          .map(parseLink)
          .whereType<OpdsLink>()
          .toList(growable: false);
      final authors = element.childElements
          .where((child) => child.localName == 'author')
          .map((author) => textOf(author, 'name'))
          .whereType<String>()
          .where((name) => name.isNotEmpty)
          .toList(growable: false);
      entries.add(
        OpdsEntry(
          id: id,
          title: title,
          subtitle: textOf(element, 'content') ?? textOf(element, 'summary'),
          updated: dateOf(textOf(element, 'updated')),
          authors: authors,
          links: entryLinks,
        ),
      );
    }

    Uri? findRel(String rel) =>
        links.where((link) => link.rel == rel).firstOrNull?.href;

    return OpdsCatalog(
      title: textOf(root, 'title') ?? 'OPDS catalogue',
      id: textOf(root, 'id'),
      updated: dateOf(textOf(root, 'updated')),
      entries: entries,
      navigationLinks: links
          .where(
            (link) =>
                link.rel == 'subsection' ||
                link.rel == 'http://opds-spec.org/shelf' ||
                link.rel == 'http://opds-spec.org/group',
          )
          .toList(growable: false),
      next: findRel('next'),
      previous: findRel('previous'),
      start: findRel('start'),
      search: findRel('search'),
    );
  }
}
