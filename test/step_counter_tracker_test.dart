import 'package:flutter_test/flutter_test.dart';
import 'package:toad_health/core/step_counter_tracker.dart';

void main() {
  group('StepCounterTracker', () {
    final day = DateTime(2026, 5, 4, 9);
    StepCounterReading reading(int total, int uptime, DateTime at) =>
        StepCounterReading(
          total: total,
          elapsedRealtimeMs: uptime,
          observedAt: at,
        );

    test('uses first reading as a baseline, not as steps', () {
      final result = StepCounterTracker.advance(null, reading(12000, 500000, day));
      expect(result.delta, 0);
      expect(result.checkpoint.total, 12000);
      expect(result.baselineReason, 'first reading');
    });

    test('adds only the difference from a persisted checkpoint', () {
      const checkpoint = StepCounterCheckpoint(
        total: 12000,
        elapsedRealtimeMs: 500000,
        dayKey: '2026-05-04',
      );
      final result = StepCounterTracker.advance(
        checkpoint,
        reading(12037, 540000, day.add(const Duration(minutes: 1))),
      );
      expect(result.delta, 37);
      expect(result.shouldSample, isTrue);
      expect(result.checkpoint.total, 12037);
    });

    test('duplicate readings do not add steps', () {
      const checkpoint = StepCounterCheckpoint(
        total: 12037,
        elapsedRealtimeMs: 540000,
        dayKey: '2026-05-04',
      );
      final result = StepCounterTracker.advance(
        checkpoint,
        reading(12037, 540000, day.add(const Duration(minutes: 1))),
      );
      expect(result.delta, 0);
    });

    test('a process restart on the same boot retains the delta', () {
      const restored = StepCounterCheckpoint(
        total: 800,
        elapsedRealtimeMs: 9000000,
        dayKey: '2026-05-04',
      );
      final result = StepCounterTracker.advance(
        restored,
        reading(965, 16200000, day.add(const Duration(hours: 2))),
      );
      expect(result.delta, 165);
      expect(result.shouldSample, isFalse);
    });

    test('a device reboot establishes a fresh baseline', () {
      const checkpoint = StepCounterCheckpoint(
        total: 12000,
        elapsedRealtimeMs: 500000,
        dayKey: '2026-05-04',
      );
      final result = StepCounterTracker.advance(
        checkpoint,
        reading(15, 30000, day.add(const Duration(minutes: 3))),
      );
      expect(result.delta, 0);
      expect(result.baselineReason, 'device reboot');
      expect(result.checkpoint.total, 15);
    });

    test('a decreasing hardware counter establishes a fresh baseline', () {
      const checkpoint = StepCounterCheckpoint(
        total: 12000,
        elapsedRealtimeMs: 500000,
        dayKey: '2026-05-04',
      );
      final result = StepCounterTracker.advance(
        checkpoint,
        reading(10, 510000, day.add(const Duration(minutes: 1))),
      );
      expect(result.delta, 0);
      expect(result.baselineReason, 'sensor counter reset');
    });

    test('a nearby midnight transition attributes the live delta to new day', () {
      const checkpoint = StepCounterCheckpoint(
        total: 14999,
        elapsedRealtimeMs: 86399000,
        dayKey: '2026-05-04',
      );
      final result = StepCounterTracker.advance(
        checkpoint,
        reading(15001, 86419000, DateTime(2026, 5, 5, 0, 0, 20)),
      );
      expect(result.delta, 2);
      expect(result.checkpoint.dayKey, '2026-05-05');
    });

    test('an ambiguous long gap across midnight is not invented', () {
      const checkpoint = StepCounterCheckpoint(
        total: 14999,
        elapsedRealtimeMs: 80000000,
        dayKey: '2026-05-04',
      );
      final result = StepCounterTracker.advance(
        checkpoint,
        reading(15300, 90000000, DateTime(2026, 5, 5, 0, 10)),
      );
      expect(result.delta, 0);
      expect(result.baselineReason, 'unknown interval across date boundary');
    });

    test('rejects negative sensor values', () {
      expect(
        () => StepCounterTracker.advance(null, reading(-1, 1000, day)),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
