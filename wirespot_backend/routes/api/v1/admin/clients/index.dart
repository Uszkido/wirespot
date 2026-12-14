import 'package:dart_frog/dart_frog.dart';
import 'package:wirespot_backend/auth.dart';
import 'package:wirespot_backend/backend_store.dart';

Future<Response> onRequest(RequestContext context) async {
  if (!isPlatformAdmin(context)) {
    return Response.json(
      statusCode: 403,
      body: {'error': 'Platform administrator credentials are required.'},
    );
  }
  if (context.request.method == HttpMethod.delete) {
    final orgId = context.request.uri.queryParameters['organizationId']?.trim();
    final clientId = context.request.uri.queryParameters['clientId']?.trim();
    if (orgId == null ||
        orgId.isEmpty ||
        clientId == null ||
        clientId.isEmpty) {
      return Response.json(
          statusCode: 400,
          body: {'error': 'organizationId and clientId are required.'});
    }
    final removed = BackendStore.deleteAppClient(orgId, clientId);
    return Response.json(body: {'status': removed ? 'removed' : 'not_found'});
  }
  if (context.request.method != HttpMethod.get) {
    return Response(statusCode: 405, body: 'Method Not Allowed');
  }
  final clients = BackendStore.allAppClients();
  return Response.json(
    body: {
      'status': 'success',
      'activeWindowMinutes': 5,
      'activeCount': clients.where((client) => client['active'] == true).length,
      'totalCount': clients.length,
      'organizations':
          clients.map((client) => client['organizationId']).toSet().length,
      'clients': clients,
    },
  );
}
