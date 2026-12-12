import 'package:flutter_test/flutter_test.dart';
import 'package:comic_shelf/features/sources/data/source_manifest.dart';

void main() {
  test('parses a versioned declarative GET manifest', () {
    final manifest = DeclarativeSourceManifest.decode('''
      {"schemaVersion":1,"id":"community.example","name":"Community Comics",
       "baseUrl":"https://catalog.example/api/","language":"en",
       "allowedHosts":["catalog.example"],"capabilities":["search","latest"],
       "endpoints":{"search":{"path":"search","query":{"q":"query","p":"page"}},
                    "latest":{"path":"latest"}}}
    ''');
    expect(manifest.descriptor.id, 'community.example');
    expect(manifest.capabilities.length, 2);
    expect(manifest.endpoints['search']?.query['q'], 'query');
  });

  test('rejects unknown fields, unsupported versions and unsafe endpoints', () {
    const base =
        '{"schemaVersion":1,"id":"community.example","name":"Community Comics",'
        '"baseUrl":"https://catalog.example/","allowedHosts":["catalog.example"],'
        '"capabilities":["search"],"endpoints":{"search":{"path":"search"}},'
        '"script":"arbitrary code"}';
    expect(() => DeclarativeSourceManifest.decode(base), throwsFormatException);
    final version = base
        .replaceAll('"schemaVersion":1', '"schemaVersion":2')
        .replaceAll(',"script":"arbitrary code"', '');
    expect(
      () => DeclarativeSourceManifest.decode(version),
      throwsFormatException,
    );
    final unsafe = base
        .replaceAll(',"script":"arbitrary code"', '')
        .replaceAll('"path":"search"', '"path":"../private"');
    expect(
      () => DeclarativeSourceManifest.decode(unsafe),
      throwsFormatException,
    );
  });

  test('requires HTTPS and base host allowlisting', () {
    const source =
        '{"schemaVersion":1,"id":"community.example","name":"Community Comics",'
        '"baseUrl":"http://catalog.example/","allowedHosts":["other.example"],'
        '"capabilities":[],"endpoints":{}}';
    expect(
      () => DeclarativeSourceManifest.decode(source),
      throwsFormatException,
    );
  });
  test('rejects percent-encoded traversal in endpoint paths', () {
    const source =
        '{"schemaVersion":1,"id":"community.example","name":"Community Comics",'
        '"baseUrl":"https://catalog.example/","allowedHosts":["catalog.example"],'
        '"capabilities":["search"],"endpoints":{"search":{"path":"%2e%2e/private"}}}';
    expect(
      () => DeclarativeSourceManifest.decode(source),
      throwsFormatException,
    );
  });
}
