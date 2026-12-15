import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/branding/app_branding.dart';
import '../../../core/di/providers.dart';
import '../../../core/licensing/billing_plan.dart';
import '../../../core/licensing/entitlement_snapshot.dart';
import '../../../core/licensing/premium_feature.dart';
import '../../../core/localization/app_text.dart';
import '../../../core/platform/external_action_service.dart';
import '../../../core/printer/printer_models.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/utils/id_generator.dart';
import '../../../shared/widgets/brand_logo.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../../authentication/domain/entities/operator_role.dart';
import '../../authentication/domain/services/biometric_auth_service.dart';
import '../../cloud/presentation/cloud_providers.dart';
import '../../scheduler/domain/entities/scheduled_task.dart';
import '../../voucher/domain/entities/ticket_template.dart';
import '../../voucher/domain/entities/voucher_encoding_settings.dart';
import '../../voucher/domain/entities/voucher_entity.dart';
import '../../voucher/presentation/voucher_providers.dart';
import '../domain/entities/app_settings.dart';
import '../domain/entities/backup_payload.dart';
import '../domain/entities/printer_config_entity.dart';
import 'settings_providers.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);
    final text = AppText(settings.asData?.value.languageCode ?? 'en');
    final printers = ref.watch(printerConfigsProvider);
    final entitlement = ref.watch(entitlementSnapshotProvider);
    final encoding = ref.watch(voucherEncodingSettingsProvider);
    final selectedTemplate = ref.watch(selectedTicketTemplateProvider);
    final schedulerTasks = ref.watch(schedulerTasksProvider);
    final role =
        ref.watch(cloudControllerProvider).session?.role ?? OperatorRole.owner;
    final isReadOnly = OperatorPermissionMatrix.isReadOnly(role);

    Widget editable(Widget child) {
      if (!isReadOnly) return child;
      return IgnorePointer(child: Opacity(opacity: 0.58, child: child));
    }

    return Scaffold(
      appBar: AppBar(title: Text(text.settings)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const _SetupGuideCard(),
          const SizedBox(height: 16),
          if (isReadOnly)
            const Card(
              child: ListTile(
                leading: Icon(Icons.lock_outline),
                title: Text('Read-only operator access'),
                subtitle: Text(
                  'Your viewer role can review settings but cannot change them.',
                ),
              ),
            ),
          editable(
            settings.when(
              data: (value) => _CoBrandingCard(
                settings: value,
                entitlement: entitlement.asData?.value,
              ),
              error: (error, stackTrace) =>
                  Text('Could not load business branding: $error'),
              loading: () => const LinearProgressIndicator(),
            ),
          ),
          const SizedBox(height: 16),
          editable(const _SecurityCard()),
          const SizedBox(height: 16),
          const _PermissionSettingsCard(),
          const SizedBox(height: 16),
          editable(const _WireGuardSettingsCard()),
          const SizedBox(height: 16),
          editable(const _CloudSyncSettingsCard()),
          const SizedBox(height: 16),
          entitlement.when(
            data: (value) => _PremiumLicenseCard(entitlement: value),
            error: (error, stackTrace) =>
                Text('Could not load license: $error'),
            loading: () => const LinearProgressIndicator(),
          ),
          const SizedBox(height: 16),
          editable(
            settings.when(
              data: (value) => _PreferencesCard(settings: value),
              error: (error, stackTrace) =>
                  Text('Could not load settings: $error'),
              loading: () => const LinearProgressIndicator(),
            ),
          ),
          const SizedBox(height: 16),
          editable(
            encoding.when(
              data: (value) => _VoucherEncodingCard(settings: value),
              error: (error, stackTrace) =>
                  Text('Could not load voucher encoding: $error'),
              loading: () => const LinearProgressIndicator(),
            ),
          ),
          const SizedBox(height: 16),
          editable(
            selectedTemplate.when(
              data: (value) => _TicketTemplateCard(
                selected: value,
                entitlement: entitlement.asData?.value,
              ),
              error: (error, stackTrace) =>
                  Text('Could not load ticket templates: $error'),
              loading: () => const LinearProgressIndicator(),
            ),
          ),
          const SizedBox(height: 16),
          editable(
            schedulerTasks.when(
              data: (tasks) => _SchedulerCard(
                tasks: tasks,
                entitlement: entitlement.asData?.value,
              ),
              error: (error, stackTrace) =>
                  Text('Could not load scheduler: $error'),
              loading: () => const LinearProgressIndicator(),
            ),
          ),
          const SizedBox(height: 16),
          editable(
            printers.when(
              data: (items) => _PrinterCard(printers: items),
              error: (error, stackTrace) =>
                  Text('Could not load printers: $error'),
              loading: () => const LinearProgressIndicator(),
            ),
          ),
          const SizedBox(height: 16),
          editable(const _BackupCard()),
          const SizedBox(height: 16),
          editable(const _CloudBackupCard()),
        ],
      ),
    );
  }
}

class _SetupGuideCard extends StatelessWidget {
  const _SetupGuideCard();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.auto_awesome_outlined),
        title: const Text('Replay setup walkthrough'),
        subtitle: const Text(
          'Review router, VPN, cloud sync, and hotspot setup steps.',
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push(AppRoutes.onboarding),
      ),
    );
  }
}

class _PermissionSettingsCard extends ConsumerWidget {
  const _PermissionSettingsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = AppText(
      ref.watch(appSettingsProvider).asData?.value.languageCode ?? 'en',
    );
    return Card(
      child: ListTile(
        leading: const Icon(Icons.admin_panel_settings_outlined),
        title: Text(text.permissionReadiness),
        subtitle: Text(text.permissionReadinessSubtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push(AppRoutes.permissions),
      ),
    );
  }
}

class _WireGuardSettingsCard extends ConsumerWidget {
  const _WireGuardSettingsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = AppText(
      ref.watch(appSettingsProvider).asData?.value.languageCode ?? 'en',
    );
    return Card(
      child: ListTile(
        leading: const Icon(Icons.vpn_key_outlined),
        title: Text(text.wireGuardVpn),
        subtitle: Text(text.wireGuardVpnSubtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push(AppRoutes.wireGuard),
      ),
    );
  }
}

class _CloudSyncSettingsCard extends ConsumerWidget {
  const _CloudSyncSettingsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = AppText(
      ref.watch(appSettingsProvider).asData?.value.languageCode ?? 'en',
    );
    return Card(
      child: ListTile(
        leading: const Icon(Icons.cloud_sync_outlined),
        title: Text(text.cloudSync),
        subtitle: Text(text.cloudSyncSubtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push(AppRoutes.cloud),
      ),
    );
  }
}

class _SchedulerCard extends ConsumerWidget {
  const _SchedulerCard({required this.tasks, required this.entitlement});

  final List<ScheduledTask> tasks;
  final EntitlementSnapshot? entitlement;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isPremium = entitlement?.allows(PremiumFeature.scheduler) ?? false;
    final text = AppText(
      ref.watch(appSettingsProvider).asData?.value.languageCode ?? 'en',
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    text.scheduler,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (!isPremium) Chip(label: Text(text.premium)),
              ],
            ),
            const SizedBox(height: 8),
            for (final task in tasks)
              SwitchListTile(
                value: isPremium && task.enabled,
                onChanged: isPremium
                    ? (value) async {
                        await ref
                            .read(schedulerSettingsServiceProvider)
                            .save(task.copyWith(enabled: value));
                        ref.invalidate(schedulerTasksProvider);
                      }
                    : null,
                title: Text(
                  text.scheduledTaskLabel(task.type.name, task.label),
                ),
                subtitle: Text(
                  '${text.everyMinutes(task.intervalMinutes)}\n'
                  '${text.lastRun}: ${_lastRunText(task)}',
                ),
                contentPadding: EdgeInsets.zero,
              ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: isPremium
                  ? () async {
                      final messenger = ScaffoldMessenger.of(context);
                      final results = await ref
                          .read(schedulerExecutionServiceProvider)
                          .runDueTasks();
                      ref.invalidate(schedulerTasksProvider);
                      if (!context.mounted) {
                        return;
                      }
                      final summary = results.isEmpty
                          ? text.noSchedulerTasksDue
                          : text.ranSchedulerTasks(results.length);
                      messenger.showSnackBar(SnackBar(content: Text(summary)));
                    }
                  : null,
              icon: const Icon(Icons.play_arrow_outlined),
              label: Text(text.runDueTasksNow),
            ),
          ],
        ),
      ),
    );
  }

  String _lastRunText(ScheduledTask task) {
    final ranAt = task.lastRunAt;
    if (ranAt == null) {
      return task.lastRunStatus;
    }
    return '${ranAt.year}-${_two(ranAt.month)}-${_two(ranAt.day)} '
        '${_two(ranAt.hour)}:${_two(ranAt.minute)} - '
        '${task.lastRunStatus}';
  }

  String _two(int value) => value.toString().padLeft(2, '0');
}

class _TicketTemplateCard extends ConsumerWidget {
  const _TicketTemplateCard({
    required this.selected,
    required this.entitlement,
  });

  final TicketTemplate selected;
  final EntitlementSnapshot? entitlement;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isPremium =
        entitlement?.allows(PremiumFeature.ticketTemplates) ?? false;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Ticket templates',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (!isPremium) const Chip(label: Text('Premium')),
              ],
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<TicketTemplate>(
              initialValue: selected,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Receipt layout',
                prefixIcon: Icon(Icons.confirmation_number_outlined),
              ),
              items: [
                for (final template in TicketTemplate.defaults)
                  DropdownMenuItem(
                    value: template,
                    child: Text(
                      '${template.name} - ${template.paperWidthMm}mm',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: isPremium
                  ? (template) async {
                      if (template == null) {
                        return;
                      }
                      await ref
                          .read(ticketTemplateSettingsServiceProvider)
                          .saveSelected(template);
                      ref.invalidate(selectedTicketTemplateProvider);
                    }
                  : null,
            ),
            const SizedBox(height: 8),
            Text(
              selected.description,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: isPremium
                      ? () => _showTemplateEditor(context, ref, selected)
                      : null,
                  icon: const Icon(Icons.tune_outlined),
                  label: const Text('Edit layout'),
                ),
                Chip(label: Text('${selected.paperWidthMm}mm')),
                if (selected.showLogo) const Chip(label: Text('Logo')),
                if (selected.showQrCode) const Chip(label: Text('QR')),
                if (selected.showPrice) const Chip(label: Text('Price')),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showTemplateEditor(
    BuildContext context,
    WidgetRef ref,
    TicketTemplate selected,
  ) async {
    final nameController = TextEditingController(text: selected.name);
    final footerController = TextEditingController(text: selected.footer);
    var paperWidthMm = selected.paperWidthMm;
    var showLogo = selected.showLogo;
    var showQrCode = selected.showQrCode;
    var showPrice = selected.showPrice;

    try {
      final template = await showDialog<TicketTemplate>(
        context: context,
        builder: (context) => StatefulBuilder(
          builder: (context, setState) => AlertDialog(
            title: const Text('Edit ticket layout'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: 'Template name',
                      prefixIcon: Icon(Icons.badge_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<int>(
                    segments: const [
                      ButtonSegment(
                        value: 58,
                        label: Text('58mm'),
                        icon: Icon(Icons.receipt_long_outlined),
                      ),
                      ButtonSegment(
                        value: 80,
                        label: Text('80mm'),
                        icon: Icon(Icons.table_rows_outlined),
                      ),
                    ],
                    selected: {paperWidthMm},
                    onSelectionChanged: (value) {
                      setState(() => paperWidthMm = value.first);
                    },
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    value: showLogo,
                    onChanged: (value) => setState(() => showLogo = value),
                    title: const Text('Show logo marker'),
                    contentPadding: EdgeInsets.zero,
                  ),
                  SwitchListTile(
                    value: showQrCode,
                    onChanged: (value) => setState(() => showQrCode = value),
                    title: const Text('Show QR code'),
                    contentPadding: EdgeInsets.zero,
                  ),
                  SwitchListTile(
                    value: showPrice,
                    onChanged: (value) => setState(() => showPrice = value),
                    title: const Text('Show price'),
                    contentPadding: EdgeInsets.zero,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: footerController,
                    minLines: 2,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Footer',
                      prefixIcon: Icon(Icons.notes_outlined),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton.icon(
                onPressed: () {
                  Navigator.of(context).pop(
                    selected.copyWith(
                      name: nameController.text.trim().isEmpty
                          ? selected.name
                          : nameController.text.trim(),
                      paperWidthMm: paperWidthMm,
                      showLogo: showLogo,
                      showQrCode: showQrCode,
                      showPrice: showPrice,
                      footer: footerController.text.trim().isEmpty
                          ? selected.footer
                          : footerController.text.trim(),
                    ),
                  );
                },
                icon: const Icon(Icons.save_outlined),
                label: const Text('Save'),
              ),
            ],
          ),
        ),
      );

      if (template == null) {
        return;
      }
      await ref
          .read(ticketTemplateSettingsServiceProvider)
          .saveCustom(template);
      if (!context.mounted) {
        return;
      }
      ref
        ..invalidate(selectedTicketTemplateProvider)
        ..invalidate(voucherTicketTemplateProvider);
    } finally {
      // showDialog returns before its exit animation has fully detached the
      // TextFields. Dispose after that frame to avoid Flutter's dependents
      // assertion in debug builds.
      await Future<void>.delayed(const Duration(milliseconds: 300));
      nameController.dispose();
      footerController.dispose();
    }
  }
}

class _PremiumLicenseCard extends ConsumerWidget {
  const _PremiumLicenseCard({required this.entitlement});

  final EntitlementSnapshot entitlement;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider).asData?.value;
    final text = AppText(settings?.languageCode ?? 'en');
    final controller = TextEditingController(
      text: entitlement.licenseKey ?? '',
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    text.premiumLicense,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Chip(label: Text(entitlement.statusLabel)),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              entitlement.isPremium
                  ? 'This device has active WireSpot access. Trial limits no longer apply.'
                  : entitlement.isTrialActive
                  ? 'WireSpot includes a 7-day trial. Add a license anytime to keep access after the trial.'
                  : 'Trial ended. Enter a valid device license to continue using WireSpot.',
            ),
            const SizedBox(height: 12),
            _LicenseStatusRow(
              label: text.activePlan,
              value: entitlement.planLabel,
            ),
            _LicenseStatusRow(
              label: text.trialStatus,
              value: entitlement.isTrialActive
                  ? '${entitlement.trialDaysRemaining} days left'
                  : 'Ended',
            ),
            _LicenseStatusRow(
              label: text.licenseSource,
              value: entitlement.source.label,
            ),
            if (entitlement.entitlementEndsAt != null)
              _LicenseStatusRow(
                label: 'Renewal/expiry',
                value: _date(entitlement.entitlementEndsAt!),
              ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.fingerprint),
              title: const Text('Device license ID'),
              subtitle: SelectableText(entitlement.deviceId),
              trailing: IconButton(
                tooltip: 'Copy device ID',
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: entitlement.deviceId));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Device ID copied.')),
                  );
                },
                icon: const Icon(Icons.copy),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              decoration: const InputDecoration(
                labelText: 'License key',
                helperText:
                    'Device-bound license key or temporary dev license.',
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () async {
                await ref
                    .read(entitlementServiceProvider)
                    .saveDevLicense(controller.text);
                ref.invalidate(entitlementSnapshotProvider);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('License saved. Status will refresh now.'),
                    ),
                  );
                }
              },
              icon: const Icon(Icons.workspace_premium_outlined),
              label: const Text('Apply license'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: entitlement.isPremium
                  ? () async {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text('Deactivate this device?'),
                          content: const Text(
                            'This removes the local activation from this device. It does not cancel a subscription.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context, false),
                              child: const Text('Cancel'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(context, true),
                              child: const Text('Deactivate'),
                            ),
                          ],
                        ),
                      );
                      if (confirmed != true) return;
                      await ref
                          .read(entitlementServiceProvider)
                          .deactivateDevice();
                      ref.invalidate(entitlementSnapshotProvider);
                    }
                  : null,
              icon: const Icon(Icons.no_accounts_outlined),
              label: const Text('Deactivate this device'),
            ),
            const SizedBox(height: 16),
            Text(
              'Subscription plans',
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            for (final plan in BillingPlan.values.where(
              (plan) => plan != BillingPlan.trial,
            ))
              _BillingPlanTile(plan: plan),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: () async {
                try {
                  await const MethodChannel(
                    'com.wirespot.app/play_store',
                  ).invokeMethod<bool>('openSubscriptions');
                } on PlatformException catch (error) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          error.message ??
                              'Could not open Google Play subscriptions.',
                        ),
                      ),
                    );
                  }
                }
              },
              icon: const Icon(Icons.shop_outlined),
              label: const Text('Google Play subscription'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () {
                final request = [
                  'WireSpot license request',
                  'Device ID: ${entitlement.deviceId}',
                  'Plan: ${BillingPlan.proMonthly.title}',
                  'Contact: ${AppBranding.supportEmail}',
                ].join('\n');
                Clipboard.setData(ClipboardData(text: request));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('License request copied.')),
                );
              },
              icon: const Icon(Icons.content_copy_outlined),
              label: const Text('Copy license request'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () async {
                final opened = await ExternalActionService.openWebsite(
                  AppBranding.activationWebsite,
                );
                if (!opened && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Could not open the Vexel activation page.',
                      ),
                    ),
                  );
                }
              },
              icon: const Icon(Icons.open_in_new),
              label: const Text('Request activation by email'),
            ),
          ],
        ),
      ),
    );
  }

  String _date(DateTime value) {
    return '${value.year}-${value.month.toString().padLeft(2, '0')}-'
        '${value.day.toString().padLeft(2, '0')}';
  }
}

class _LicenseStatusRow extends StatelessWidget {
  const _LicenseStatusRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _BillingPlanTile extends StatelessWidget {
  const _BillingPlanTile({required this.plan});

  final BillingPlan plan;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: Theme.of(context).colorScheme.outline),
          borderRadius: BorderRadius.circular(8),
        ),
        child: ListTile(
          dense: true,
          leading: const Icon(Icons.workspace_premium_outlined),
          title: Text(plan.title),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(plan.description),
              const SizedBox(height: 4),
              Text(
                plan.monthlyPriceGuide,
                style: Theme.of(
                  context,
                ).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VoucherEncodingCard extends ConsumerWidget {
  const _VoucherEncodingCard({required this.settings});

  final VoucherEncodingSettings settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefixController = TextEditingController(
      text: settings.defaultPrefix,
    );
    final usernameMinController = TextEditingController(
      text: '${settings.usernameMinLength}',
    );
    final usernameMaxController = TextEditingController(
      text: '${settings.usernameMaxLength}',
    );
    final passwordMinController = TextEditingController(
      text: '${settings.passwordMinLength}',
    );
    final passwordMaxController = TextEditingController(
      text: '${settings.passwordMaxLength}',
    );
    var mode = settings.mode;
    var characterSet = settings.characterSet;
    var excludeConfusing = settings.excludeConfusingCharacters;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: StatefulBuilder(
          builder: (context, setState) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Voucher encoding',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<VoucherCodeMode>(
                initialValue: mode,
                decoration: const InputDecoration(
                  labelText: 'Default code mode',
                ),
                items: const [
                  DropdownMenuItem(
                    value: VoucherCodeMode.usernamePassword,
                    child: Text('Username + password'),
                  ),
                  DropdownMenuItem(
                    value: VoucherCodeMode.usernameOnly,
                    child: Text('Username only'),
                  ),
                  DropdownMenuItem(
                    value: VoucherCodeMode.pinOnly,
                    child: Text('Username as PIN only'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setState(() => mode = value);
                  }
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<VoucherCharacterSet>(
                initialValue: characterSet,
                decoration: const InputDecoration(labelText: 'Characters'),
                items: const [
                  DropdownMenuItem(
                    value: VoucherCharacterSet.numeric,
                    child: Text('Numeric'),
                  ),
                  DropdownMenuItem(
                    value: VoucherCharacterSet.alphabetic,
                    child: Text('Alphabetic'),
                  ),
                  DropdownMenuItem(
                    value: VoucherCharacterSet.alphanumeric,
                    child: Text('Alphanumeric'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setState(() => characterSet = value);
                  }
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: prefixController,
                decoration: const InputDecoration(labelText: 'Default prefix'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: usernameMinController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'User min'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: usernameMaxController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'User max'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: passwordMinController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Pass min'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: passwordMaxController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Pass max'),
                    ),
                  ),
                ],
              ),
              SwitchListTile(
                value: excludeConfusing,
                onChanged: (value) => setState(() => excludeConfusing = value),
                title: const Text('Avoid confusing characters'),
                subtitle: const Text(
                  'Skips values like 0/O and 1/I where possible.',
                ),
                contentPadding: EdgeInsets.zero,
              ),
              FilledButton.icon(
                onPressed: () async {
                  await ref
                      .read(voucherEncodingSettingsServiceProvider)
                      .save(
                        VoucherEncodingSettings(
                          mode: mode,
                          characterSet: characterSet,
                          defaultPrefix: prefixController.text.trim(),
                          usernameMinLength:
                              int.tryParse(usernameMinController.text) ?? 4,
                          usernameMaxLength:
                              int.tryParse(usernameMaxController.text) ?? 10,
                          passwordMinLength:
                              int.tryParse(passwordMinController.text) ?? 4,
                          passwordMaxLength:
                              int.tryParse(passwordMaxController.text) ?? 10,
                          excludeConfusingCharacters: excludeConfusing,
                        ),
                      );
                  ref.invalidate(voucherEncodingSettingsProvider);
                },
                icon: const Icon(Icons.save_outlined),
                label: const Text('Save encoding'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SecurityCard extends ConsumerStatefulWidget {
  const _SecurityCard();

  @override
  ConsumerState<_SecurityCard> createState() => _SecurityCardState();
}

class _SecurityCardState extends ConsumerState<_SecurityCard> {
  AppLockMode _lockMode = AppLockMode.never;
  late final Future<List<BiometricType>> _biometricMethodsFuture;

  @override
  void initState() {
    super.initState();
    _biometricMethodsFuture = ref
        .read(biometricAuthServiceProvider)
        .availableBiometrics();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final value = await ref
          .read(settingsRepositoryProvider)
          .readSetting(AppSettingsKeys.appLockMode);
      if (!mounted) return;
      setState(() {
        _lockMode = AppLockMode.values.firstWhere(
          (mode) => mode.name == value,
          orElse: () => AppLockMode.never,
        );
      });
    });
  }

  Future<void> _saveLockMode(AppLockMode mode) async {
    setState(() => _lockMode = mode);
    await ref
        .read(settingsRepositoryProvider)
        .writeSetting(AppSettingsKeys.appLockMode, mode.name);
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(appSettingsProvider).asData?.value;
    final text = AppText(settings?.languageCode ?? 'en');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              text.security,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            FutureBuilder<List<BiometricType>>(
              future: _biometricMethodsFuture,
              builder: (context, snapshot) {
                final methods = snapshot.data ?? const <BiometricType>[];
                final description = BiometricAuthService.describe(methods);
                final ready = methods.isNotEmpty;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(
                          ready
                              ? Icons.verified_user_outlined
                              : Icons.lock_outline,
                          size: 20,
                          color: ready
                              ? Theme.of(context).colorScheme.primary
                              : Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            ready
                                ? 'Biometric unlock is ready'
                                : 'PIN unlock is ready',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        Chip(
                          label: Text(ready ? 'Available' : 'Fallback'),
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      ready
                          ? 'Available methods: $description. The PIN remains your fallback.'
                          : 'Local PIN protects this device. Enroll a device biometric to enable faster unlock.',
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<AppLockMode>(
              initialValue: _lockMode,
              decoration: const InputDecoration(
                labelText: 'Automatic app lock',
                prefixIcon: Icon(Icons.lock_clock_outlined),
              ),
              items: const [
                DropdownMenuItem(
                  value: AppLockMode.never,
                  child: Text('Never (manual sign out only)'),
                ),
                DropdownMenuItem(
                  value: AppLockMode.onBackground,
                  child: Text('When app goes to background'),
                ),
                DropdownMenuItem(
                  value: AppLockMode.afterFiveMinutes,
                  child: Text('After 5 minutes away'),
                ),
              ],
              onChanged: (mode) {
                if (mode != null) _saveLockMode(mode);
              },
            ),
            const SizedBox(height: 8),
            Text(
              'Choose how aggressively WireSpot should require your PIN or biometrics again.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () async {
                await ref.read(authControllerProvider).signOut();
                if (context.mounted) {
                  context.go(AppRoutes.login);
                }
              },
              icon: const Icon(Icons.logout),
              label: const Text('Sign out'),
            ),
          ],
        ),
      ),
    );
  }
}

// Brand information now lives exclusively on the dedicated About page.
// ignore: unused_element
class _BrandCard extends StatelessWidget {
  const _BrandCard();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const BrandLogo(size: 56, borderRadius: 12),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppBranding.appName,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        AppBranding.partnershipLine,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              AppBranding.tagline,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: colorScheme.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              AppBranding.aboutDescription,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.info_outline, size: 18),
                const SizedBox(width: 8),
                Text('Version ${AppBranding.version}'),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    AppBranding.releaseChannel,
                    textAlign: TextAlign.end,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            DecoratedBox(
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Padding(
                padding: EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _SupportLine(
                      icon: Icons.handshake_outlined,
                      label: 'Partner',
                      value: AppBranding.collaboratorName,
                      action: SupportContactAction.copy,
                    ),
                    SizedBox(height: 8),
                    _SupportLine(
                      icon: Icons.mail_outline,
                      label: 'Email',
                      value: AppBranding.supportEmail,
                      action: SupportContactAction.email,
                    ),
                    SizedBox(height: 8),
                    _SupportLine(
                      icon: Icons.phone_outlined,
                      label: 'Phone',
                      value: AppBranding.supportPhone,
                      action: SupportContactAction.phone,
                    ),
                    SizedBox(height: 8),
                    _SupportLine(
                      icon: Icons.language_outlined,
                      label: 'Website',
                      value: AppBranding.website,
                      action: SupportContactAction.website,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum SupportContactAction { copy, email, phone, website }

class _SupportLine extends StatelessWidget {
  const _SupportLine({
    required this.icon,
    required this.label,
    required this.value,
    required this.action,
  });

  final IconData icon;
  final String label;
  final String value;
  final SupportContactAction action;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => _open(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Icon(icon, size: 18),
            const SizedBox(width: 10),
            SizedBox(
              width: 58,
              child: Text(
                label,
                style: Theme.of(
                  context,
                ).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            Expanded(
              child: SelectableText(
                value,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            IconButton(
              tooltip: _actionTooltip,
              onPressed: () => _open(context),
              icon: Icon(_actionIcon, size: 18),
            ),
            IconButton(
              tooltip: 'Copy $label',
              onPressed: () => _copy(context),
              icon: const Icon(Icons.copy, size: 18),
            ),
          ],
        ),
      ),
    );
  }

  IconData get _actionIcon {
    return switch (action) {
      SupportContactAction.email => Icons.outgoing_mail,
      SupportContactAction.phone => Icons.call_outlined,
      SupportContactAction.website => Icons.open_in_browser_outlined,
      SupportContactAction.copy => Icons.info_outline,
    };
  }

  String get _actionTooltip {
    return switch (action) {
      SupportContactAction.email => 'Email support',
      SupportContactAction.phone => 'Call support',
      SupportContactAction.website => 'Open website',
      SupportContactAction.copy => 'View $label',
    };
  }

  Future<void> _open(BuildContext context) async {
    if (action == SupportContactAction.copy) {
      _copy(context);
      return;
    }
    final opened = await (switch (action) {
      SupportContactAction.email => ExternalActionService.openEmail(value),
      SupportContactAction.phone => ExternalActionService.openPhone(value),
      SupportContactAction.website => ExternalActionService.openWebsite(value),
      SupportContactAction.copy => Future.value(false),
    });
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not open $label.')));
    }
  }

  void _copy(BuildContext context) {
    Clipboard.setData(ClipboardData(text: value));
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('$label copied.')));
  }
}

class _PreferencesCard extends ConsumerWidget {
  const _PreferencesCard({required this.settings});

  final AppSettingsSnapshot settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = AppText(settings.languageCode);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              text.preferences,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<AppThemePreference>(
              initialValue: settings.themePreference,
              decoration: InputDecoration(labelText: text.theme),
              items: const [
                DropdownMenuItem(
                  value: AppThemePreference.system,
                  child: Text('System'),
                ),
                DropdownMenuItem(
                  value: AppThemePreference.light,
                  child: Text('Light'),
                ),
                DropdownMenuItem(
                  value: AppThemePreference.dark,
                  child: Text('Dark'),
                ),
                DropdownMenuItem(
                  value: AppThemePreference.ocean,
                  child: Text('Ocean'),
                ),
                DropdownMenuItem(
                  value: AppThemePreference.glass,
                  child: Text('Liquid glass'),
                ),
                DropdownMenuItem(
                  value: AppThemePreference.colorful,
                  child: Text('Colorful'),
                ),
                DropdownMenuItem(
                  value: AppThemePreference.hacker,
                  child: Text('Hacker'),
                ),
                DropdownMenuItem(
                  value: AppThemePreference.playful,
                  child: Text('Playful'),
                ),
              ],
              onChanged: (value) {
                if (value != null) {
                  _save(ref, settings.copyWith(themePreference: value));
                }
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: settings.languageCode,
              decoration: InputDecoration(labelText: text.language),
              items: [
                for (final language in AppSettingsOptions.languages)
                  DropdownMenuItem(
                    value: language.code,
                    child: Text('${language.name} - ${language.nativeName}'),
                  ),
              ],
              onChanged: (value) {
                if (value != null) {
                  _save(ref, settings.copyWith(languageCode: value));
                }
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: settings.currencyCode,
              isExpanded: true,
              decoration: InputDecoration(labelText: text.defaultCurrency),
              items: [
                for (final currency in AppSettingsOptions.currencies)
                  DropdownMenuItem(
                    value: currency.code,
                    child: Text(
                      currency.label,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (value) {
                if (value != null) {
                  _save(ref, settings.copyWith(currencyCode: value));
                }
              },
            ),
            SwitchListTile(
              value: settings.notificationsEnabled,
              onChanged: (value) {
                _save(ref, settings.copyWith(notificationsEnabled: value));
              },
              title: Text(text.notifications),
              contentPadding: EdgeInsets.zero,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _save(WidgetRef ref, AppSettingsSnapshot next) async {
    await ref.read(appSettingsServiceProvider).save(next);
    ref.invalidate(appSettingsProvider);
  }
}

class _CoBrandingCard extends ConsumerWidget {
  const _CoBrandingCard({required this.settings, required this.entitlement});

  final AppSettingsSnapshot settings;
  final EntitlementSnapshot? entitlement;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isPremium = entitlement?.allows(PremiumFeature.coBranding) ?? false;
    var businessName = settings.businessName;
    var businessEmail = settings.businessEmail;
    var businessPhone = settings.businessPhone;
    var businessWebsite = settings.businessWebsite;
    var businessLogoPath = settings.businessLogoPath;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Business branding',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (!isPremium) const Chip(label: Text('Premium')),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Select the operator logo from the phone gallery and enter the '
              'identity used on receipts and reports.',
            ),
            const SizedBox(height: 12),
            _BusinessLogoPreview(path: businessLogoPath),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: isPremium
                  ? () async {
                      final selectedPath = await _pickBusinessLogo(
                        context,
                        ref,
                        settings,
                      );
                      if (selectedPath != null) {
                        businessLogoPath = selectedPath;
                      }
                    }
                  : null,
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('Upload logo from gallery'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              enabled: isPremium,
              initialValue: businessLogoPath,
              onChanged: (value) => businessLogoPath = value,
              keyboardType: TextInputType.text,
              decoration: const InputDecoration(
                labelText: 'Selected business logo',
                helperText: 'Choose a PNG or JPG from your phone gallery.',
                prefixIcon: Icon(Icons.image_outlined),
              ),
              readOnly: true,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: isPremium
                      ? () async {
                          final clipboard = await Clipboard.getData(
                            Clipboard.kTextPlain,
                          );
                          businessLogoPath = clipboard?.text?.trim() ?? '';
                          await ref
                              .read(appSettingsServiceProvider)
                              .save(
                                settings.copyWith(
                                  businessLogoPath: businessLogoPath,
                                ),
                              );
                          ref.invalidate(appSettingsProvider);
                        }
                      : null,
                  icon: const Icon(Icons.content_paste_outlined),
                  label: const Text('Paste logo path'),
                ),
                OutlinedButton.icon(
                  onPressed: isPremium
                      ? () async {
                          businessLogoPath = '';
                          await ref
                              .read(appSettingsServiceProvider)
                              .save(settings.copyWith(businessLogoPath: ''));
                          ref.invalidate(appSettingsProvider);
                        }
                      : null,
                  icon: const Icon(Icons.clear_outlined),
                  label: const Text('Clear logo'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              enabled: isPremium,
              initialValue: businessName,
              onChanged: (value) => businessName = value,
              decoration: const InputDecoration(
                labelText: 'Business name',
                prefixIcon: Icon(Icons.storefront_outlined),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              enabled: isPremium,
              initialValue: businessEmail,
              onChanged: (value) => businessEmail = value,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Business email',
                prefixIcon: Icon(Icons.mail_outline),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              enabled: isPremium,
              initialValue: businessPhone,
              onChanged: (value) => businessPhone = value,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Business phone',
                prefixIcon: Icon(Icons.phone_outlined),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              enabled: isPremium,
              initialValue: businessWebsite,
              onChanged: (value) => businessWebsite = value,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'Business website',
                prefixIcon: Icon(Icons.language_outlined),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: isPremium
                  ? () async {
                      await ref
                          .read(appSettingsServiceProvider)
                          .save(
                            settings.copyWith(
                              businessName: businessName.trim(),
                              businessEmail: businessEmail.trim(),
                              businessPhone: businessPhone.trim(),
                              businessWebsite: businessWebsite.trim(),
                              businessLogoPath: businessLogoPath.trim(),
                            ),
                          );
                      ref.invalidate(appSettingsProvider);
                    }
                  : null,
              icon: const Icon(Icons.save_outlined),
              label: const Text('Save co-branding'),
            ),
          ],
        ),
      ),
    );
  }

  Future<String?> _pickBusinessLogo(
    BuildContext context,
    WidgetRef ref,
    AppSettingsSnapshot settings,
  ) async {
    final settingsService = ref.read(appSettingsServiceProvider);
    final messenger = ScaffoldMessenger.of(context);

    try {
      final pickedImage = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 95,
      );
      if (pickedImage == null) {
        return null;
      }

      final documents = await getApplicationDocumentsDirectory();
      final brandingDirectory = Directory(p.join(documents.path, 'branding'));
      if (!brandingDirectory.existsSync()) {
        await brandingDirectory.create(recursive: true);
      }

      final extension = _safeLogoExtension(pickedImage.path);
      final logoFile = File(
        p.join(brandingDirectory.path, 'business_logo$extension'),
      );
      await File(pickedImage.path).copy(logoFile.path);
      await settingsService.save(
        settings.copyWith(businessLogoPath: logoFile.path),
      );
      ref.invalidate(appSettingsProvider);

      messenger.showSnackBar(
        const SnackBar(content: Text('Business logo selected.')),
      );
      return logoFile.path;
    } on Object catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not select logo: $error')),
      );
      return null;
    }
  }

  String _safeLogoExtension(String sourcePath) {
    final extension = p.extension(sourcePath).toLowerCase();
    return switch (extension) {
      '.jpg' || '.jpeg' || '.png' || '.webp' => extension,
      _ => '.png',
    };
  }
}

class _BusinessLogoPreview extends StatelessWidget {
  const _BusinessLogoPreview({required this.path});

  final String path;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final trimmed = path.trim();
    final exists = trimmed.isNotEmpty && File(trimmed).existsSync();

    return Container(
      height: 96,
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: exists
          ? Image.file(File(trimmed), fit: BoxFit.contain)
          : Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.image_outlined, color: colorScheme.primary),
                const SizedBox(width: 8),
                Text(
                  trimmed.isEmpty
                      ? 'No business logo selected'
                      : 'Logo file not found',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
    );
  }
}

class _PrinterCard extends ConsumerWidget {
  const _PrinterCard({required this.printers});

  final List<PrinterConfigEntity> printers;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Printers',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Add printer',
                  onPressed: () => _showPrinterDialog(context, ref),
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
            if (printers.isEmpty)
              const Text('No printer configured.')
            else
              for (final printer in printers)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.print_outlined),
                  title: Text(printer.name),
                  subtitle: Text(
                    '${printer.address} - ${printer.paperWidthMm}mm',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Test print',
                        onPressed: () => _testPrint(context, ref, printer),
                        icon: const Icon(Icons.print),
                      ),
                      IconButton(
                        tooltip: 'Delete printer',
                        onPressed: () async {
                          await ref
                              .read(settingsRepositoryProvider)
                              .deletePrinter(printer.id);
                          ref.invalidate(printerConfigsProvider);
                        },
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }

  Future<void> _testPrint(
    BuildContext context,
    WidgetRef ref,
    PrinterConfigEntity printer,
  ) async {
    final settings = await ref.read(appSettingsServiceProvider).load();
    final template = await ref
        .read(ticketTemplateSettingsServiceProvider)
        .loadSelected();
    final testVoucher = VoucherEntity(
      id: 'test-123',
      routerId: 'r-1',
      username: 'WS-8899',
      password: '99',
      currency: settings.currencyCode,
      priceMinor: 50000,
      generatedAt: DateTime.now(),
      validityMinutes: 60,
      profileId: 'default',
    );
    final receipt = ref
        .read(voucherReceiptTemplateServiceProvider)
        .build(voucher: testVoucher, settings: settings, template: template);
    final printerDevice = BluetoothPrinterDevice(
      name: printer.name,
      address: printer.address,
    );
    try {
      final result = await ref
          .read(printerServiceProvider)
          .printVoucherReceipt(
            printer: printerDevice,
            receipt: receipt,
            paperWidth: printer.paperWidthMm == 80
                ? PrinterPaperWidth.mm80
                : PrinterPaperWidth.mm58,
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(result.message ?? 'Test print sent.')),
        );
      }
    } on Object catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Test print error: $error')));
      }
    }
  }

  Future<void> _showPrinterDialog(BuildContext context, WidgetRef ref) async {
    final nameController = TextEditingController();
    final addressController = TextEditingController();
    var width = 58;
    var pairedPrinters = <BluetoothPrinterDevice>[];
    var isLoadingPrinters = false;
    String? printerLoadError;
    try {
      final printer = await showDialog<PrinterConfigEntity>(
        context: context,
        builder: (context) => StatefulBuilder(
          builder: (context, setState) => AlertDialog(
            title: const Text('Add printer'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameController,
                    decoration: const InputDecoration(labelText: 'Name'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: addressController,
                    decoration: const InputDecoration(
                      labelText: 'Bluetooth address',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: isLoadingPrinters
                          ? null
                          : () async {
                              setState(() {
                                isLoadingPrinters = true;
                                printerLoadError = null;
                              });
                              try {
                                final devices = await ref
                                    .read(printerServiceProvider)
                                    .pairedBluetoothPrinters();
                                setState(() {
                                  pairedPrinters = devices;
                                });
                              } on Object catch (error) {
                                setState(() {
                                  printerLoadError = error.toString();
                                });
                              } finally {
                                setState(() => isLoadingPrinters = false);
                              }
                            },
                      icon: isLoadingPrinters
                          ? const SizedBox.square(
                              dimension: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.bluetooth_searching),
                      label: Text(
                        isLoadingPrinters
                            ? 'Loading printers...'
                            : 'Load paired printers',
                      ),
                    ),
                  ),
                  if (printerLoadError != null)
                    Text(
                      printerLoadError!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  if (pairedPrinters.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    DropdownButtonFormField<BluetoothPrinterDevice>(
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Paired printer',
                        prefixIcon: Icon(Icons.print_outlined),
                      ),
                      items: [
                        for (final printer in pairedPrinters)
                          DropdownMenuItem(
                            value: printer,
                            child: Text(
                              '${printer.name} (${printer.address})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (printer) {
                        if (printer == null) {
                          return;
                        }
                        nameController.text = printer.name;
                        addressController.text = printer.address;
                      },
                    ),
                  ],
                  const SizedBox(height: 8),
                  SegmentedButton<int>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: 58, label: Text('58mm')),
                      ButtonSegment(value: 80, label: Text('80mm')),
                    ],
                    selected: {width},
                    onSelectionChanged: (value) =>
                        setState(() => width = value.first),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(
                  PrinterConfigEntity(
                    id: IdGenerator.timestampId('printer'),
                    name: nameController.text.trim(),
                    address: addressController.text.trim(),
                    paperWidthMm: width,
                    isDefault: printers.isEmpty,
                  ),
                ),
                child: const Text('Save'),
              ),
            ],
          ),
        ),
      );
      if (printer == null) {
        return;
      }
      await ref.read(settingsRepositoryProvider).savePrinter(printer);
      ref.invalidate(printerConfigsProvider);
    } finally {
      await Future<void>.delayed(const Duration(milliseconds: 300));
      nameController.dispose();
      addressController.dispose();
    }
  }
}

class _BackupCard extends ConsumerWidget {
  const _BackupCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Backup and Restore',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            const Text(
              'Full standalone backup of routers, hotspot profiles, router groups, '
              'WireGuard configs, printers, and business settings.',
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => _exportBackup(context, ref),
              icon: const Icon(Icons.download_outlined),
              label: const Text('Export backup file (.json)'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => _importBackupFile(context, ref),
              icon: const Icon(Icons.file_open_outlined),
              label: const Text('Pick & import backup file'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => _autoDetectBackup(context, ref),
              icon: const Icon(Icons.find_in_page_outlined),
              label: const Text('Auto-detect pasted backup file'),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextButton.icon(
                    onPressed: () => _showBackupPreview(context, ref),
                    icon: const Icon(Icons.code_outlined),
                    label: const Text('Preview JSON'),
                  ),
                ),
                Expanded(
                  child: TextButton.icon(
                    onPressed: () => _restoreRawJson(context, ref),
                    icon: const Icon(Icons.paste_outlined),
                    label: const Text('Paste JSON'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _exportBackup(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final file = await ref.read(backupServiceProvider).exportBackupToFile();
      if (!context.mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text('Backup exported to: ${file.path}'),
          action: SnackBarAction(
            label: 'Share',
            onPressed: () async {
              await ref
                  .read(shareServiceProvider)
                  .shareFile(
                    path: file.path,
                    mimeType: 'application/json',
                    subject: 'WireSpot Backup',
                  );
            },
          ),
        ),
      );
    } on Object catch (error) {
      if (!context.mounted) return;
      messenger.showSnackBar(SnackBar(content: Text('Export failed: $error')));
    }
  }

  Future<void> _importBackupFile(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final restored = await ref
          .read(backupServiceProvider)
          .importBackupFromFile();
      if (!context.mounted) return;
      if (restored) {
        ref
          ..invalidate(appSettingsProvider)
          ..invalidate(printerConfigsProvider)
          ..invalidate(routerRepositoryProvider);
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Backup file imported and restored successfully!'),
          ),
        );
      }
    } on Object catch (error) {
      if (!context.mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Could not import backup file: $error')),
      );
    }
  }

  Future<void> _autoDetectBackup(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final restored = await ref
          .read(backupServiceProvider)
          .autoRestoreIfBackupFound();
      if (!context.mounted) return;
      if (restored) {
        ref
          ..invalidate(appSettingsProvider)
          ..invalidate(printerConfigsProvider)
          ..invalidate(routerRepositoryProvider);
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Pasted backup file auto-detected and restored!'),
          ),
        );
      } else {
        messenger.showSnackBar(
          const SnackBar(
            content: Text(
              'No pasted wirespot_backup.json found in Downloads or Documents folder.',
            ),
          ),
        );
      }
    } on Object catch (error) {
      if (!context.mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Auto-detect error: $error')),
      );
    }
  }

  Future<void> _showBackupPreview(BuildContext context, WidgetRef ref) async {
    final payload = await ref.read(backupServiceProvider).buildBackup();
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Backup preview'),
        content: SingleChildScrollView(
          child: SelectableText(
            const JsonEncoder.withIndent('  ').convert(payload.toJson()),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _restoreRawJson(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    try {
      String? errorText;
      final payload = await showDialog<BackupPayload>(
        context: context,
        builder: (context) => StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text('Restore from JSON text'),
              content: TextField(
                controller: controller,
                minLines: 8,
                maxLines: 12,
                decoration: InputDecoration(
                  labelText: 'Backup JSON',
                  alignLabelWithHint: true,
                  errorText: errorText,
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton.icon(
                  onPressed: () {
                    try {
                      final decoded = jsonDecode(controller.text);
                      if (decoded is! Map) {
                        throw const FormatException(
                          'Backup JSON must be an object.',
                        );
                      }
                      Navigator.of(context).pop(
                        BackupPayload.fromJson({
                          for (final entry in decoded.entries)
                            entry.key.toString(): entry.value,
                        }),
                      );
                    } on Object catch (error) {
                      setState(() => errorText = error.toString());
                    }
                  },
                  icon: const Icon(Icons.restore_outlined),
                  label: const Text('Restore'),
                ),
              ],
            );
          },
        ),
      );
      if (payload == null) return;
      await ref.read(backupServiceProvider).restoreBackup(payload);
      ref
        ..invalidate(appSettingsProvider)
        ..invalidate(printerConfigsProvider)
        ..invalidate(routerRepositoryProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Backup restored from text.')),
        );
      }
    } on Object catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not restore backup: $error')),
        );
      }
    } finally {
      // The restore dialog may still be detaching its TextField when the
      // Future completes.
      await Future<void>.delayed(const Duration(milliseconds: 300));
      controller.dispose();
    }
  }
}

class _CloudBackupCard extends ConsumerStatefulWidget {
  const _CloudBackupCard();

  @override
  ConsumerState<_CloudBackupCard> createState() => _CloudBackupCardState();
}

class _CloudBackupCardState extends ConsumerState<_CloudBackupCard> {
  bool _isBackingUp = false;
  bool _isRestoring = false;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Cloud Backup',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const Icon(Icons.cloud_done_outlined, color: Colors.green),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Back up your data to WireSpot Cloud. You can restore them when you reinstall WireSpot.',
            ),
            const SizedBox(height: 12),
            FutureBuilder<String?>(
              future: ref
                  .read(cloudBackupServiceProvider)
                  .getLastCloudBackupAt(),
              builder: (context, snapshot) {
                final dateStr = snapshot.data;
                if (dateStr == null || dateStr.isEmpty) {
                  return const Text('Last backup: Never');
                }
                final date = DateTime.tryParse(dateStr);
                if (date == null) return const Text('Last backup: Unknown');
                return Text('Last backup: ${_formatDate(date)}');
              },
            ),
            const SizedBox(height: 4),
            FutureBuilder<int?>(
              future: ref
                  .read(cloudBackupServiceProvider)
                  .getLastCloudBackupSize(),
              builder: (context, snapshot) {
                final size = snapshot.data;
                if (size == null) return const SizedBox.shrink();
                return Text('Size: ${(size / 1024).toStringAsFixed(1)} KB');
              },
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _isBackingUp || _isRestoring
                  ? null
                  : _performCloudBackup,
              icon: _isBackingUp
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.cloud_upload_outlined),
              label: Text(
                _isBackingUp ? 'Backing up...' : 'Back Up to Cloud Now',
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _isBackingUp || _isRestoring
                  ? null
                  : _performCloudRestore,
              icon: _isRestoring
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.cloud_download_outlined),
              label: Text(_isRestoring ? 'Restoring...' : 'Restore from Cloud'),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _performCloudBackup() async {
    setState(() => _isBackingUp = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final success = await ref
          .read(cloudBackupServiceProvider)
          .uploadCloudBackup();
      if (!mounted) return;
      if (success) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Cloud backup successful!')),
        );
      } else {
        messenger.showSnackBar(
          const SnackBar(
            content: Text(
              'Could not upload cloud backup. Make sure you are signed in to WireSpot Cloud.',
            ),
          ),
        );
      }
    } on Object catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text('Cloud backup error: $e')));
    } finally {
      if (mounted) setState(() => _isBackingUp = false);
    }
  }

  Future<void> _performCloudRestore() async {
    setState(() => _isRestoring = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final success = await ref
          .read(cloudBackupServiceProvider)
          .restoreFromCloud();
      if (!mounted) return;
      if (success) {
        ref
          ..invalidate(appSettingsProvider)
          ..invalidate(printerConfigsProvider)
          ..invalidate(routerRepositoryProvider);
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Backup restored from Cloud successfully!'),
          ),
        );
      } else {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('No cloud backup found or restore failed.'),
          ),
        );
      }
    } on Object catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Cloud restore error: $e')),
      );
    } finally {
      if (mounted) setState(() => _isRestoring = false);
    }
  }
}
