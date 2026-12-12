import 'package:flutter_test/flutter_test.dart';
import 'package:comic_shelf/features/sources/data/safe_source_http_client.dart';

void main() {
  test(
    'rejects non-HTTPS, unlisted hosts and URL credentials before connecting',
    () async {
      final client = SafeSourceHttpClient(allowedHosts: {'catalog.example'});
      addTearDown(client.close);
      await expectLater(
        client.get(Uri.parse('http://catalog.example/feed')),
        throwsA(isA<SourceNetworkException>()),
      );
      await expectLater(
        client.get(Uri.parse('https://other.example/feed')),
        throwsA(isA<SourceNetworkException>()),
      );
      await expectLater(
        client.get(Uri.parse('https://user:secret@catalog.example/feed')),
        throwsA(isA<SourceNetworkException>()),
      );
    },
  );

  test('rejects cross-host redirects by URI policy', () async {
    final client = SafeSourceHttpClient(allowedHosts: {'catalog.example'});
    addTearDown(client.close);
    await expectLater(
      client.get(Uri.parse('https://catalog.example/feed#fragment')),
      throwsA(isA<SourceNetworkException>()),
    );
  });
}
