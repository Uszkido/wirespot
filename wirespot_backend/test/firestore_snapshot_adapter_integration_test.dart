import 'dart:io';

import 'package:test/test.dart';
import 'package:wirespot_backend/firestore_snapshot_adapter.dart';

void main() {
  final enabled =
      Platform.environment['WIRESPOT_FIRESTORE_INTEGRATION'] == 'true';
  final projectId = Platform.environment['FIREBASE_PROJECT_ID'] ?? '';
  final credentials =
      Platform.environment['FIREBASE_SERVICE_ACCOUNT_JSON'] ?? '';

  test(
    'Firestore snapshot adapter writes and reads a staging snapshot',
    () async {
      final adapter = FirestoreSnapshotAdapter(
        projectId: projectId,
        serviceAccountJson: credentials,
        documentPath: 'wirespot/adapter-test-staging',
      );
      final snapshot = {
        'testMarker':
            'wirespot-adapter-${DateTime.now().microsecondsSinceEpoch}',
        'organization': 'staging-only',
      };
      await adapter.save(snapshot);
      expect(await adapter.load(), snapshot);
      await adapter.close();
    },
    skip: enabled && projectId.isNotEmpty && credentials.isNotEmpty
        ? false
        : 'Set WIRESPOT_FIRESTORE_INTEGRATION=true and staging credentials to run.',
  );
}
