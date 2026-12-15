import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../domain/entities/router_entity.dart';
import '../domain/services/router_terminal_service.dart';
import 'router_providers.dart';

class RouterTerminalPage extends ConsumerStatefulWidget {
  const RouterTerminalPage({super.key});

  @override
  ConsumerState<RouterTerminalPage> createState() => _RouterTerminalPageState();
}

class _RouterTerminalPageState extends ConsumerState<RouterTerminalPage> {
  final _command = TextEditingController(text: '/system/identity/print');
  final _output = <String>[];
  RouterEntity? _router;
  bool _canWrite = false;
  bool _busy = false;

  @override
  void dispose() {
    _command.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    final router = _router;
    if (router == null) return;
    setState(() => _busy = true);
    final terminal = RouterTerminalService(
      connection: ref.read(routerConnectionServiceProvider),
    );
    try {
      final response = await terminal.execute(
        router: router,
        command: _command.text,
        canWrite: _canWrite,
        destructive: _looksDestructive(_command.text),
      );
      setState(
        () => _output.insert(
          0,
          '[${DateTime.now().toIso8601String()}] ${response.records}',
        ),
      );
    } catch (error) {
      setState(() => _output.insert(0, '[error] $error'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool _looksDestructive(String command) {
    final value = command.toLowerCase();
    return value.contains(' remove ') ||
        value.contains('/system/reboot') ||
        value.contains('/user set');
  }

  @override
  Widget build(BuildContext context) {
    final routers =
        ref.watch(routersProvider).asData?.value ?? const <RouterEntity>[];
    final path = _router == null
        ? RouterConnectionPath.unknown
        : RouterTerminalService().detectPath(_router!);
    return Scaffold(
      appBar: AppBar(title: const Text('Professional router terminal')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButtonFormField<RouterEntity>(
            value: routers.contains(_router) ? _router : null,
            decoration: const InputDecoration(
              labelText: 'Router',
              border: OutlineInputBorder(),
            ),
            items: routers
                .map(
                  (router) =>
                      DropdownMenuItem(value: router, child: Text(router.name)),
                )
                .toList(),
            onChanged: (value) => setState(() => _router = value),
          ),
          const SizedBox(height: 10),
          Chip(
            avatar: const Icon(Icons.lock_outline),
            label: Text('Connection path: ${path.name}'),
          ),
          SwitchListTile(
            title: const Text('Allow write commands'),
            subtitle: const Text(
              'Destructive commands require this permission.',
            ),
            value: _canWrite,
            onChanged: (value) => setState(() => _canWrite = value),
          ),
          TextField(
            controller: _command,
            minLines: 2,
            maxLines: 5,
            decoration: const InputDecoration(
              labelText: 'RouterOS command',
              hintText: '/ip/hotspot/user/print',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: _busy || _router == null ? null : _run,
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.play_arrow),
            label: const Text('Run securely over API / API‑SSL'),
          ),
          const SizedBox(height: 16),
          Text(
            'Command history and audit output',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          ..._output.map(
            (line) => Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: SelectableText(line),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
