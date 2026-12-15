import 'package:flutter_test/flutter_test.dart';
import 'package:wirespot/features/routers/domain/entities/router_entity.dart';
import 'package:wirespot/features/routers/domain/services/router_terminal_service.dart';

void main() {
  final service = RouterTerminalService();

  test('detects private LAN and VPN connection paths', () {
    const lan = RouterEntity(
      id: 'lan',
      name: 'LAN',
      host: '192.168.88.1',
      username: 'admin',
      remoteAccessMode: RouterRemoteAccessMode.localLan,
    );
    const vpn = RouterEntity(
      id: 'vpn',
      name: 'VPN',
      host: '10.77.0.1',
      username: 'admin',
      remoteAccessMode: RouterRemoteAccessMode.wireGuard,
    );
    expect(service.detectPath(lan), RouterConnectionPath.lan);
    expect(service.detectPath(vpn), RouterConnectionPath.vpn);
  });
}
