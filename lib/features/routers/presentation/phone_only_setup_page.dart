import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/providers.dart';
import '../domain/entities/router_entity.dart';
import '../domain/services/mikrotik_script_generator_service.dart';
import '../domain/services/phone_only_setup_service.dart';
import '../domain/entities/router_discovery_result.dart';
import '../domain/services/router_discovery_service.dart';
import '../../hotspot/domain/entities/captive_portal_template.dart';
import '../../hotspot/domain/services/captive_portal_service.dart';
import 'router_providers.dart';

class PhoneOnlySetupPage extends ConsumerStatefulWidget {
  const PhoneOnlySetupPage({super.key});

  @override
  ConsumerState<PhoneOnlySetupPage> createState() => _PhoneOnlySetupPageState();
}

class _PhoneOnlySetupPageState extends ConsumerState<PhoneOnlySetupPage> {
  final _user = TextEditingController(text: 'wirespot');
  final _password = TextEditingController();
  final _bridge = TextEditingController(text: 'bridge-wirespot');
  final _firstUser = TextEditingController();
  final _firstPassword = TextEditingController();
  final _staticIp = TextEditingController(text: '192.168.1.2/24');
  final _staticGateway = TextEditingController(text: '192.168.1.1');
  final _pppoeUser = TextEditingController();
  final _pppoePassword = TextEditingController();
  String _wanMode = 'dhcp';
  bool _deployDefaultPortal = true;
  RouterEntity? _router;
  final _selectedPorts = <String>{'ether2', 'ether3', 'ether4'};
  MikroTikProvisioningPlan? _plan;
  PhoneOnlySetupReport? _report;
  bool _busy = false;

  @override
  void dispose() {
    _user.dispose();
    _password.dispose();
    _bridge.dispose();
    _firstUser.dispose();
    _firstPassword.dispose();
    _staticIp.dispose();
    _staticGateway.dispose();
    _pppoeUser.dispose();
    _pppoePassword.dispose();
    super.dispose();
  }

  Future<void> _buildPlan() async {
    if (_router == null || _password.text.isEmpty) {
      _message('Select a MikroTik and enter the new WireSpot password.');
      return;
    }
    try {
      final basePlan = const MikroTikScriptGeneratorService()
          .generateProvisioningPlan(
            username: _user.text,
            password: _password.text,
            lanInterface: _bridge.text,
            hotspotPorts: _selectedPorts.join(','),
            wanInterface: _wanMode == 'pppoe' ? 'wirespot-pppoe' : 'ether1',
          );
      final steps = [...basePlan.steps];
      if (_wanMode == 'dhcp') {
        steps.insert(
          2,
          const MikroTikProvisioningStep(
            title: 'Configure DHCP WAN',
            description: 'Requests the ISP address automatically on ether1.',
            command:
                '/ip dhcp-client add interface="ether1" add-default-route=yes use-peer-dns=yes disabled=no comment="WireSpot DHCP WAN"',
          ),
        );
      } else if (_wanMode == 'static') {
        if (_staticIp.text.trim().isEmpty ||
            _staticGateway.text.trim().isEmpty) {
          throw ArgumentError('Enter the static WAN address and gateway.');
        }
        steps.insert(
          2,
          MikroTikProvisioningStep(
            title: 'Configure static WAN',
            description:
                'Assigns the ISP address, default route, and DNS path.',
            command:
                '/ip address add address="${_quote(_staticIp.text)}" interface="ether1" comment="WireSpot static WAN"\n/ip route add dst-address=0.0.0.0/0 gateway="${_quote(_staticGateway.text)}" comment="WireSpot default route"',
          ),
        );
      } else {
        if (_pppoeUser.text.trim().isEmpty || _pppoePassword.text.isEmpty) {
          throw ArgumentError('Enter the ISP PPPoE username and password.');
        }
        steps.insert(
          2,
          MikroTikProvisioningStep(
            title: 'Configure PPPoE WAN',
            description: 'Creates the ISP PPPoE client on ether1.',
            command:
                '/interface pppoe-client add name="wirespot-pppoe" interface="ether1" user="${_quote(_pppoeUser.text)}" password="${_quote(_pppoePassword.text)}" add-default-route=yes use-peer-dns=yes disabled=no comment="WireSpot PPPoE WAN"',
          ),
        );
      }
      if (_firstUser.text.trim().isNotEmpty && _firstPassword.text.isNotEmpty) {
        steps.add(
          MikroTikProvisioningStep(
            title: 'Create the first hotspot user',
            description:
                'Creates the first operator-selected hotspot account under wirespot-default.',
            command:
                '/ip hotspot user add name="${_quote(_firstUser.text)}" password="${_quote(_firstPassword.text)}" profile="wirespot-default" service=hotspot comment="WireSpot first user"',
          ),
        );
      }
      final plan = MikroTikProvisioningPlan(steps: steps);
      setState(() => _plan = plan);
    } catch (error) {
      _message('$error');
    }
  }

  Future<void> _apply() async {
    final router = _router;
    final plan = _plan;
    if (router == null || plan == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Apply phone-only setup?'),
        content: const Text(
          'WireSpot will create an encrypted backup, apply each step in order, verify the router after every step, and restore the backup if a step fails.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Apply securely'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _busy = true);
    try {
      final connection = ref.read(routerConnectionServiceProvider);
      final reachable = await connection.testConnection(router);
      if (!reachable) {
        throw StateError(
          'The selected ${router.remoteAccessMode.label} path is not reachable. Check the LAN/VPN or companion connection first.',
        );
      }
      final recovery = ref.read(routerDisasterRecoveryServiceProvider);
      final snapshot = await recovery.createBackup(
        router: router,
        isAutomated: true,
      );
      final report = await const PhoneOnlySetupService().apply(
        router: router,
        connection: connection,
        plan: plan,
        rollback: () async {
          await recovery.restoreBackup(router: router, snapshot: snapshot);
        },
      );
      if (mounted) setState(() => _report = report);
      if (report.succeeded && _deployDefaultPortal) {
        try {
          await const CaptivePortalService().deployToRouter(
            router: router,
            connection: connection,
            template: CaptivePortalTemplate.defaultTemplate(),
            vendor: CaptivePortalVendor.mikrotik,
          );
        } catch (portalError) {
          await recovery.restoreBackup(router: router, snapshot: snapshot);
          _message(
            'Portal deployment failed; the complete setup was rolled back: $portalError',
          );
          return;
        }
      }
      _message(
        report.succeeded
            ? (_deployDefaultPortal
                  ? 'Setup and captive portal completed and verified.'
                  : 'Setup completed and verified.')
            : 'Setup failed; rollback was attempted.',
      );
    } catch (error) {
      _message('Setup failed: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static String _quote(String value) =>
      value.trim().replaceAll('\\', '\\\\').replaceAll('"', '\\"');

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _discoverRouter() async {
    try {
      final results = await const RouterDiscoveryService().discover();
      if (!mounted) return;
      if (results.isEmpty) {
        _message('No MikroTik router was found on this local network.');
        return;
      }
      final selected = await showDialog<RouterDiscoveryResult>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Select nearby MikroTik'),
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
                  onTap: () => Navigator.pop(dialogContext, result),
                );
              },
            ),
          ),
        ),
      );
      if (!mounted || selected == null) return;
      // Save credentials and test the router in the normal Add Router flow;
      // returning here then exposes it in the setup selector.
      context.push(
        '/routers/new?host=${Uri.encodeComponent(selected.host)}&name=${Uri.encodeComponent(selected.displayName)}',
      );
    } on Object catch (error) {
      if (mounted) _message('Router discovery failed: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final routers =
        ref.watch(routersProvider).asData?.value ?? const <RouterEntity>[];
    final mikrotiks = routers
        .where((router) => router.vendor == RouterVendor.mikrotik)
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Phone-only MikroTik setup')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Connect your phone to the router LAN or Wi‑Fi, select the discovered router, then apply the verified setup. No PC or WinBox is required when the router is reachable and authenticated.',
              ),
            ),
          ),
          if (_router != null) ...[
            const SizedBox(height: 8),
            Card(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              child: ListTile(
                leading: const Icon(Icons.alt_route),
                title: Text(
                  'Connection path: ${_router!.remoteAccessMode.label}',
                ),
                subtitle: Text(
                  'WireSpot will verify this path before making any changes.',
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _busy ? null : _discoverRouter,
            icon: const Icon(Icons.radar),
            label: const Text('Discover a MikroTik on this Wi‑Fi'),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<RouterEntity>(
            value: mikrotiks.contains(_router) ? _router : null,
            decoration: const InputDecoration(
              labelText: 'MikroTik router',
              border: OutlineInputBorder(),
            ),
            items: mikrotiks
                .map(
                  (router) => DropdownMenuItem(
                    value: router,
                    child: Text('${router.name} (${router.host})'),
                  ),
                )
                .toList(),
            onChanged: (value) => setState(() => _router = value),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _user,
            decoration: const InputDecoration(
              labelText: 'WireSpot RouterOS username',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _password,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'New RouterOS password',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _bridge,
            decoration: const InputDecoration(
              labelText: 'Hotspot bridge name',
              hintText: 'bridge-wirespot',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            value: _wanMode,
            decoration: const InputDecoration(
              labelText: 'Internet/WAN setup',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(
                value: 'dhcp',
                child: Text('DHCP (automatic ISP)'),
              ),
              DropdownMenuItem(value: 'static', child: Text('Static IP')),
              DropdownMenuItem(value: 'pppoe', child: Text('PPPoE ISP')),
            ],
            onChanged: (value) => setState(() => _wanMode = value ?? 'dhcp'),
          ),
          if (_wanMode == 'static') ...[
            const SizedBox(height: 8),
            TextField(
              controller: _staticIp,
              decoration: const InputDecoration(
                labelText: 'WAN IP/CIDR',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _staticGateway,
              decoration: const InputDecoration(
                labelText: 'WAN gateway',
                border: OutlineInputBorder(),
              ),
            ),
          ],
          if (_wanMode == 'pppoe') ...[
            const SizedBox(height: 8),
            TextField(
              controller: _pppoeUser,
              decoration: const InputDecoration(
                labelText: 'PPPoE username',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _pppoePassword,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'PPPoE password',
                border: OutlineInputBorder(),
              ),
            ),
          ],
          const SizedBox(height: 8),
          const Text('Select hotspot ports (WAN ether1 stays separate)'),
          Wrap(
            spacing: 6,
            children: [
              for (var index = 2; index <= 10; index++)
                FilterChip(
                  label: Text('ether$index'),
                  selected: _selectedPorts.contains('ether$index'),
                  onSelected: (selected) => setState(() {
                    if (selected) {
                      _selectedPorts.add('ether$index');
                    } else {
                      _selectedPorts.remove('ether$index');
                    }
                  }),
                ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _firstUser,
            decoration: const InputDecoration(
              labelText: 'First hotspot username (optional)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _firstPassword,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'First hotspot password (optional)',
              border: OutlineInputBorder(),
            ),
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _deployDefaultPortal,
            onChanged: (value) =>
                setState(() => _deployDefaultPortal = value ?? true),
            title: const Text('Deploy the WireSpot captive portal'),
            subtitle: const Text(
              'Uploads the default responsive login page after setup succeeds.',
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _buildPlan,
            icon: const Icon(Icons.fact_check_outlined),
            label: const Text('Review verified setup plan'),
          ),
          if (_plan != null) ...[
            const SizedBox(height: 12),
            ..._plan!.steps.asMap().entries.map(
              (entry) => ListTile(
                leading: CircleAvatar(child: Text('${entry.key + 1}')),
                title: Text(entry.value.title),
                subtitle: Text(entry.value.description),
              ),
            ),
            FilledButton.icon(
              onPressed: _busy ? null : _apply,
              icon: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.play_arrow),
              label: const Text('Apply step-by-step with rollback'),
            ),
          ],
          if (_report != null) ...[
            const SizedBox(height: 16),
            Text(
              'Execution report',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            ..._report!.steps.map(
              (result) => ListTile(
                leading: Icon(
                  result.status == SetupStepStatus.passed
                      ? Icons.check_circle
                      : Icons.error,
                  color: result.status == SetupStepStatus.passed
                      ? Colors.green
                      : Colors.red,
                ),
                title: Text(result.step.title),
                subtitle: Text(result.error?.toString() ?? result.status.name),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
