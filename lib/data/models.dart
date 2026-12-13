import '../icon_painter.dart';

/// User-tunable settings persisted inside the encrypted vault.
class VaultSettings {
  int stepsGoal;
  int waterGoal;
  int sleepGoalMin;
  bool firstRunDone;
  bool demoData;

  /// Mirror the pond onto paired Wear OS wrists (feature/wear-os).
  bool wearMirror;

  /// Automatically collect hardware step counts unless the user pauses it.
  bool stepTrackingEnabled;

  /// Height in centimetres - the second half of the BMI estimate (v1.7).
  /// Lives in the settings because it is a body fact, not a daily record.
  int heightCm;

  VaultSettings({
    this.stepsGoal = 8000,
    this.waterGoal = 8,
    this.sleepGoalMin = 480,
    this.firstRunDone = false,
    this.demoData = false,
    this.wearMirror = false,
    this.stepTrackingEnabled = true,
    this.heightCm = 170,
  });

  factory VaultSettings.fromMap(Map<String, dynamic> m) => VaultSettings(
        stepsGoal: (m['stepsGoal'] as num?)?.toInt() ?? 8000,
        waterGoal: (m['waterGoal'] as num?)?.toInt() ?? 8,
        sleepGoalMin: (m['sleepGoalMin'] as num?)?.toInt() ?? 480,
        firstRunDone: m['firstRunDone'] as bool? ?? false,
        demoData: m['demoData'] as bool? ?? false,
        wearMirror: m['wearMirror'] as bool? ?? false,
        // Old vaults predate the pause control and should keep auto-tracking.
        stepTrackingEnabled: m['stepTrackingEnabled'] as bool? ?? true,
        heightCm: (m['heightCm'] as num?)?.toInt() ?? 170,
      );

  Map<String, dynamic> toMap() => {
        'stepsGoal': stepsGoal,
        'waterGoal': waterGoal,
        'sleepGoalMin': sleepGoalMin,
        'firstRunDone': firstRunDone,
        'demoData': demoData,
        'wearMirror': wearMirror,
        'stepTrackingEnabled': stepTrackingEnabled,
        'heightCm': heightCm,
      };
}

/// One immutable snapshot of a tracked day (used for week aggregates).
///
/// Steps, water and sleep form the sensor/manual trio. The body vitals
/// (weight, resting heart rate, blood pressure) stay null until the user
/// honestly logs them that day - the app has no sensor path for them, so
/// nothing is ever invented.
class DayStat {
  final String date;
  final int steps;
  final int water;
  final int sleepMin;
  final double? weightKg;
  final int? restHr;
  final int? bpSys;
  final int? bpDia;

  const DayStat(
    this.date,
    this.steps,
    this.water,
    this.sleepMin, {
    this.weightKg,
    this.restHr,
    this.bpSys,
    this.bpDia,
  });
}

/// A real user action recorded in the vault (activity feed).
class HopEntry {
  final DateTime ts;

  /// steps | water | sleep | body | heart | goal | security
  final String type;
  final String detail;

  const HopEntry(this.ts, this.type, this.detail);

  String get time =>
      '${ts.hour.toString().padLeft(2, '0')}:${ts.minute.toString().padLeft(2, '0')}';

  String get label => detail;

  ToadIcon get icon {
    switch (type) {
      case 'water':
        return ToadIcon.drop;
      case 'sleep':
        return ToadIcon.moon;
      case 'body':
        return ToadIcon.scale;
      case 'heart':
        return ToadIcon.heart;
      case 'goal':
        return ToadIcon.target;
      case 'security':
        return ToadIcon.sparkle;
      default:
        return ToadIcon.paws;
    }
  }
}
