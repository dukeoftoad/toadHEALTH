import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'step_counter_tracker.dart';

/// Hardware step counter (Sensor.TYPE_STEP_COUNTER).
///
/// The native bridge emits a cumulative counter plus monotonic uptime and
/// wall-clock observation time. Keeping those together lets Dart distinguish
/// a device reboot from an ordinary app restart without Google services.
class StepSensor {
  static const EventChannel _channel = EventChannel('toadhealth/steps');

  static Stream<StepCounterReading>? listen() {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      return _channel.receiveBroadcastStream().map<StepCounterReading>((event) {
        if (event is Map) {
          final total = event['total'];
          final elapsed = event['elapsedRealtimeMs'];
          final observedAt = event['observedAtMs'];
          if (total is! num || elapsed is! num || observedAt is! num) {
            throw const FormatException('Invalid step sensor event');
          }
          return StepCounterReading(
            total: total.toInt(),
            elapsedRealtimeMs: elapsed.toInt(),
            observedAt: DateTime.fromMillisecondsSinceEpoch(observedAt.toInt()),
            utcOffsetMinutes: (event['utcOffsetMinutes'] as num?)?.toInt() ?? 0,
          );
        }
        // Compatibility with an older bridge: force one safe fresh baseline.
        if (event is num) {
          return StepCounterReading(
            total: event.toInt(),
            elapsedRealtimeMs: 0,
            observedAt: DateTime.now(),
            utcOffsetMinutes: DateTime.now().timeZoneOffset.inMinutes,
          );
        }
        throw const FormatException('Unexpected step sensor event');
      });
    } catch (_) {
      return null;
    }
  }
}
