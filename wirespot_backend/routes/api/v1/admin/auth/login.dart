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
    final tokenCredential =
        payload is Map ? payload['token']?.toString().trim() : null;
    final configuredTokens =
        (Platform.environment['WIRESPOT_PLATFORM_ADMIN_TOKENS'] ?? '')
            .split(',')
            .map((value) => value.trim())
            .where((value) => value.isNotEmpty);
    final emailConfigured =
        (Platform.environment['WIRESPOT_PLATFORM_ADMIN_EMAIL'] ?? '')
            .isNotEmpty;
    final passwordConfigured =
        (Platform.environment['WIRESPOT_PLATFORM_ADMIN_PASSWORD'] ?? '')
            .isNotEmpty;
    if (tokenCredential != null &&
        !emailConfigured &&
        !passwordConfigured &&
        configuredTokens.isEmpty) {
      return Response.json(
        statusCode: 503,
        body: {
          'error':
              'Platform admin credentials are not loaded by the API. Save the Render variables and redeploy the API service.',
        },
      );
    }
    if (tokenCredential != null && configuredTokens.contains(tokenCredential)) {
      return Response.json(body: {
        'status': 'success',
        'accessToken': BackendStore.createPlatformAdminSession(),
        'expiresInSeconds': const Duration(hours: 8).inSeconds,
      });
    }
    final expectedEmail =
        Platform.environment['WIRESPOT_PLATFORM_ADMIN_EMAIL'] ?? '';
    final expectedPassword =
        Platform.environment['WIRESPOT_PLATFORM_ADMIN_PASSWORD'] ?? '';
    if (!emailConfigured || !passwordConfigured) {
      return Response.json(
        statusCode: 503,
        body: {
          'error':
              'Platform admin email/password are not loaded by the API. Save the Render variables and redeploy the API service.',
        },
      );
    }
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
