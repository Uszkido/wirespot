import 'package:dart_frog/dart_frog.dart';
import 'package:wirespot_backend/auth.dart';
import 'package:wirespot_backend/backend_store.dart';

Future<Response> onRequest(RequestContext context) async {
  if (!isPlatformAdmin(context)) {
    return Response.json(
        statusCode: 403,
        body: {'error': 'Platform administrator credentials are required.'});
  }
  if (context.request.method != HttpMethod.get) {
    return Response(statusCode: 405, body: 'Method Not Allowed');
  }
  final users = BackendStore.accountSummaries();
  final sessions = BackendStore.sessionSummaries();
  final bindings = BackendStore.pairingSummaries();
  final queues = BackendStore.commandSummaries();
  final clients = BackendStore.allAppClients();
  final organizations = <String>{
    ...users.map((user) => user['organizationId']?.toString() ?? ''),
    ...clients.map((client) => client['organizationId']?.toString() ?? ''),
  }..remove('');
  return Response.json(body: {
    'status': 'success',
    'organizations': organizations.length,
    'users': users,
    'sessions': sessions,
    'bindings': bindings,
    'queues': queues,
    'clients': clients,
    'cookies': {
      'storedByApi': false,
      'description':
          'Browser session credentials remain in the administrator browser and are never stored or displayed by the API.',
    },
    'profiles': {
      'source': 'workspace backups',
      'count': 0,
      'description':
          'Profiles are workspace data; inspect them from the customer workspace or backup records.',
    },
    'deployment': {
      'productionReady': productionConfigurationReady,
      'authenticationMode': authenticationModeLabel,
      'configurationGaps': productionConfigurationGaps,
    },
  });
}
