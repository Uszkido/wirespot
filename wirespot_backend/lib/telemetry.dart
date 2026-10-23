/// Normalizes telemetry frames before they enter the organization-scoped
/// history. Keeping this at the API boundary prevents malformed values from
/// reaching dashboards or being used for online/offline decisions.
Map<String, dynamic>? normalizeTelemetryFrame(
  Map<String, dynamic> frame, {
  DateTime Function()? clock,
}) {
  final routerId = frame['routerId']?.toString().trim();
  if (routerId == null || routerId.isEmpty) return null;

  final now = (clock ?? DateTime.now)().toUtc();
  final parsedTimestamp = DateTime.tryParse(
    (frame['timestamp'] ?? frame['recordedAt'])?.toString() ?? '',
  )?.toUtc();
  final timestamp = parsedTimestamp == null ||
          parsedTimestamp.isAfter(now.add(const Duration(minutes: 5)))
      ? now
      : parsedTimestamp;

  num number(String key) => frame[key] is num
      ? frame[key] as num
      : num.tryParse(frame[key]?.toString() ?? '') ?? 0;
  int integer(String key) => number(key).toInt().clamp(0, 2147483647).toInt();

  return {
    'routerId': routerId,
    'cpuLoad': number('cpuLoad').clamp(0, 100),
    'freeMemoryMb': number('freeMemoryMb').clamp(0, double.maxFinite),
    'totalMemoryMb': number('totalMemoryMb').clamp(0, double.maxFinite),
    'uptimeSeconds': integer('uptimeSeconds'),
    'activeHotspotUsersCount': integer('activeHotspotUsersCount'),
    'downloadMbps': number('downloadMbps').clamp(0, double.maxFinite),
    'uploadMbps': number('uploadMbps').clamp(0, double.maxFinite),
    'timestamp': timestamp.toIso8601String(),
  };
}
