import 'package:flutter_test/flutter_test.dart';
import 'package:toad_health/data/models.dart';

void main() {
  group('step tracking setting', () {
    test('defaults to enabled for new and existing vaults', () {
      expect(VaultSettings().stepTrackingEnabled, isTrue);
      expect(
        VaultSettings.fromMap({
          'stepsGoal': 8000,
          'waterGoal': 8,
          'sleepGoalMin': 480,
        }).stepTrackingEnabled,
        isTrue,
      );
    });

    test('persists an explicit paused state', () {
      final settings = VaultSettings(stepTrackingEnabled: false);
      final restored = VaultSettings.fromMap(settings.toMap());

      expect(restored.stepTrackingEnabled, isFalse);
    });
  });
}
