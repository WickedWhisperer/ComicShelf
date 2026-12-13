import 'dart:convert';

import 'supabase_auth_client.dart';
import '../domain/sync_event.dart';

class SyncTransportException implements Exception {
  const SyncTransportException(this.statusCode, this.code);

  final int statusCode;
  final String code;

  @override
  String toString() => 'Sync transport failed ($code).';
}

/// Authenticated RPC client for the bounded Supabase sync endpoints.
///
/// The publishable key identifies the application; the user's access token
/// supplies authorization. No service-role credential is accepted here.
class SupabaseSyncTransportClient {
  SupabaseSyncTransportClient({
    required this.config,
    required this.authClient,
    SupabaseAuthTransport? transport,
  }) : _transport = transport ?? IoSupabaseAuthTransport(),
       _ownsTransport = transport == null;

  static const maxPushEvents = 50;
  static const maxPullEvents = 100;
  static const _maxRequestBytes = 16 * 1024 * 1024;

  final SupabaseAuthConfig config;
  final SupabaseAuthClient authClient;
  final SupabaseAuthTransport _transport;
  final bool _ownsTransport;

  Uri _restUri(String resource, {Map<String, String>? queryParameters}) {\n    final basePath = config.baseUrl.path.replaceFirst(RegExp(r'/+
    final basePath = config.baseUrl.path.replaceFirst(RegExp(r'/+$'), '');
    return config.baseUrl.replace(
      path: '$basePath/rest/v1/rpc/$functionName',
      query: null,
      fragment: null,
    );
  }

  Future<Map<String, String>> _headers() async {
    final token = await authClient.validAccessToken();
    if (token == null || token.isEmpty) {
      throw const SyncTransportException(401, 'session_missing');
    }
    return {
      'apikey': config.publishableKey,
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    };
  }

  Future<void> registerDevice({
    required String userId,
    required String deviceId,
    required String label,
    required String platform,
  }) async {
    const supportedPlatforms = {
      'android',
      'ios',
      'macos',
      'windows',
      'linux',
      'web',
      'unknown',
    };
    if (!SyncIdGenerator.isUuidV4(deviceId) ||
        userId.isEmpty ||
        label.trim().isEmpty ||
        !supportedPlatforms.contains(platform)) {
      throw ArgumentError('Invalid sync device registration.');
    }
    final headers = await _headers();
    if (authClient.currentSession?.userId != userId) {
      throw ArgumentError('The device owner must match the active account.');
    }
    headers['Prefer'] = 'resolution=merge-duplicates,return=minimal';
    final response = await _transport.post(
      _restUri(
        'devices',
        queryParameters: const {'on_conflict': 'user_id,id'},
      ),
      headers: headers,
      body: jsonEncode({
        'user_id': userId,
        'id': deviceId,
        'label': label.trim(),
        'platform': platform,
      }),
    );
    _throwForResponse(response);
  }

  Future<int> pushEvents({
    required String deviceId,
    required List<SyncEvent> events,
  }) async {
    if (events.isEmpty || events.length > maxPushEvents) {
      throw ArgumentError.value(
        events.length,
        'events',
        'A push batch must contain 1 to $maxPushEvents events.',
      );
    }
    if (events.any((event) => event.deviceId != deviceId)) {
      throw ArgumentError('Every event must belong to the supplied device.');
    }

    final body = jsonEncode({
      'p_device_id': deviceId,
      'p_events': events.map((event) => event.toJson()).toList(),
    });
    if (utf8.encode(body).length > _maxRequestBytes) {
      throw const FormatException('The sync batch exceeds the request limit.');
    }

    final response = await _transport.post(
      _rpcUri('push_sync_events'),
      headers: await _headers(),
      body: body,
    );
    _throwForResponse(response);
    final decoded = jsonDecode(response.body);
    if (decoded is! int || decoded < 0 || decoded > events.length) {
      throw const FormatException('Invalid sync upload acknowledgement.');
    }
    // A successful RPC also confirms duplicate event IDs: the server's
    // unique constraint makes replay idempotent, so the whole batch is safe
    // to acknowledge locally after this response.
    return decoded;
  }

  Future<SyncPullPage> pullEvents({
    required String deviceId,
    required int afterRevision,
    int limit = 50,
  }) async {
    if (afterRevision < 0 ||
        limit < 1 ||
        limit > maxPullEvents) {
      throw ArgumentError('Invalid sync cursor or pull page limit.');
    }

    final body = jsonEncode({
      'p_device_id': deviceId,
      'p_after_revision': afterRevision,
      'p_limit': limit,
    });
    final response = await _transport.post(
      _rpcUri('pull_sync_events'),
      headers: await _headers(),
      body: body,
    );
    _throwForResponse(response);

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid sync pull response.');
    }
    final rawEvents = decoded['events'];
    final nextCursor = decoded['nextCursor'];
    if (rawEvents is! List || nextCursor is! int || nextCursor < afterRevision) {
      throw const FormatException('Invalid sync pull page envelope.');
    }

    final events = <SyncRemoteEvent>[];
    var previousRevision = afterRevision;
    for (final raw in rawEvents) {
      if (raw is! Map<String, dynamic>) {
        throw const FormatException('Invalid remote sync event.');
      }
      final revision = raw['serverRevision'];
      if (revision is! int || revision <= previousRevision) {
        throw const FormatException('Remote sync revisions are not ordered.');
      }
      final event = SyncEvent.fromJson(Map<String, Object?>.from(raw));
      events.add(SyncRemoteEvent(serverRevision: revision, event: event));
      previousRevision = revision;
    }

    if (events.isEmpty ? nextCursor != afterRevision : nextCursor != previousRevision) {
      throw const FormatException('The sync cursor does not match its page.');
    }
    return SyncPullPage(
      events: List.unmodifiable(events),
      nextCursor: nextCursor,
    );
  }

  void _throwForResponse(SupabaseHttpResponse response) {
    if (response.statusCode >= 200 && response.statusCode < 300) return;
    var code = 'request_failed';
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map) {
        final candidate = decoded['code'] ?? decoded['error_code'];
        if (candidate is String &&
            RegExp(r'^[a-zA-Z0-9_.-]{1,64}$').hasMatch(candidate)) {
          code = candidate;
        }
      }
    } catch (_) {
      // Never surface or persist an arbitrary server response body.
    }
    throw SyncTransportException(response.statusCode, code);
  }

  void dispose() {
    if (_ownsTransport) _transport.close();
  }
}
), '');\n    return config.baseUrl.replace(\n      path: '$basePath/rest/v1/$resource',\n      queryParameters: queryParameters,\n      fragment: null,\n    );\n  }\n\n  Uri _rpcUri(String functionName) {
    final basePath = config.baseUrl.path.replaceFirst(RegExp(r'/+$'), '');
    return config.baseUrl.replace(
      path: '$basePath/rest/v1/rpc/$functionName',
      query: null,
      fragment: null,
    );
  }

  Future<Map<String, String>> _headers() async {
    final token = await authClient.validAccessToken();
    if (token == null || token.isEmpty) {
      throw const SyncTransportException(401, 'session_missing');
    }
    return {
      'apikey': config.publishableKey,
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    };
  }

  Future<int> pushEvents({
    required String deviceId,
    required List<SyncEvent> events,
  }) async {
    if (events.isEmpty || events.length > maxPushEvents) {
      throw ArgumentError.value(
        events.length,
        'events',
        'A push batch must contain 1 to $maxPushEvents events.',
      );
    }
    if (events.any((event) => event.deviceId != deviceId)) {
      throw ArgumentError('Every event must belong to the supplied device.');
    }

    final body = jsonEncode({
      'p_device_id': deviceId,
      'p_events': events.map((event) => event.toJson()).toList(),
    });
    if (utf8.encode(body).length > _maxRequestBytes) {
      throw const FormatException('The sync batch exceeds the request limit.');
    }

    final response = await _transport.post(
      _rpcUri('push_sync_events'),
      headers: await _headers(),
      body: body,
    );
    _throwForResponse(response);
    final decoded = jsonDecode(response.body);
    if (decoded is! int || decoded < 0 || decoded > events.length) {
      throw const FormatException('Invalid sync upload acknowledgement.');
    }
    // A successful RPC also confirms duplicate event IDs: the server's
    // unique constraint makes replay idempotent, so the whole batch is safe
    // to acknowledge locally after this response.
    return decoded;
  }

  Future<SyncPullPage> pullEvents({
    required String deviceId,
    required int afterRevision,
    int limit = 50,
  }) async {
    if (afterRevision < 0 ||
        limit < 1 ||
        limit > maxPullEvents) {
      throw ArgumentError('Invalid sync cursor or pull page limit.');
    }

    final body = jsonEncode({
      'p_device_id': deviceId,
      'p_after_revision': afterRevision,
      'p_limit': limit,
    });
    final response = await _transport.post(
      _rpcUri('pull_sync_events'),
      headers: await _headers(),
      body: body,
    );
    _throwForResponse(response);

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid sync pull response.');
    }
    final rawEvents = decoded['events'];
    final nextCursor = decoded['nextCursor'];
    if (rawEvents is! List || nextCursor is! int || nextCursor < afterRevision) {
      throw const FormatException('Invalid sync pull page envelope.');
    }

    final events = <SyncRemoteEvent>[];
    var previousRevision = afterRevision;
    for (final raw in rawEvents) {
      if (raw is! Map<String, dynamic>) {
        throw const FormatException('Invalid remote sync event.');
      }
      final revision = raw['serverRevision'];
      if (revision is! int || revision <= previousRevision) {
        throw const FormatException('Remote sync revisions are not ordered.');
      }
      final event = SyncEvent.fromJson(Map<String, Object?>.from(raw));
      events.add(SyncRemoteEvent(serverRevision: revision, event: event));
      previousRevision = revision;
    }

    if (events.isEmpty ? nextCursor != afterRevision : nextCursor != previousRevision) {
      throw const FormatException('The sync cursor does not match its page.');
    }
    return SyncPullPage(
      events: List.unmodifiable(events),
      nextCursor: nextCursor,
    );
  }

  void _throwForResponse(SupabaseHttpResponse response) {
    if (response.statusCode >= 200 && response.statusCode < 300) return;
    var code = 'request_failed';
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map) {
        final candidate = decoded['code'] ?? decoded['error_code'];
        if (candidate is String &&
            RegExp(r'^[a-zA-Z0-9_.-]{1,64}$').hasMatch(candidate)) {
          code = candidate;
        }
      }
    } catch (_) {
      // Never surface or persist an arbitrary server response body.
    }
    throw SyncTransportException(response.statusCode, code);
  }

  void dispose() {
    if (_ownsTransport) _transport.close();
  }
}
