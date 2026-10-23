import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wirespot/core/storage/router_credentials.dart';
import 'package:wirespot/core/api/routeros_api_response.dart';
import 'package:wirespot/core/api/routeros_models.dart';
import 'package:wirespot/features/cloud/data/cloud_api_client.dart';
import 'package:wirespot/features/cloud/domain/services/cloud_telemetry_service.dart';
import 'package:wirespot/features/hotspot/domain/entities/hotspot_active_session_entity.dart';
import 'package:wirespot/features/hotspot/domain/entities/hotspot_cookie_entity.dart';
import 'package:wirespot/features/hotspot/domain/entities/hotspot_ip_binding_entity.dart';
import 'package:wirespot/features/hotspot/domain/entities/hotspot_ip_binding_input.dart';
import 'package:wirespot/features/hotspot/domain/entities/hotspot_profile_input.dart';
import 'package:wirespot/features/hotspot/domain/entities/hotspot_queue_entity.dart';
import 'package:wirespot/features/hotspot/domain/entities/hotspot_setup_inspection.dart';
import 'package:wirespot/features/hotspot/domain/entities/hotspot_setup_input.dart';
import 'package:wirespot/features/hotspot/domain/entities/hotspot_user_entity.dart';
import 'package:wirespot/features/hotspot/domain/entities/hotspot_user_input.dart';
import 'package:wirespot/features/hotspot/domain/entities/hotspot_user_profile_entity.dart';
import 'package:wirespot/features/hotspot/domain/services/hotspot_service.dart';
import 'package:wirespot/features/routers/domain/entities/router_entity.dart';
import 'package:wirespot/features/routers/domain/entities/router_group_entity.dart';
import 'package:wirespot/features/routers/domain/repositories/router_repository.dart';
import 'package:wirespot/features/routers/domain/services/router_connection_service.dart';

void main() {
  test(
    'CloudTelemetryService collects metrics and posts telemetry frame',
    () async {
      final apiClient = _FakeCloudApiClient();
      final routerRepo = _FakeRouterRepository();
      final hotspotService = _FakeHotspotService();
      final routerConnectionService = _FakeRouterConnectionService();

      final service = CloudTelemetryService(
        apiClient: apiClient,
        routerRepository: routerRepo,
        hotspotService: hotspotService,
        routerConnectionService: routerConnectionService,
      );

      final count = await service.collectAndPostTelemetry();

      expect(count, 1);
      expect(apiClient.postedTelemetry.length, 1);
      expect(apiClient.postedTelemetry.first['routerId'], 'router-1');
      expect(apiClient.postedTelemetry.first['activeHotspotUsersCount'], 1);
    },
  );

  test('publishes measured interface rates after counters advance', () async {
    final apiClient = _FakeCloudApiClient();
    final routerConnectionService = _FakeRouterConnectionService();
    final service = CloudTelemetryService(
      apiClient: apiClient,
      routerRepository: _FakeRouterRepository(),
      hotspotService: _FakeHotspotService(),
      routerConnectionService: routerConnectionService,
    );

    routerConnectionService.snapshot = _snapshot(
      rxByte: 1000000,
      txByte: 2000000,
    );
    await service.collectAndPostTelemetry();
    routerConnectionService.snapshot = _snapshot(
      rxByte: 2000000,
      txByte: 3000000,
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await service.collectAndPostTelemetry();

    expect(apiClient.postedTelemetry, hasLength(2));
    expect(apiClient.postedTelemetry.last['downloadMbps'], greaterThan(0));
    expect(apiClient.postedTelemetry.last['uploadMbps'], greaterThan(0));
  });
}

RouterOsRouterSnapshot _snapshot({required int rxByte, required int txByte}) =>
    RouterOsRouterSnapshot(
      identity: 'Main Router',
      resource: const RouterOsSystemResource(
        uptime: '2d3h4m',
        version: '7.16',
        boardName: 'test',
        cpuLoad: 12,
        freeMemory: 128 * 1024 * 1024,
        totalMemory: 256 * 1024 * 1024,
      ),
      interfaces: [
        RouterOsInterface(
          name: 'ether1',
          type: 'ether',
          running: true,
          disabled: false,
          rxByte: rxByte,
          txByte: txByte,
        ),
      ],
    );

class _FakeRouterConnectionService implements RouterConnectionService {
  RouterOsRouterSnapshot snapshot = const RouterOsRouterSnapshot(
    identity: 'Main Router',
    resource: RouterOsSystemResource(
      uptime: '2d3h4m',
      version: '7.16',
      boardName: 'test',
      cpuLoad: 12,
      freeMemory: 128 * 1024 * 1024,
      totalMemory: 256 * 1024 * 1024,
    ),
    interfaces: [],
  );

  @override
  Future<bool> testConnection(RouterEntity router) async => true;

  @override
  Future<RouterOsApiResponse> execute(
    RouterEntity router,
    String command, {
    Map<String, String> attributes = const {},
    List<String> queries = const [],
  }) async => const RouterOsApiResponse(records: []);

  @override
  Future<RouterOsRouterSnapshot> getSnapshot(RouterEntity router) async =>
      snapshot;

  @override
  Stream<Map<String, String>> stream(
    RouterEntity router,
    String command, {
    Map<String, String> attributes = const {},
    List<String> queries = const [],
  }) async* {}
}

class _FakeCloudApiClient implements CloudApiClient {
  @override
  Future<bool> uploadCloudBackup(Map<String, Object?> payloadJson) async =>
      true;
  @override
  Future<Map<String, dynamic>?> fetchLatestCloudBackup() async => null;
  final postedTelemetry = <Map<String, Object?>>[];

  @override
  Future<List<Map<String, dynamic>>> fetchPendingCommands() async => [];

  @override
  Future<bool> acknowledgeCommand({
    required String commandId,
    required String status,
    Map<String, Object?>? resultPayload,
    String? errorMessage,
  }) async => true;

  @override
  Future<bool> postTelemetry(Map<String, Object?> telemetryData) async {
    postedTelemetry.add(telemetryData);
    return true;
  }

  @override
  Future<bool> testConnection() async => true;

  @override
  Future<Map<String, dynamic>> pairDevice(
    String pairingKey, {
    String? organizationId,
  }) async => {'status': 'success', 'accessToken': 'token_pair_123'};

  @override
  Future<Map<String, dynamic>> createPairingCode() async => {
    'status': 'success',
    'pairingCode': 'WS-TEST-CODE',
  };

  @override
  Future<Map<String, dynamic>> login(String email, String password) async => {
    'status': 'success',
    'accessToken': 'token_login_123',
  };

  @override
  Future<Map<String, dynamic>> register({
    required String email,
    required String password,
    required String organizationName,
  }) async => {'status': 'success', 'accessToken': 'token_reg_123'};

  @override
  Future<Response<Map<String, dynamic>>> getJson(String path) async {
    return Response<Map<String, dynamic>>(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
      data: {'status': 'ok'},
    );
  }

  @override
  Future<Response<Map<String, dynamic>>> postJson(
    String path, {
    Map<String, Object?> data = const {},
    String? idempotencyKey,
  }) async {
    return Response<Map<String, dynamic>>(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
      data: {'status': 'ok'},
    );
  }
}

class _FakeRouterRepository implements RouterRepository {
  @override
  Stream<List<RouterEntity>> watchRouters() => Stream.value(const [
    RouterEntity(
      id: 'router-1',
      name: 'Main Router',
      host: '192.168.88.1',
      username: 'admin',
    ),
  ]);

  @override
  Future<List<RouterEntity>> getRouters() async => [
    const RouterEntity(
      id: 'router-1',
      name: 'Main Router',
      host: '192.168.88.1',
      username: 'admin',
    ),
  ];

  @override
  Future<RouterEntity?> getRouter(String id) async => const RouterEntity(
    id: 'router-1',
    name: 'Main Router',
    host: '192.168.88.1',
    username: 'admin',
  );

  @override
  Future<void> deleteRouter(String id) async {}

  @override
  Future<List<RouterGroupEntity>> getGroups() async => const [];

  @override
  Future<void> saveGroup(RouterGroupEntity group) async {}

  @override
  Future<void> saveRouter(
    RouterEntity router, {
    RouterCredentials? credentials,
  }) async {}
}

class _FakeHotspotService implements HotspotService {
  @override
  Future<List<HotspotActiveSessionEntity>> getActiveSessions(
    RouterEntity router,
  ) async => [
    const HotspotActiveSessionEntity(
      id: 'sess-1',
      user: 'user1',
      address: '192.168.88.10',
      macAddress: 'AA:BB:CC:DD:EE:FF',
      uptime: '10m',
      bytesIn: 1000,
      bytesOut: 500,
    ),
  ];

  @override
  Future<void> disconnectSession(RouterEntity router, String sessionId) async {}

  @override
  Future<void> createIpBinding(
    RouterEntity router,
    HotspotIpBindingInput input,
  ) async {}

  @override
  Future<void> createProfile(
    RouterEntity router,
    HotspotProfileInput input,
  ) async {}

  @override
  Future<void> createUser(RouterEntity router, HotspotUserInput input) async {}

  @override
  Future<void> deleteCookie(RouterEntity router, String cookieId) async {}

  @override
  Future<void> deleteIpBinding(RouterEntity router, String bindingId) async {}

  @override
  Future<void> deleteProfile(RouterEntity router, String profileId) async {}

  @override
  Future<void> deleteUser(RouterEntity router, String userId) async {}

  @override
  Future<List<HotspotCookieEntity>> getCookies(RouterEntity router) async =>
      const [];

  @override
  Future<List<HotspotIpBindingEntity>> getIpBindings(
    RouterEntity router,
  ) async => const [];

  @override
  Future<List<HotspotUserProfileEntity>> getProfiles(
    RouterEntity router,
  ) async => const [];

  @override
  Future<List<HotspotQueueEntity>> getQueues(RouterEntity router) async =>
      const [];

  @override
  Future<List<HotspotUserEntity>> getUsers(RouterEntity router) async =>
      const [];

  @override
  Future<HotspotSetupInspection> inspectSetup(
    RouterEntity router,
    HotspotSetupInput input,
  ) async =>
      const HotspotSetupInspection(serverExists: true, profileExists: true);

  @override
  Future<void> resetUserCounters(RouterEntity router, String userId) async {}

  @override
  Future<void> setupHotspot(
    RouterEntity router,
    HotspotSetupInput input,
  ) async {}

  @override
  Future<void> updateIpBinding(
    RouterEntity router,
    String bindingId,
    HotspotIpBindingInput input,
  ) async {}

  @override
  Future<void> updateProfile(
    RouterEntity router,
    String profileId,
    HotspotProfileInput input,
  ) async {}

  @override
  Future<void> updateUser(
    RouterEntity router,
    String userId,
    HotspotUserInput input,
  ) async {}
}
