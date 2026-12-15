class MikroTikScriptGeneratorService {
  const MikroTikScriptGeneratorService();

  /// Builds the ordered first-boot plan shown in the setup wizard. The
  /// commands are deliberately idempotent: rerunning the plan updates the
  /// WireSpot account and only creates hotspot objects that are missing.
  MikroTikProvisioningPlan generateProvisioningPlan({
    required String username,
    required String password,
    String lanInterface = 'bridge',
    String hotspotPorts = '',
    String hotspotAddress = '10.10.0.1/24',
    String poolRange = '10.10.0.10-10.10.0.254',
    String dnsName = 'wifi.wirespot.local',
    int apiPort = 8728,
    bool enableSsl = true,
    bool isRouterOsV7 = true,
    String vpnName = 'wirespot-wg',
    String vpnAddress = '10.77.0.2/24',
    String vpnPeerPublicKey = '',
    String vpnEndpoint = '',
    String wanInterface = 'ether1',
    String secondWanInterface = '',
  }) {
    _validate(username, password, apiPort);
    final interfaceName = lanInterface.trim();
    final selectedPorts = hotspotPorts
        .split(',')
        .map((port) => port.trim())
        .where((port) => port.isNotEmpty)
        .toSet()
        .toList(growable: false);
    final address = hotspotAddress.trim();
    final range = poolRange.trim();
    final portalDns = dnsName.trim();
    if (interfaceName.isEmpty || address.isEmpty || range.isEmpty) {
      throw ArgumentError(
        'LAN interface, hotspot address, and pool range are required.',
      );
    }
    if (portalDns.isEmpty || portalDns.contains(RegExp(r'[\r\n\s]'))) {
      throw ArgumentError.value(
        dnsName,
        'dnsName',
        'must be a valid single-line hostname',
      );
    }
    final gateway = _gatewayFromCidr(address);
    final network = _networkFromCidr(address);
    final safeUser = _quote(username);
    final safePassword = _quote(password);
    final safeInterface = _quote(interfaceName);
    final bridgeCommands = selectedPorts.isEmpty
        ? ''
        : ':if ([:len [/interface bridge find name=$safeInterface]] = 0) do={ /interface bridge add name=$safeInterface protocol-mode=rstp }\n${selectedPorts.map((port) => '/interface bridge port add bridge=$safeInterface interface="${_quote(port)}"').join('\n')}\n';
    final safeAddress = _quote(address);
    final safeRange = _quote(range);
    final safeDns = _quote(portalDns);
    final safeGateway = _quote(gateway);
    final safeNetwork = _quote(network);
    final safeVpnName = _quote(
      vpnName.trim().isEmpty ? 'wirespot-wg' : vpnName.trim(),
    );
    final safeVpnAddress = _quote(
      vpnAddress.trim().isEmpty ? '10.77.0.2/24' : vpnAddress.trim(),
    );
    final safeVpnPeer = _quote(vpnPeerPublicKey.trim());
    final safeVpnEndpoint = _quote(vpnEndpoint.trim());
    final safeWan = _quote(
      wanInterface.trim().isEmpty ? 'ether1' : wanInterface.trim(),
    );
    final safeSecondWan = _quote(secondWanInterface.trim());
    final apiSsl = enableSsl
        ? '/ip service set api-ssl disabled=no port=${apiPort + 1}'
        : '# API-SSL left disabled; use WireGuard or a trusted LAN.';
    final rest = isRouterOsV7
        ? '/ip service set rest disabled=no port=8080 comment="WireSpot RouterOS v7 REST API"'
        : '# RouterOS v6 detected: REST API is not enabled.';
    return MikroTikProvisioningPlan(
      steps: [
        MikroTikProvisioningStep(
          title: 'Create the WireSpot API account',
          description:
              'Creates the least-privilege management group and updates the account password.',
          command:
              ':if ([:len [/user group find name="wirespot"]] = 0) do={ /user group add name=wirespot policy=api,read,write,test comment="WireSpot Managed Access" }\n:if ([:len [/user find name="$safeUser"]] = 0) do={ /user add name="$safeUser" group=wirespot password="$safePassword" comment="WireSpot API User" } else={ /user set [find name="$safeUser"] group=wirespot password="$safePassword" }',
        ),
        MikroTikProvisioningStep(
          title: 'Enable the management API',
          description:
              'Enables RouterOS API and optionally API-SSL for the port entered in WireSpot.',
          command:
              '/ip service set api disabled=no port=$apiPort\n$apiSsl\n$rest',
        ),
        MikroTikProvisioningStep(
          title: 'Prepare the hotspot network',
          description:
              'Adds the LAN address, DHCP pool, and DHCP server only when they are not already present.',
          command:
              '$bridgeCommands:if ([:len [/ip address find address="$safeAddress" interface="$safeInterface"]] = 0) do={ /ip address add address=$safeAddress interface="$safeInterface" comment="WireSpot hotspot gateway" }\n:if ([:len [/ip pool find name="wirespot-pool"]] = 0) do={ /ip pool add name="wirespot-pool" ranges=$safeRange }\n:if ([:len [/ip dhcp-server network find address="$safeNetwork"]] = 0) do={ /ip dhcp-server network add address=$safeNetwork gateway=$safeGateway dns-server=$safeGateway comment="WireSpot hotspot network" }\n:if ([:len [/ip dhcp-server find name="wirespot-dhcp"]] = 0) do={ /ip dhcp-server add name="wirespot-dhcp" interface="$safeInterface" address-pool="wirespot-pool" disabled=no comment="WireSpot DHCP" }',
        ),
        MikroTikProvisioningStep(
          title: 'Create the captive portal service',
          description:
              'Creates a RouterOS hotspot profile and service using the selected LAN interface.',
          command:
              ':if ([:len [/ip hotspot profile find name="wirespot-profile"]] = 0) do={ /ip hotspot profile add name="wirespot-profile" hotspot-address=$safeGateway dns-name=$safeDns html-directory=hotspot }\n:if ([:len [/ip hotspot find name="wirespot-hotspot"]] = 0) do={ /ip hotspot add name="wirespot-hotspot" interface="$safeInterface" address-pool="wirespot-pool" profile="wirespot-profile" disabled=no }\n:if ([:len [/ip hotspot user profile find name="wirespot-default"]] = 0) do={ /ip hotspot user profile add name="wirespot-default" shared-users=1 }',
        ),
        MikroTikProvisioningStep(
          title: 'Apply safe firewall and internet NAT',
          description:
              'Adds a default-deny input policy for the WAN and a masquerade rule so hotspot clients can reach the internet.',
          command:
              ':if ([:len [/ip firewall filter find comment="WireSpot: allow established"]] = 0) do={ /ip firewall filter add chain=input action=accept connection-state=established,related comment="WireSpot: allow established" }\n:if ([:len [/ip firewall filter find comment="WireSpot: drop WAN input"]] = 0) do={ /ip firewall filter add chain=input action=drop in-interface="$safeWan" comment="WireSpot: drop WAN input" }\n:if ([:len [/ip firewall nat find comment="WireSpot: masquerade"]] = 0) do={ /ip firewall nat add chain=srcnat out-interface="$safeWan" action=masquerade comment="WireSpot: masquerade" }',
        ),
        if (secondWanInterface.trim().isNotEmpty)
          MikroTikProvisioningStep(
            title: 'Configure two-WAN load balancing',
            description:
                'Adds a reviewable PCC policy for two internet links. Confirm gateway health checks and provider policy before enabling it.',
            command:
                ':if ([:len [/ip firewall mangle find comment="WireSpot: PCC WAN1"]] = 0) do={ /ip firewall mangle add chain=prerouting in-interface="$safeInterface" connection-mark=no-mark per-connection-classifier=both-addresses-and-ports:2/0 action=mark-connection new-connection-mark=wire-wan1 passthrough=yes comment="WireSpot: PCC WAN1" }\n:if ([:len [/ip firewall mangle find comment="WireSpot: PCC WAN2"]] = 0) do={ /ip firewall mangle add chain=prerouting in-interface="$safeInterface" connection-mark=no-mark per-connection-classifier=both-addresses-and-ports:2/1 action=mark-connection new-connection-mark=wire-wan2 passthrough=yes comment="WireSpot: PCC WAN2" }\n# Add provider-specific marked routes for $safeWan and $safeSecondWan after confirming gateway addresses.',
          ),
        MikroTikProvisioningStep(
          title: 'Set up secure remote access (WireGuard)',
          description:
              'Creates the router-side WireGuard interface so WireSpot can work remotely. The peer key and endpoint remain explicit inputs.',
          command: safeVpnPeer.isEmpty
              ? '# Add the WireSpot server public key and endpoint, then run: /interface wireguard add name="$safeVpnName" listen-port=51820; /ip address add address="$safeVpnAddress" interface="$safeVpnName"; # add the peer with the server public key and endpoint'
              : '/interface wireguard add name="$safeVpnName" listen-port=51820\n/ip address add address="$safeVpnAddress" interface="$safeVpnName"\n/interface wireguard peers add interface="$safeVpnName" public-key="$safeVpnPeer" endpoint-address="$safeVpnEndpoint" endpoint-port=51820 allowed-address=0.0.0.0/0 persistent-keepalive=25',
        ),
        const MikroTikProvisioningStep(
          title: 'Verify before connecting WireSpot',
          description:
              'Confirm the API service is reachable from the phone or the selected VPN path, then test the router connection.',
          command:
              '/ip service print where name~"api"\n/ip hotspot print\n/ip dhcp-server print',
        ),
      ],
    );
  }

  /// Generates clean MikroTik RouterOS terminal commands to auto-configure WireSpot API access.
  String generateSetupScript({
    required String username,
    required String password,
    int apiPort = 8728,
    bool enableSsl = false,
    bool isRouterOsV7 = true,
  }) {
    _validate(username, password, apiPort);
    final safeUsername = _quote(username);
    final safePassword = _quote(password);
    final buffer = StringBuffer()
      ..writeln(
        '# --- WireSpot Auto-Provisioning Script for MikroTik RouterOS ---',
      )
      ..writeln(
        '/user group add name=wirespot policy=api,read,write,test comment="WireSpot Managed Access"',
      )
      ..writeln(
        '/user add name="$safeUsername" group=wirespot password="$safePassword" comment="WireSpot API User"',
      )
      ..writeln('/ip service set api disabled=no port=$apiPort');

    if (enableSsl) {
      buffer.writeln('/ip service set api-ssl disabled=no port=${apiPort + 1}');
    }

    if (isRouterOsV7) {
      buffer.writeln(
        '/ip service set rest disabled=no port=8080 comment="WireSpot RouterOS v7 REST API"',
      );
    }

    buffer.writeln(
      '/ip hotspot user profile add name="wirespot-default" shared-users=1',
    );
    return buffer.toString();
  }

  /// Generates a single compact copy-paste command for MikroTik Terminal.
  String generateOneLiner({
    required String username,
    required String password,
    int apiPort = 8728,
    bool isRouterOsV7 = true,
  }) {
    _validate(username, password, apiPort);
    final safeUsername = _quote(username);
    final safePassword = _quote(password);
    final restCmd = isRouterOsV7
        ? '; /ip service set rest disabled=no port=8080'
        : '';
    return '/user group add name=wirespot policy=api,read,write,test; '
        '/user add name="$safeUsername" group=wirespot password="$safePassword"; '
        '/ip service set api disabled=no port=$apiPort$restCmd; '
        '/ip hotspot user profile add name="wirespot-default" shared-users=1';
  }

  static void _validate(String username, String password, int apiPort) {
    if (username.trim().isEmpty || username.contains(RegExp(r'[\r\n]'))) {
      throw ArgumentError.value(
        username,
        'username',
        'must be a non-empty single line',
      );
    }
    if (password.isEmpty || password.contains(RegExp(r'[\r\n]'))) {
      throw ArgumentError.value(
        password,
        'password',
        'must be a non-empty single line',
      );
    }
    if (apiPort < 1 || apiPort > 65535) {
      throw ArgumentError.value(
        apiPort,
        'apiPort',
        'must be between 1 and 65535',
      );
    }
  }

  static String _quote(String value) => value
      .replaceAll('\\', '\\\\')
      .replaceAll('"', '\\"')
      .replaceAll(r'$', r'\$');

  static String _gatewayFromCidr(String cidr) {
    final host = cidr.split('/').first.trim();
    final parts = host.split('.');
    if (parts.length != 4 || parts.any((part) => int.tryParse(part) == null)) {
      throw ArgumentError.value(
        cidr,
        'hotspotAddress',
        'must be an IPv4 CIDR such as 10.10.0.1/24',
      );
    }
    return host;
  }

  static String _networkFromCidr(String cidr) {
    final gateway = _gatewayFromCidr(cidr).split('.').map(int.parse).toList();
    final cidrParts = cidr.split('/');
    final prefix = cidrParts.length == 2 ? int.tryParse(cidrParts[1]) : null;
    if (prefix == null || prefix < 1 || prefix > 30) {
      throw ArgumentError.value(
        cidr,
        'hotspotAddress',
        'must use an IPv4 prefix from /1 to /30',
      );
    }
    final mask = prefix == 32
        ? 0xffffffff
        : (0xffffffff << (32 - prefix)) & 0xffffffff;
    final value =
        (gateway[0] << 24) |
        (gateway[1] << 16) |
        (gateway[2] << 8) |
        gateway[3];
    final network = value & mask;
    return '${(network >> 24) & 255}.${(network >> 16) & 255}.${(network >> 8) & 255}.${network & 255}/$prefix';
  }
}

class MikroTikProvisioningPlan {
  const MikroTikProvisioningPlan({required this.steps});

  final List<MikroTikProvisioningStep> steps;

  String get script => steps
      .asMap()
      .entries
      .map(
        (entry) =>
            '# STEP ${entry.key + 1}: ${entry.value.title}\n${entry.value.command}',
      )
      .join('\n\n');
}

class MikroTikProvisioningStep {
  const MikroTikProvisioningStep({
    required this.title,
    required this.description,
    required this.command,
  });

  final String title;
  final String description;
  final String command;
}
