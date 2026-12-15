import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dart_frog/dart_frog.dart';
import 'package:wirespot_backend/auth.dart';
import 'package:wirespot_backend/backend_store.dart';

Future<Response> onRequest(RequestContext context) async {
  if (!isAuthenticated(context)) return unauthorized();
  if (!hasRole(context, routerManagementRoles)) {
    return forbidden('Router enrollment permission required.');
  }
  if (context.request.method != HttpMethod.post) {
    return Response(statusCode: 405, body: 'Method Not Allowed');
  }
  final secret =
      (Platform.environment['WIRESPOT_ENROLLMENT_SIGNING_SECRET'] ?? '').trim();
  if (secret.length < 32) {
    return Response.json(statusCode: 503, body: {
      'error':
          'Enrollment signing is unavailable until WIRESPOT_ENROLLMENT_SIGNING_SECRET is configured.'
    });
  }
  final token = BackendStore.createEnrollmentToken(organizationId(context));
  final payload = jsonEncode({
    'organizationId': organizationId(context),
    'enrollmentToken': token,
    'issuedAt': DateTime.now().toUtc().toIso8601String(),
    'expiresInSeconds': 86400,
    'apiBaseUrl': Platform.environment['WIRESPOT_PUBLIC_API_URL'] ?? '',
  });
  final signature = Hmac(sha256, utf8.encode(secret))
      .convert(utf8.encode(payload))
      .toString();
  return Response.json(body: {
    'status': 'success',
    'payload': base64UrlEncode(utf8.encode(payload)),
    'signature': signature,
    'expiresInSeconds': 86400,
    'warning':
        'Use only on routers prepared for WireSpot enrollment; this does not bypass RouterOS authentication.',
  });
}
