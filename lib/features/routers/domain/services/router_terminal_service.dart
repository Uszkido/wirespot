import '../../../../core/api/routeros_api_response.dart';
import '../entities/router_entity.dart';
import 'router_connection_service.dart';

enum RouterConnectionPath { lan, vpn, apiSsl, cloudAgent, unknown }

class RouterTerminalAuditEntry {
  const RouterTerminalAuditEntry({
    required this.routerId,
    required this.command,
    required this.executedAt,
    required this.succeeded,
    this.error,
  });

  final String routerId;
  final String command;
  final DateTime executedAt;
  final bool succeeded;
  final String? error;
}

class RouterTerminalService {
  RouterTerminalService({RouterConnectionService? connection})
    : _connection = connection;

  final RouterConnectionService? _connection;
  final List<RouterTerminalAuditEntry> _audit = [];

  List<RouterTerminalAuditEntry> get audit => List.unmodifiable(_audit);

  RouterConnectionPath detectPath(RouterEntity router) {
    if (router.remoteAccessMode == RouterRemoteAccessMode.custom &&
        router.host.toLowerCase().contains('cloud')) {
      return RouterConnectionPath.cloudAgent;
    }
    if (router.requiresPrivateTunnel) return RouterConnectionPath.vpn;
    if (router.useSsl) return RouterConnectionPath.apiSsl;
    if (_isPrivateHost(router.host)) return RouterConnectionPath.lan;
    return RouterConnectionPath.unknown;
  }

  Future<RouterOsApiResponse> execute({
    required RouterEntity router,
    required String command,
    bool destructive = false,
    bool canWrite = false,
  }) async {
    final normalized = command.trim();
    if (normalized.isEmpty) throw ArgumentError('Command cannot be empty.');
    if (destructive && !canWrite) {
      throw StateError(
        'This command requires write permission and confirmation.',
      );
    }
    final connection = _connection;
    if (connection == null) {
      throw StateError('No router connection is available.');
    }
    try {
      final result = await connection.execute(router, normalized);
      _audit.add(
        RouterTerminalAuditEntry(
          routerId: router.id,
          command: normalized,
          executedAt: DateTime.now(),
          succeeded: true,
        ),
      );
      return result;
    } catch (error) {
      _audit.add(
        RouterTerminalAuditEntry(
          routerId: router.id,
          command: normalized,
          executedAt: DateTime.now(),
          succeeded: false,
          error: error.toString(),
        ),
      );
      rethrow;
    }
  }

  static bool _isPrivateHost(String host) {
    final value = host.trim();
    return value.startsWith('10.') ||
        value.startsWith('192.168.') ||
        RegExp(r'^172\.(1[6-9]|2\d|3[0-1])\.').hasMatch(value) ||
        value == 'localhost';
  }
}
