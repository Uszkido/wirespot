import 'package:flutter/foundation.dart';
import 'package:wirespot/core/api/routeros_models.dart';
import 'package:wirespot/core/branding/app_branding.dart';
import 'package:wirespot/core/licensing/entitlement_service.dart';
import 'package:wirespot/features/hotspot/domain/services/hotspot_service.dart';
import 'package:wirespot/features/routers/domain/services/router_connection_service.dart';
import 'package:wirespot/features/routers/domain/repositories/router_repository.dart';
import '../../data/cloud_api_client.dart';
import '../entities/cloud_telemetry_frame.dart';

class CloudTelemetryService {
  CloudTelemetryService({
    required CloudApiClient apiClient,
    required RouterRepository routerRepository,
    required HotspotService hotspotService,
    RouterConnectionService? routerConnectionService,
    EntitlementService? entitlementService,
  }) : _apiClient = apiClient,
       _routerRepository = routerRepository,
       _hotspotService = hotspotService,
       _routerConnectionService = routerConnectionService,
       _entitlementService = entitlementService;

  final CloudApiClient _apiClient;
  final RouterRepository _routerRepository;
  final HotspotService _hotspotService;
  final RouterConnectionService? _routerConnectionService;
  final EntitlementService? _entitlementService;
  final _lastTraffic = <String, _TrafficSample>{};

  Future<int> collectAndPostTelemetry() async {
    var postedCount = 0;
    try {
      await _postPresence();
      final routers = await _routerRepository.getRouters();
      if (_routerConnectionService == null) return 0;
      for (final router in routers) {
        try {
          final snapshot = await _routerConnectionService.getSnapshot(router);
          final activeSessions = await _hotspotService.getActiveSessions(
            router,
          );
          final now = DateTime.now();
          final traffic = _trafficRate(router.id, snapshot, now);
          final frame = CloudTelemetryFrame(
            routerId: router.id,
            cpuLoad: snapshot.resource.cpuLoad.toDouble(),
            freeMemoryMb: _bytesToMb(snapshot.resource.freeMemory),
            totalMemoryMb: _bytesToMb(snapshot.resource.totalMemory),
            uptimeSeconds: _parseUptime(snapshot.resource.uptime),
            activeHotspotUsersCount: activeSessions.length,
            timestamp: now,
            downloadMbps: traffic.downloadMbps,
            uploadMbps: traffic.uploadMbps,
          );

          final success = await _apiClient.postTelemetry(frame.toJson());
          if (success) postedCount++;
        } on Object {
          // Do not publish invented values when a router is unreachable.
        }
      }
    } catch (_) {
      // Ignore network errors when offline
    }
    return postedCount;
  }

  Future<void> _postPresence() async {
    final entitlementService = _entitlementService;
    if (entitlementService == null) return;
    try {
      final entitlement = await entitlementService.load();
      await _apiClient.postJson(
        'clients',
        data: {
          'clientId': entitlement.deviceId,
          'platform': defaultTargetPlatform.name,
          'appVersion': AppBranding.version,
        },
      );
    } on Object {
      // Presence must never prevent router telemetry or local sync.
    }
  }

  _TrafficRate _trafficRate(
    String routerId,
    RouterOsRouterSnapshot snapshot,
    DateTime now,
  ) {
    var rxBytes = 0;
    var txBytes = 0;
    for (final networkInterface in snapshot.interfaces) {
      rxBytes += networkInterface.rxByte ?? 0;
      txBytes += networkInterface.txByte ?? 0;
    }
    final previous = _lastTraffic[routerId];
    _lastTraffic[routerId] = _TrafficSample(
      rxBytes: rxBytes,
      txBytes: txBytes,
      timestamp: now,
    );
    if (previous == null) return const _TrafficRate.zero();
    final seconds = now.difference(previous.timestamp).inMilliseconds / 1000;
    if (seconds <= 0) return const _TrafficRate.zero();
    final rxDelta = rxBytes - previous.rxBytes;
    final txDelta = txBytes - previous.txBytes;
    return _TrafficRate(
      downloadMbps: rxDelta <= 0 ? 0 : rxDelta * 8 / seconds / 1000000,
      uploadMbps: txDelta <= 0 ? 0 : txDelta * 8 / seconds / 1000000,
    );
  }

  static double _bytesToMb(int bytes) => bytes <= 0 ? 0 : bytes / (1024 * 1024);

  static int _parseUptime(String value) {
    final pattern = RegExp(
      r'(?:(\d+)w)?(?:(\d+)d)?(?:(\d+)h)?(?:(\d+)m)?(?:(\d+)s)?',
    );
    final match = pattern.firstMatch(value.toLowerCase());
    if (match == null) return 0;
    int part(int index) => int.tryParse(match.group(index) ?? '') ?? 0;
    return part(1) * 604800 +
        part(2) * 86400 +
        part(3) * 3600 +
        part(4) * 60 +
        part(5);
  }
}

class _TrafficSample {
  const _TrafficSample({
    required this.rxBytes,
    required this.txBytes,
    required this.timestamp,
  });

  final int rxBytes;
  final int txBytes;
  final DateTime timestamp;
}

class _TrafficRate {
  const _TrafficRate({required this.downloadMbps, required this.uploadMbps});
  const _TrafficRate.zero() : downloadMbps = 0, uploadMbps = 0;

  final double downloadMbps;
  final double uploadMbps;
}
