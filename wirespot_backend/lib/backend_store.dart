import 'dart:convert';
import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'firestore_snapshot_adapter.dart';

/// Organization-scoped state with an atomic JSON snapshot for restart-safe
/// single-instance deployments. Configure WIRESPOT_STORE_PATH to a persistent
/// volume in production; use Firestore before running multiple instances.
class BackendStore {
  BackendStore._();
  static final _vouchers = <String, List<Map<String, dynamic>>>{};
  static final _routers = <String, List<Map<String, dynamic>>>{};
  static final _backups = <String, Map<String, dynamic>>{};
  static final _backupTimes = <String, DateTime>{};
  static final _telemetryEvents = <String, int>{};
  static final _telemetryFrames = <String, List<Map<String, dynamic>>>{};
  static final _entitlements = <String, Map<String, dynamic>>{};
  static final _commands = <String, List<Map<String, dynamic>>>{};
  static final _pairingCodes = <String, Map<String, dynamic>>{};
  static final _enrollmentTokens = <String, Map<String, dynamic>>{};
  static final _accounts = <String, Map<String, dynamic>>{};
  static final _sessions = <String, Map<String, dynamic>>{};
  static final _platformSessions = <String, DateTime>{};
  static final _appClients = <String, List<Map<String, dynamic>>>{};
  static final _path =
      Platform.environment['WIRESPOT_STORE_PATH'] ?? '.wirespot/store.json';
  static bool _loaded = false;
  static Future<void>? _remoteInitialization;
  static FirestoreSnapshotAdapter? _firestore;
  static Future<void> _remoteWrite = Future<void>.value();

  /// Hydrates the local snapshot from Firestore before the first request when
  /// explicitly enabled. JSON remains the fallback for local development.
  static Future<void> initialize() {
    return _remoteInitialization ??= _initializeRemote();
  }

  static bool get firestoreEnabled =>
      Platform.environment['WIRESPOT_FIRESTORE_ENABLED'] == 'true';

  static String get persistenceLabel => firestoreEnabled
      ? 'firestore (startup hydration + write-through)'
      : (Platform.environment['WIRESPOT_STORE_PATH'] == null
          ? 'file-snapshot (default path)'
          : 'file-snapshot (configured path)');

  static Future<void> _initializeRemote() async {
    _ensureLoaded();
    if (Platform.environment['WIRESPOT_FIRESTORE_ENABLED'] != 'true') return;
    final projectId = Platform.environment['FIREBASE_PROJECT_ID']?.trim() ?? '';
    final credentials =
        Platform.environment['FIREBASE_SERVICE_ACCOUNT_JSON'] ?? '';
    if (projectId.isEmpty || credentials.trim().isEmpty) {
      throw StateError(
          'Firestore is enabled but Firebase credentials are missing.');
    }
    final adapter = FirestoreSnapshotAdapter(
      projectId: projectId,
      serviceAccountJson: credentials,
    );
    final remote = await adapter.load();
    if (remote != null) {
      _applySnapshot(remote);
      persist();
    }
    _firestore = adapter;
  }

  /// Clears the in-memory and snapshot state for deterministic unit tests.
  ///
  /// Production code should never call this: [persist] is intentionally
  /// restart-safe and the configured snapshot is part of the backend state.
  static void resetForTesting() {
    _vouchers.clear();
    _routers.clear();
    _backups.clear();
    _backupTimes.clear();
    _telemetryEvents.clear();
    _telemetryFrames.clear();
    _entitlements.clear();
    _commands.clear();
    _pairingCodes.clear();
    _enrollmentTokens.clear();
    _accounts.clear();
    _sessions.clear();
    _platformSessions.clear();
    _appClients.clear();
    _loaded = false;
    final file = File(_path);
    if (file.existsSync()) file.deleteSync();
    final temp = File('$_path.tmp');
    if (temp.existsSync()) temp.deleteSync();
  }

  static void _ensureLoaded() {
    if (_loaded) return;
    _loaded = true;
    final file = File(_path);
    if (!file.existsSync()) return;
    try {
      final root = jsonDecode(file.readAsStringSync());
      if (root is! Map) return;
      _applySnapshot(Map<String, dynamic>.from(root));
    } on Object {
      // Ignore a corrupt snapshot and allow the service to start cleanly.
    }
  }

  static void _applySnapshot(Map<String, dynamic> root) {
    _readLists(root['vouchers'], _vouchers);
    _readLists(root['routers'], _routers);
    _readLists(root['commands'], _commands);
    _readMaps(root['backups'], _backups);
    _readMaps(root['entitlements'], _entitlements);
    _readMaps(root['accounts'], _accounts);
    _readMaps(root['sessions'], _sessions);
    if (root['platformSessions'] is Map) {
      for (final entry in (root['platformSessions'] as Map).entries) {
        final expiry = DateTime.tryParse(entry.value.toString());
        if (expiry != null) _platformSessions[entry.key.toString()] = expiry;
      }
    }
    _readLists(root['appClients'], _appClients);
    _readMaps(root['pairingCodes'], _pairingCodes);
    _readMaps(root['enrollmentTokens'], _enrollmentTokens);
    _readLists(root['telemetryFrames'], _telemetryFrames);
    if (root['backupTimes'] is Map) {
      for (final e in (root['backupTimes'] as Map).entries) {
        final value = DateTime.tryParse(e.value.toString());
        if (value != null) _backupTimes[e.key.toString()] = value;
      }
    }
    if (root['telemetryEvents'] is Map) {
      for (final e in (root['telemetryEvents'] as Map).entries) {
        _telemetryEvents[e.key.toString()] = e.value is num
            ? (e.value as num).toInt()
            : int.tryParse(e.value.toString()) ?? 0;
      }
    }
  }

  static void _readLists(
      Object? value, Map<String, List<Map<String, dynamic>>> target) {
    if (value is! Map) return;
    for (final e in value.entries) {
      if (e.value is List) {
        target[e.key.toString()] = (e.value as List)
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
      }
    }
  }

  static void _readMaps(
      Object? value, Map<String, Map<String, dynamic>> target) {
    if (value is! Map) return;
    for (final e in value.entries) {
      if (e.value is Map)
        target[e.key.toString()] = Map<String, dynamic>.from(e.value as Map);
    }
  }

  static List<Map<String, dynamic>> vouchersFor(String orgId) {
    _ensureLoaded();
    return _vouchers.putIfAbsent(orgId, () => <Map<String, dynamic>>[]);
  }

  static List<Map<String, dynamic>> routersFor(String orgId) {
    _ensureLoaded();
    return _routers.putIfAbsent(orgId, () => <Map<String, dynamic>>[]);
  }

  /// Merge router inventory from a device without deleting routers that were
  /// created by another device in the same workspace. A full replacement is
  /// available to explicit administrative restore flows.
  static int mergeRouters(
    String orgId,
    Iterable<Map<String, dynamic>> incoming, {
    bool replace = false,
  }) {
    final stored = routersFor(orgId);
    if (replace) stored.clear();
    var merged = 0;
    for (final router in incoming) {
      final key = _routerKey(router);
      if (key == null) continue;
      final index = stored.indexWhere((item) => _routerKey(item) == key);
      if (index >= 0) {
        stored[index] = router;
      } else {
        stored.add(router);
      }
      merged++;
    }
    persist();
    return merged;
  }

  static String? _routerKey(Map<String, dynamic> router) {
    final value =
        router['id'] ?? router['routerId'] ?? router['ip'] ?? router['host'];
    if (value is! String || value.trim().isEmpty) return null;
    return value.trim().toLowerCase();
  }

  static Map<String, dynamic>? latestBackupFor(String orgId) {
    _ensureLoaded();
    return _backups[orgId];
  }

  static DateTime? latestBackupAtFor(String orgId) {
    _ensureLoaded();
    return _backupTimes[orgId];
  }

  static void saveBackup(String orgId, Map<String, dynamic> backup) {
    _ensureLoaded();
    _backups[orgId] = backup;
    _backupTimes[orgId] = DateTime.now().toUtc();
    persist();
  }

  static Map<String, dynamic>? accountFor(String email) {
    _ensureLoaded();
    return _accounts[email.trim().toLowerCase()];
  }

  static void saveAccount(String email, Map<String, dynamic> account) {
    _ensureLoaded();
    _accounts[email.trim().toLowerCase()] = Map<String, dynamic>.from(account);
    persist();
  }

  static Map<String, String> passwordRecord(String password) {
    final random = Random.secure();
    final salt =
        base64Url.encode(List<int>.generate(16, (_) => random.nextInt(256)));
    return {
      'passwordSalt': salt,
      'passwordHash': _passwordDigest(password, salt),
    };
  }

  static bool verifyPassword(
    Map<String, dynamic> account,
    String password,
  ) {
    final salt = account['passwordSalt']?.toString();
    final expected = account['passwordHash']?.toString();
    if (salt == null || expected == null || salt.isEmpty || expected.isEmpty) {
      return false;
    }
    return _passwordDigest(password, salt) == expected;
  }

  static String _passwordDigest(String password, String salt) =>
      sha256.convert(utf8.encode('$salt:$password')).toString();

  static String _randomTokenBytes(int length) {
    final random = Random.secure();
    return base64Url.encode(
      List<int>.generate(length, (_) => random.nextInt(256)),
    );
  }

  /// Creates a short-lived bearer session for a successful login or pairing
  /// flow. The session is stored with its organization and role so production
  /// pairing remains authenticated after the request that created it.
  static String createSession(
    String organizationId, {
    String role = 'operator',
    Duration lifetime = const Duration(hours: 24),
  }) {
    _ensureLoaded();
    // Bearer credentials must not be derived from timestamps or organization
    // IDs. They may be copied between devices and must remain unguessable.
    final token = 'ws_session_${_randomTokenBytes(32)}';
    _sessions[token] = {
      'organizationId': organizationId,
      'role': role.toLowerCase(),
      'expiresAt': DateTime.now().toUtc().add(lifetime).toIso8601String(),
    };
    persist();
    return token;
  }

  static String createPlatformAdminSession({
    Duration lifetime = const Duration(hours: 8),
  }) {
    _ensureLoaded();
    final token = 'ws_admin_${_randomTokenBytes(32)}';
    _platformSessions[token] = DateTime.now().toUtc().add(lifetime);
    persist();
    return token;
  }

  static bool platformAdminSessionValid(String token) {
    _ensureLoaded();
    final expiry = _platformSessions[token];
    if (expiry == null) return false;
    if (!expiry.isAfter(DateTime.now().toUtc())) {
      _platformSessions.remove(token);
      persist();
      return false;
    }
    return true;
  }

  static Map<String, dynamic>? sessionFor(String token) {
    _ensureLoaded();
    final session = _sessions[token];
    if (session == null) return null;
    final expiry = DateTime.tryParse(session['expiresAt']?.toString() ?? '');
    if (expiry == null || !expiry.isAfter(DateTime.now().toUtc())) {
      _sessions.remove(token);
      persist();
      return null;
    }
    return Map<String, dynamic>.from(session);
  }

  static int incrementTelemetry(String orgId) {
    _ensureLoaded();
    final count = (_telemetryEvents[orgId] ?? 0) + 1;
    _telemetryEvents[orgId] = count;
    persist();
    return count;
  }

  /// Stores the latest authenticated telemetry frames for an organization.
  /// Frames are retained in bounded per-organization history so dashboards can
  /// render real measurements without allowing an unbounded process snapshot.
  static void saveTelemetry(
    String orgId,
    Iterable<Map<String, dynamic>> frames, {
    int maxFrames = 240,
  }) {
    _ensureLoaded();
    final incoming = frames.toList(growable: false);
    final stored = _telemetryFrames.putIfAbsent(
      orgId,
      () => <Map<String, dynamic>>[],
    );
    for (final frame in incoming) {
      final routerId = frame['routerId']?.toString().trim();
      if (routerId == null || routerId.isEmpty) continue;
      stored.add(Map<String, dynamic>.from(frame));
    }
    if (stored.length > maxFrames) {
      stored.removeRange(0, stored.length - maxFrames);
    }
    _telemetryEvents[orgId] = (_telemetryEvents[orgId] ?? 0) + incoming.length;
    persist();
  }

  static List<Map<String, dynamic>> telemetryFor(
    String orgId, {
    int limit = 120,
  }) {
    _ensureLoaded();
    final frames = _telemetryFrames[orgId] ?? const <Map<String, dynamic>>[];
    final safeLimit = limit.clamp(1, 240).toInt();
    final start = frames.length > safeLimit ? frames.length - safeLimit : 0;
    return frames
        .sublist(start)
        .map((frame) => Map<String, dynamic>.from(frame))
        .toList(growable: false);
  }

  /// Records a privacy-safe heartbeat from a WireSpot installation. The
  /// server owns lastSeenAt; clients never get to claim that they are online.
  static Map<String, dynamic> upsertAppClient(
    String orgId,
    Map<String, dynamic> incoming,
  ) {
    _ensureLoaded();
    final clientId = incoming['clientId']?.toString().trim();
    if (clientId == null || clientId.isEmpty) {
      throw ArgumentError('clientId is required');
    }
    final clients =
        _appClients.putIfAbsent(orgId, () => <Map<String, dynamic>>[]);
    final record = <String, dynamic>{
      'clientId': clientId,
      'platform':
          incoming['platform']?.toString().trim().toLowerCase() ?? 'unknown',
      'appVersion': incoming['appVersion']?.toString().trim() ?? 'unknown',
      if ((incoming['deviceLabel']?.toString().trim() ?? '').isNotEmpty)
        'deviceLabel': incoming['deviceLabel'].toString().trim(),
      if ((incoming['region']?.toString().trim() ?? '').isNotEmpty)
        'region': incoming['region'].toString().trim(),
      'lastSeenAt': DateTime.now().toUtc().toIso8601String(),
    };
    final index = clients.indexWhere((item) => item['clientId'] == clientId);
    if (index >= 0) {
      clients[index] = record;
    } else {
      clients.add(record);
    }
    persist();
    return Map<String, dynamic>.from(record);
  }

  static List<Map<String, dynamic>> appClientsFor(
    String orgId, {
    Duration activeWindow = const Duration(minutes: 5),
  }) {
    _ensureLoaded();
    final cutoff = DateTime.now().toUtc().subtract(activeWindow);
    return (_appClients[orgId] ?? const <Map<String, dynamic>>[]).map((item) {
      final record = Map<String, dynamic>.from(item);
      final seen = DateTime.tryParse(record['lastSeenAt']?.toString() ?? '');
      record['active'] = seen != null && seen.isAfter(cutoff);
      return record;
    }).toList(growable: false)
      ..sort((a, b) => (b['lastSeenAt'] ?? '')
          .toString()
          .compareTo((a['lastSeenAt'] ?? '').toString()));
  }

  static List<Map<String, dynamic>> allAppClients() {
    _ensureLoaded();
    final result = <Map<String, dynamic>>[];
    for (final entry in _appClients.entries) {
      for (final client in appClientsFor(entry.key)) {
        result.add({...client, 'organizationId': entry.key});
      }
    }
    return result;
  }

  static bool deleteAppClient(String orgId, String clientId) {
    _ensureLoaded();
    final clients = _appClients[orgId];
    if (clients == null) return false;
    final before = clients.length;
    clients.removeWhere((client) => client['clientId'] == clientId);
    if (clients.length == before) return false;
    persist();
    return true;
  }

  static List<Map<String, dynamic>> accountSummaries() {
    _ensureLoaded();
    return _accounts.entries
        .map((entry) => {
              'email': entry.key,
              'organizationId': entry.value['organizationId'],
              'role': entry.value['role'] ?? 'owner',
              'createdAt': entry.value['createdAt'],
            })
        .toList(growable: false);
  }

  static List<Map<String, dynamic>> sessionSummaries() {
    _ensureLoaded();
    final now = DateTime.now().toUtc();
    return _sessions.values.map((session) {
      final expiresAt =
          DateTime.tryParse(session['expiresAt']?.toString() ?? '');
      return {
        'organizationId': session['organizationId'],
        'role': session['role'],
        'expiresAt': session['expiresAt'],
        'active': expiresAt != null && expiresAt.isAfter(now),
      };
    }).toList(growable: false);
  }

  static List<Map<String, dynamic>> pairingSummaries() {
    _ensureLoaded();
    final now = DateTime.now().toUtc();
    return _pairingCodes.values.map((pairing) {
      final expiresAt =
          DateTime.tryParse(pairing['expiresAt']?.toString() ?? '');
      return {
        'organizationId': pairing['organizationId'],
        'expiresAt': pairing['expiresAt'],
        'active': expiresAt != null && expiresAt.isAfter(now),
      };
    }).toList(growable: false);
  }

  static List<Map<String, dynamic>> commandSummaries() {
    _ensureLoaded();
    final result = <Map<String, dynamic>>[];
    for (final entry in _commands.entries) {
      for (final command in entry.value) {
        result.add({
          'organizationId': entry.key,
          'id': command['id'],
          'type': command['type'],
          'status': command['status'] ?? 'pending',
          'createdAt': command['createdAt'] ?? command['queuedAt'],
          'targetResourceId': command['targetResourceId'],
        });
      }
    }
    return result;
  }

  static Map<String, dynamic>? entitlementFor(String orgId) {
    _ensureLoaded();
    return _entitlements[orgId];
  }

  static void saveEntitlement(String orgId, Map<String, dynamic> value) {
    _ensureLoaded();
    _entitlements[orgId] = value;
    persist();
  }

  static List<Map<String, dynamic>> commandsFor(String orgId) {
    _ensureLoaded();
    return _commands.putIfAbsent(orgId, () => <Map<String, dynamic>>[]);
  }

  static void enqueueCommand(String orgId, Map<String, dynamic> command) {
    commandsFor(orgId).add(command);
    persist();
  }

  static Map<String, dynamic>? commandFor(String orgId, String commandId) =>
      commandsFor(orgId)
          .cast<Map<String, dynamic>?>()
          .firstWhere((c) => c?['id'] == commandId, orElse: () => null);

  static String createPairingCode(String orgId) {
    _ensureLoaded();
    final code = 'WS-${_randomTokenBytes(9).toUpperCase()}-SYNC';
    _pairingCodes[code] = {
      'organizationId': orgId,
      'expiresAt': DateTime.now()
          .toUtc()
          .add(const Duration(minutes: 10))
          .toIso8601String(),
    };
    persist();
    return code;
  }

  static String? consumePairingCode(String code) {
    _ensureLoaded();
    final entry = _pairingCodes.remove(code.trim().toUpperCase());
    persist();
    if (entry == null) return null;
    final expiry = DateTime.tryParse(entry['expiresAt']?.toString() ?? '');
    if (expiry == null || !expiry.isAfter(DateTime.now().toUtc())) return null;
    return entry['organizationId']?.toString();
  }

  static String createEnrollmentToken(String orgId,
      {Duration ttl = const Duration(hours: 24)}) {
    _ensureLoaded();
    final token = 'wse_${_randomTokenBytes(24)}';
    _enrollmentTokens[token] = {
      'organizationId': orgId,
      'expiresAt': DateTime.now().toUtc().add(ttl).toIso8601String(),
      'consumed': false,
    };
    persist();
    return token;
  }

  static String? consumeEnrollmentToken(String token) {
    _ensureLoaded();
    final entry = _enrollmentTokens[token.trim()];
    if (entry == null || entry['consumed'] == true) return null;
    final expiry = DateTime.tryParse(entry['expiresAt']?.toString() ?? '');
    if (expiry == null || !expiry.isAfter(DateTime.now().toUtc())) return null;
    entry['consumed'] = true;
    persist();
    return entry['organizationId']?.toString();
  }

  /// Persist after callers mutate a list returned by this store.
  static void persist() {
    _ensureLoaded();
    try {
      final file = File(_path);
      file.parent.createSync(recursive: true);
      final temp = File('$_path.tmp');
      final snapshot = _snapshot();
      temp.writeAsStringSync(jsonEncode(snapshot));
      if (_firestore != null) {
        _remoteWrite = _remoteWrite.then((_) => _firestore!.save(snapshot));
        unawaited(_remoteWrite.catchError((_) {}));
      }
      if (file.existsSync()) file.deleteSync();
      temp.renameSync(_path);
    } on Object {
      // Read-only filesystems continue operating with in-memory state.
    }
  }

  static Map<String, dynamic> _snapshot() => {
        'vouchers': _vouchers,
        'routers': _routers,
        'backups': _backups,
        'backupTimes':
            _backupTimes.map((k, v) => MapEntry(k, v.toIso8601String())),
        'telemetryEvents': _telemetryEvents,
        'telemetryFrames': _telemetryFrames,
        'entitlements': _entitlements,
        'accounts': _accounts,
        'sessions': _sessions,
        'platformSessions': _platformSessions
            .map((key, value) => MapEntry(key, value.toIso8601String())),
        'pairingCodes': _pairingCodes,
        'enrollmentTokens': _enrollmentTokens,
        'commands': _commands,
        'appClients': _appClients,
      };
}
