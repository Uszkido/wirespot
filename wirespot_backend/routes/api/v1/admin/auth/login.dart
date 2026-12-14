import 'dart:convert';
import 'dart:io';

import 'package:dart_frog/dart_frog.dart';
import 'package:wirespot_backend/backend_store.dart';

Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.post) {
    return Response(statusCode: 405, body: 'Method Not Allowed');
  }
  try {
    final payload = await context.request.body().then(jsonDecode);
    final email = payload is Map ? payload['email']?.toString().trim() : null;
    final password = payload is Map ? payload['password']?.toString() : null;
    final expectedEmail =
        Platform.environment['WIRESPOT_PLATFORM_ADMIN_EMAIL'] ?? '';
    final expectedPassword =
        Platform.environment['WIRESPOT_PLATFORM_ADMIN_PASSWORD'] ?? '';
    if (email == null ||
        password == null ||
        expectedEmail.isEmpty ||
        expectedPassword.isEmpty ||
        email.toLowerCase() != expectedEmail.toLowerCase() ||
        password != expectedPassword) {
      return Response.json(
          statusCode: 401,
          body: {'error': 'Invalid administrator credentials.'});
    }
    final token = BackendStore.createPlatformAdminSession();
    return Response.json(body: {
      'status': 'success',
      'accessToken': token,
      'expiresInSeconds': const Duration(hours: 8).inSeconds,
    });
  } catch (_) {
    return Response.json(
        statusCode: 400, body: {'error': 'Invalid login request.'});
  }
}
