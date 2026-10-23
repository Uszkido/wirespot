import 'package:dart_frog/dart_frog.dart';
import 'package:wirespot_backend/auth.dart';

/// Returns the organization and role claims resolved by the API for the
/// supplied bearer token. Clients must use these claims for UI permissions;
/// they must not infer ownership from the fact that a token was accepted.
Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.get) {
    return Response(statusCode: 405, body: 'Method Not Allowed');
  }
  final current = principal(context);
  if (current == null) return unauthorized();
  return Response.json(
    body: {
      'status': 'success',
      'user': {
        'organizationId': current.organizationId,
        'role': current.role,
      },
    },
  );
}
