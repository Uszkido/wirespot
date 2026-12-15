import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_text.dart';
import '../../authentication/domain/entities/operator_role.dart';
import '../../settings/presentation/settings_providers.dart';
import '../domain/entities/cloud_connection_settings.dart';
import '../domain/entities/cloud_sync_operation.dart';
import 'cloud_controller.dart';
import 'cloud_providers.dart';

class CloudSettingsPage extends ConsumerStatefulWidget {
  const CloudSettingsPage({super.key});

  @override
  ConsumerState<CloudSettingsPage> createState() => _CloudSettingsPageState();
}

class _CloudSettingsPageState extends ConsumerState<CloudSettingsPage> {
  final _urlController = TextEditingController();
  final _orgController = TextEditingController();
  final _tokenController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _regOrgController = TextEditingController();
  final _pairingController = TextEditingController();
  bool _allowInsecure = false;
  int _authTabIndex = 0; // 0: Sign In, 1: Sign Up, 2: Token

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final state = ref.read(cloudControllerProvider);
      if (state.connection != null) {
        _urlController.text = state.connection!.apiBaseUrl;
        _orgController.text = state.connection!.organizationId ?? '';
        setState(() {
          _allowInsecure = state.connection!.allowInsecureDevelopment;
        });
      }
    });
  }

  @override
  void dispose() {
    _urlController.dispose();
    _orgController.dispose();
    _tokenController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _regOrgController.dispose();
    _pairingController.dispose();
    super.dispose();
  }

  CloudConnectionSettings _settingsFromForm() {
    final settings = CloudConnectionSettings(
      apiBaseUrl: _urlController.text.trim(),
      organizationId: _orgController.text.trim().isEmpty
          ? null
          : _orgController.text.trim(),
      allowInsecureDevelopment: _allowInsecure,
    );
    settings.apiBaseUri; // Validate before persisting or testing.
    return settings;
  }

  Future<void> _saveAndTest(CloudController controller) async {
    try {
      final saved = await controller.saveConnection(_settingsFromForm());
      if (!mounted || !saved) return;
      await controller.testConnection();
    } on ArgumentError catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.message?.toString() ?? 'Invalid cloud URL.'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(appSettingsProvider).asData?.value;
    final text = AppText(settings?.languageCode ?? 'en');
    final state = ref.watch(cloudControllerProvider);
    final controller = ref.read(cloudControllerProvider.notifier);

    ref.listen<CloudState>(cloudControllerProvider, (previous, next) {
      if (next.errorMessage != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(next.errorMessage!),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
      if (next.successMessage != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(next.successMessage!)));
      }
      if (previous?.connection != next.connection && next.connection != null) {
        _urlController.text = next.connection!.apiBaseUrl;
        _orgController.text = next.connection!.organizationId ?? '';
        setState(() {
          _allowInsecure = next.connection!.allowInsecureDevelopment;
        });
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: Text(text.cloudSync),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: state.isLoading ? null : () => controller.load(),
            tooltip: text.refresh,
          ),
        ],
      ),
      body: state.isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _buildConnectionCard(context, text, state, controller),
                const SizedBox(height: 16),
                _buildRemoteSetupCard(context, state, controller),
                const SizedBox(height: 16),
                _buildSessionCard(context, text, state, controller),
                const SizedBox(height: 16),
                _buildSyncDashboardCard(context, text, state, controller),
              ],
            ),
    );
  }

  Widget _buildRemoteSetupCard(
    BuildContext context,
    CloudState state,
    CloudController controller,
  ) {
    final hasSession = state.session != null && !state.session!.isExpired;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.router_outlined, size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Choose how WireSpot reaches the router',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.wifi),
              title: Text('Nearby router'),
              subtitle: Text(
                'Use RouterOS API-SSL over the local LAN. No cloud relay is required.',
              ),
            ),
            const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.vpn_lock_outlined),
              title: Text('Remote router with WireGuard'),
              subtitle: Text(
                'Keep API-SSL private and route the connection through the WireSpot tunnel.',
              ),
            ),
            const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.devices_other),
              title: Text('Remote router without a public IP'),
              subtitle: Text(
                'Pair a phone or Windows companion at the site. It connects locally and polls WireSpot Cloud for commands.',
              ),
            ),
            if (hasSession)
              OutlinedButton.icon(
                onPressed: state.isLoading
                    ? null
                    : () async {
                        final code = await controller.createCompanionCode();
                        if (!mounted || code == null) return;
                        await Clipboard.setData(ClipboardData(text: code));
                        if (!mounted || !context.mounted) return;
                        showDialog<void>(
                          context: context,
                          builder: (dialogContext) => AlertDialog(
                            title: const Text('One-time companion enrollment'),
                            content: SelectableText(
                              '$code\n\nUse this code on the companion device at the router site. It expires in 10 minutes and can be used once. The companion keeps the router API private and reports command results back to this organization.',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(dialogContext),
                                child: const Text('Close'),
                              ),
                            ],
                          ),
                        );
                      },
                icon: const Icon(Icons.key_outlined),
                label: const Text('Create one-time companion enrollment code'),
              ),
            if (hasSession)
              OutlinedButton.icon(
                onPressed: state.isLoading
                    ? null
                    : () async {
                        final payload = await controller
                            .createRouterEnrollmentPayload();
                        if (!mounted || payload == null) return;
                        final text =
                            'WireSpot enrollment payload\n\n${payload['payload']}\n\nSignature\n${payload['signature']}';
                        await Clipboard.setData(ClipboardData(text: text));
                        if (!mounted || !context.mounted) return;
                        showDialog<void>(
                          context: context,
                          builder: (dialogContext) => AlertDialog(
                            title: const Text('Signed router pre-enrollment'),
                            content: SelectableText(
                              '$text\n\nThis payload expires in 24 hours and is intended for a router prepared before delivery. It does not bypass RouterOS authentication.',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(dialogContext),
                                child: const Text('Close'),
                              ),
                            ],
                          ),
                        );
                      },
                icon: const Icon(Icons.verified_user_outlined),
                label: const Text('Create signed router pre-enrollment'),
              )
            else
              const Text(
                'Sign in to generate a one-time companion enrollment code.',
                style: TextStyle(fontStyle: FontStyle.italic),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildConnectionCard(
    BuildContext context,
    AppText text,
    CloudState state,
    CloudController controller,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.cloud_outlined, size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    text.cloudConnection,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Set the cloud address and workspace before signing in or syncing.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _urlController,
              decoration: InputDecoration(
                labelText: text.apiBaseUrl,
                hintText: 'https://cloud.wirespot.app/api',
                prefixIcon: const Icon(Icons.link),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _orgController,
              decoration: InputDecoration(
                labelText: text.organizationId,
                hintText: 'org_12345',
                prefixIcon: const Icon(Icons.business),
              ),
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              title: Text(text.allowInsecureDev),
              value: _allowInsecure,
              onChanged: (val) => setState(() => _allowInsecure = val),
              contentPadding: EdgeInsets.zero,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.end,
              children: [
                FilledButton.icon(
                  onPressed: state.isLoading
                      ? null
                      : () => _saveAndTest(controller),
                  icon: const Icon(Icons.save),
                  label: Text(text.save),
                ),
                OutlinedButton.icon(
                  onPressed: state.isLoading || state.isTestingConnection
                      ? null
                      : () => _saveAndTest(controller),
                  icon: state.isTestingConnection
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.network_check),
                  label: Text(text.testConnection),
                ),
              ],
            ),
            if (state.connectionHealthy != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: state.connectionHealthy!
                      ? Colors.green.withValues(alpha: 0.1)
                      : Colors.red.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: state.connectionHealthy!
                        ? Colors.green.withValues(alpha: 0.5)
                        : Colors.red.withValues(alpha: 0.5),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      state.connectionHealthy!
                          ? Icons.check_circle_outline
                          : Icons.error_outline,
                      color: state.connectionHealthy!
                          ? Colors.green
                          : Colors.red,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        state.connectionHealthy!
                            ? 'Cloud Connection Verified & Reachable'
                            : 'Cloud Connection Failed or Unreachable',
                        style: TextStyle(
                          color: state.connectionHealthy!
                              ? Colors.green
                              : Colors.red,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSessionCard(
    BuildContext context,
    AppText text,
    CloudState state,
    CloudController controller,
  ) {
    final session = state.session;
    final hasSession = session != null && !session.isExpired;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  hasSession ? Icons.key : Icons.key_off,
                  size: 28,
                  color: hasSession ? Colors.green : Colors.grey,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        text.cloudSessionText,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        hasSession
                            ? 'Session Active (Expires: ${_formatDate(session.expiresAt)})'
                            : 'No Active Session',
                        style: TextStyle(
                          fontSize: 12,
                          color: hasSession ? Colors.green : Colors.orange,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                if (hasSession)
                  OutlinedButton(
                    onPressed: () => controller.clearSession(),
                    child: const Text('Disconnect'),
                  ),
              ],
            ),
            if (hasSession) ...[
              const SizedBox(height: 12),
              _buildCredentialRow(
                label: 'API Base URL',
                value: state.connection?.apiBaseUrl ?? 'Not configured',
              ),
              _buildCredentialRow(
                label: 'Organization ID',
                value: state.connection?.organizationId ?? 'Not assigned',
              ),
              _buildCredentialRow(
                label: 'Mobile access code',
                value: session.accessToken,
                obscured: true,
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: state.isLoading
                    ? null
                    : () async {
                        // The page remains mounted before the dialog is shown below.
                        // ignore: use_build_context_synchronously
                        final dialogContext = context;
                        final code = await controller.createCompanionCode();
                        if (!mounted || code == null) return;
                        await Clipboard.setData(ClipboardData(text: code));
                        if (!mounted) return;
                        showDialog<void>(
                          // The captured context is valid after the mounted check.
                          // ignore: use_build_context_synchronously
                          context: dialogContext,
                          builder: (context) => AlertDialog(
                            title: const Text('Windows companion code'),
                            content: SelectableText(
                              '$code\n\nValid for 10 minutes and one device only. It has been copied to the clipboard.',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(context),
                                child: const Text('Done'),
                              ),
                            ],
                          ),
                        );
                      },
                icon: const Icon(Icons.devices_other),
                label: const Text('Generate Windows companion code'),
              ),
            ],
            const SizedBox(height: 16),
            if (!hasSession) ...[
              Text(
                'Choose how this device connects',
                style: Theme.of(
                  context,
                ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              _buildAuthModeSelector(context),
              const SizedBox(height: 16),
              if (_authTabIndex == 0) ...[
                TextField(
                  controller: _emailController,
                  decoration: const InputDecoration(
                    labelText: 'Operator Email',
                    hintText: 'admin@wirespot.app',
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                  keyboardType: TextInputType.emailAddress,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _passwordController,
                  decoration: const InputDecoration(
                    labelText: 'Password',
                    prefixIcon: Icon(Icons.lock_outline),
                  ),
                  obscureText: true,
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: state.isLoading
                      ? null
                      : () {
                          final email = _emailController.text.trim();
                          final pass = _passwordController.text.trim();
                          if (email.isNotEmpty && pass.isNotEmpty) {
                            controller.signIn(email, pass);
                          }
                        },
                  icon: const Icon(Icons.login),
                  label: const Text('Sign In to WireSpot Cloud'),
                ),
              ] else if (_authTabIndex == 1) ...[
                TextField(
                  controller: _emailController,
                  decoration: const InputDecoration(
                    labelText: 'Operator Email',
                    hintText: 'admin@wirespot.app',
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                  keyboardType: TextInputType.emailAddress,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _passwordController,
                  decoration: const InputDecoration(
                    labelText: 'Password (min 6 chars)',
                    prefixIcon: Icon(Icons.lock_outline),
                  ),
                  obscureText: true,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _regOrgController,
                  decoration: const InputDecoration(
                    labelText: 'Organization / Business Name',
                    hintText: 'StarCoffee Wifi',
                    prefixIcon: Icon(Icons.business_outlined),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: state.isLoading
                      ? null
                      : () {
                          final email = _emailController.text.trim();
                          final pass = _passwordController.text.trim();
                          final org = _regOrgController.text.trim();
                          if (email.isNotEmpty && pass.isNotEmpty) {
                            controller.signUp(
                              email: email,
                              password: pass,
                              organizationName: org.isEmpty
                                  ? 'Default Org'
                                  : org,
                            );
                          }
                        },
                  icon: const Icon(Icons.person_add),
                  label: const Text('Create Operator Account'),
                ),
              ] else if (_authTabIndex == 2) ...[
                TextField(
                  controller: _tokenController,
                  decoration: InputDecoration(
                    labelText: text.cloudAccessToken,
                    hintText: 'ws_session_...',
                    prefixIcon: const Icon(Icons.lock_outline),
                  ),
                  obscureText: true,
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () {
                    if (_tokenController.text.trim().isNotEmpty) {
                      controller.saveSession(
                        _tokenController.text.trim(),
                        1440,
                      );
                      _tokenController.clear();
                    }
                  },
                  icon: const Icon(Icons.key),
                  label: const Text('Save Access Token'),
                ),
              ] else ...[
                const Text(
                  'Pair this Windows PC with your activated phone. The PC will use the same cloud workspace without requiring a second subscription.',
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _pairingController,
                  decoration: const InputDecoration(
                    labelText: 'Phone pairing code',
                    hintText: 'WS-XXXX-SYNC',
                    prefixIcon: Icon(Icons.qr_code_2),
                  ),
                  textCapitalization: TextCapitalization.characters,
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: state.isLoading
                      ? null
                      : () {
                          final key = _pairingController.text.trim();
                          if (key.isNotEmpty) controller.pairCompanion(key);
                        },
                  icon: const Icon(Icons.link),
                  label: const Text('Pair as companion device'),
                ),
              ],
            ] else ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.green.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: Colors.green.withValues(alpha: 0.4),
                  ),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.check_circle, color: Colors.green),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Authenticated & Ready for Cloud Sync!',
                        style: TextStyle(
                          color: Colors.green,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCredentialRow({
    required String label,
    required String value,
    bool obscured = false,
  }) {
    return Builder(
      builder: (context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          children: [
            SizedBox(width: 132, child: Text(label)),
            Expanded(
              child: SelectableText(
                obscured && value.length > 8
                    ? '${value.substring(0, 4)}••••${value.substring(value.length - 4)}'
                    : value,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(fontFamily: 'monospace'),
              ),
            ),
            IconButton(
              tooltip: 'Copy $label',
              icon: const Icon(Icons.copy_outlined, size: 18),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: value));
                if (context.mounted) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text('$label copied.')));
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAuthModeSelector(BuildContext context) {
    const modes = [
      (0, 'Sign in', Icons.login),
      (1, 'Create account', Icons.person_add),
      (2, 'Access token', Icons.key),
      (3, 'Companion device', Icons.devices_other),
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final mode in modes)
          ChoiceChip(
            avatar: Icon(mode.$3, size: 18),
            label: Text(mode.$2),
            selected: _authTabIndex == mode.$1,
            onSelected: (_) => setState(() => _authTabIndex = mode.$1),
          ),
      ],
    );
  }

  Widget _buildSyncDashboardCard(
    BuildContext context,
    AppText text,
    CloudState state,
    CloudController controller,
  ) {
    final ops = state.pendingOperations;
    final canManageCloud = OperatorPermissionMatrix.canManageCloudBackup(
      state.session?.role ?? OperatorRole.owner,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.sync, size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        text.pendingOperations,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        '${ops.length} operation(s) in queue',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: !canManageCloud || state.isSyncing
                      ? null
                      : () => controller.syncPending(),
                  icon: state.isSyncing
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.sync),
                  label: Text(text.syncNow),
                ),
                OutlinedButton.icon(
                  onPressed: !canManageCloud || state.isSyncing
                      ? null
                      : () => controller.restoreLatestBackup(),
                  icon: const Icon(Icons.cloud_download_outlined),
                  label: const Text('Restore cloud'),
                ),
              ],
            ),
            if (!canManageCloud) ...[
              const SizedBox(height: 8),
              const Text(
                'Your account can view sync status but cannot change cloud backups.',
                style: TextStyle(color: Colors.grey),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: canManageCloud
                      ? () => controller.retryFailed()
                      : null,
                  icon: const Icon(Icons.replay, size: 16),
                  label: Text(text.retryFailed),
                ),
                OutlinedButton.icon(
                  onPressed: canManageCloud
                      ? () => controller.clearCompleted()
                      : null,
                  icon: const Icon(Icons.cleaning_services, size: 16),
                  label: Text(text.clearCompleted),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (ops.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text(
                    'No pending sync operations. Everything is up to date!',
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: ops.length,
                separatorBuilder: (_, _) => const Divider(),
                itemBuilder: (context, index) {
                  final op = ops[index];
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Chip(
                      label: Text(
                        op.operation.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    title: Text('${op.resourceType} #${op.resourceId}'),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Attempts: ${op.attemptCount}'),
                        if (op.lastError != null)
                          Text(
                            'Error: ${op.lastError}',
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                              fontSize: 11,
                            ),
                          ),
                      ],
                    ),
                    trailing: _buildStatusChip(op.status),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusChip(CloudSyncStatus status) {
    final color = switch (status) {
      CloudSyncStatus.pending => Colors.orange,
      CloudSyncStatus.syncing => Colors.blue,
      CloudSyncStatus.completed => Colors.green,
      CloudSyncStatus.failed => Colors.red,
    };

    return Chip(
      label: Text(
        status.name.toUpperCase(),
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
      backgroundColor: color.withValues(alpha: 0.1),
      side: BorderSide(color: color.withValues(alpha: 0.5)),
    );
  }

  String _formatDate(DateTime dt) {
    return '${dt.year}-${_two(dt.month)}-${_two(dt.day)} ${_two(dt.hour)}:${_two(dt.minute)}';
  }

  String _two(int n) => n.toString().padLeft(2, '0');
}
