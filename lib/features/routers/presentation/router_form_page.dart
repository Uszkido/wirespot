import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/services/mikrotik_script_generator_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/providers.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/storage/router_credentials.dart';
import '../../../core/utils/id_generator.dart';
import '../../../core/utils/validators.dart';
import '../domain/entities/router_entity.dart';
import '../domain/entities/router_group_entity.dart';
import '../domain/entities/router_discovery_result.dart';
import '../domain/services/router_discovery_service.dart';
import 'router_providers.dart';

class RouterFormPage extends ConsumerStatefulWidget {
  const RouterFormPage({
    this.routerId,
    this.initialHost,
    this.initialName,
    super.key,
  });

  final String? routerId;
  final String? initialHost;
  final String? initialName;

  @override
  ConsumerState<RouterFormPage> createState() => _RouterFormPageState();
}

class _RouterFormPageState extends ConsumerState<RouterFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _hostController = TextEditingController();
  final _portController = TextEditingController(text: '8728');
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _controllerSiteIdController = TextEditingController();
  final _controllerDeviceIdController = TextEditingController();

  bool _useSsl = false;
  bool _requireVpn = true;
  RouterVendor _vendor = RouterVendor.mikrotik;
  RouterRemoteAccessMode _remoteAccessMode = RouterRemoteAccessMode.wireGuard;
  String? _groupId;
  bool _isSaving = false;
  bool _isTestingConnection = false;
  bool _didHydrate = false;

  bool get _isEditing => widget.routerId != null;

  @override
  void dispose() {
    _nameController.dispose();
    _hostController.dispose();
    _portController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _controllerSiteIdController.dispose();
    _controllerDeviceIdController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.routerId == null) {
      return _buildScaffold(null);
    }

    final router = ref.watch(routerByIdProvider(widget.routerId!));
    return router.when(
      data: _buildScaffold,
      error: (error, stackTrace) => Scaffold(
        appBar: AppBar(title: const Text('Edit router')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Could not load router: $error'),
          ),
        ),
      ),
      loading: () => Scaffold(
        appBar: AppBar(title: const Text('Edit router')),
        body: const Center(child: CircularProgressIndicator()),
      ),
    );
  }

  Widget _buildScaffold(RouterEntity? existingRouter) {
    if (_isEditing && existingRouter == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Edit router')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.router_outlined, size: 48),
                const SizedBox(height: 16),
                const Text('Router not found'),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => _returnToRouters(),
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('Back to routers'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final groups = ref.watch(routerGroupsProvider).asData?.value ?? const [];
    return Scaffold(
      appBar: AppBar(title: Text(_isEditing ? 'Edit router' : 'Add router')),
      body: Builder(
        builder: (context) {
          _hydrate(existingRouter);
          return _RouterFormBody(
            formKey: _formKey,
            nameController: _nameController,
            hostController: _hostController,
            portController: _portController,
            usernameController: _usernameController,
            passwordController: _passwordController,
            controllerSiteIdController: _controllerSiteIdController,
            controllerDeviceIdController: _controllerDeviceIdController,
            useSsl: _useSsl,
            requireVpn: _requireVpn,
            vendor: _vendor,
            remoteAccessMode: _remoteAccessMode,
            groups: groups,
            groupId: _groupId,
            isEditing: _isEditing,
            isSaving: _isSaving,
            isTestingConnection: _isTestingConnection,
            onVendorChanged: _setVendor,
            onUseSslChanged: (value) => setState(() => _useSsl = value),
            onRemoteAccessModeChanged: _setRemoteAccessMode,
            onGroupChanged: (value) => setState(() => _groupId = value),
            onCreateGroup: _createGroup,
            onDiscover: _discoverRouter,
            onSave: () => _save(existingRouter),
            onTestConnection: _testConnection,
            onShowMikroTikWizard: _showMikroTikWizard,
            onCancel: _returnToRouters,
          );
        },
      ),
    );
  }

  void _hydrate(RouterEntity? router) {
    if (_didHydrate) {
      return;
    }

    if (router == null) {
      _nameController.text = widget.initialName ?? '';
      _hostController.text = widget.initialHost ?? '';
      _didHydrate = true;
      return;
    }

    _nameController.text = router.name;
    _hostController.text = router.host;
    _portController.text = router.apiPort.toString();
    _usernameController.text = router.username;
    _useSsl = router.useSsl;
    _requireVpn = router.requireVpn;
    _vendor = router.vendor;
    _remoteAccessMode = router.remoteAccessMode;
    _groupId = router.groupId;
    _controllerSiteIdController.text = router.controllerSiteId ?? '';
    _controllerDeviceIdController.text = router.controllerDeviceId ?? '';
    _didHydrate = true;
  }

  void _setVendor(RouterVendor vendor) {
    setState(() {
      final oldVendor = _vendor;
      _vendor = vendor;
      final port = _portController.text.trim();
      if (port.isEmpty || port == oldVendor.defaultPort.toString()) {
        _portController.text = vendor.defaultPort.toString();
      }
      _useSsl = vendor.defaultUseSsl;
      if (vendor.usesCloudAccessToken) {
        _remoteAccessMode = RouterRemoteAccessMode.publicApiSsl;
        _requireVpn = false;
      }
      if (vendor == RouterVendor.mikrotik &&
          _remoteAccessMode == RouterRemoteAccessMode.publicApiSsl) {
        _useSsl = true;
      }
    });
  }

  void _setRemoteAccessMode(RouterRemoteAccessMode mode) {
    setState(() {
      _remoteAccessMode = mode;
      _requireVpn = mode.requiresPrivateTunnel;
      if (mode.recommendedSsl) {
        _useSsl = true;
      }
      final port = _portController.text.trim();
      if (port.isEmpty || port == '8728' || port == '8729' || port == '443') {
        _portController.text = mode.recommendedPort.toString();
      }
    });
  }

  Future<void> _save(RouterEntity? existingRouter) async {
    if (_isSaving) {
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    final password = _passwordController.text.trim();
    if (!_isEditing && password.isEmpty) {
      _showMessage(
        _vendor.usesCloudAccessToken
            ? 'Ruijie Cloud access token is required for a new router.'
            : 'Password is required for a new router.',
      );
      return;
    }
    if (!_vendor.usesCloudAccessToken &&
        _isEditing &&
        existingRouter != null &&
        existingRouter.username != _usernameController.text.trim() &&
        password.isEmpty) {
      _showMessage('Enter the router password after changing username.');
      return;
    }

    setState(() => _isSaving = true);
    try {
      final now = DateTime.now();
      final router = RouterEntity(
        id: existingRouter?.id ?? IdGenerator.timestampId('router'),
        groupId: _groupId,
        name: _nameController.text.trim(),
        host: _hostController.text.trim(),
        vendor: _vendor,
        apiPort: int.parse(_portController.text.trim()),
        useSsl: _useSsl,
        requireVpn: _requireVpn,
        remoteAccessMode: _remoteAccessMode,
        username: _usernameController.text.trim(),
        identity: existingRouter?.identity,
        version: existingRouter?.version,
        boardName: existingRouter?.boardName,
        controllerSiteId: _optionalText(_controllerSiteIdController.text),
        controllerDeviceId: _optionalText(_controllerDeviceIdController.text),
        isEnabled: existingRouter?.isEnabled ?? true,
        lastConnectedAt: existingRouter?.lastConnectedAt,
        createdAt: existingRouter?.createdAt ?? now,
        updatedAt: now,
      );

      await ref
          .read(routerRepositoryProvider)
          .saveRouter(
            router,
            credentials: password.isEmpty
                ? null
                : RouterCredentials(
                    username: router.username,
                    password: _vendor.usesCloudAccessToken ? '' : password,
                    accessToken: _vendor.usesCloudAccessToken ? password : null,
                  ),
          );
      ref.invalidate(routersProvider);

      if (!mounted) {
        return;
      }
      _showMessage(_isEditing ? 'Router updated.' : 'Router added.');
      _returnToRouters();
    } on Object catch (error) {
      if (mounted) {
        _showMessage('Could not save router: $error');
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _testConnection() async {
    if (_isSaving || _isTestingConnection) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final password = _passwordController.text.trim();
    if (password.isEmpty) {
      _showMessage('Enter the password or access token before testing.');
      return;
    }
    final testId = 'connection-test-${DateTime.now().microsecondsSinceEpoch}';
    final router = RouterEntity(
      id: testId,
      name: _nameController.text.trim(),
      host: _hostController.text.trim(),
      vendor: _vendor,
      apiPort: int.parse(_portController.text.trim()),
      useSsl: _useSsl,
      requireVpn: _requireVpn,
      remoteAccessMode: _remoteAccessMode,
      username: _usernameController.text.trim(),
    );
    setState(() => _isTestingConnection = true);
    try {
      await ref
          .read(routerCredentialStoreProvider)
          .write(
            testId,
            RouterCredentials(
              username: router.username,
              password: _vendor.usesCloudAccessToken ? '' : password,
              accessToken: _vendor.usesCloudAccessToken ? password : null,
            ),
          );
      final connected = await ref
          .read(routerConnectionServiceProvider)
          .testConnection(router);
      if (mounted) {
        _showMessage(
          connected
              ? 'Connection verified. You can save this router.'
              : 'The router did not respond. Check address, credentials, VPN, and port.',
        );
      }
    } on Object catch (error) {
      if (mounted) _showMessage('Connection test failed: $error');
    } finally {
      await ref.read(routerCredentialStoreProvider).delete(testId);
      if (mounted) setState(() => _isTestingConnection = false);
    }
  }

  Future<void> _discoverRouter() async {
    try {
      final results = await const RouterDiscoveryService().discover();
      if (!mounted) return;
      if (results.isEmpty) {
        _showMessage('No MikroTik router was found on this local network.');
        return;
      }
      final selected = await showDialog<RouterDiscoveryResult>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Select discovered router'),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: results.length,
              itemBuilder: (context, index) {
                final result = results[index];
                return ListTile(
                  leading: const Icon(Icons.router_outlined),
                  title: Text(result.displayName),
                  subtitle: Text(result.host),
                  onTap: () => Navigator.of(context).pop(result),
                );
              },
            ),
          ),
        ),
      );
      if (!mounted || selected == null) return;
      setState(() {
        _vendor = RouterVendor.mikrotik;
        _nameController.text = selected.displayName;
        _hostController.text = selected.host;
      });
      _showMessage('Router details filled. Add credentials, test, and save.');
    } on Object catch (error) {
      if (mounted) _showMessage('Router discovery failed: $error');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  String? _optionalText(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  void _returnToRouters() {
    if (context.canPop()) {
      context.pop();
      return;
    }
    context.go(AppRoutes.routers);
  }

  Future<void> _createGroup() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Create router group'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(
            labelText: 'Group name',
            hintText: 'Example: Lagos branches',
          ),
          onSubmitted: (value) => Navigator.of(context).pop(value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    // Let the dialog route finish detaching its TextField before disposing
    // the controller. Flutter asserts if dependents are still attached.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    controller.dispose();
    final trimmedName = name?.trim() ?? '';
    if (trimmedName.isEmpty) {
      return;
    }
    final group = RouterGroupEntity(
      id: IdGenerator.timestampId('group'),
      name: trimmedName,
    );
    await ref.read(routerRepositoryProvider).saveGroup(group);
    ref.invalidate(routerGroupsProvider);
    if (mounted) {
      setState(() => _groupId = group.id);
    }
  }

  Future<void> _showMikroTikWizard() async {
    final username = _usernameController.text.trim().isEmpty
        ? 'wirespot'
        : _usernameController.text.trim();
    final password = _passwordController.text;
    if (password.isEmpty) {
      _showMessage(
        'Enter the API password first so the setup plan can be generated.',
      );
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (context) => _MikroTikProvisioningDialog(
        username: username,
        password: password,
        apiPort: int.tryParse(_portController.text) ?? 8728,
        useSsl: _useSsl,
      ),
    );
  }
}

class _RemoteAccessModeHint extends StatelessWidget {
  const _RemoteAccessModeHint({required this.mode});

  final RouterRemoteAccessMode mode;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Text(
          mode.description,
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant),
        ),
      ),
    );
  }
}

class _RouterVendorHint extends StatelessWidget {
  const _RouterVendorHint({required this.vendor});

  final RouterVendor vendor;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final activeCapabilities = vendor.hasLiveConnector
        ? 'Available now: ${vendor.activeCapabilitySummary}.'
        : 'Available now: connector planned.';
    final plannedCapabilities = vendor.plannedCapabilities.isEmpty
        ? null
        : 'Planned: ${vendor.plannedCapabilitySummary}.';

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              vendor.description,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Connection target: ${vendor.managementSurfaceLabel}.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Security: ${vendor.securityNote}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              activeCapabilities,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            if (plannedCapabilities != null) ...[
              const SizedBox(height: 4),
              Text(
                plannedCapabilities,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              'Setup checklist',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            for (final item in vendor.setupChecklist)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '• ',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        item,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _RouterFormBody extends StatelessWidget {
  const _RouterFormBody({
    required this.formKey,
    required this.nameController,
    required this.hostController,
    required this.portController,
    required this.usernameController,
    required this.passwordController,
    required this.controllerSiteIdController,
    required this.controllerDeviceIdController,
    required this.useSsl,
    required this.requireVpn,
    required this.vendor,
    required this.remoteAccessMode,
    required this.groups,
    required this.groupId,
    required this.isEditing,
    required this.isSaving,
    required this.isTestingConnection,
    required this.onVendorChanged,
    required this.onUseSslChanged,
    required this.onRemoteAccessModeChanged,
    required this.onGroupChanged,
    required this.onCreateGroup,
    required this.onDiscover,
    required this.onSave,
    required this.onTestConnection,
    required this.onShowMikroTikWizard,
    required this.onCancel,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController nameController;
  final TextEditingController hostController;
  final TextEditingController portController;
  final TextEditingController usernameController;
  final TextEditingController passwordController;
  final TextEditingController controllerSiteIdController;
  final TextEditingController controllerDeviceIdController;
  final bool useSsl;
  final bool requireVpn;
  final RouterVendor vendor;
  final RouterRemoteAccessMode remoteAccessMode;
  final List<RouterGroupEntity> groups;
  final String? groupId;
  final bool isEditing;
  final bool isSaving;
  final bool isTestingConnection;
  final ValueChanged<RouterVendor> onVendorChanged;
  final ValueChanged<bool> onUseSslChanged;
  final ValueChanged<RouterRemoteAccessMode> onRemoteAccessModeChanged;
  final ValueChanged<String?> onGroupChanged;
  final Future<void> Function() onCreateGroup;
  final Future<void> Function() onDiscover;
  final VoidCallback onSave;
  final VoidCallback onTestConnection;
  final Future<void> Function() onShowMikroTikWizard;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final sslIsRequired = remoteAccessMode.recommendedSsl;
    final usesCloudAccessToken = vendor.usesCloudAccessToken;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Form(
            key: formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: nameController,
                  textInputAction: TextInputAction.next,
                  validator: (value) =>
                      Validators.requiredText(value, label: 'Router name'),
                  decoration: const InputDecoration(
                    labelText: 'Router name',
                    prefixIcon: Icon(Icons.label_outline),
                  ),
                ),
                if (!isEditing) ...[
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: onDiscover,
                      icon: const Icon(Icons.wifi_find_outlined),
                      label: const Text('Discover on local network'),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                DropdownButtonFormField<String?>(
                  initialValue: groupId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Router group / site',
                    prefixIcon: Icon(Icons.folder_outlined),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('No group'),
                    ),
                    for (final group in groups)
                      DropdownMenuItem<String?>(
                        value: group.id,
                        child: Text(
                          group.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: onGroupChanged,
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: onCreateGroup,
                    icon: const Icon(Icons.create_new_folder_outlined),
                    label: const Text('Create group'),
                  ),
                ),
                const SizedBox(height: 4),
                DropdownButtonFormField<RouterVendor>(
                  initialValue: vendor,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Router brand',
                    prefixIcon: Icon(Icons.memory_outlined),
                  ),
                  items: [
                    for (final value in RouterVendor.values)
                      DropdownMenuItem(
                        value: value,
                        child: Text(
                          value.label,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      onVendorChanged(value);
                    }
                  },
                ),
                const SizedBox(height: 8),
                _RouterVendorHint(vendor: vendor),
                const SizedBox(height: 12),
                TextFormField(
                  controller: hostController,
                  textInputAction: TextInputAction.next,
                  validator: (value) =>
                      Validators.requiredText(value, label: 'Host'),
                  decoration: const InputDecoration(
                    labelText: 'Router IP or host',
                    helperText:
                        'Use the VPN IP for remote routers or LAN IP on-site.',
                    prefixIcon: Icon(Icons.dns_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: portController,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.next,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: _validatePort,
                  decoration: const InputDecoration(
                    labelText: 'API port',
                    prefixIcon: Icon(Icons.numbers),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<RouterRemoteAccessMode>(
                  initialValue: remoteAccessMode,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Remote access method',
                    prefixIcon: Icon(Icons.hub_outlined),
                  ),
                  items: [
                    for (final mode in RouterRemoteAccessMode.values)
                      DropdownMenuItem(
                        value: mode,
                        child: Text(
                          mode.label,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (mode) {
                    if (mode != null) {
                      onRemoteAccessModeChanged(mode);
                    }
                  },
                ),
                const SizedBox(height: 8),
                _RemoteAccessModeHint(mode: remoteAccessMode),
                const SizedBox(height: 12),
                SwitchListTile(
                  value: useSsl,
                  onChanged: sslIsRequired ? null : onUseSslChanged,
                  title: const Text('Use SSL'),
                  subtitle: Text(
                    sslIsRequired
                        ? 'Required for this remote access method.'
                        : 'Enable for RouterOS API SSL, usually port 8729.',
                    style: TextStyle(color: colorScheme.onSurfaceVariant),
                  ),
                  secondary: const Icon(Icons.enhanced_encryption_outlined),
                  contentPadding: EdgeInsets.zero,
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    requireVpn ? Icons.vpn_lock_outlined : Icons.lan_outlined,
                  ),
                  title: Text(
                    requireVpn
                        ? 'Private tunnel required'
                        : 'Direct connection allowed',
                  ),
                  subtitle: Text(
                    requireVpn
                        ? 'Connect WireGuard, Back To Home, or ZeroTier before RouterOS API communication.'
                        : 'Only use direct modes on trusted LAN or tightly firewalled API-SSL endpoints.',
                    style: TextStyle(color: colorScheme.onSurfaceVariant),
                  ),
                ),
                const SizedBox(height: 12),
                if (vendor == RouterVendor.ubiquitiUniFi) ...[
                  TextFormField(
                    controller: controllerSiteIdController,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'UniFi controller site ID',
                      helperText:
                          'Required for targeted remote reboot actions.',
                      prefixIcon: Icon(Icons.location_city_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: controllerDeviceIdController,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'UniFi controller device ID',
                      helperText:
                          'Use the ID returned by the UniFi device list.',
                      prefixIcon: Icon(Icons.router_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                TextFormField(
                  controller: usernameController,
                  textInputAction: TextInputAction.next,
                  validator: usesCloudAccessToken
                      ? null
                      : (value) =>
                            Validators.requiredText(value, label: 'Username'),
                  decoration: InputDecoration(
                    labelText: usesCloudAccessToken
                        ? 'Ruijie Cloud account (optional)'
                        : 'Username',
                    prefixIcon: const Icon(Icons.person_outline),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: passwordController,
                  obscureText: true,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => onSave(),
                  decoration: InputDecoration(
                    labelText: usesCloudAccessToken
                        ? isEditing
                              ? 'Ruijie Cloud access token'
                              : 'Ruijie Cloud access token required'
                        : isEditing
                        ? 'Password'
                        : 'Password required',
                    helperText: isEditing
                        ? usesCloudAccessToken
                              ? 'Leave blank to keep the current access token.'
                              : 'Leave blank to keep current password.'
                        : usesCloudAccessToken
                        ? 'Get an AppID/Secret and access token from Ruijie Cloud.'
                        : null,
                    prefixIcon: const Icon(Icons.password_outlined),
                  ),
                ),
                if (vendor == RouterVendor.mikrotik) ...[
                  const SizedBox(height: 16),
                  _MikroTikSetupCommandCard(
                    username: usernameController.text.isEmpty
                        ? 'wirespot'
                        : usernameController.text,
                    password: passwordController.text.isEmpty
                        ? '<YOUR_PASSWORD>'
                        : passwordController.text,
                    apiPort: int.tryParse(portController.text) ?? 8728,
                    useSsl: useSsl,
                    onShowWizard: onShowMikroTikWizard,
                  ),
                ],
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: isSaving ? null : onSave,
                  icon: isSaving
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save_outlined),
                  label: Text(isSaving ? 'Saving...' : 'Save router'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: isSaving || isTestingConnection
                      ? null
                      : onTestConnection,
                  icon: isTestingConnection
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.network_check_outlined),
                  label: Text(
                    isTestingConnection
                        ? 'Testing connection...'
                        : 'Test connection',
                  ),
                ),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: isSaving ? null : onCancel,
                  icon: const Icon(Icons.close),
                  label: const Text('Cancel'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String? _validatePort(String? value) {
    final required = Validators.requiredText(value, label: 'API port');
    if (required != null) {
      return required;
    }

    final port = int.tryParse(value!.trim());
    if (port == null || port < 1 || port > 65535) {
      return 'Enter a valid port from 1 to 65535';
    }
    return null;
  }
}

class _MikroTikSetupCommandCard extends StatelessWidget {
  const _MikroTikSetupCommandCard({
    required this.username,
    required this.password,
    required this.apiPort,
    required this.useSsl,
    required this.onShowWizard,
  });

  final String username;
  final String password;
  final int apiPort;
  final bool useSsl;
  final Future<void> Function() onShowWizard;

  static const _scriptService = MikroTikScriptGeneratorService();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final fullScript = _scriptService.generateSetupScript(
      username: username,
      password: password,
      apiPort: apiPort,
      enableSsl: useSsl,
    );
    final oneLiner = _scriptService.generateOneLiner(
      username: username,
      password: password,
      apiPort: apiPort,
    );

    return Card(
      color: colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.terminal, color: colorScheme.onSecondaryContainer),
                const SizedBox(width: 8),
                Text(
                  'MikroTik Auto-Setup Command',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: colorScheme.onSecondaryContainer,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onShowWizard,
              icon: const Icon(Icons.auto_fix_high_outlined),
              label: const Text('Open guided first-time setup'),
            ),
            const SizedBox(height: 8),
            Text(
              'Paste this into WinBox Terminal or SSH to bind this router to WireSpot:',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colorScheme.onSecondaryContainer,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colorScheme.surface,
                borderRadius: BorderRadius.circular(8),
              ),
              child: SelectableText(
                fullScript,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontFamily: 'monospace',
                  fontSize: 11,
                  color: colorScheme.onSurface,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: oneLiner));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Setup command copied to clipboard!'),
                        ),
                      );
                    },
                    icon: const Icon(Icons.copy, size: 18),
                    label: const Text('Copy 1-liner'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: fullScript));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Full script copied to clipboard!'),
                        ),
                      );
                    },
                    icon: const Icon(Icons.content_copy, size: 18),
                    label: const Text('Copy full script'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MikroTikProvisioningDialog extends StatefulWidget {
  const _MikroTikProvisioningDialog({
    required this.username,
    required this.password,
    required this.apiPort,
    required this.useSsl,
  });

  final String username;
  final String password;
  final int apiPort;
  final bool useSsl;

  @override
  State<_MikroTikProvisioningDialog> createState() =>
      _MikroTikProvisioningDialogState();
}

class _MikroTikProvisioningDialogState
    extends State<_MikroTikProvisioningDialog> {
  final _interfaceController = TextEditingController(text: 'bridge');
  final _hotspotPortsController = TextEditingController(
    text: 'ether2,ether3,ether4',
  );
  final _addressController = TextEditingController(text: '10.10.0.1/24');
  final _poolController = TextEditingController(text: '10.10.0.10-10.10.0.254');
  final _dnsController = TextEditingController(text: 'wifi.wirespot.local');
  final _vpnNameController = TextEditingController(text: 'wirespot-wg');
  final _vpnAddressController = TextEditingController(text: '10.77.0.2/24');
  final _vpnPeerController = TextEditingController();
  final _vpnEndpointController = TextEditingController();
  final _wanController = TextEditingController(text: 'ether1');
  final _secondWanController = TextEditingController();
  MikroTikProvisioningPlan? _plan;
  String? _error;

  @override
  void dispose() {
    _interfaceController.dispose();
    _hotspotPortsController.dispose();
    _addressController.dispose();
    _poolController.dispose();
    _dnsController.dispose();
    _vpnNameController.dispose();
    _vpnAddressController.dispose();
    _vpnPeerController.dispose();
    _vpnEndpointController.dispose();
    _wanController.dispose();
    _secondWanController.dispose();
    super.dispose();
  }

  void _buildPlan() {
    try {
      final plan = const MikroTikScriptGeneratorService()
          .generateProvisioningPlan(
            username: widget.username,
            password: widget.password,
            lanInterface: _interfaceController.text,
            hotspotPorts: _hotspotPortsController.text,
            hotspotAddress: _addressController.text,
            poolRange: _poolController.text,
            dnsName: _dnsController.text,
            apiPort: widget.apiPort,
            enableSsl: widget.useSsl,
            vpnName: _vpnNameController.text,
            vpnAddress: _vpnAddressController.text,
            vpnPeerPublicKey: _vpnPeerController.text,
            vpnEndpoint: _vpnEndpointController.text,
            wanInterface: _wanController.text,
            secondWanInterface: _secondWanController.text,
          );
      setState(() {
        _plan = plan;
        _error = null;
      });
    } on Object catch (error) {
      setState(() => _error = error.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final plan = _plan;
    return AlertDialog(
      title: const Text('MikroTik first-time setup'),
      content: SizedBox(
        width: 620,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Enter the network details for a new router. WireSpot will generate a reviewable, repeat-safe RouterOS plan; it will not run commands without your confirmation in WinBox or SSH.',
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _interfaceController,
                decoration: const InputDecoration(
                  labelText: 'Hotspot bridge name',
                  helperText: 'Usually bridge or bridge-wirespot',
                ),
              ),
              TextField(
                controller: _hotspotPortsController,
                decoration: const InputDecoration(
                  labelText: 'Hotspot ports',
                  helperText:
                      'Comma-separated ports, for example ether2,ether3,ether4. Leave empty if a bridge already exists.',
                ),
              ),
              TextField(
                controller: _addressController,
                decoration: const InputDecoration(
                  labelText: 'Hotspot gateway CIDR',
                  helperText: 'Example: 10.10.0.1/24',
                ),
              ),
              TextField(
                controller: _poolController,
                decoration: const InputDecoration(
                  labelText: 'DHCP pool range',
                  helperText: 'Example: 10.10.0.10-10.10.0.254',
                ),
              ),
              TextField(
                controller: _dnsController,
                decoration: const InputDecoration(
                  labelText: 'Captive portal DNS name',
                  helperText: 'Example: wifi.wirespot.local',
                ),
              ),
              const SizedBox(height: 12),
              const Divider(),
              const SizedBox(height: 8),
              Text(
                'Secure remote access (WireGuard)',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              const Text(
                'Use the same WireGuard tunnel on the phone and router for remote management. Leave the peer fields blank if the tunnel is already configured in WireSpot.',
              ),
              TextField(
                controller: _vpnNameController,
                decoration: const InputDecoration(
                  labelText: 'WireGuard interface name',
                ),
              ),
              TextField(
                controller: _vpnAddressController,
                decoration: const InputDecoration(
                  labelText: 'Router tunnel address',
                  helperText: 'Example: 10.77.0.2/24',
                ),
              ),
              TextField(
                controller: _vpnPeerController,
                decoration: const InputDecoration(
                  labelText: 'WireSpot server public key (optional)',
                ),
              ),
              TextField(
                controller: _vpnEndpointController,
                decoration: const InputDecoration(
                  labelText: 'WireSpot server endpoint (optional)',
                  helperText: 'Example: vpn.example.com',
                ),
              ),
              TextField(
                controller: _wanController,
                decoration: const InputDecoration(
                  labelText: 'Internet/WAN interface',
                  helperText: 'Example: ether1',
                ),
              ),
              TextField(
                controller: _secondWanController,
                decoration: const InputDecoration(
                  labelText: 'Second WAN interface (optional)',
                  helperText: 'Enables a reviewable two-link PCC plan',
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 16),
              if (plan == null)
                FilledButton.icon(
                  onPressed: _buildPlan,
                  icon: const Icon(Icons.checklist_outlined),
                  label: const Text('Generate setup steps'),
                )
              else ...[
                for (var index = 0; index < plan.steps.length; index++)
                  Card(
                    child: ListTile(
                      leading: CircleAvatar(child: Text('${index + 1}')),
                      title: Text(plan.steps[index].title),
                      subtitle: Text(plan.steps[index].description),
                    ),
                  ),
                OutlinedButton.icon(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: plan.script));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Complete setup script copied.'),
                      ),
                    );
                  },
                  icon: const Icon(Icons.copy_all_outlined),
                  label: const Text('Copy complete script'),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
