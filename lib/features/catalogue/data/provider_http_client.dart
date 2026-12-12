import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

class ProviderHttpException implements Exception {
  const ProviderHttpException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class ProviderRateLimitException extends ProviderHttpException {
  const ProviderRateLimitException(
    super.message, {
    this.retryAfter,
    this.rateLimitHeaders = const {},
  });
  final Duration? retryAfter;
  final Map<String, String> rateLimitHeaders;

  @override
  String toString() => rateLimitHeaders.isEmpty
      ? message
      : message +
            ' Rate limits: ' +
            rateLimitHeaders.entries
                .map((entry) => entry.key + '=' + entry.value)
                .join(', ');
}

class ProviderHttpResponse {
  const ProviderHttpResponse({
    required this.statusCode,
    required this.body,
    required this.headers,
  });

  final int statusCode;
  final Object? body;
  final HttpHeaders headers;
}

class ProviderHttpClient {
  ProviderHttpClient({
    required Uri baseUri,
    HttpClient? client,
    this.maximumResponseBytes = 2 * 1024 * 1024,
  }) : baseUri = _validateBaseUri(baseUri),
       _client = client ?? HttpClient() {
    _client.connectionTimeout = const Duration(seconds: 15);
  }

  final Uri baseUri;
  final HttpClient _client;
  final int maximumResponseBytes;

  static Uri _validateBaseUri(Uri uri) {
    if (uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw const ProviderHttpException(
        'Provider URL must be an HTTPS origin or path without credentials.',
      );
    }
    return uri;
  }

  Future<ProviderHttpResponse> get(
    String path, {
    Map<String, String> headers = const {},
    Map<String, String> query = const {},
  }) => request('GET', path, headers: headers, query: query);

  Future<ProviderHttpResponse> postJson(
    String path, {
    required Object body,
    Map<String, String> headers = const {},
    Map<String, String> query = const {},
  }) => request('POST', path, headers: headers, query: query, body: body);

  Future<ProviderHttpResponse> request(
    String method,
    String path, {
    Map<String, String> headers = const {},
    Map<String, String> query = const {},
    Object? body,
  }) async {
    final relative = Uri.parse(path);
    if (relative.hasScheme ||
        relative.hasAuthority ||
        relative.userInfo.isNotEmpty ||
        relative.hasFragment ||
        path.startsWith('//')) {
      throw const ProviderHttpException('Provider endpoint must be relative.');
    }
    final resolved = baseUri
        .resolveUri(relative)
        .replace(queryParameters: query.isEmpty ? null : query);
    if (resolved.scheme != 'https' ||
        resolved.host.toLowerCase() != baseUri.host.toLowerCase() ||
        resolved.port != baseUri.port) {
      throw const ProviderHttpException(
        'Provider request escaped its configured HTTPS origin.',
      );
    }

    final request = await _client.openUrl(method, resolved);
    request.followRedirects = false;
    request.headers.set(HttpHeaders.acceptHeader, 'application/json');
    for (final entry in headers.entries) {
      final key = entry.key.toLowerCase();
      if (key == 'host' || key == 'content-length' || key == 'connection') {
        continue;
      }
      request.headers.set(entry.key, entry.value);
    }
    if (body != null) {
      request.headers.contentType = ContentType.json;
      request.add(utf8.encode(jsonEncode(body)));
    }

    final response = await request.close().timeout(const Duration(seconds: 20));
    if (response.statusCode == HttpStatus.notModified) {
      await response.drain<void>();
      return ProviderHttpResponse(
        statusCode: response.statusCode,
        body: null,
        headers: response.headers,
      );
    }
    if (response.statusCode >= 300 && response.statusCode < 400) {
      final status = response.statusCode;
      await response.drain<void>();
      throw ProviderHttpException(
        'Provider redirect was blocked (HTTP ' + status.toString() + ').',
        statusCode: status,
      );
    }
    if (response.statusCode == HttpStatus.tooManyRequests) {
      final retry = response.headers.value(HttpHeaders.retryAfterHeader);
      final rateHeaders = <String, String>{};
      response.headers.forEach((name, values) {
        if (name.toLowerCase().startsWith('x-ratelimit-')) {
          rateHeaders[name] = values.join(', ');
        }
      });
      await response.drain<void>();
      throw ProviderRateLimitException(
        'Provider rate limit reached.',
        retryAfter: _retryAfter(retry),
        rateLimitHeaders: rateHeaders,
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final status = response.statusCode;
      await response.drain<void>();
      throw ProviderHttpException(
        'Provider returned HTTP ' + status.toString() + '.',
        statusCode: status,
      );
    }

    final bytes = BytesBuilder(copy: false);
    var received = 0;
    await for (final chunk in response.timeout(const Duration(seconds: 20))) {
      received += chunk.length;
      if (received > maximumResponseBytes) {
        throw const ProviderHttpException(
          'Provider response exceeded the configured size limit.',
        );
      }
      bytes.add(chunk);
    }
    final text = utf8.decode(bytes.takeBytes(), allowMalformed: false);
    if (text.isEmpty) {
      return ProviderHttpResponse(
        statusCode: response.statusCode,
        body: null,
        headers: response.headers,
      );
    }
    Object? decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException {
      decoded = text;
    }
    return ProviderHttpResponse(
      statusCode: response.statusCode,
      body: decoded,
      headers: response.headers,
    );
  }

  Duration? _retryAfter(String? value) {
    if (value == null) return null;
    final seconds = int.tryParse(value);
    if (seconds != null && seconds >= 0) {
      return Duration(seconds: seconds);
    }
    try {
      final date = HttpDate.parse(value);
      final remaining = date.difference(DateTime.now().toUtc());
      return remaining.isNegative ? Duration.zero : remaining;
    } on FormatException {
      return null;
    }
  }

  void close() => _client.close(force: true);
}
