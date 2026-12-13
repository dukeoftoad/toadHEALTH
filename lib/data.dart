import 'package:flutter/foundation.dart';

import 'data/models.dart';
import 'state/app_controller.dart';

/// Compatibility facade over the live [AppController].
///
/// Before v1.1 this file held simulated data; now every value is REAL,

String fmtNumber(int n) {
  final s = n.toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    final rem = s.length - i;
    b.write(s[i]);
    if (rem > 1 && rem % 3 == 1) {
      b.write(',');
    }
  }
  return b.toString();
}

String fmtDuration(int minutes) {
  final h = minutes ~/ 60;
  final m = minutes % 60;
  return '${h}h ${m.toString().padLeft(2, '0')}m';
}

/// One decimal of kilograms, the way the pond weighs in (v1.7).
String fmtKg(double kg) => kg.toStringAsFixed(1);

/// BMI from kilograms and centimetres; null when either part is missing.
/// A rough screening number - the app never calls it a diagnosis.
double? bmiFor(double? weightKg, int heightCm) {
  if (weightKg == null || weightKg <= 0 || heightCm <= 0) return null;
  final m = heightCm / 100.0;
  return weightKg / (m * m);
}

/// Honest, gentle wording for the BMI screening bands.
String bmiLabel(double bmi) {
  if (bmi < 18.5) return 'below the healthy band';
  if (bmi < 25) return 'in the healthy band';
  if (bmi < 30) return 'above the healthy band';
  return 'well above the healthy band';
}

/// Gentle wording for resting heart rate bands (adults, at rest).
String restHrLabel(int bpm) {
  if (bpm <= 60) return 'very relaxed - typical for trained hearts';
  if (bpm <= 69) return 'a healthy resting range';
  if (bpm <= 79) return 'an average resting range';
  if (bpm <= 89) return 'a little high - slow breathing may help';
  return 'high - worth checking with a doctor';
}

/// Gentle wording for blood pressure bands (mmHg, adults).
String bpLabel(int sys, int dia) {
  if (sys < 120 && dia < 80) return 'in the healthy range';
  if (sys < 130 && dia < 80) return 'slightly elevated';
  if (sys < 140 || dia < 90) return 'stage 1 range - log it regularly';
  if (sys < 180 || dia < 120) return 'stage 2 range - consider seeing a doctor';
  return 'very high - please seek medical advice';
}

class HealthData {
  static AppController? _c;

  static void attach(AppController c) => _c = c;

  static AppController get controller {
    assert(_c != null, 'AppController not attached yet');
    return _c!;
  }

  static bool get ready => _c != null;

  static ValueNotifier<int> get steps => controller.stepsN;
  static ValueNotifier<int> get water => controller.waterN;
  static ValueNotifier<double> get weight => controller.weightN;
  static ValueNotifier<int> get restHr => controller.restHrN;
  static ValueNotifier<int> get bpSys => controller.bpSysN;
  static ValueNotifier<int> get bpDia => controller.bpDiaN;

  static int get stepsGoal => controller.settings.stepsGoal;
  static int get waterGoal => controller.settings.waterGoal;
  static int get sleepGoalMin => controller.settings.sleepGoalMin;
  static int get heightCm => controller.settings.heightCm;

  static List<double> get weekSteps => controller.weekSteps;
  static List<double> get weekSleep => controller.weekSleep;
  static List<int> get weekSleepMinutes => controller.weekSleepMinutes;
  static List<double> get hourly => controller.hourly;
  static List<String> get weekLabels => const ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  static int get streakDays => controller.streakDays;
  static int get avgSteps7 => controller.avgSteps7;
  static int get totalSteps30 => controller.totalSteps30;
  static int get avgSteps30 => controller.avgSteps30;
  static int get todaySleepMin => controller.todaySleepMin;
  static List<HopEntry> get recentHops => controller.recentHops;

  // Body vitals (v1.7): null until the user honestly logs them today.
  static double? get todayWeightKg => controller.todayWeightKg;
  static int? get todayRestHr => controller.todayRestHr;
  static int? get todayBpSys => controller.todayBpSys;
  static int? get todayBpDia => controller.todayBpDia;
  static List<double?> get weekWeight => controller.weekWeight;
  static List<int?> get weekRestHr => controller.weekRestHr;
  static List<int?> get weekBpSys => controller.weekBpSys;
  static List<int?> get weekBpDia => controller.weekBpDia;
  static int get avgRestHr7 => controller.avgRestHr7;
  static double get weightChange7 => controller.weightChange7;

  static bool get firstRunDone => controller.settings.firstRunDone;
  static bool get demoData => controller.settings.demoData;

  static const List<String> tips = [
    'Drink a glass of water before every meal. Ribbit.',
    'Stretch like a lily pad in the sun - five minutes counts.',
    'Hop outside! Ten minutes of green time lifts the whole pond.',
    'Sleep is the pond where tomorrow grows. Aim for eight hours.',
    'Small hops beat giant leaps. Start with five minutes.',
    'Breathe in for four counts, out for six. Stay floaty.',
  ];
}
