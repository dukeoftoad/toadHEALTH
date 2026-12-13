import 'package:flutter_test/flutter_test.dart';
import 'package:toad_health/data.dart';
import 'package:toad_health/data/repository.dart';
import 'package:toad_health/data/vault_service.dart';
import 'package:toad_health/state/app_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // A fresh VaultService is never unlocked, so its read/write paths are
  // honest no-ops: the repository runs fully in memory with zero platform
  // channels - exactly what these logic tests need.
  HealthRepository freshRepo() => HealthRepository(VaultService());

  String today() => HealthRepository.dayKey(DateTime.now());

  group('body metric day records', () {
    test('a fresh day has no body vitals', () async {
      final repo = freshRepo();
      await repo.load();
      final key = today();
      expect(repo.dayWeight(key), isNull);
      expect(repo.dayRestHr(key), isNull);
      expect(repo.dayBpSys(key), isNull);
      expect(repo.dayBpDia(key), isNull);
    });

    test('weight lands on today and clamps typos', () async {
      final repo = freshRepo();
      await repo.load();
      repo.setWeight(72.4);
      expect(repo.dayWeight(today()), 72.4);
      repo.setWeight(500);
      expect(repo.dayWeight(today()), 300.0);
      repo.setWeight(3);
      expect(repo.dayWeight(today()), 25.0);
    });

    test('resting heart rate clamps into a sane band', () async {
      final repo = freshRepo();
      await repo.load();
      repo.setRestHr(62);
      expect(repo.dayRestHr(today()), 62);
      repo.setRestHr(400);
      expect(repo.dayRestHr(today()), 220);
    });

    test('an impossible blood pressure pair is refused', () async {
      final repo = freshRepo();
      await repo.load();
      repo.setBp(120, 125);
      expect(repo.dayBpSys(today()), isNull);
      repo.setBp(118, 76);
      expect(repo.dayBpSys(today()), 118);
      expect(repo.dayBpDia(today()), 76);
    });

    test('lastDays carries the body vitals into week aggregates', () async {
      final repo = freshRepo();
      await repo.load();
      repo.setWeight(71.2);
      repo.setRestHr(58);
      repo.setBp(116, 74);
      final week = repo.lastDays(7);
      expect(week.last.date, today());
      expect(week.last.weightKg, 71.2);
      expect(week.last.restHr, 58);
      expect(week.last.bpSys, 116);
      expect(week.last.bpDia, 74);
      expect(week.first.weightKg, isNull);
    });

    test('body vitals survive a backup round-trip', () async {
      final repo = freshRepo();
      await repo.load();
      repo.setWeight(68.9);
      repo.setRestHr(55);
      final json = repo.exportJson();
      final restored = freshRepo();
      await restored.load();
      restored.importJson(json);
      expect(restored.dayWeight(today()), 68.9);
      expect(restored.dayRestHr(today()), 55);
    });
  });

  group('bmi and honest labels', () {
    test('bmi math', () {
      expect(bmiFor(null, 175), isNull);
      expect(bmiFor(70, 0), isNull);
      expect(bmiFor(70, 175)!, closeTo(22.9, 0.05));
    });

    test('bmi bands', () {
      expect(bmiLabel(bmiFor(45, 175)!), 'below the healthy band');
      expect(bmiLabel(bmiFor(70, 175)!), 'in the healthy band');
      expect(bmiLabel(bmiFor(85, 175)!), 'above the healthy band');
      expect(bmiLabel(bmiFor(110, 175)!), 'well above the healthy band');
    });

    test('resting heart rate bands', () {
      expect(restHrLabel(52), contains('relaxed'));
      expect(restHrLabel(64), contains('healthy'));
      expect(restHrLabel(96), contains('doctor'));
    });

    test('blood pressure bands', () {
      expect(bpLabel(112, 72), 'in the healthy range');
      expect(bpLabel(126, 78), 'slightly elevated');
      expect(bpLabel(136, 84), contains('stage 1'));
      expect(bpLabel(150, 95), contains('stage 2'));
      expect(bpLabel(185, 125), contains('medical advice'));
    });
  });

  group('controller mutations', () {
    test('weight, height, resting hr and bp flow through the controller',
        () async {
      final controller = AppController(VaultService());
      await controller.load();

      await controller.setWeight(72.8);
      expect(controller.todayWeightKg, 72.8);
      expect(controller.weightN.value, 72.8);

      await controller.setHeight(182);
      expect(controller.settings.heightCm, 182);

      await controller.setRestHr(61);
      expect(controller.todayRestHr, 61);
      expect(controller.avgRestHr7, 61);

      await controller.setBp(120, 125);
      expect(controller.todayBpSys, isNull);
      await controller.setBp(118, 76);
      expect(controller.todayBpSys, 118);
      expect(controller.todayBpDia, 76);

      // The activity feed remembers the honest logs.
      final types = controller.recentHops.map((e) => e.type).toSet();
      expect(types, containsAll(<String>['body', 'heart']));

      controller.dispose();
    });

    test('the demo pond fills body vitals too', () async {
      final controller = AppController(VaultService());
      await controller.load();
      await controller.seedDemo();
      expect(controller.todayWeightKg, isNotNull);
      expect(controller.todayRestHr, isNotNull);
      expect(controller.todayBpSys, isNotNull);
      expect(controller.todayBpDia, lessThan(controller.todayBpSys!));
      final loggedWeek = controller.weekWeight.whereType<double>().length;
      expect(loggedWeek, 7);
      controller.dispose();
    });
  });
}
