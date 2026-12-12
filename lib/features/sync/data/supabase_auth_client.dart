import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

/// Build-time Supabase configuration. No project URL or key is bundled.
class SupabaseAuthConfig {
  const SupabaseAuthConfig({
    required this.baseUrl,
    required this.publishableKey,
  });

  final Uri baseUrl;
  final String publishableKey;

  static SupabaseAuthConfig? fromEnvironment() {
    const url = String.fromEnvironment('SUPABASE_URL');
    const key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
    if (url.isEmpty || key.isEmpty) return null;
    final uri = Uri.tryParse(url);
    if (uri == null || !_isAllowedBaseUri(uri)) return null;
    return SupabaseAuthConfig(baseUrl: uri, publishableKey: key);
  }

  static bool _isAllowedBaseUri(Uri uri) {
    final localHost = uri.host == 'localhost' ||
        uri.host == '127.0.0.1' ||
        uri.host == '10.0.2.2';
    return uri.hasAuthority &&
        uri.userInfo.isEmpty &&
        uri.query.isEmpty &&
        uri.fragment.isEmpty &&
        (uri.scheme == 'https' || (uri.scheme == 'http' && localHost));
  }
}

class SupabaseAuthSession {
  const SupabaseAuthSession({
    required this.userId,
    required this.accessToken,
    required this.refreshToken,
    required this.expiresAt,
    this.email,
  });

  final String userId;
  final String? email;
  final String accessToken;
  final String refreshToken;
  final DateTime expiresAt;

  bool get isExpired => !expiresAt.isAfter(DateTime.now().toUtc());
}

class SupabaseAuthException implements Exception {
  const SupabaseAuthException(this.statusCode, this.code);

  final int statusCode;
  final String code;

  @override
  String toString() => 'Supabase authentication failed ($code).';
}

abstract interface class SyncRefreshTokenStore {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> clear();
}

/// Uses the existing Android Keystore-backed credential bridge.
class AndroidSyncRefreshTokenStore implements SyncRefreshTokenStore {
  static const _channel = MethodChannel('com.comicshelf/sources');
  static const _sourceId = 'com.comicshelf.sync';
  static const _key = 'refresh_token';

  @override
  Future<String?> read() => _channel.invokeMethod<String>('readCredential', {
    'sourceId': _sourceId,
    'key': _key,
  });

  @override
  Future<void> write(String value) => _channel.invokeMethod<void>(
    'writeCredential',
    {'sourceId': _sourceId, 'key': _key, 'value': value},
  );

  @override
  Future<void> clear() => _channel.invokeMethod<void>('deleteCredential', {
    'sourceId': _sourceId,
    'key': _key,
  });
}

class SupabaseHttpResponse {
  const SupabaseHttpResponse(
    this.statusCode,
    this.body, {
    this.headers = const {},
  });

  final int statusCode;
  final String body;
  final Map<String, String> headers;
}

abstract interface class SupabaseAuthTransport {
  Future<SupabaseHttpResponse> post(
    Uri uri, {
    required Map<String, String> headers,
    required String body,
  });

  Future<SupabaseHttpResponse> get(
    Uri uri, {
    required Map<String, String> headers,
  });

  void close();
}

class IoSupabaseAuthTransport implements SupabaseAuthTransport {
  IoSupabaseAuthTransport() : _client = HttpClient() {
    _client.connectionTimeout = const Duration(seconds: 15);
  }

  final HttpClient _client;

  @override
  Future<SupabaseHttpResponse> post(
    Uri uri, {
    required Map<String, String> headers,
    required String body,
  }) async {
    final request = await _client.postUrl(uri).timeout(
      const Duration(seconds: 20),
    );
    headers.forEach(request.headers.set);
    request.headers.contentType = ContentType.json;
    request.write(body);
    final response = await request.close().timeout(
      const Duration(seconds: 20),
    );
    if (response.contentLength > 1024 * 1024) {
      await response.drain<void>();
      throw const FormatException('Authentication response is too large.');
    }
    final bytes = <int>[];
    await for (final chunk in response) {
      if (bytes.length + chunk.length > 1024 * 1024) {
        throw const FormatException('Authentication response is too large.');
      }
      bytes.addAll(chunk);
    }
    return SupabaseHttpResponse(
      response.statusCode,
      utf8.decode(bytes, allowMalformed: false),
    );
  }

  @override
  Future<SupabaseHttpResponse> get(
    Uri uri, {
    required Map<String, String> headers,
  }) async {
    final request = await _client.getUrl(uri).timeout(
      const Duration(seconds: 20),
    );
    headers.forEach(request.headers.set);
    final response = await request.close().timeout(
      const Duration(seconds: 20),
    );
    if (response.contentLength > 1024 * 1024) {
      await response.drain<void>();
      throw const FormatException('Sync preview response is too large.');
    }
    final bytes = <int>[];
    await for (final chunk in response) {
      if (bytes.length + chunk.length > 1024 * 1024) {
        throw const FormatException('Sync preview response is too large.');
      }
      bytes.addAll(chunk);
    }
    return SupabaseHttpResponse(
      response.statusCode,
      utf8.decode(bytes, allowMalformed: false),
      headers: {
        if (response.headers.value('content-range') case final value?)
          'content-range': value,
      },
    );
  }

  @override
  void close() => _client.close(force: true);
}

/// Optional email/password auth. Refresh tokens are persisted only through the
/// platform's encrypted credential store; access tokens remain in memory.
class SupabaseAuthClient {
  SupabaseAuthClient({
    required this.config,
    required this.tokenStore,
    SupabaseAuthTransport? transport,
  }) : _transport = transport ?? IoSupabaseAuthTransport();

  final SupabaseAuthConfig config;
  final SyncRefreshTokenStore tokenStore;
  final SupabaseAuthTransport _transport;

  SupabaseAuthSession? _session;
  SupabaseAuthSession? get currentSession => _session;

  Uri _restEndpoint(String path, {Map<String, String>? queryParameters}) {
    final basePath = config.baseUrl.path.replaceFirst(RegExp(r'/+$'), '');
    return config.baseUrl.replace(
      path: '${basePath}/rest/v1/${path}',
      queryParameters: queryParameters,
      fragment: null,
    );
  }

  Uri _endpoint(String path) {
    final separator = path.indexOf('?');
    final endpointPath = separator < 0 ? path : path.substring(0, separator);
    final query = separator < 0 ? null : path.substring(separator + 1);
    final basePath = config.baseUrl.path.replaceFirst(RegExp(r'/+$'), '');
    return config.baseUrl.replace(
      path: '${basePath}/auth/v1/${endpointPath}',
      query: query,
      fragment: null,
    );
  }
  Future<SupabaseAuthSession?> signUp({
    required String email,
    required String password,
  }) async {
    final json = await _request('signup', {
      'email': email.trim(),
      'password': password,
    });
    return _acceptResponse(json);
  }

  Future<SupabaseAuthSession> signIn({
    required String email,
    required String password,
  }) async {
    final json = await _request(
      'token?grant_type=password',
      {'email': email.trim(), 'password': password},
    );
    final session = await _acceptResponse(json);
    if (session == null) {
      throw const SupabaseAuthException(401, 'session_missing');
    }
    return session;
  }

  Future<SupabaseAuthSession?> restoreSession() async {
    final refreshToken = await tokenStore.read();
    if (refreshToken == null || refreshToken.isEmpty) return null;
    try {
      final json = await _request(
        'token?grant_type=refresh_token',
        {'refresh_token': refreshToken},
      );
      return _acceptResponse(json);
    } on SupabaseAuthException catch (error) {
      if (error.statusCode == 400 || error.statusCode == 401) {
        await tokenStore.clear();
        _session = null;
        return null;
      }
      rethrow;
    }
  }

  Future<String?> validAccessToken() async {
    final session = _session;
    if (session == null) return null;
    if (session.expiresAt.isAfter(
      DateTime.now().toUtc().add(const Duration(minutes: 1)),
    )) {
      return session.accessToken;
    }
    final restored = await restoreSession();
    return restored?.accessToken;
  }

  Future<int> fetchCloudEventCount() async {
    final token = await validAccessToken();
    if (token == null) {
      throw const SupabaseAuthException(401, 'session_missing');
    }
    final response = await _transport.get(
      _restEndpoint(
        'sync_events',
        queryParameters: const {'select': 'server_revision'},
      ),
      headers: {
        'apikey': config.publishableKey,
        'Authorization': 'Bearer $token',
        'Prefer': 'count=exact',
        'Range': '0-0',
        'Range-Unit': 'items',
      },
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw SupabaseAuthException(
        response.statusCode,
        _safeErrorCode(response.body),
      );
    }
    final range = response.headers['content-range'];
    final match = range == null
        ? null
        : RegExp(r'/([0-9]+)
    final session = _session;
    try {
      if (session != null) {
        final response = await _transport.post(
          _endpoint('logout'),
          headers: {
            'apikey': config.publishableKey,
            'Authorization': 'Bearer ${session.accessToken}',
          },
          body: '{}',
        );
        if (response.statusCode < 200 || response.statusCode >= 300) {
          throw SupabaseAuthException(
            response.statusCode,
            _safeErrorCode(response.body),
          );
        }
      }
    } finally {
      _session = null;
      await tokenStore.clear();
    }
  }

  Future<Map<String, Object?>> _request(
    String path,
    Map<String, Object?> payload,
  ) async {
    final response = await _transport.post(
      _endpoint(path),
      headers: {
        'apikey': config.publishableKey,
        'Authorization': 'Bearer ${config.publishableKey}',
      },
      body: jsonEncode(payload),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw SupabaseAuthException(
        response.statusCode,
        _safeErrorCode(response.body),
      );
    }
    if (response.body.isEmpty) return <String, Object?>{};
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid Supabase authentication response.');
    }
    return Map<String, Object?>.from(decoded);
  }

  Future<SupabaseAuthSession?> _acceptResponse(
    Map<String, Object?> json,
  ) async {
    final accessToken = json['access_token'];
    final refreshToken = json['refresh_token'];
    final user = json['user'];
    if (accessToken is! String ||
        accessToken.isEmpty ||
        refreshToken is! String ||
        refreshToken.isEmpty ||
        user is! Map ||
        user['id'] is! String ||
        (user['id'] as String).isEmpty) {
      // Email confirmation may be enabled, in which case signup creates a
      // user but intentionally does not create an authenticated session.
      _session = null;
      return null;
    }
    final expiresIn = json['expires_in'];
    final expiresAt = json['expires_at'];
    final expiry = expiresAt is int
        ? DateTime.fromMillisecondsSinceEpoch(expiresAt * 1000, isUtc: true)
        : DateTime.now().toUtc().add(
            Duration(seconds: expiresIn is int ? expiresIn : 3600),
          );
    final session = SupabaseAuthSession(
      userId: user['id'] as String,
      email: user['email'] as String?,
      accessToken: accessToken,
      refreshToken: refreshToken,
      expiresAt: expiry,
    );
    await tokenStore.write(refreshToken);
    _session = session;
    return session;
  }

  String _safeErrorCode(String body) {
    try {
      final json = jsonDecode(body);
      if (json is Map) {
        final raw = json['error_code'] ?? json['code'];
        if (raw is String &&
            RegExp(r'^[a-zA-Z0-9_.-]{1,64}$').hasMatch(raw)) {
          return raw;
        }
      }
    } catch (_) {
      // Do not retain or surface arbitrary server response bodies.
    }
    return 'request_failed';
  }

  void dispose() => _transport.close();
}
), '');
    return config.baseUrl.replace(
      path: '${basePath}/rest/v1/${path}',
      queryParameters: queryParameters,
      fragment: null,
    );
  }

  Uri _endpoint(String path) {
    final separator = path.indexOf('?');
    final endpointPath = separator < 0 ? path : path.substring(0, separator);
    final query = separator < 0 ? null : path.substring(separator + 1);
    final basePath = config.baseUrl.path.replaceFirst(RegExp(r'/+$'), '');
    return config.baseUrl.replace(
      path: '${basePath}/auth/v1/${endpointPath}',
      query: query,
      fragment: null,
    );
  }

  Future<SupabaseAuthSession?> signUp({
    required String email,
    required String password,
  }) async {
    final json = await _request('signup', {
      'email': email.trim(),
      'password': password,
    });
    return _acceptResponse(json);
  }

  Future<SupabaseAuthSession> signIn({
    required String email,
    required String password,
  }) async {
    final json = await _request(
      'token?grant_type=password',
      {'email': email.trim(), 'password': password},
    );
    final session = await _acceptResponse(json);
    if (session == null) {
      throw const SupabaseAuthException(401, 'session_missing');
    }
    return session;
  }

  Future<SupabaseAuthSession?> restoreSession() async {
    final refreshToken = await tokenStore.read();
    if (refreshToken == null || refreshToken.isEmpty) return null;
    try {
      final json = await _request(
        'token?grant_type=refresh_token',
        {'refresh_token': refreshToken},
      );
      return _acceptResponse(json);
    } on SupabaseAuthException catch (error) {
      if (error.statusCode == 400 || error.statusCode == 401) {
        await tokenStore.clear();
        _session = null;
        return null;
      }
      rethrow;
    }
  }

  Future<String?> validAccessToken() async {
    final session = _session;
    if (session == null) return null;
    if (session.expiresAt.isAfter(
      DateTime.now().toUtc().add(const Duration(minutes: 1)),
    )) {
      return session.accessToken;
    }
    final restored = await restoreSession();
    return restored?.accessToken;
  }

  Future<void> signOut() async {
    final session = _session;
    try {
      if (session != null) {
        final response = await _transport.post(
          _endpoint('logout'),
          headers: {
            'apikey': config.publishableKey,
            'Authorization': 'Bearer ${session.accessToken}',
          },
          body: '{}',
        );
        if (response.statusCode < 200 || response.statusCode >= 300) {
          throw SupabaseAuthException(
            response.statusCode,
            _safeErrorCode(response.body),
          );
        }
      }
    } finally {
      _session = null;
      await tokenStore.clear();
    }
  }

  Future<Map<String, Object?>> _request(
    String path,
    Map<String, Object?> payload,
  ) async {
    final response = await _transport.post(
      _endpoint(path),
      headers: {
        'apikey': config.publishableKey,
        'Authorization': 'Bearer ${config.publishableKey}',
      },
      body: jsonEncode(payload),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw SupabaseAuthException(
        response.statusCode,
        _safeErrorCode(response.body),
      );
    }
    if (response.body.isEmpty) return <String, Object?>{};
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid Supabase authentication response.');
    }
    return Map<String, Object?>.from(decoded);
  }

  Future<SupabaseAuthSession?> _acceptResponse(
    Map<String, Object?> json,
  ) async {
    final accessToken = json['access_token'];
    final refreshToken = json['refresh_token'];
    final user = json['user'];
    if (accessToken is! String ||
        accessToken.isEmpty ||
        refreshToken is! String ||
        refreshToken.isEmpty ||
        user is! Map ||
        user['id'] is! String ||
        (user['id'] as String).isEmpty) {
      // Email confirmation may be enabled, in which case signup creates a
      // user but intentionally does not create an authenticated session.
      _session = null;
      return null;
    }
    final expiresIn = json['expires_in'];
    final expiresAt = json['expires_at'];
    final expiry = expiresAt is int
        ? DateTime.fromMillisecondsSinceEpoch(expiresAt * 1000, isUtc: true)
        : DateTime.now().toUtc().add(
            Duration(seconds: expiresIn is int ? expiresIn : 3600),
          );
    final session = SupabaseAuthSession(
      userId: user['id'] as String,
      email: user['email'] as String?,
      accessToken: accessToken,
      refreshToken: refreshToken,
      expiresAt: expiry,
    );
    await tokenStore.write(refreshToken);
    _session = session;
    return session;
  }

  String _safeErrorCode(String body) {
    try {
      final json = jsonDecode(body);
      if (json is Map) {
        final raw = json['error_code'] ?? json['code'];
        if (raw is String &&
            RegExp(r'^[a-zA-Z0-9_.-]{1,64}$').hasMatch(raw)) {
          return raw;
        }
      }
    } catch (_) {
      // Do not retain or surface arbitrary server response bodies.
    }
    return 'request_failed';
  }

  void dispose() => _transport.close();
}
).firstMatch(range);
    if (match == null) {
      throw const FormatException('The sync preview count was unavailable.');
    }
    return int.parse(match.group(1)!);
  }

  Future<void> signOut() async {
    final session = _session;
    try {
      if (session != null) {
        final response = await _transport.post(
          _endpoint('logout'),
          headers: {
            'apikey': config.publishableKey,
            'Authorization': 'Bearer ${session.accessToken}',
          },
          body: '{}',
        );
        if (response.statusCode < 200 || response.statusCode >= 300) {
          throw SupabaseAuthException(
            response.statusCode,
            _safeErrorCode(response.body),
          );
        }
      }
    } finally {
      _session = null;
      await tokenStore.clear();
    }
  }

  Future<Map<String, Object?>> _request(
    String path,
    Map<String, Object?> payload,
  ) async {
    final response = await _transport.post(
      _endpoint(path),
      headers: {
        'apikey': config.publishableKey,
        'Authorization': 'Bearer ${config.publishableKey}',
      },
      body: jsonEncode(payload),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw SupabaseAuthException(
        response.statusCode,
        _safeErrorCode(response.body),
      );
    }
    if (response.body.isEmpty) return <String, Object?>{};
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid Supabase authentication response.');
    }
    return Map<String, Object?>.from(decoded);
  }

  Future<SupabaseAuthSession?> _acceptResponse(
    Map<String, Object?> json,
  ) async {
    final accessToken = json['access_token'];
    final refreshToken = json['refresh_token'];
    final user = json['user'];
    if (accessToken is! String ||
        accessToken.isEmpty ||
        refreshToken is! String ||
        refreshToken.isEmpty ||
        user is! Map ||
        user['id'] is! String ||
        (user['id'] as String).isEmpty) {
      // Email confirmation may be enabled, in which case signup creates a
      // user but intentionally does not create an authenticated session.
      _session = null;
      return null;
    }
    final expiresIn = json['expires_in'];
    final expiresAt = json['expires_at'];
    final expiry = expiresAt is int
        ? DateTime.fromMillisecondsSinceEpoch(expiresAt * 1000, isUtc: true)
        : DateTime.now().toUtc().add(
            Duration(seconds: expiresIn is int ? expiresIn : 3600),
          );
    final session = SupabaseAuthSession(
      userId: user['id'] as String,
      email: user['email'] as String?,
      accessToken: accessToken,
      refreshToken: refreshToken,
      expiresAt: expiry,
    );
    await tokenStore.write(refreshToken);
    _session = session;
    return session;
  }

  String _safeErrorCode(String body) {
    try {
      final json = jsonDecode(body);
      if (json is Map) {
        final raw = json['error_code'] ?? json['code'];
        if (raw is String &&
            RegExp(r'^[a-zA-Z0-9_.-]{1,64}$').hasMatch(raw)) {
          return raw;
        }
      }
    } catch (_) {
      // Do not retain or surface arbitrary server response bodies.
    }
    return 'request_failed';
  }

  void dispose() => _transport.close();
}
), '');
    return config.baseUrl.replace(
      path: '${basePath}/rest/v1/${path}',
      queryParameters: queryParameters,
      fragment: null,
    );
  }

  Uri _endpoint(String path) {
    final separator = path.indexOf('?');
    final endpointPath = separator < 0 ? path : path.substring(0, separator);
    final query = separator < 0 ? null : path.substring(separator + 1);
    final basePath = config.baseUrl.path.replaceFirst(RegExp(r'/+$'), '');
    return config.baseUrl.replace(
      path: '${basePath}/auth/v1/${endpointPath}',
      query: query,
      fragment: null,
    );
  }

  Future<SupabaseAuthSession?> signUp({
    required String email,
    required String password,
  }) async {
    final json = await _request('signup', {
      'email': email.trim(),
      'password': password,
    });
    return _acceptResponse(json);
  }

  Future<SupabaseAuthSession> signIn({
    required String email,
    required String password,
  }) async {
    final json = await _request(
      'token?grant_type=password',
      {'email': email.trim(), 'password': password},
    );
    final session = await _acceptResponse(json);
    if (session == null) {
      throw const SupabaseAuthException(401, 'session_missing');
    }
    return session;
  }

  Future<SupabaseAuthSession?> restoreSession() async {
    final refreshToken = await tokenStore.read();
    if (refreshToken == null || refreshToken.isEmpty) return null;
    try {
      final json = await _request(
        'token?grant_type=refresh_token',
        {'refresh_token': refreshToken},
      );
      return _acceptResponse(json);
    } on SupabaseAuthException catch (error) {
      if (error.statusCode == 400 || error.statusCode == 401) {
        await tokenStore.clear();
        _session = null;
        return null;
      }
      rethrow;
    }
  }

  Future<String?> validAccessToken() async {
    final session = _session;
    if (session == null) return null;
    if (session.expiresAt.isAfter(
      DateTime.now().toUtc().add(const Duration(minutes: 1)),
    )) {
      return session.accessToken;
    }
    final restored = await restoreSession();
    return restored?.accessToken;
  }

  Future<void> signOut() async {
    final session = _session;
    try {
      if (session != null) {
        final response = await _transport.post(
          _endpoint('logout'),
          headers: {
            'apikey': config.publishableKey,
            'Authorization': 'Bearer ${session.accessToken}',
          },
          body: '{}',
        );
        if (response.statusCode < 200 || response.statusCode >= 300) {
          throw SupabaseAuthException(
            response.statusCode,
            _safeErrorCode(response.body),
          );
        }
      }
    } finally {
      _session = null;
      await tokenStore.clear();
    }
  }

  Future<Map<String, Object?>> _request(
    String path,
    Map<String, Object?> payload,
  ) async {
    final response = await _transport.post(
      _endpoint(path),
      headers: {
        'apikey': config.publishableKey,
        'Authorization': 'Bearer ${config.publishableKey}',
      },
      body: jsonEncode(payload),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw SupabaseAuthException(
        response.statusCode,
        _safeErrorCode(response.body),
      );
    }
    if (response.body.isEmpty) return <String, Object?>{};
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid Supabase authentication response.');
    }
    return Map<String, Object?>.from(decoded);
  }

  Future<SupabaseAuthSession?> _acceptResponse(
    Map<String, Object?> json,
  ) async {
    final accessToken = json['access_token'];
    final refreshToken = json['refresh_token'];
    final user = json['user'];
    if (accessToken is! String ||
        accessToken.isEmpty ||
        refreshToken is! String ||
        refreshToken.isEmpty ||
        user is! Map ||
        user['id'] is! String ||
        (user['id'] as String).isEmpty) {
      // Email confirmation may be enabled, in which case signup creates a
      // user but intentionally does not create an authenticated session.
      _session = null;
      return null;
    }
    final expiresIn = json['expires_in'];
    final expiresAt = json['expires_at'];
    final expiry = expiresAt is int
        ? DateTime.fromMillisecondsSinceEpoch(expiresAt * 1000, isUtc: true)
        : DateTime.now().toUtc().add(
            Duration(seconds: expiresIn is int ? expiresIn : 3600),
          );
    final session = SupabaseAuthSession(
      userId: user['id'] as String,
      email: user['email'] as String?,
      accessToken: accessToken,
      refreshToken: refreshToken,
      expiresAt: expiry,
    );
    await tokenStore.write(refreshToken);
    _session = session;
    return session;
  }

  String _safeErrorCode(String body) {
    try {
      final json = jsonDecode(body);
      if (json is Map) {
        final raw = json['error_code'] ?? json['code'];
        if (raw is String &&
            RegExp(r'^[a-zA-Z0-9_.-]{1,64}$').hasMatch(raw)) {
          return raw;
        }
      }
    } catch (_) {
      // Do not retain or surface arbitrary server response bodies.
    }
    return 'request_failed';
  }

  void dispose() => _transport.close();
}
