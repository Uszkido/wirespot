import 'package:test/test.dart';
import 'package:wirespot_backend/telemetry.dart';

void main() {
  final now = DateTime.utc(2026, 10, 23, 12);

  test('normalizes telemetry values and preserves a valid timestamp', () {
    final frame = normalizeTelemetryFrame(
      {
        'routerId': ' router-a ',
        'cpuLoad': 142,
        'freeMemoryMb': '-4',
        'uptimeSeconds': '12.8',
        'activeHotspotUsersCount': -2,
        'timestamp': '2026-10-23T11:59:30Z',
      },
      clock: () => now,
    );

    expect(frame, isNotNull);
    expect(frame!['routerId'], 'router-a');
    expect(frame['cpuLoad'], 100);
    expect(frame['freeMemoryMb'], 0);
    expect(frame['uptimeSeconds'], 12);
    expect(frame['activeHotspotUsersCount'], 0);
    expect(frame['timestamp'], '2026-10-23T11:59:30.000Z');
  });

  test('clamps a future device clock to the server time', () {
    final frame = normalizeTelemetryFrame(
      {
        'routerId': 'router-a',
        'timestamp': '2026-10-24T12:00:00Z',
      },
      clock: () => now,
    );

    expect(frame!['timestamp'], now.toIso8601String());
  });

  test('rejects frames without a router identity', () {
    expect(
      normalizeTelemetryFrame({'cpuLoad': 12}, clock: () => now),
      isNull,
    );
  });
}
