import 'dart:convert';

import 'package:dart_frog/dart_frog.dart';
import 'package:wirespot_backend/auth.dart';
import 'package:wirespot_backend/backend_store.dart';

/// Installation presence is deliberately separate from router telemetry.
/// It tells an operator which WireSpot clients have checked in, without
/// collecting GPS coordinates or exposing credentials.
Future<Response> onRequest(RequestContext context) async {
  if (!isAuthenticated(context)) return unauthorized();
  final orgId = organizationId(context);
  if (context.request.method == HttpMethod.get) {
    final clients = BackendStore.appClientsFor(orgId);
    return Response.json(
      body: {
        'status': 'success',
        'organizationId': orgId,
        'activeWindowMinutes': 5,
        'activeCount':
            clients.where((client) => client['active'] == true).length,
        'totalCount': clients.length,
        'clients': clients,
      },
    );
  }
  if (context.request.method != HttpMethod.post) {
    return Response(statusCode: 405, body: 'Method Not Allowed');
  }
  try {
    final payload = await context.request.body().then(jsonDecode);
    if (payload is! Map) {
      return Response.json(
          statusCode: 400, body: {'error': 'Invalid client heartbeat.'});
    }
    final clientId = payload['clientId'];
    if (clientId is! String ||
        clientId.trim().length < 8 ||
        clientId.length > 160) {
      return Response.json(
          statusCode: 400, body: {'error': 'A stable clientId is required.'});
    }
    final record = BackendStore.upsertAppClient(orgId, {
      'clientId': clientId.trim(),
      'platform': payload['platform'],
      'appVersion': payload['appVersion'],
      'deviceLabel': payload['deviceLabel'],
      'region': payload['region'],
    });
    return Response.json(statusCode: 201, body: {
      'status': 'accepted',
      'organizationId': orgId,
      'client': record,
    });
  } catch (_) {
    return Response.json(
        statusCode: 400, body: {'error': 'Invalid client heartbeat.'});
  }
}
