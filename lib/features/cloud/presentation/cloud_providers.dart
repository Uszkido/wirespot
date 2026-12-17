import 'package:flutter_riverpod/legacy.dart';

import '../../../core/di/providers.dart';
import 'cloud_controller.dart';

final cloudControllerProvider =
    StateNotifierProvider<CloudController, CloudState>((ref) {
      return CloudController(
        settingsService: ref.watch(cloudSettingsServiceProvider),
        syncRepository: ref.watch(cloudSyncRepositoryProvider),
        syncService: ref.watch(cloudSyncServiceProvider),
        commandService: ref.watch(cloudCommandServiceProvider),
        apiClient: ref.watch(cloudApiClientProvider),
        backupService: ref.watch(cloudBackupServiceProvider),
        telemetryService: ref.watch(cloudTelemetryServiceProvider),
      );
    });
