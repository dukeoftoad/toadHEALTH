import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../core/step_sensor.dart';
import '../core/step_counter_tracker.dart';
import '../data/models.dart';
import '../data/repository.dart';
import '../data/vault_service.dart';
import 'watch_controller.dart';
import 'wear_os_controller.dart';

/// Single source of truth for the UI. Reads and writes REAL records through
/// [HealthRepository]; every change is persisted (debounced) into the
/// encrypted vault and pushed to listeners + ValueNotifiers.
class AppController extends ChangeNotifier {
  AppController(this._vault) : repo = HealthRepository(_vault);

  final VaultService _vault;
  final HealthRepository repo;

  /// Smart-watch link state (BLE GATT heart-rate buddy).
  final WatchController watch = WatchController();

  /// Wear OS companion state (Data Layer mirror + wrist commands).
  final WearOsController wearos = WearOsController();

  final ValueNotifier<int> stepsN = ValueNotifier<int>(0);
  final ValueNotifier<int> waterN = ValueNotifier<int>(0);

  // Body vitals (v1.7): weight, resting heart rate, blood pressure.
  // Honest manual logs - the app has no sensor path for them, so the
  // notifiers read zero until the user logs a value today.
  final ValueNotifier<double> weightN = ValueNotifier<double>(0);
  final ValueNotifier<int> restHrN = ValueNotifier<int>(0);
  final ValueNotifier<int> bpSysN = ValueNotifier<int>(0);
  final ValueNotifier<int> bpDiaN = ValueNotifier<int>(0);

  List<double> weekSteps = List<double>.filled(7, 0);
  List<double> weekSleep = List<double>.filled(7, 0);
  List<int> weekSleepMinutes = List<int>.filled(7, 0);
  List<double> hourly = List<double>.filled(24, 0);
  int streakDays = 0;
  int avgSteps7 = 0;
  int totalSteps30 = 0;
  int avgSteps30 = 0;
  int todaySleepMin = 0;
  List<HopEntry> recentHops = const <HopEntry>[];

  // Body vitals: null until the user honestly logs them that day.
  double? todayWeightKg;
  int? todayRestHr;
  int? todayBpSys;
  int? todayBpDia;
  List<double?> weekWeight = List<double?>.filled(7, null);
  List<int?> weekRestHr = List<int?>.filled(7, null);
  List<int?> weekBpSys = List<int?>.filled(7, null);
  List<int?> weekBpDia = List<int?>.filled(7, null);
  int avgRestHr7 = 0;
  double weightChange7 = 0.0;

  StreamSubscription<StepCounterReading>? _sensorSub;
  StepCounterCheckpoint? _sensorCheckpoint;
  Future<void> _sensorQueue = Future<void>.value();
  Timer? _saveTimer;

  bool sensorTracking = false;
  bool sensorTransitioning = false;
  bool _disposed = false;
  String sensorStatus = 'Step counter is starting…';

  VaultSettings get settings => repo.settings;

  bool get stepSensorSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  bool get hasData =>
      stepsN.value > 0 ||
      waterN.value > 0 ||
      todaySleepMin > 0 ||
      todayWeightKg != null ||
      todayRestHr != null ||
      todayBpSys != null;

  Future<void> load() async {
    await repo.load();
    refresh();
  }

  void refresh() {
    final today = repo.today(create: false);
    stepsN.value = (today['steps'] as num?)?.toInt() ?? 0;
    waterN.value = (today['water'] as num?)?.toInt() ?? 0;
    todaySleepMin = (today['sleepMin'] as num?)?.toInt() ?? 0;

    final week = repo.lastDays(7);
    weekSteps = [
      for (final d in week)
        (d.steps / settings.stepsGoal).clamp(0.0, 1.0).toDouble(),
    ];
    weekSleepMinutes = [for (final d in week) d.sleepMin];
    weekSleep = [
      for (final d in week)
        (d.sleepMin / settings.sleepGoalMin).clamp(0.0, 1.0).toDouble(),
    ];
    avgSteps7 = (week.fold<int>(0, (a, d) => a + d.steps) / 7).round();
    final month = repo.lastDays(30);
    totalSteps30 = month.fold<int>(0, (a, d) => a + d.steps);
    avgSteps30 = (totalSteps30 / 30).round();

    // Body vitals (v1.7): today's honest manual logs (the week's last
    // day) plus the aggregates the Body screen charts read.
    todayWeightKg = week.last.weightKg;
    todayRestHr = week.last.restHr;
    todayBpSys = week.last.bpSys;
    todayBpDia = week.last.bpDia;
    weightN.value = todayWeightKg ?? 0;
    restHrN.value = todayRestHr ?? 0;
    bpSysN.value = todayBpSys ?? 0;
    bpDiaN.value = todayBpDia ?? 0;
    weekWeight = [for (final d in week) d.weightKg];
    weekRestHr = [for (final d in week) d.restHr];
    weekBpSys = [for (final d in week) d.bpSys];
    weekBpDia = [for (final d in week) d.bpDia];
    final hrLogged = [
      for (final hr in weekRestHr)
        if (hr != null) hr,
    ];
    avgRestHr7 = hrLogged.isEmpty
        ? 0
        : (hrLogged.fold<int>(0, (a, b) => a + b) / hrLogged.length).round();
    final weightLogged = [
      for (final w in weekWeight)
        if (w != null) w,
    ];
    weightChange7 = weightLogged.length >= 2
        ? weightLogged.last - weightLogged.first
        : 0.0;

    // Hourly rhythm from today's real step samples, normalised to the
    // busiest hour so the sketch chart shows the shape of the day.
    final key = HealthRepository.dayKey(DateTime.now());
    final samples = repo.samplesForDay(key);
    final perHour = List<int>.filled(24, 0);
    for (final s in samples) {
      final hour =
          DateTime.fromMillisecondsSinceEpoch((s['ts'] as num).toInt()).hour;
      perHour[hour] += (s['delta'] as num? ?? 0).toInt();
    }
    var maxHour = 0;
    for (final v in perHour) {
      if (v > maxHour) maxHour = v;
    }
    hourly = [for (final v in perHour) maxHour > 0 ? v / maxHour : 0.0];

    streakDays = _computeStreak();
    recentHops = repo.recentEntries(6);

    _mirrorToWrist();

    notifyListeners();
  }

  /// Mirrors the pond snapshot to paired Wear OS wrists (feature/wear-os).
  /// Only while the user's mirror toggle is on; coalesced inside the
  /// controller so step bursts stay calm on the wrist.
  void _mirrorToWrist() {
    if (!repo.settings.wearMirror) return;
    wearos.mirror({
      'steps': stepsN.value,
      'stepsGoal': repo.settings.stepsGoal,
      'water': waterN.value,
      'waterGoal': repo.settings.waterGoal,
      'sleepMin': todaySleepMin,
      'sleepGoalMin': repo.settings.sleepGoalMin,
      'hr': watch.bpm,
      'hrOn': watch.connected,
      'ts': DateTime.now().millisecondsSinceEpoch,
    });
  }

  /// Wrist commands land here (wired by AppServices.boot).
  Future<void> handleWristCommand(
    String action,
    Map<String, Object?> args,
  ) async {
    // A delayed/in-flight Data Layer message must not mutate data after the
    // user has disabled the wrist mirror.
    if (!settings.wearMirror) return;
    switch (action) {
      case 'log_water':
        final glasses = ((args['glasses'] as num?)?.toInt() ?? 1).clamp(1, 5);
        await addWater(glasses);
        break;
      case 'ping':
        // The wrist wants a fresh snapshot: refresh re-mirrors.
        refresh();
        break;
    }
  }

  /// Toggles the wrist mirror (persisted with the rest of the vault).
  /// refresh() below queues the first snapshot for the wrist.
  Future<void> setWearMirror(bool on) async {
    if (!on) wearos.clearMirror();
    final s = settings..wearMirror = on;
    repo.settings = s;
    repo.addEntry('security', on ? 'wrist mirror on' : 'wrist mirror off');
    _touch();
    refresh();
  }

  /// A day counts toward the hop streak if any real activity was logged.
  int _computeStreak() {
    final now = DateTime.now();
    var streak = 0;
    for (var i = 0; i < 3650; i++) {
      final d = DateTime(now.year, now.month, now.day - i);
      final key = HealthRepository.dayKey(d);
      final active = repo.daySteps(key) >= 1000 ||
          repo.dayWater(key) >= 1 ||
          repo.daySleep(key) >= 300;
      if (active) {
        streak++;
      } else {
        break;
      }
    }
    return streak;
  }

  void _touch() {
    // Persist at least every two seconds during a long walk instead of
    // postponing all writes until the sensor becomes quiet.
    if (_saveTimer?.isActive ?? false) return;
    _saveTimer = Timer(const Duration(seconds: 2), () {
      _saveTimer = null;
      unawaited(repo.save().catchError((Object error) {
        if (!_disposed) {
          sensorStatus = 'Step history could not be saved securely.';
          notifyListeners();
        }
      }));
    });
  }

  // ---------- mutations (all persisted) ----------

  Future<void> addSteps(int delta, {bool manual = false}) async {
    if (delta <= 0 || (manual && delta > 100000)) return;
    repo.addSteps(delta);
    repo.addSample(DateTime.now().millisecondsSinceEpoch, delta);
    if (manual) {
      repo.addEntry('steps', '+$delta hops (logged)');
    }
    _touch();
    refresh();
  }

  Future<void> addWater(int delta) async {
    final key = HealthRepository.dayKey(DateTime.now());
    final current = repo.dayWater(key);
    final next = current + delta;
    repo.setWater(next < 0 ? 0 : next);
    if (delta > 0) {
      repo.addEntry('water', '${next < 0 ? 0 : next} / ${settings.waterGoal} glasses');
    }
    _touch();
    refresh();
  }

  Future<void> logSleep(int minutes) async {
    repo.logSleep(minutes);
    final h = minutes ~/ 60;
    final m = minutes % 60;
    repo.addEntry('sleep', '${h}h ${m.toString().padLeft(2, '0')}m');
    _touch();
    refresh();
  }

  // ---------- body vitals (v1.7, honest manual logs) ----------

  /// Weight in kilograms, one honest decimal a day. Ranges mirror the
  /// repository clamps so a typo can never enter the vault history.
  Future<void> setWeight(double kg) async {
    if (kg < 25 || kg > 300) return;
    repo.setWeight(kg);
    repo.addEntry('body', '${kg.toStringAsFixed(1)} kg');
    _touch();
    refresh();
  }

  /// Height in centimetres - the second half of the BMI estimate.
  Future<void> setHeight(int cm) async {
    final s = settings..heightCm = cm.clamp(100, 250).toInt();
    repo.settings = s;
    repo.addEntry('body', 'height ${s.heightCm} cm');
    _touch();
    refresh();
  }

  /// Resting heart rate in bpm.
  Future<void> setRestHr(int bpm) async {
    if (bpm < 25 || bpm > 220) return;
    repo.setRestHr(bpm);
    repo.addEntry('heart', 'resting $bpm bpm');
    _touch();
    refresh();
  }

  /// Blood pressure in mmHg; impossible pairs are refused, never stored.
  Future<void> setBp(int sys, int dia) async {
    if (sys < 60 || sys > 260 || dia < 30 || dia > 180 || dia >= sys) return;
    repo.setBp(sys, dia);
    repo.addEntry('heart', 'blood pressure $sys/$dia');
    _touch();
    refresh();
  }

  Future<void> updateGoals({
    int? stepsGoal,
    int? waterGoal,
    int? sleepGoalMin,
  }) async {
    final s = settings;
    s.stepsGoal = stepsGoal ?? s.stepsGoal;
    s.waterGoal = waterGoal ?? s.waterGoal;
    s.sleepGoalMin = sleepGoalMin ?? s.sleepGoalMin;
    repo.settings = s;
    repo.addEntry(
      'goal',
      '${s.stepsGoal} hops / ${s.waterGoal} glasses / '
      '${(s.sleepGoalMin / 60).toStringAsFixed(1)} h sleep',
    );
    _touch();
    refresh();
  }

  Future<void> markFirstRunDone() async {
    final s = settings..firstRunDone = true;
    repo.settings = s;
    await repo.save();
    refresh();
  }

  /// Fill 30 days of clearly-labelled pretend data so reviewers can explore
  /// the app without owning a pond. One tap to erase.
  Future<void> seedDemo() async {
    final now = DateTime.now();
    final rnd = Random(11);
    for (var i = 29; i >= 0; i--) {
      final d = DateTime(now.year, now.month, now.day - i);
      final key = HealthRepository.dayKey(d);
      repo.upsertDay(
        key,
        steps: 2600 + rnd.nextInt(5600),
        water: 3 + rnd.nextInt(6),
        sleepMin: 360 + rnd.nextInt(160),
        weightKg: 68.0 + rnd.nextInt(80) / 10.0,
        restHr: 54 + rnd.nextInt(18),
        bpSys: 112 + rnd.nextInt(16),
        bpDia: 70 + rnd.nextInt(12),
      );
    }
    repo.upsertDay(
      HealthRepository.dayKey(now),
      steps: 4382,
      water: 5,
      sleepMin: 440,
      weightKg: 71.8,
      restHr: 62,
      bpSys: 118,
      bpDia: 76,
    );
    for (var h = 6; h <= 20; h += 2) {
      repo.addSample(
        DateTime(now.year, now.month, now.day, h).millisecondsSinceEpoch,
        200 + rnd.nextInt(600),
      );
    }
    final s = settings..demoData = true..firstRunDone = true;
    repo.settings = s;
    repo.addEntry('security', 'demo pond filled');
    await repo.save();
    refresh();
  }

  Future<bool> importBackup(String code, String passphrase) async {
    final json = await _vault.importBackup(code, passphrase);
    if (json == null) return false;
    try {
      repo.importJson(json);
      _sensorCheckpoint = null;
    } on FormatException {
      return false;
    }
    // A restored vault must not silently re-enable the optional Wear Data
    // Layer from an older backup; the user can opt in again explicitly.
    final restoredSettings = settings..wearMirror = false;
    repo.settings = restoredSettings;
    wearos.clearMirror();
    await repo.save();
    if (settings.stepTrackingEnabled) {
      await startSensor();
    } else {
      await _stopSensorSession();
      sensorStatus = 'Manual mode is on. Add the steps from each walk to update your daily total.';
    }
    refresh();
    return true;
  }

  Future<String> exportBackup(String passphrase) async {
    await repo.save();
    return await _vault.exportBackup(passphrase, repo.exportJson());
  }

  Future<void> wipeData() async {
    // Erase the remote wrist snapshot along with the phone vault.
    wearos.clearMirror();
    repo.reset();
    _sensorCheckpoint = null;
    await _vault.wipeEverything();
    await repo.save();
    await startSensor();
    refresh();
  }

  // ---------- hardware sensor ----------

  /// Switches between automatic hardware counting and manual step entry.
  /// A resumed automatic session starts from a fresh baseline, so steps taken
  /// while manual mode was active are never retroactively added.
  Future<void> setStepTrackingEnabled(bool enabled) async {
    if (sensorTransitioning || settings.stepTrackingEnabled == enabled) return;

    sensorTransitioning = true;
    final nextSettings = settings..stepTrackingEnabled = enabled;
    repo.settings = nextSettings;
    repo.addEntry(
      'security',
      enabled ? 'step tracking started' : 'step tracking stopped',
    );
    sensorTracking = false;
    sensorStatus = enabled
        ? 'Starting phone step counter…'
        : 'Stopping phone step counter…';
    notifyListeners();

    try {
      if (enabled) {
        _sensorCheckpoint = null;
        repo.stepSensorCheckpoint = null;
        await repo.save();
        await startSensor();
      } else {
        await _stopSensorSession();
        sensorStatus = 'Manual mode is on. Add the steps from each walk to update your daily total.';
      }
    } catch (_) {
      sensorStatus = enabled
          ? 'Tracking could not start because settings could not be saved securely.'
          : 'Tracking is paused, but the preference could not be saved securely.';
    } finally {
      sensorTransitioning = false;
      notifyListeners();
    }
  }

  /// Cancels the native EventChannel listener and persists a clean baseline.
  Future<void> _stopSensorSession() async {
    sensorTracking = false;
    final previous = _sensorSub;
    _sensorSub = null;
    await previous?.cancel();
    await _sensorQueue;
    _sensorCheckpoint = null;
    repo.stepSensorCheckpoint = null;
    _saveTimer?.cancel();
    _saveTimer = null;
    await repo.save();
  }

  // ---------- hardware sensor ----------

  Future<void> startSensor() async {
    if (!settings.stepTrackingEnabled) {
      sensorTracking = false;
      sensorStatus = 'Manual mode is on. Add the steps from each walk to update your daily total.';
      notifyListeners();
      return;
    }
    if (_sensorSub != null) return;
    final stream = StepSensor.listen();
    if (stream == null) {
      sensorTracking = false;
      sensorStatus = 'Hardware step counting is available on Android devices.';
      notifyListeners();
      return;
    }

    _sensorCheckpoint = repo.stepSensorCheckpoint;
    sensorTracking = false;
    sensorStatus = 'Waiting for phone step sensor…';
    notifyListeners();

    _sensorSub = stream.listen(
      (reading) {
        _sensorQueue = _sensorQueue
            .then((_) => _processSensorReading(reading))
            .catchError((Object error, StackTrace _) {
          sensorStatus = 'Step history could not be saved securely.';
          notifyListeners();
        });
      },
      onError: (Object error, StackTrace stackTrace) {
        sensorTracking = false;
        final detail = error.toString().toLowerCase();
        if (detail.contains('permission_denied')) {
          sensorStatus = 'Allow physical activity access to count steps.';
        } else if (detail.contains('unavailable')) {
          sensorStatus = 'No hardware step counter was found on this device.';
        } else {
          sensorStatus = 'Phone step sensor is unavailable. Try again.';
        }
        final subscription = _sensorSub;
        _sensorSub = null;
        if (subscription != null) unawaited(subscription.cancel());
        notifyListeners();
      },
    );
  }

  void _processSensorReading(StepCounterReading reading) {
    if (_disposed) return;
    final update = StepCounterTracker.advance(_sensorCheckpoint, reading);
    _sensorCheckpoint = update.checkpoint;

    if (update.delta > 0) {
      repo.addStepsAt(update.delta, at: reading.observedAt);
      // Long gaps can contribute to today's total when the date is unchanged,
      // but they are not presented as precise hourly activity samples.
      if (update.shouldSample) {
        repo.addSample(reading.observedAt.millisecondsSinceEpoch, update.delta);
      }
    }

    repo.stepSensorCheckpoint = update.checkpoint;
    // Debounced persistence writes the new daily total and this checkpoint
    // together in the same encrypted document.
    _touch();

    sensorTracking = true;
    sensorStatus = switch (update.baselineReason) {
      'first reading' =>
        'Live sensor ready. Today’s count starts from this baseline.',
      'device reboot' =>
        'Phone restarted. A fresh step baseline is active.',
      'sensor counter reset' =>
        'Step sensor reset. A fresh baseline is active.',
      'clock or timezone changed' =>
        'Clock or time zone changed. A fresh baseline is active.',
      'unknown interval across date boundary' =>
        'A date boundary was missed. Tracking has safely reset its baseline.',
      _ => 'Live step tracking is on this device.',
    };
    refresh();
  }

  /// Reconnects after a permission denial or a transient sensor error.
  Future<void> retrySensor() async {
    if (!settings.stepTrackingEnabled || sensorTransitioning) return;
    final previous = _sensorSub;
    _sensorSub = null;
    await previous?.cancel();
    sensorStatus = 'Checking phone step sensor…';
    notifyListeners();
    await startSensor();
  }

  /// Keep the watch event pipe warm so a previously linked buddy's events
  /// (battery, disconnects) are seen even before the Pond Watch screen is
  /// opened. Harmless on platforms without the channel.
  void startWatchListener() {
    watch.ensureListener();
  }

  @override
  void dispose() {
    _disposed = true;
    _saveTimer?.cancel();
    final pendingSensorWork = _sensorQueue;
    unawaited(pendingSensorWork.then((_) => repo.save()).catchError((Object _) {}));
    _sensorSub?.cancel();
    watch.dispose();
    wearos.dispose();
    stepsN.dispose();
    waterN.dispose();
    weightN.dispose();
    restHrN.dispose();
    bpSysN.dispose();
    bpDiaN.dispose();
    super.dispose();
  }
}
