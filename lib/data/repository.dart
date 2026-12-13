import 'dart:convert';

import '../core/step_counter_tracker.dart';
import 'models.dart';
import 'vault_service.dart';

/// The on-device health database, persisted as an AES-256-GCM sealed JSON
/// document through [VaultService]. All numbers here are REAL user data -
/// nothing is simulated at runtime (the optional demo pond is a clearly
class HealthRepository {
  HealthRepository(this._vault);

  final VaultService _vault;
  Map<String, dynamic> _doc = _freshDoc();
  bool _loaded = false;
  Future<void> _saveQueue = Future<void>.value();

  static Map<String, dynamic> _freshDoc() => {
        'schema': 1,
        'days': <String, dynamic>{},
        'samples': <dynamic>[],
        'entries': <dynamic>[],
        // Device-specific hardware state remains encrypted but is not backed up.
        'stepSensorCheckpoint': null,
        'settings': VaultSettings().toMap(),
      };

  Future<void> load() async {
    final sealed = await _vault.readData();
    if (sealed == null) {
      _doc = _freshDoc();
    } else {
      try {
        final doc = jsonDecode(sealed) as Map<String, dynamic>;
        if ((doc['schema'] as num? ?? 0) == 1) {
          _doc = doc;
        } else {
          _doc = _freshDoc();
        }
      } catch (_) {
        _doc = _freshDoc();
      }
    }
    _loaded = true;
  }

  bool get isLoaded => _loaded;

  VaultSettings get settings =>
      VaultSettings.fromMap((_doc['settings'] as Map).cast<String, dynamic>());

  set settings(VaultSettings s) => _doc['settings'] = s.toMap();

  StepCounterCheckpoint? get stepSensorCheckpoint {
    final raw = _doc['stepSensorCheckpoint'];
    if (raw is! Map) return null;
    try {
      return StepCounterCheckpoint.fromMap(Map<String, dynamic>.from(raw));
    } on FormatException {
      return null;
    }
  }

  set stepSensorCheckpoint(StepCounterCheckpoint? checkpoint) {
    _doc['stepSensorCheckpoint'] = checkpoint?.toMap();
  }

  static String dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  Map<String, dynamic> _day(String key, {bool create = false}) {
    final days = (_doc['days'] as Map).cast<String, dynamic>();
    final existing = days[key];
    if (existing != null) {
      return (existing as Map).cast<String, dynamic>();
    }
    if (!create) return const <String, dynamic>{};
    final fresh = <String, dynamic>{
      'steps': 0,
      'water': 0,
      'sleepMin': 0,
      'updatedAt': 0,
    };
    days[key] = fresh;
    return fresh;
  }

  Map<String, dynamic> today({bool create = true}) =>
      _day(dayKey(DateTime.now()), create: create);

  int daySteps(String key) => (_day(key)['steps'] as num?)?.toInt() ?? 0;

  int dayWater(String key) => (_day(key)['water'] as num?)?.toInt() ?? 0;

  int daySleep(String key) => (_day(key)['sleepMin'] as num?)?.toInt() ?? 0;

  // ---------- body vitals (v1.7, honest manual logs) ----------

  double? dayWeight(String key) {
    final v = _day(key)['weightKg'];
    return v is num ? v.toDouble() : null;
  }

  int? dayRestHr(String key) {
    final v = _day(key)['restHr'];
    return v is num ? v.toInt() : null;
  }

  int? dayBpSys(String key) {
    final v = _day(key)['bpSys'];
    return v is num ? v.toInt() : null;
  }

  int? dayBpDia(String key) {
    final v = _day(key)['bpDia'];
    return v is num ? v.toInt() : null;
  }

  void addSteps(int delta) {
    addStepsAt(delta, at: DateTime.now());
  }

  void addStepsAt(int delta, {required DateTime at}) {
    if (delta <= 0) return;
    final d = _day(dayKey(at), create: true);
    d['steps'] = ((d['steps'] as num?)?.toInt() ?? 0) + delta;
    d['updatedAt'] = at.millisecondsSinceEpoch;
  }

  void setWater(int value) {
    final d = today();
    d['water'] = value < 0 ? 0 : (value > 24 ? 24 : value);
    d['updatedAt'] = DateTime.now().millisecondsSinceEpoch;
  }

  void logSleep(int minutes) {
    final d = today();
    d['sleepMin'] = minutes < 0 ? 0 : minutes;
    d['updatedAt'] = DateTime.now().millisecondsSinceEpoch;
  }

  /// Body vitals are honest manual logs: the app has no sensor path for
  /// them, so nothing is ever invented. Clamps keep typos from poisoning
  /// the history; the log sheets offer the same sane ranges.
  void setWeight(double kg) {
    final d = today();
    d['weightKg'] = kg.clamp(25.0, 300.0).toDouble();
    d['updatedAt'] = DateTime.now().millisecondsSinceEpoch;
  }

  void setRestHr(int bpm) {
    final d = today();
    d['restHr'] = bpm.clamp(25, 220).toInt();
    d['updatedAt'] = DateTime.now().millisecondsSinceEpoch;
  }

  /// Refuses physiologically impossible pairs (diastolic >= systolic)
  /// instead of storing a meaningless record. Clamps run after the check,
  /// so a stored pair always stays ordered.
  void setBp(int sys, int dia) {
    if (dia >= sys) return;
    final d = today();
    d['bpSys'] = sys.clamp(60, 260).toInt();
    d['bpDia'] = dia.clamp(30, 180).toInt();
    d['updatedAt'] = DateTime.now().millisecondsSinceEpoch;
  }

  void upsertDay(
    String key, {
    int steps = 0,
    int water = 0,
    int sleepMin = 0,
    double? weightKg,
    int? restHr,
    int? bpSys,
    int? bpDia,
  }) {
    final d = _day(key, create: true);
    d['steps'] = steps;
    d['water'] = water;
    d['sleepMin'] = sleepMin;
    // Body vitals only land when provided - an upsert never erases an
    // honestly logged value by accident.
    if (weightKg != null) d['weightKg'] = weightKg;
    if (restHr != null) d['restHr'] = restHr;
    if (bpSys != null && bpDia != null && bpDia < bpSys) {
      d['bpSys'] = bpSys;
      d['bpDia'] = bpDia;
    }
    d['updatedAt'] = DateTime.now().millisecondsSinceEpoch;
  }

  /// Per-event step deltas (sensor or manual) - the source of the hourly
  /// rhythm chart. Capped so the vault stays small even after months.
  void addSample(int tsMs, int delta) {
    final samples = (_doc['samples'] as List);
    samples.add({'ts': tsMs, 'delta': delta});
    if (samples.length > 2000) {
      _doc['samples'] = samples.sublist(samples.length - 2000).toList();
    }
  }

  List<Map<String, dynamic>> samplesForDay(String key) {
    final out = <Map<String, dynamic>>[];
    for (final s in (_doc['samples'] as List)) {
      final m = (s as Map).cast<String, dynamic>();
      final ts = DateTime.fromMillisecondsSinceEpoch((m['ts'] as num).toInt());
      if (dayKey(ts) == key) {
        out.add(m);
      }
    }
    return out;
  }

  void addEntry(String type, String detail) {
    final entries = (_doc['entries'] as List);
    entries.add({
      'ts': DateTime.now().millisecondsSinceEpoch,
      'type': type,
      'detail': detail,
    });
    if (entries.length > 100) {
      _doc['entries'] = entries.sublist(entries.length - 100).toList();
    }
  }

  List<HopEntry> recentEntries(int n) {
    final entries = (_doc['entries'] as List);
    final out = <HopEntry>[];
    for (var i = entries.length - 1; i >= 0 && out.length < n; i--) {
      final m = (entries[i] as Map).cast<String, dynamic>();
      out.add(HopEntry(
        DateTime.fromMillisecondsSinceEpoch((m['ts'] as num).toInt()),
        m['type'] as String? ?? 'steps',
        m['detail'] as String? ?? '',
      ));
    }
    return out;
  }

  List<DayStat> lastDays(int n) {
    final now = DateTime.now();
    final out = <DayStat>[];
    for (var i = n - 1; i >= 0; i--) {
      final d = DateTime(now.year, now.month, now.day - i);
      final key = dayKey(d);
      out.add(DayStat(
        key,
        daySteps(key),
        dayWater(key),
        daySleep(key),
        weightKg: dayWeight(key),
        restHr: dayRestHr(key),
        bpSys: dayBpSys(key),
        bpDia: dayBpDia(key),
      ));
    }
    return out;
  }

  String exportJson() {
    // Sensor baselines belong to this phone's boot session, not a backup.
    final backup = Map<String, dynamic>.from(_doc)
      ..remove('stepSensorCheckpoint');
    return jsonEncode(backup);
  }

  void importJson(String json) {
    final doc = jsonDecode(json) as Map<String, dynamic>;
    if ((doc['schema'] as num? ?? 0) != 1) {
      throw const FormatException('unsupported backup schema');
    }
    doc.remove('stepSensorCheckpoint');
    _doc = doc;
  }

  void reset() {
    _doc = _freshDoc();
    _loaded = true;
  }

  Future<void> save() {
    final snapshot = jsonEncode(_doc);
    // Serialize encrypted writes so an older slow write cannot finish last
    // and overwrite a newer checkpoint or daily total.
    final ready = _saveQueue.catchError((Object _) {});
    final next = ready.then((_) => _vault.writeData(snapshot));
    _saveQueue = next;
    return next;
  }
}
