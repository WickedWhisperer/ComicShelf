import 'dart:convert';

import '../domain/comic_source.dart';

class SourceEndpoint {
  const SourceEndpoint({required this.path, this.query = const {}});
  final String path;
  final Map<String, String> query;
}

class DeclarativeSourceManifest {
  const DeclarativeSourceManifest({
    required this.id,
    required this.name,
    required this.baseUri,
    required this.allowedHosts,
    required this.capabilities,
    required this.endpoints,
    this.language = 'und',
  });
  final String id;
  final String name;
  final Uri baseUri;
  final Set<String> allowedHosts;
  final Set<ComicSourceCapability> capabilities;
  final Map<String, SourceEndpoint> endpoints;
  final String language;

  factory DeclarativeSourceManifest.decode(String input) {
    if (input.length > 64 * 1024) {
      throw const FormatException('Source manifest exceeds 64 KiB.');
    }
    final decoded = jsonDecode(input);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Source manifest must be a JSON object.');
    }
    const allowedKeys = {
      'schemaVersion',
      'id',
      'name',
      'baseUrl',
      'language',
      'allowedHosts',
      'capabilities',
      'endpoints',
    };
    if (decoded.keys.any((key) => !allowedKeys.contains(key))) {
      throw const FormatException('Source manifest contains unknown fields.');
    }
    if (decoded['schemaVersion'] != 1) {
      throw const FormatException('Unsupported source manifest version.');
    }
    final id = decoded['id'],
        name = decoded['name'],
        baseUrl = decoded['baseUrl'];
    final language = decoded['language'] ?? 'und';
    if (id is! String ||
        !RegExp(r'^[a-z0-9][a-z0-9._-]{2,63}$').hasMatch(id) ||
        name is! String ||
        name.trim().isEmpty ||
        name.length > 80 ||
        baseUrl is! String ||
        language is! String ||
        language.length > 16) {
      throw const FormatException('Source identity fields are invalid.');
    }
    final baseUri = Uri.tryParse(baseUrl);
    if (baseUri == null ||
        baseUri.scheme != 'https' ||
        baseUri.host.isEmpty ||
        baseUri.userInfo.isNotEmpty ||
        baseUri.hasFragment) {
      throw const FormatException('Source baseUrl must be an HTTPS URL.');
    }
    final hostsValue = decoded['allowedHosts'];
    final capabilitiesValue = decoded['capabilities'];
    final endpointsValue = decoded['endpoints'];
    if (hostsValue is! List ||
        hostsValue.isEmpty ||
        hostsValue.length > 20 ||
        capabilitiesValue is! List ||
        endpointsValue is! Map<String, dynamic>) {
      throw const FormatException(
        'Source hosts, capabilities or endpoints are invalid.',
      );
    }
    final hosts = <String>{};
    for (final host in hostsValue) {
      if (host is! String ||
          host.isEmpty ||
          host.contains('/') ||
          host.contains(':') ||
          host.contains('*')) {
        throw const FormatException(
          'Source host allowlist contains an invalid host.',
        );
      }
      hosts.add(host.toLowerCase());
    }
    if (!hosts.contains(baseUri.host.toLowerCase())) {
      throw const FormatException('The base host must be in allowedHosts.');
    }
    final capabilities = <ComicSourceCapability>{};
    for (final item in capabilitiesValue) {
      if (item is! String) {
        throw const FormatException('Source capabilities must be strings.');
      }
      final match = ComicSourceCapability.values.where(
        (value) => value.name == item,
      );
      if (match.isEmpty) {
        throw const FormatException(
          'Source manifest requests an unknown capability.',
        );
      }
      capabilities.add(match.first);
    }
    const endpointNames = {'search', 'latest', 'series', 'issues', 'pages'};
    final endpoints = <String, SourceEndpoint>{};
    for (final entry in endpointsValue.entries) {
      if (!endpointNames.contains(entry.key) ||
          entry.value is! Map<String, dynamic>) {
        throw const FormatException('Source endpoint definition is invalid.');
      }
      final value = entry.value as Map<String, dynamic>;
      if (value.keys.any((key) => key != 'path' && key != 'query')) {
        throw const FormatException('Source endpoint contains unknown fields.');
      }
      final path = value['path'],
          query = value['query'] ?? const <String, dynamic>{};
      if (path is! String ||
          path.isEmpty ||
          path.length > 256 ||
          path.startsWith('/') ||
          path.contains(r'\') ||
          Uri.decodeComponent(path).split('/').any((part) => part == '..') ||
          Uri.decodeComponent(path).contains(String.fromCharCode(92)) ||
          path.contains('?') ||
          path.contains('#') ||
          query is! Map<String, dynamic>) {
        throw const FormatException(
          'Source endpoint path or query is invalid.',
        );
      }
      final queryMap = <String, String>{};
      for (final item in query.entries) {
        if (!RegExp(r'^[a-zA-Z][a-zA-Z0-9_-]{0,39}$').hasMatch(item.key) ||
            item.value is! String ||
            (item.value as String).length > 40 ||
            !{'query', 'page', 'seriesId', 'issueId'}.contains(item.value)) {
          throw const FormatException('Source query mapping is invalid.');
        }
        queryMap[item.key] = item.value as String;
      }
      endpoints[entry.key] = SourceEndpoint(path: path, query: queryMap);
    }
    if (capabilities.contains(ComicSourceCapability.search) &&
        !endpoints.containsKey('search')) {
      throw const FormatException(
        'Search capability requires a search endpoint.',
      );
    }
    if (capabilities.contains(ComicSourceCapability.latest) &&
        !endpoints.containsKey('latest')) {
      throw const FormatException(
        'Latest capability requires a latest endpoint.',
      );
    }
    return DeclarativeSourceManifest(
      id: id,
      name: name.trim(),
      baseUri: baseUri,
      allowedHosts: Set.unmodifiable(hosts),
      capabilities: Set.unmodifiable(capabilities),
      endpoints: Map.unmodifiable(endpoints),
      language: language,
    );
  }

  ComicSourceDescriptor get descriptor => ComicSourceDescriptor(
    id: id,
    name: name,
    baseUri: baseUri,
    capabilities: capabilities,
    language: language,
  );
}
