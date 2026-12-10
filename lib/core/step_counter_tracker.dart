/// Data-only model and accumulator for Android's cumulative step counter.
///
/// TYPE_STEP_COUNTER is a total since boot, not a daily count. A persisted
/// checkpoint plus monotonic uptime distinguishes app restart from reboot.
class StepCounterReading {
  const StepCounterReading({
    required this.total,
    required this.elapsedRealtimeMs,
    required this.observedAt,
  });

  final int total;
  final int elapsedRealtimeMs;
  final DateTime observedAt;
}

class StepCounterCheckpoint {
  const StepCounterCheckpoint({
    required this.total,
    required this.elapsedRealtimeMs,
    required this.dayKey,
  });

  final int total;
  final int elapsedRealtimeMs;
  final String dayKey;

  Map<String, dynamic> toMap() => {
        'total': total,
        'elapsedRealtimeMs': elapsedRealtimeMs,
        'dayKey': dayKey,
      };

  factory StepCounterCheckpoint.fromMap(Map<String, dynamic> map) {
    final total = map['total'];
    final elapsed = map['elapsedRealtimeMs'];
    final day = map['dayKey'];
    if (total is! num ||
        elapsed is! num ||
        day is! String ||
        !RegExp(r'^\d{4}-\d{2}-\d{2}
    return StepCounterCheckpoint(
      total: total.toInt(),
      elapsedRealtimeMs: elapsed.toInt(),
      dayKey: day,
    );
  }
}

class StepCounterUpdate {
  const StepCounterUpdate({
    required this.delta,
    required this.checkpoint,
    required this.shouldSample,
    this.baselineReason,
  });

  final int delta;
  final StepCounterCheckpoint checkpoint;
  final bool shouldSample;
  final String? baselineReason;
}

class StepCounterTracker {
  StepCounterTracker._();

  static const Duration midnightGrace = Duration(minutes: 2);
  static const Duration sampleGapLimit = Duration(minutes: 15);

  static StepCounterUpdate advance(
    StepCounterCheckpoint? previous,
    StepCounterReading reading,
  ) {
    if (reading.total < 0 || reading.elapsedRealtimeMs < 0) {
      throw const FormatException('Invalid step sensor reading');
    }

    final next = StepCounterCheckpoint(
      total: reading.total,
      elapsedRealtimeMs: reading.elapsedRealtimeMs,
      dayKey: dayKey(reading.observedAt),
    );

    if (previous == null) {
      return StepCounterUpdate(
        delta: 0,
        checkpoint: next,
        shouldSample: false,
        baselineReason: 'first reading',
      );
    }

    final elapsedGap = reading.elapsedRealtimeMs - previous.elapsedRealtimeMs;
    if (elapsedGap < 0) {
      return StepCounterUpdate(
        delta: 0,
        checkpoint: next,
        shouldSample: false,
        baselineReason: 'device reboot',
      );
    }

    if (reading.total < previous.total) {
      return StepCounterUpdate(
        delta: 0,
        checkpoint: next,
        shouldSample: false,
        baselineReason: 'sensor counter reset',
      );
    }

    final dayChanged = next.dayKey != previous.dayKey;
    if (dayChanged && elapsedGap > midnightGrace.inMilliseconds) {
      return StepCounterUpdate(
        delta: 0,
        checkpoint: next,
        shouldSample: false,
        baselineReason: 'unknown interval across date boundary',
      );
    }

    final delta = reading.total - previous.total;
    return StepCounterUpdate(
      delta: delta,
      checkpoint: next,
      shouldSample: delta > 0 && elapsedGap <= sampleGapLimit.inMilliseconds,
    );
  }

  static String dayKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
).hasMatch(day) ||
        total.toInt() < 0 ||
        elapsed.toInt() < 0) {
      throw const FormatException('Invalid step sensor checkpoint');
    }
    return StepCounterCheckpoint(
      total: total.toInt(),
      elapsedRealtimeMs: elapsed.toInt(),
      dayKey: day,
    );
  }
}

class StepCounterUpdate {
  const StepCounterUpdate({
    required this.delta,
    required this.checkpoint,
    required this.shouldSample,
    this.baselineReason,
  });

  final int delta;
  final StepCounterCheckpoint checkpoint;
  final bool shouldSample;
  final String? baselineReason;
}

class StepCounterTracker {
  StepCounterTracker._();

  static const Duration midnightGrace = Duration(minutes: 2);
  static const Duration sampleGapLimit = Duration(minutes: 15);

  static StepCounterUpdate advance(
    StepCounterCheckpoint? previous,
    StepCounterReading reading,
  ) {
    if (reading.total < 0 || reading.elapsedRealtimeMs < 0) {
      throw const FormatException('Invalid step sensor reading');
    }

    final next = StepCounterCheckpoint(
      total: reading.total,
      elapsedRealtimeMs: reading.elapsedRealtimeMs,
      dayKey: dayKey(reading.observedAt),
    );

    if (previous == null) {
      return StepCounterUpdate(
        delta: 0,
        checkpoint: next,
        shouldSample: false,
        baselineReason: 'first reading',
      );
    }

    final elapsedGap = reading.elapsedRealtimeMs - previous.elapsedRealtimeMs;
    if (elapsedGap < 0) {
      return StepCounterUpdate(
        delta: 0,
        checkpoint: next,
        shouldSample: false,
        baselineReason: 'device reboot',
      );
    }

    if (reading.total < previous.total) {
      return StepCounterUpdate(
        delta: 0,
        checkpoint: next,
        shouldSample: false,
        baselineReason: 'sensor counter reset',
      );
    }

    final dayChanged = next.dayKey != previous.dayKey;
    if (dayChanged && elapsedGap > midnightGrace.inMilliseconds) {
      return StepCounterUpdate(
        delta: 0,
        checkpoint: next,
        shouldSample: false,
        baselineReason: 'unknown interval across date boundary',
      );
    }

    final delta = reading.total - previous.total;
    return StepCounterUpdate(
      delta: delta,
      checkpoint: next,
      shouldSample: delta > 0 && elapsedGap <= sampleGapLimit.inMilliseconds,
    );
  }

  static String dayKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
