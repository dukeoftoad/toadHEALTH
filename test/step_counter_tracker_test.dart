import 'package:flutter_test/flutter_test.dart';
import 'package:toad_health/core/step_counter_tracker.dart';

void main() {
  group('StepCounterTracker', () {
    final morning = DateTime(2026, 5, 4, 9);

    StepCounterReading reading(int total, int uptime, DateTime at) =>
        StepCounterReading(
          total: total,
          elapsedRealtimeMs: uptime,
          observedAt: at,
        );

    test('uses first reading as a baseline, not as steps', () {
      final result = StepCounterTracker.advance(
        null,
        reading(12000, 500000, morning),
      );
      expect(result.delta, 0);
      expect(result.checkpoint.total, 12000);
      expect(result.baselineReason, 'first reading');
    });

    test('adds only the difference from a persisted checkpoint', () {
      final checkpoint = StepCounterCheckpoint(
        total: 12000,
        elapsedRealtimeMs: 500000,
        dayKey: '2026-05-04',
        observedAtMs: morning.millisecondsSinceEpoch,
      );
      final result = StepCounterTracker.advance(
        checkpoint,
        reading(12037, 540000, morning.add(const Duration(minutes: 1))),
      );
      expect(result.delta, 37);
      expect(result.shouldSample, isTrue);
      expect(result.checkpoint.total, 12037);
    });

    test('duplicate readings do not add steps', () {
      final at = morning.add(const Duration(minutes: 1));
      final checkpoint = StepCounterCheckpoint(
        total: 12037,
        elapsedRealtimeMs: 540000,
        dayKey: '2026-05-04',
        observedAtMs: at.millisecondsSinceEpoch,
      );
      final result = StepCounterTracker.advance(
        checkpoint,
        reading(12037, 540000, at),
      );
      expect(result.delta, 0);
    });

    test('a process restart on the same boot retains the delta', () {
      final checkpoint = StepCounterCheckpoint(
        total: 800,
        elapsedRealtimeMs: 9000000,
        dayKey: '2026-05-04',
        observedAtMs: morning.millisecondsSinceEpoch,
      );
      final result = StepCounterTracker.advance(
        checkpoint,
        reading(965, 16200000, morning.add(const Duration(hours: 2))),
      );
      expect(result.delta, 165);
      expect(result.shouldSample, isFalse);
    });

    test('a device reboot establishes a fresh baseline', () {
      final checkpoint = StepCounterCheckpoint(
        total: 12000,
        elapsedRealtimeMs: 500000,
        dayKey: '2026-05-04',
        observedAtMs: morning.millisecondsSinceEpoch,
      );
      final result = StepCounterTracker.advance(
        checkpoint,
        reading(15, 30000, morning.add(const Duration(minutes: 3))),
      );
      expect(result.delta, 0);
      expect(result.baselineReason, 'device reboot');
      expect(result.checkpoint.total, 15);
    });

    test('a decreasing hardware counter establishes a fresh baseline', () {
      final checkpoint = StepCounterCheckpoint(
        total: 12000,
        elapsedRealtimeMs: 500000,
        dayKey: '2026-05-04',
        observedAtMs: morning.millisecondsSinceEpoch,
      );
      final result = StepCounterTracker.advance(
        checkpoint,
        reading(10, 510000, morning.add(const Duration(minutes: 1))),
      );
      expect(result.delta, 0);
      expect(result.baselineReason, 'sensor counter reset');
    });

    test('a nearby midnight transition attributes the live delta to new day', () {
      const checkpoint = StepCounterCheckpoint(
        total: 14999,
        elapsedRealtimeMs: 86399000,
        dayKey: '2026-05-04',
        observedAtMs: 0,
      );
      final result = StepCounterTracker.advance(
        checkpoint,
        reading(
          15001,
          86419000,
          DateTime(2026, 5, 5, 0, 0, 20),
        ),
      );
      expect(result.delta, 2);
      expect(result.checkpoint.dayKey, '2026-05-05');
    });

    test('an ambiguous long gap across midnight is not invented', () {
      final checkpoint = StepCounterCheckpoint(
        total: 14999,
        elapsedRealtimeMs: 80000000,
        dayKey: '2026-05-04',
        observedAtMs: DateTime(2026, 5, 4, 22, 13, 20).millisecondsSinceEpoch,
      );
      final result = StepCounterTracker.advance(
        checkpoint,
        reading(15300, 87000000, DateTime(2026, 5, 5, 0, 10)),
      );
      expect(result.delta, 0);
      expect(result.baselineReason, 'unknown interval across date boundary');
    });

    test('a time-zone change starts a fresh baseline', () {
      final checkpoint = StepCounterCheckpoint(
        total: 12000,
        elapsedRealtimeMs: 500000,
        dayKey: '2026-05-04',
        observedAtMs: morning.millisecondsSinceEpoch,
        utcOffsetMinutes: 0,
      );
      final result = StepCounterTracker.advance(
        checkpoint,
        StepCounterReading(
          total: 12020,
          elapsedRealtimeMs: 520000,
          observedAt: morning.add(const Duration(seconds: 20)),
          utcOffsetMinutes: 60,
        ),
      );
      expect(result.delta, 0);
      expect(result.baselineReason, 'clock or timezone changed');
    });

    test('checkpoint metadata round-trips', () {
      final checkpoint = StepCounterCheckpoint(
        total: 450,
        elapsedRealtimeMs: 1234,
        dayKey: '2026-05-04',
        observedAtMs: morning.millisecondsSinceEpoch,
        utcOffsetMinutes: 330,
      );
      expect(
        StepCounterCheckpoint.fromMap(checkpoint.toMap()).toMap(),
        checkpoint.toMap(),
      );
    });

    test('rejects negative sensor values', () {
      expect(
        () => StepCounterTracker.advance(null, reading(-1, 1000, morning)),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
