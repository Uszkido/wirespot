import '../entities/router_entity.dart';
import 'mikrotik_script_generator_service.dart';
import 'router_connection_service.dart';

enum SetupStepStatus { pending, running, passed, failed, rolledBack }

class PhoneOnlySetupStepResult {
  const PhoneOnlySetupStepResult({
    required this.step,
    required this.status,
    this.error,
  });

  final MikroTikProvisioningStep step;
  final SetupStepStatus status;
  final Object? error;
}

class PhoneOnlySetupReport {
  const PhoneOnlySetupReport({required this.steps, required this.rolledBack});

  final List<PhoneOnlySetupStepResult> steps;
  final bool rolledBack;

  bool get succeeded =>
      steps.every((step) => step.status == SetupStepStatus.passed);
}

/// Applies the generated plan in order and verifies the RouterOS API after
/// every step. A caller supplies the rollback operation so the same service is
/// usable with local backups or cloud-agent backups.
class PhoneOnlySetupService {
  const PhoneOnlySetupService();

  Future<PhoneOnlySetupReport> apply({
    required RouterEntity router,
    required RouterConnectionService connection,
    required MikroTikProvisioningPlan plan,
    Future<void> Function()? rollback,
  }) async {
    if (router.vendor != RouterVendor.mikrotik) {
      throw UnsupportedError(
        'Phone-only bootstrap currently targets MikroTik RouterOS.',
      );
    }
    final results = <PhoneOnlySetupStepResult>[];
    for (final step in plan.steps) {
      try {
        await connection.execute(router, step.command);
        await connection.execute(router, '/system/identity/print');
        results.add(
          PhoneOnlySetupStepResult(step: step, status: SetupStepStatus.passed),
        );
      } catch (error) {
        results.add(
          PhoneOnlySetupStepResult(
            step: step,
            status: SetupStepStatus.failed,
            error: error,
          ),
        );
        if (rollback != null) {
          try {
            await rollback();
            results.add(
              PhoneOnlySetupStepResult(
                step: step,
                status: SetupStepStatus.rolledBack,
                error: error,
              ),
            );
          } catch (_) {}
        }
        return PhoneOnlySetupReport(
          steps: results,
          rolledBack: rollback != null,
        );
      }
    }
    return PhoneOnlySetupReport(steps: results, rolledBack: false);
  }
}
