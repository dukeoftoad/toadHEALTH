import 'package:flutter_test/flutter_test.dart';
import 'package:toad_health/data/repository.dart';
import 'package:toad_health/data/vault_service.dart';
import 'package:toad_health/state/app_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('manual step tracking', () {
    test('manual entries update today, hourly rhythm and activity feed',
        () async {
      final controller = AppController(VaultService());
      await controller.load();

      await controller.addSteps(1840, manual: true);

      final today = HealthRepository.dayKey(DateTime.now());
      expect(controller.repo.daySteps(today), 1840);
      expect(controller.stepsN.value, 1840);
      expect(controller.hourly[DateTime.now().hour], 1.0);
      expect(controller.recentHops.first.type, 'steps');
      expect(controller.recentHops.first.label, '+1840 hops (logged)');

      controller.dispose();
    });

    test('invalid manual step amounts are ignored', () async {
      final controller = AppController(VaultService());
      await controller.load();

      await controller.addSteps(0, manual: true);
      await controller.addSteps(-20, manual: true);
      await controller.addSteps(100001, manual: true);

      expect(controller.stepsN.value, 0);
      expect(controller.recentHops, isEmpty);

      controller.dispose();
    });

    test('switching tracking mode persists automatic/manual preference',
        () async {
      final controller = AppController(VaultService());
      await controller.load();

      expect(controller.settings.stepTrackingEnabled, isTrue);
      await controller.setStepTrackingEnabled(false);
      expect(controller.settings.stepTrackingEnabled, isFalse);
      expect(controller.sensorStatus, contains('Manual mode'));

      await controller.setStepTrackingEnabled(true);
      expect(controller.settings.stepTrackingEnabled, isTrue);

      controller.dispose();
    });
  });
}
