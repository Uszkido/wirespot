import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/utils/byte_format.dart';
import '../../../core/vpn/vpn_statistics.dart';
import '../../../core/vpn/vpn_status.dart';
import '../../../core/vpn/unified_vpn_profile.dart';
import '../../../core/vpn/vpn_protocol.dart';
import '../../../core/vpn/wireguard_config.dart';
import '../domain/entities/wireguard_settings.dart';
import 'wireguard_qr_scan_page.dart';
import 'wireguard_providers.dart';

class WireGuardPage extends ConsumerStatefulWidget {
  const WireGuardPage({super.key, this.initialTunnelName});

  final String? initialTunnelName;

  @override
  ConsumerState<WireGuardPage> createState() => _WireGuardPageState();
}

class _WireGuardPageState extends ConsumerState<WireGuardPage> {
  late final TextEditingController _tunnelNameController;
  bool _didHydrateSettings = false;

  @override
  void initState() {
    super.initState();
    _tunnelNameController = TextEditingController(
      text: widget.initialTunnelName ?? 'wirespot',
    );
  }

  @override
  void dispose() {
    _tunnelNameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(wireGuardStatusStreamProvider).asData?.value;
    final statusFallback = ref.watch(wireGuardStatusProvider);
    final statistics = ref.watch(wireGuardStatisticsProvider);
    final logs = ref.watch(wireGuardLogsProvider);
    final profiles = ref.watch(unifiedVpnProfilesProvider);
    final settings = ref.watch(wireGuardSettingsProvider);
    final resolvedStatus = status ?? statusFallback.asData?.value;
    final settingsValue = settings.asData?.value;
    if (!_didHydrateSettings && settingsValue != null) {
      _didHydrateSettings = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        if (widget.initialTunnelName == null) {
          _tunnelNameController.text = settingsValue.selectedTunnelName;
        }
        if (settingsValue.autoReconnectEnabled) {
          ref
              .read(wireGuardAutoReconnectServiceProvider)
              .start(tunnelName: settingsValue.selectedTunnelName);
        }
      });
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('WireGuard'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => _refresh(),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _VpnPermissionCard(onRequestPermission: _requestVpnPermission),
            const SizedBox(height: 16),
            _TunnelCard(
              controller: _tunnelNameController,
              status: resolvedStatus,
              settings: settingsValue,
              profiles: profiles.asData?.value ?? const [],
              onImport: _showImportDialog,
              onPickFile: _pickFileAndImportConfig,
              onScanQr: _scanQrConfig,
              onConnect: _connect,
              onDisconnect: _disconnect,
              onRenameSelected: _renameSelectedProfile,
              onShowProfileDetails: _showSelectedProfileDetails,
              onDeleteSelected: _deleteSelectedProfile,
              onTunnelSelected: _selectTunnel,
              onAutoReconnectChanged: (value) {
                _setAutoReconnect(value);
              },
            ),
            const SizedBox(height: 16),
            statistics.when(
              data: (value) => _StatisticsCard(statistics: value),
              error: (error, stackTrace) =>
                  _ErrorCard(message: 'Could not load statistics: $error'),
              loading: () => const LinearProgressIndicator(),
            ),
            const SizedBox(height: 16),
            logs.when(
              data: (items) => _LogsCard(logs: items),
              error: (error, stackTrace) =>
                  _ErrorCard(message: 'Could not load logs: $error'),
              loading: () => const LinearProgressIndicator(),
            ),
          ],
        ),
      ),
    );
  }

  void _refresh() {
    ref
      ..invalidate(wireGuardStatusProvider)
      ..invalidate(wireGuardStatisticsProvider)
      ..invalidate(wireGuardLogsProvider)
      ..invalidate(unifiedVpnProfilesProvider)
      ..invalidate(wireGuardTunnelsProvider);
  }

  Future<void> _selectTunnel(String name) async {
    final selected = name.trim();
    if (selected.isEmpty) return;
    final current = ref.read(wireGuardStatusProvider).asData?.value;
    _tunnelNameController.text = selected;
    if (current?.isConnected == true && current?.tunnelName != selected) {
      try {
        await ref.read(unifiedVpnServiceProvider).disconnect();
        await ref.read(unifiedVpnServiceProvider).connect(selected);
        _showSnack('Switched to VPN profile "$selected".');
      } on Object catch (error) {
        _showSnack('Could not switch WireGuard tunnel: $error');
      }
    }
    await _saveSettings(selectedTunnelName: selected);
    _refresh();
  }

  Future<void> _connect() async {
    final name = _tunnelNameController.text.trim();
    if (name.isEmpty) {
      _showSnack('Tunnel name is required.');
      return;
    }
    try {
      final autoReconnectEnabled =
          ref
              .read(wireGuardSettingsProvider)
              .asData
              ?.value
              .autoReconnectEnabled ??
          false;
      await ref.read(unifiedVpnServiceProvider).connect(name);
      await _saveSettings(selectedTunnelName: name);
      if (autoReconnectEnabled) {
        ref.read(wireGuardAutoReconnectServiceProvider).start(tunnelName: name);
      }
      _refresh();
      _showSnack('VPN connection requested. Grant VPN access if prompted.');
    } on Object catch (error) {
      _showSnack('Could not connect WireGuard: $error');
    }
  }

  Future<void> _disconnect() async {
    try {
      await ref.read(wireGuardVpnServiceProvider).disconnect();
      await ref.read(wireGuardAutoReconnectServiceProvider).stop();
      _refresh();
      _showSnack('WireGuard disconnect requested.');
    } on Object catch (error) {
      _showSnack('Could not disconnect WireGuard: $error');
    }
  }

  Future<void> _renameSelectedProfile() async {
    final currentName = _tunnelNameController.text.trim();
    if (currentName.isEmpty) return;
    final newName = await _promptProfileName(currentName);
    if (newName == null || newName == currentName) return;
    try {
      await ref
          .read(unifiedVpnServiceProvider)
          .renameProfile(profileId: currentName, newName: newName);
      _tunnelNameController.text = newName;
      await _saveSettings(selectedTunnelName: newName);
      _refresh();
      _showSnack('VPN profile renamed to "$newName".');
    } on Object catch (error) {
      _showSnack('Could not rename VPN profile: $error');
    }
  }

  Future<void> _showSelectedProfileDetails() async {
    final name = _tunnelNameController.text.trim();
    final profile =
        (await ref.read(unifiedVpnServiceProvider).getSavedProfiles())
            .where((item) => item.id == name || item.name == name)
            .firstOrNull;
    if (!mounted || profile == null) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(profile.name),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Protocol: ${profile.protocol.displayName}'),
            if (profile.remoteHost != null)
              Text('Server: ${profile.remoteHost}:${profile.remotePort ?? ''}'),
            Text('Configuration: ${profile.rawConfig.length} characters'),
            const SizedBox(height: 12),
            Text(
              profile.protocol == VpnProtocol.wireGuard
                  ? 'Ready for native WireGuard connection.'
                  : 'Saved for reference; native connection support is not available on this device yet.',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteSelectedProfile() async {
    final name = _tunnelNameController.text.trim();
    if (name.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Delete "$name"?'),
        content: const Text(
          'This removes the saved profile from this device. It will not delete the source configuration file.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(unifiedVpnServiceProvider).deleteProfile(name);
      _tunnelNameController.clear();
      await _saveSettings(selectedTunnelName: 'wirespot');
      _refresh();
      _showSnack('VPN profile deleted.');
    } on Object catch (error) {
      _showSnack('Could not delete VPN profile: $error');
    }
  }

  Future<void> _requestVpnPermission() async {
    try {
      await ref.read(wireGuardVpnServiceProvider).requestPermission();
      _refresh();
      _showSnack('VPN permission screen opened if Android requires it.');
    } on Object catch (error) {
      _showSnack('Could not request VPN permission: $error');
    }
  }

  Future<void> _pickFileAndImportConfig() async {
    try {
      // Android's DocumentsUI does not consistently advertise `.conf` files
      // (many providers report them as application/octet-stream).  Filtering
      // by extension therefore makes valid WireGuard exports disappear from
      // the picker.  Let the provider show all documents, then validate the
      // selected text below.  This also works for files shared from Drive,
      // Downloads, and document-management apps where there is no local path.
      final file = await FilePicker.pickFile(type: FileType.any);
      if (file == null) {
        return;
      }

      final content = utf8
          .decode(await file.readAsBytes(), allowMalformed: true)
          .replaceFirst('\uFEFF', '');

      if (content.trim().isEmpty) {
        _showSnack('Selected VPN config file is empty.');
        return;
      }

      final defaultName = file.name
          .replaceAll(RegExp(r'\.(conf|ovpn|txt)$', caseSensitive: false), '')
          .trim();
      final requestedName = defaultName.isEmpty ? 'wirespot' : defaultName;
      final name = await _promptProfileName(requestedName);
      if (name == null) return;
      if (await _profileNameExists(name)) {
        _showSnack(
          'A VPN profile named "$name" already exists. Choose a different name.',
        );
        return;
      }

      if (content.contains('[Interface]') || content.contains('[interface]')) {
        WireGuardConfig.parse(name: name, config: content);
        await ref
            .read(unifiedVpnServiceProvider)
            .importConfigText(name: name, configText: content);
        _tunnelNameController.text = name;
        await _saveSettings(selectedTunnelName: name);
        _refresh();
        _showSnack('WireGuard profile "$name" imported!');
      } else {
        await ref
            .read(unifiedVpnServiceProvider)
            .importConfigText(name: name, configText: content);
        _tunnelNameController.text = name;
        await _saveSettings(selectedTunnelName: name);
        _refresh();
        _showSnack('OpenVPN profile "$name" imported from .ovpn file!');
      }
    } on FormatException catch (error) {
      _showSnack('Invalid VPN config file: ${error.message}');
    } on Object catch (error) {
      _showSnack('Could not pick VPN file: $error');
    }
  }

  Future<void> _showImportDialog() async {
    final nameController = TextEditingController(
      text: _tunnelNameController.text.trim().isEmpty
          ? 'wirespot'
          : _tunnelNameController.text.trim(),
    );
    final configController = TextEditingController();
    try {
      final config = await showDialog<WireGuardConfig>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Import WireGuard tunnel'),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OutlinedButton.icon(
                    onPressed: () async {
                      Navigator.of(context).pop();
                      await _pickFileAndImportConfig();
                    },
                    icon: const Icon(Icons.file_open_outlined),
                    label: const Text('Pick .conf File from Phone'),
                  ),
                  const SizedBox(height: 12),
                  const Row(
                    children: [
                      Expanded(child: Divider()),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 8),
                        child: Text(
                          'OR PASTE TEXT',
                          style: TextStyle(fontSize: 11, color: Colors.grey),
                        ),
                      ),
                      Expanded(child: Divider()),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: 'Tunnel name',
                      prefixIcon: Icon(Icons.vpn_key_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: configController,
                    minLines: 6,
                    maxLines: 12,
                    decoration: const InputDecoration(
                      labelText: 'WireGuard config text',
                      alignLabelWithHint: true,
                    ),
                  ),
                ],
              ),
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
                  Navigator.of(context).pop(
                    WireGuardConfig.parse(
                      name: nameController.text,
                      config: configController.text,
                    ),
                  );
                } on FormatException catch (error) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(error.message)));
                }
              },
              icon: const Icon(Icons.file_upload_outlined),
              label: const Text('Import'),
            ),
          ],
        ),
      );

      if (config == null) {
        return;
      }
      if (await _profileNameExists(config.name)) {
        _showSnack(
          'A VPN profile named "${config.name}" already exists. Choose a different name.',
        );
        return;
      }
      await ref
          .read(unifiedVpnServiceProvider)
          .importProfile(
            UnifiedVpnProfile(
              id: config.name,
              name: config.name,
              protocol: VpnProtocol.wireGuard,
              rawConfig: config.rawConfig,
            ),
          );
      _tunnelNameController.text = config.name;
      await _saveSettings(selectedTunnelName: config.name);
      _refresh();
      _showSnack('WireGuard profile "${config.name}" imported.');
    } on Object catch (error) {
      _showSnack('Could not import tunnel: $error');
    } finally {
      // The dialog route is still completing its exit animation when
      // showDialog returns. Dispose after that frame so TextField has no
      // live dependents (Flutter asserts otherwise in debug builds).
      await Future<void>.delayed(const Duration(milliseconds: 300));
      nameController.dispose();
      configController.dispose();
    }
  }

  Future<void> _scanQrConfig() async {
    final qrText = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (context) => const WireGuardQrScanPage()),
    );
    if (!mounted) {
      return;
    }
    if (qrText == null || qrText.trim().isEmpty) {
      return;
    }
    final requestedName = _tunnelNameController.text.trim().isEmpty
        ? 'wirespot'
        : _tunnelNameController.text.trim();
    try {
      final name = await _promptProfileName(requestedName);
      if (name == null) return;
      if (await _profileNameExists(name)) {
        _showSnack(
          'A VPN profile named "$name" already exists. Choose a different name.',
        );
        return;
      }
      final config = WireGuardConfig.parse(name: name, config: qrText);
      await ref
          .read(unifiedVpnServiceProvider)
          .importProfile(
            UnifiedVpnProfile(
              id: config.name,
              name: config.name,
              protocol: VpnProtocol.wireGuard,
              rawConfig: config.rawConfig,
            ),
          );
      _tunnelNameController.text = config.name;
      await _saveSettings(selectedTunnelName: config.name);
      _refresh();
      _showSnack('WireGuard QR config imported.');
    } on Object catch (error) {
      _showSnack('Could not import WireGuard QR: $error');
    }
  }

  Future<void> _setAutoReconnect(bool enabled) async {
    final tunnelName = _tunnelNameController.text.trim().isEmpty
        ? 'wirespot'
        : _tunnelNameController.text.trim();
    await _saveSettings(
      selectedTunnelName: tunnelName,
      autoReconnectEnabled: enabled,
    );
    if (enabled) {
      ref
          .read(wireGuardAutoReconnectServiceProvider)
          .start(tunnelName: tunnelName);
    } else {
      await ref.read(wireGuardAutoReconnectServiceProvider).stop();
    }
    ref.invalidate(wireGuardSettingsProvider);
  }

  Future<void> _saveSettings({
    String? selectedTunnelName,
    bool? autoReconnectEnabled,
  }) async {
    final current =
        ref.read(wireGuardSettingsProvider).asData?.value ??
        const WireGuardSettings();
    await ref
        .read(wireGuardSettingsServiceProvider)
        .save(
          current.copyWith(
            selectedTunnelName: selectedTunnelName,
            autoReconnectEnabled: autoReconnectEnabled,
          ),
        );
    ref.invalidate(wireGuardSettingsProvider);
  }

  Future<bool> _profileNameExists(String requestedName) async {
    final profiles = await ref
        .read(unifiedVpnServiceProvider)
        .getSavedProfiles();
    return profiles.any(
      (profile) => profile.name.toLowerCase() == requestedName.toLowerCase(),
    );
  }

  Future<String?> _promptProfileName(String suggestedName) async {
    final controller = TextEditingController(text: suggestedName);
    try {
      return await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Name this VPN profile'),
          content: TextField(
            controller: controller,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Profile name',
              hintText: 'e.g. Office, Home, Warehouse',
              prefixIcon: Icon(Icons.label_outline),
            ),
            onSubmitted: (value) {
              final name = value.trim();
              if (name.isNotEmpty) Navigator.of(dialogContext).pop(name);
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final name = controller.text.trim();
                if (name.isNotEmpty) Navigator.of(dialogContext).pop(name);
              },
              child: const Text('Continue'),
            ),
          ],
        ),
      );
    } finally {
      // Do not dispose while the dialog's TextField is still mounted.
      await Future<void>.delayed(const Duration(milliseconds: 300));
      controller.dispose();
    }
  }

  void _showSnack(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

class _VpnPermissionCard extends StatelessWidget {
  const _VpnPermissionCard({required this.onRequestPermission});

  final Future<void> Function() onRequestPermission;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.verified_user_outlined,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Android requires VPN consent at runtime. This cannot be granted silently during installation.',
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await onRequestPermission();
                    },
                    icon: const Icon(Icons.security_outlined),
                    label: const Text('Grant VPN access'),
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

class _TunnelCard extends StatelessWidget {
  const _TunnelCard({
    required this.controller,
    required this.status,
    required this.settings,
    required this.profiles,
    required this.onImport,
    required this.onPickFile,
    required this.onScanQr,
    required this.onConnect,
    required this.onDisconnect,
    required this.onRenameSelected,
    required this.onShowProfileDetails,
    required this.onDeleteSelected,
    required this.onTunnelSelected,
    required this.onAutoReconnectChanged,
  });

  final TextEditingController controller;
  final VpnStatus? status;
  final WireGuardSettings? settings;
  final List<UnifiedVpnProfile> profiles;
  final Future<void> Function() onImport;
  final Future<void> Function() onPickFile;
  final Future<void> Function() onScanQr;
  final Future<void> Function() onConnect;
  final Future<void> Function() onDisconnect;
  final Future<void> Function() onRenameSelected;
  final Future<void> Function() onShowProfileDetails;
  final Future<void> Function() onDeleteSelected;
  final Future<void> Function(String name) onTunnelSelected;
  final ValueChanged<bool> onAutoReconnectChanged;

  @override
  Widget build(BuildContext context) {
    final connected = status?.isConnected ?? false;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  connected ? Icons.vpn_lock : Icons.vpn_lock_outlined,
                  color: connected
                      ? Theme.of(context).colorScheme.primary
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _statusLabel(status),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            if (status?.message != null) ...[
              const SizedBox(height: 8),
              Text(status!.message!),
            ],
            const SizedBox(height: 12),
            if (profiles.isEmpty)
              TextField(
                controller: controller,
                decoration: const InputDecoration(
                  labelText: 'Tunnel name',
                  prefixIcon: Icon(Icons.label_outline),
                ),
              )
            else
              InputDecorator(
                decoration: InputDecoration(
                  labelText: 'Saved tunnel profile',
                  prefixIcon: Icon(Icons.route_outlined),
                  suffixIcon: IconButton(
                    tooltip: 'Profile actions',
                    onPressed: controller.text.trim().isEmpty
                        ? null
                        : () async {
                            await showModalBottomSheet<void>(
                              context: context,
                              builder: (sheetContext) => SafeArea(
                                child: Wrap(
                                  children: [
                                    ListTile(
                                      leading: const Icon(Icons.info_outline),
                                      title: const Text('Profile details'),
                                      onTap: () {
                                        Navigator.of(sheetContext).pop();
                                        onShowProfileDetails();
                                      },
                                    ),
                                    ListTile(
                                      leading: const Icon(Icons.edit_outlined),
                                      title: const Text('Rename profile'),
                                      onTap: () {
                                        Navigator.of(sheetContext).pop();
                                        onRenameSelected();
                                      },
                                    ),
                                    ListTile(
                                      leading: const Icon(Icons.delete_outline),
                                      title: const Text('Delete profile'),
                                      onTap: () {
                                        Navigator.of(sheetContext).pop();
                                        onDeleteSelected();
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                    icon: const Icon(Icons.more_vert),
                  ),
                  helperText:
                      '${profiles.length} saved profile${profiles.length == 1 ? '' : 's'} · add more from any .conf, QR code, or text',
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    isExpanded: true,
                    value:
                        profiles.any(
                          (profile) => profile.name == controller.text,
                        )
                        ? controller.text
                        : null,
                    hint: const Text('Select a saved tunnel'),
                    items: profiles
                        .map(
                          (profile) => DropdownMenuItem<String>(
                            value: profile.id,
                            child: Row(
                              children: [
                                Chip(
                                  label: Text(profile.protocol.badgeLabel),
                                  visualDensity: VisualDensity.compact,
                                ),
                                const SizedBox(width: 8),
                                Expanded(child: Text(profile.name)),
                              ],
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (name) {
                      if (name != null) onTunnelSelected(name);
                    },
                  ),
                ),
              ),
            const SizedBox(height: 12),
            SwitchListTile(
              value: settings?.autoReconnectEnabled ?? false,
              onChanged: onAutoReconnectChanged,
              title: const Text('Auto reconnect'),
              subtitle: const Text('Reconnect this tunnel after VPN errors.'),
              contentPadding: EdgeInsets.zero,
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () async {
                    await onPickFile();
                  },
                  icon: const Icon(Icons.file_open_outlined),
                  label: const Text('Pick .conf'),
                ),
                OutlinedButton.icon(
                  onPressed: () {
                    onImport();
                  },
                  icon: const Icon(Icons.file_upload_outlined),
                  label: const Text('Text / Manual'),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    await onScanQr();
                  },
                  icon: const Icon(Icons.qr_code_scanner_outlined),
                  label: const Text('Scan QR'),
                ),
                FilledButton.icon(
                  onPressed: () {
                    if (connected) {
                      onDisconnect();
                    } else {
                      onConnect();
                    }
                  },
                  icon: Icon(connected ? Icons.link_off : Icons.play_arrow),
                  label: Text(connected ? 'Disconnect' : 'Connect'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _statusLabel(VpnStatus? status) {
    final name = status?.tunnelName;
    final suffix = name == null || name.isEmpty ? '' : ' - $name';
    return switch (status?.state) {
      VpnConnectionState.connecting => 'Connecting$suffix',
      VpnConnectionState.connected => 'Connected$suffix',
      VpnConnectionState.disconnecting => 'Disconnecting$suffix',
      VpnConnectionState.error => 'Error$suffix',
      _ => 'Disconnected$suffix',
    };
  }
}

class _StatisticsCard extends StatelessWidget {
  const _StatisticsCard({required this.statistics});

  final VpnStatistics statistics;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Statistics',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _MetricTile(
                    label: 'Received',
                    value: ByteFormat.compact(statistics.rxBytes),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _MetricTile(
                    label: 'Sent',
                    value: ByteFormat.compact(statistics.txBytes),
                  ),
                ),
              ],
            ),
            if (statistics.latestHandshakeAt != null) ...[
              const SizedBox(height: 12),
              Text('Latest handshake: ${statistics.latestHandshakeAt}'),
            ],
          ],
        ),
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(height: 4),
            Text(
              value,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

class _LogsCard extends StatelessWidget {
  const _LogsCard({required this.logs});

  final List<String> logs;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Logs',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            if (logs.isEmpty)
              const Text('No WireGuard logs yet.')
            else
              SelectableText(logs.take(40).join('\n')),
          ],
        ),
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(padding: const EdgeInsets.all(16), child: Text(message)),
    );
  }
}
