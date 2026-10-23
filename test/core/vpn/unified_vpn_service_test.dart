import 'package:flutter_test/flutter_test.dart';
import 'package:wirespot/core/storage/secure_storage_service.dart';
import 'package:wirespot/core/vpn/unified_vpn_profile.dart';
import 'package:wirespot/core/vpn/unified_vpn_service.dart';
import 'package:wirespot/core/vpn/vpn_statistics.dart';
import 'package:wirespot/core/vpn/vpn_status.dart';
import 'package:wirespot/core/vpn/vpn_protocol.dart';
import 'package:wirespot/core/vpn/wireguard_config.dart';
import 'package:wirespot/core/vpn/wireguard_tunnel.dart';
import 'package:wirespot/core/vpn/wireguard_vpn_service.dart';

class _FakeStorage implements SecureStorageService {
  final values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<Map<String, String>> readAll() async => Map.unmodifiable(values);

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}

class _FakeWireGuard implements WireGuardVpnService {
  final tunnels = <WireGuardTunnel>[];

  @override
  Future<void> importConfig(WireGuardConfig config) async {
    tunnels.removeWhere((tunnel) => tunnel.name == config.name);
    tunnels.add(WireGuardTunnel(name: config.name, config: config.rawConfig));
  }

  @override
  Future<void> importConfigFromQrText({
    required String name,
    required String qrText,
  }) => Future.value();

  @override
  Future<void> importConfigString(String rawConfig) => Future.value();

  @override
  Future<void> connect(String tunnelName) => Future.value();

  @override
  Future<void> disconnect() => Future.value();

  @override
  Future<void> requestPermission() => Future.value();

  @override
  Future<VpnStatus> currentStatus() async =>
      const VpnStatus(state: VpnConnectionState.disconnected);

  @override
  Future<VpnStatistics> statistics() async =>
      const VpnStatistics(rxBytes: 0, txBytes: 0);

  @override
  Future<List<String>> logs() async => const [];

  @override
  Future<List<WireGuardTunnel>> getSavedTunnels() async => tunnels;

  @override
  Stream<VpnStatus> watchStatus() => const Stream.empty();
}

void main() {
  test('stores and lists more than two VPN profiles', () async {
    final storage = _FakeStorage();
    final wireGuard = _FakeWireGuard();
    final service = PlatformUnifiedVpnService(
      wireGuardService: wireGuard,
      secureStorage: storage,
    );

    for (final name in ['office', 'warehouse', 'backhaul', 'backup']) {
      await service.importProfile(
        UnifiedVpnProfile(
          id: name,
          name: name,
          protocol: VpnProtocol.openVpn,
          rawConfig: 'client\nremote $name.example.test 1194',
        ),
      );
    }

    final profiles = await service.getSavedProfiles();

    expect(
      profiles.map((profile) => profile.id),
      containsAll(<String>['office', 'warehouse', 'backhaul', 'backup']),
    );
    expect(profiles, hasLength(4));
  });

  test('fails closed when an unsupported profile is selected', () async {
    final service = PlatformUnifiedVpnService(
      wireGuardService: _FakeWireGuard(),
      secureStorage: _FakeStorage(),
    );

    await service.importProfile(
      const UnifiedVpnProfile(
        id: 'office-openvpn',
        name: 'Office OpenVPN',
        protocol: VpnProtocol.openVpn,
        rawConfig: 'client\nremote office.example.test 1194',
      ),
    );

    expect(
      () => service.connect('office-openvpn'),
      throwsA(isA<UnsupportedError>()),
    );
  });

  test('renames a saved profile without losing its configuration', () async {
    final storage = _FakeStorage();
    final service = PlatformUnifiedVpnService(
      wireGuardService: _FakeWireGuard(),
      secureStorage: storage,
    );
    await service.importProfile(
      const UnifiedVpnProfile(
        id: 'home',
        name: 'home',
        protocol: VpnProtocol.openVpn,
        rawConfig: 'client\nremote home.example.test 1194',
      ),
    );

    await service.renameProfile(profileId: 'home', newName: 'Home router');

    final profiles = await service.getSavedProfiles();
    expect(profiles.single.name, 'Home router');
    expect(profiles.single.rawConfig, contains('home.example.test'));
    expect(storage.values.keys, contains('unified_vpn_profile_Home router'));
    expect(storage.values.keys, isNot(contains('unified_vpn_profile_home')));
  });

  test('deletes only the selected saved profile', () async {
    final storage = _FakeStorage();
    final service = PlatformUnifiedVpnService(
      wireGuardService: _FakeWireGuard(),
      secureStorage: storage,
    );
    for (final name in ['home', 'office']) {
      await service.importProfile(
        UnifiedVpnProfile(
          id: name,
          name: name,
          protocol: VpnProtocol.openVpn,
          rawConfig: 'client\nremote $name.example.test 1194',
        ),
      );
    }

    await service.deleteProfile('home');

    final profiles = await service.getSavedProfiles();
    expect(profiles.map((profile) => profile.name), ['office']);
  });
}
