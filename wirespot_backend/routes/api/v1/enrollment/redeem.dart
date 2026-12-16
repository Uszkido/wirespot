import 'dart:convert';

import 'package:dart_frog/dart_frog.dart';
import 'package:wirespot_backend/backend_store.dart';

Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.post) {
    return Response(statusCode: 405, body: 'Method Not Allowed');
  }
  try {
    final body = jsonDecode(await context.request.body());
    if (body is! Map || body['enrollmentToken'] is! String) {
      return Response.json(
          statusCode: 400, body: {'error': 'enrollmentToken is required.'});
    }
    final org =
        BackendStore.consumeEnrollmentToken(body['enrollmentToken'] as String);
    if (org == null) {
      return Response.json(
          statusCode: 410,
          body: {'error': 'Enrollment token is expired or already used.'});
    }
    return Response.json(body: {
      'status': 'success',
      'organizationId': org,
      'pairingKey': BackendStore.createPairingCode(org),
    });
  } catch (_) {
    return Response.json(
        statusCode: 400, body: {'error': 'Invalid enrollment payload.'});
  }
}
