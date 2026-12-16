import 'package:wirespot_backend/auth.dart';
import 'dart:io';

import 'package:dart_frog/dart_frog.dart';

Response onRequest(RequestContext context) {
  return Response.json(
    body: {
      'status': 'ok',
      'timestamp': DateTime.now().toIso8601String(),
      'database': BackendStore.persistenceLabel,
      'productionReady': productionConfigurationReady,
      'productionConfigurationGaps': productionConfigurationGaps,
      'authenticationMode': authenticationModeLabel,
    },
  );
}
