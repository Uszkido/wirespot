import 'dart:convert';

import 'package:googleapis_auth/auth_io.dart' as auth;
import 'package:http/http.dart' as http;

/// Optional Firestore persistence for the backend snapshot.
///
/// This adapter is intentionally independent from [BackendStore] while it is
/// being validated. Enable it only after running the Firestore emulator or an
/// isolated project migration. The backend remains safe on its JSON fallback
/// until the async startup hydration path is enabled.
class FirestoreSnapshotAdapter {
  FirestoreSnapshotAdapter({
    required this.projectId,
    required this.serviceAccountJson,
    this.documentPath = _defaultDocumentPath,
    http.Client? client,
  }) : _client = client;

  final String projectId;
  final String serviceAccountJson;
  final String documentPath;
  http.Client? _client;
  auth.AutoRefreshingAuthClient? _authClient;

  static const _scope = 'https://www.googleapis.com/auth/datastore';
  // Firestore paths must alternate collection/document segments.
  static const _defaultDocumentPath = 'wirespot/state';

  Future<Map<String, dynamic>?> load() async {
    final response = await _request('GET');
    if (response.statusCode == 404) return null;
    _check(response);
    final fields =
        (jsonDecode(response.body)['fields'] as Map?)?.cast<String, dynamic>();
    final raw = fields?['snapshot']?['stringValue'];
    if (raw is! String || raw.isEmpty) return null;
    final decoded = jsonDecode(raw);
    return decoded is Map ? Map<String, dynamic>.from(decoded) : null;
  }

  Future<void> save(Map<String, dynamic> snapshot) async {
    final response = await _request(
      'PATCH',
      body: jsonEncode({
        'fields': {
          'snapshot': {'stringValue': jsonEncode(snapshot)},
          'updatedAt': {
            'timestampValue': DateTime.now().toUtc().toIso8601String(),
          },
        },
      }),
    );
    _check(response);
  }

  Future<http.Response> _request(String method, {String? body}) async {
    final client = await _authorizedClient();
    final uri = Uri.https(
      'firestore.googleapis.com',
      '/v1/projects/$projectId/databases/(default)/documents/$documentPath',
    );
    return client.send(http.Request(method, uri)..body = body ?? '').then(
          (streamed) => http.Response.fromStream(streamed),
        );
  }

  Future<auth.AutoRefreshingAuthClient> _authorizedClient() async {
    if (_authClient != null) return _authClient!;
    final credentials = auth.ServiceAccountCredentials.fromJson(
      jsonDecode(serviceAccountJson) as Map<String, dynamic>,
    );
    _authClient = await auth.clientViaServiceAccount(credentials, [_scope]);
    _client = _authClient;
    return _authClient!;
  }

  static void _check(http.Response response) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        'Firestore request failed (${response.statusCode}): ${response.body}',
      );
    }
  }

  Future<void> close() async {
    _client?.close();
    _authClient = null;
    _client = null;
  }
}
