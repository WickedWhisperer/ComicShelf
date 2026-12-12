import 'dart:io';
import 'dart:typed_data';

class SourceNetworkException implements Exception {
  const SourceNetworkException(this.message);
  final String message;
  @override
  String toString() => message;
}

class SafeSourceHttpClient {
  SafeSourceHttpClient({
    required this.allowedHosts,
    this.maximumResponseBytes = 2 * 1024 * 1024,
    this.maximumRedirects = 3,
    HttpClient? client,
  }) : _client = client ?? HttpClient() {
    _client.connectionTimeout = const Duration(seconds: 15);
  }

  final Set<String> allowedHosts;
  final int maximumResponseBytes;
  final int maximumRedirects;
  final HttpClient _client;

  Future<Uint8List> get(
    Uri uri, {
    Map<String, String> headers = const {},
  }) async {
    var current = uri;
    final initialHost = uri.host.toLowerCase();
    for (var redirects = 0; redirects <= maximumRedirects; redirects++) {
      _validateUri(current);
      if (current.host.toLowerCase() != initialHost) {
        throw const SourceNetworkException('Cross-host redirects are blocked.');
      }
      final request = await _client.getUrl(current);
      request.followRedirects = false;
      request.maxRedirects = 0;
      request.headers.set(HttpHeaders.acceptHeader, '*/*');
      for (final entry in headers.entries) {
        if (entry.key.toLowerCase() == 'host' ||
            entry.key.toLowerCase() == 'content-length') {
          continue;
        }
        request.headers.set(entry.key, entry.value);
      }
      final response = await request.close();
      if (_isRedirect(response.statusCode)) {
        final location = response.headers.value(HttpHeaders.locationHeader);
        await response.drain<void>();
        if (location == null || redirects == maximumRedirects) {
          throw const SourceNetworkException('Source redirect limit exceeded.');
        }
        current = current.resolve(location);
        continue;
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        await response.drain<void>();
        throw SourceNetworkException(
          'Source returned HTTP ${response.statusCode}.',
        );
      }
      final output = BytesBuilder(copy: false);
      var received = 0;
      await for (final chunk in response.timeout(const Duration(seconds: 20))) {
        received += chunk.length;
        if (received > maximumResponseBytes) {
          response.detachSocket().then((socket) => socket.destroy());
          throw const SourceNetworkException(
            'Source response exceeds the size limit.',
          );
        }
        output.add(chunk);
      }
      return output.takeBytes();
    }
    throw const SourceNetworkException('Source redirect limit exceeded.');
  }

  void _validateUri(Uri uri) {
    if (uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasFragment ||
        !allowedHosts.contains(uri.host.toLowerCase())) {
      throw const SourceNetworkException(
        'Source URL is outside its HTTPS host allowlist.',
      );
    }
  }

  bool _isRedirect(int status) =>
      status == 301 ||
      status == 302 ||
      status == 303 ||
      status == 307 ||
      status == 308;
  void close() => _client.close(force: true);
}
