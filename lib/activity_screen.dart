import 'package:flutter/material.dart';

import 'charts.dart';
import 'data.dart';
import 'icon_painter.dart';
import 'screens/log_sheets.dart';
import 'state/app_controller.dart';
import 'state/app_services.dart';
import 'theme.dart';
import 'toad_painter.dart';
import 'widgets.dart';

/// Motion: real steps from the hardware sensor (or honest manual logs),
/// real distance and energy estimates computed from them, a real hourly
/// rhythm chart, and the real activity feed from the encrypted vault.
class ActivityScreen extends StatefulWidget {
  const ActivityScreen({super.key});

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _walk = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  bool _run = false;

  @override
  void dispose() {
    _walk.dispose();
    super.dispose();
  }

  void _toggle(bool run) {
    setState(() {
      _run = run;
      _walk.duration = Duration(milliseconds: run ? 480 : 900);
      _walk.value = 0;
      _walk.repeat();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: WavePainter(
                color: ToadColors.toadLight.withOpacity(0.25),
                base: 0.08,
                amp: 10,
                phase: 1.4,
              ),
            ),
          ),
          SafeArea(
            child: AnimatedBuilder(
              animation: AppServices.controller,
              builder: (context, _) {
                return ListView(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 130),
                  children: [
                    Row(
                      children: [
                        SketchIcon(
                          icon: ToadIcon.run,
                          size: 26,
                          color: ToadColors.toadDeep,
                          seed: 3,
                        ),
                        const SizedBox(width: 8),
                        Text('Motion', style: ToadText.h1),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text('every hop counts', style: ToadText.label),
                    ),
                    const SizedBox(height: 16),
                    SketchCard(
                      seed: 2.2,
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        children: [
                          SizedBox(
                            width: 210,
                            height: 195,
                            child: AnimatedBuilder(
                              animation: _walk,
                              builder: (context, _) {
                                return CustomPaint(
                                  painter: ToadPainter(
                                    pose: _run ? ToadPose.run : ToadPose.walk,
                                    phase: _walk.value,
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _modeButton(ToadIcon.walk, 'Walk', !_run,
                                  () => _toggle(false)),
                              const SizedBox(width: 10),
                              _modeButton(ToadIcon.run, 'Run', _run,
                                  () => _toggle(true)),
                            ],
                          ),
                          const SizedBox(height: 12),
                          SketchButton(
                            onTap: () => showLogStepsSheet(context),
                            background: ToadColors.toadLight,
                            borderColor: ToadColors.toadDeep,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 10),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SketchIcon(
                                  icon: ToadIcon.paws,
                                  size: 20,
                                  color: ToadColors.toadDeep,
                                  seed: 21,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  AppServices.controller.settings.stepTrackingEnabled
                                      ? 'Log a walk'
                                      : 'Add steps',
                                  style: TextStyle(
                                    fontFamily: 'PatrickHand',
                                    fontSize: 15,
                                    color: ToadColors.toadDeep,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildStepGoal(),
                    const SizedBox(height: 12),
                    _buildTrackingMode(AppServices.controller),
                    const SizedBox(height: 14),
                    _buildStats(),
                    const SizedBox(height: 14),
                    _buildTrendCard(),
                    const SizedBox(height: 20),
                    SectionHeader(
                        title: "Today's rhythm", accent: ToadColors.toad),
                    const SizedBox(height: 10),
                    SketchCard(
                      seed: 4.4,
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              SketchIcon(
                                icon: ToadIcon.chart,
                                size: 20,
                                color: ToadColors.toadDeep,
                                seed: 7,
                              ),
                              const SizedBox(width: 8),
                              Text('steps per hour', style: ToadText.body),
                            ],
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            height: 150,
                            width: double.infinity,
                            child: CustomPaint(
                              painter: SketchLinePainter(
                                points: HealthData.hourly,
                                ink: ToadColors.ink,
                                accent: ToadColors.toad,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    SectionHeader(
                        title: 'Recent hops', accent: ToadColors.toad),
                    const SizedBox(height: 10),
                    _buildRecent(),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepGoal() {
    final steps = HealthData.steps.value;
    final goal = HealthData.stepsGoal.clamp(1000, 30000);
    final progress = (steps / goal).clamp(0.0, 1.0).toDouble();
    final remaining = (goal - steps).clamp(0, goal);
    final complete = steps >= goal;

    return SketchCard(
      seed: 2.8,
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          SizedBox(
            width: 142,
            height: 142,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox.expand(
                  child: CircularProgressIndicator(
                    value: progress,
                    strokeWidth: 11,
                    backgroundColor: ToadColors.toadLight.withOpacity(0.55),
                    valueColor: AlwaysStoppedAnimation<Color>(ToadColors.toad),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('TODAY', style: ToadText.label.copyWith(letterSpacing: 1.2)),
                    Text(fmtNumber(steps), style: ToadText.number.copyWith(fontSize: 31)),
                    Text('steps', style: ToadText.label),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Daily hop goal', style: ToadText.h2),
                Text(
                  fmtNumber(goal),
                  style: ToadText.number.copyWith(fontSize: 29, color: ToadColors.toadDeep),
                ),
                const SizedBox(height: 2),
                Text(
                  complete ? 'Goal reached. Lovely hopping!' : '${fmtNumber(remaining)} steps to go',
                  style: ToadText.body.copyWith(color: ToadColors.inkSoft),
                ),
                const SizedBox(height: 12),
                SketchButton(
                  onTap: _editStepGoal,
                  background: ToadColors.toadLight.withOpacity(0.55),
                  borderColor: ToadColors.toadDeep,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.tune_rounded, size: 17, color: ToadColors.toadDeep),
                      const SizedBox(width: 5),
                      Text('Adjust goal', style: ToadText.body.copyWith(color: ToadColors.toadDeep)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _editStepGoal() async {
    var selectedGoal = AppServices.controller.settings.stepsGoal.clamp(1000, 30000);
    final result = await showDialog<int>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('Daily hop goal', style: ToadText.h2),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${fmtNumber(selectedGoal)} steps', style: ToadText.number.copyWith(fontSize: 30)),
              Slider(
                value: selectedGoal.toDouble(),
                min: 1000,
                max: 30000,
                divisions: 58,
                label: fmtNumber(selectedGoal),
                onChanged: (value) => setDialogState(
                  () => selectedGoal = (value / 500).round() * 500,
                ),
              ),
              Text('Your goal is saved only in your encrypted vault.', style: ToadText.label),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, selectedGoal),
              child: const Text('Save goal'),
            ),
          ],
        ),
      ),
    );

    if (!mounted || result == null) return;
    await AppServices.controller.updateGoals(stepsGoal: result);
  }

  Widget _buildTrackingMode(AppController controller) {
    final automatic = controller.settings.stepTrackingEnabled;
    final supported = controller.stepSensorSupported;
    final needsRetry = automatic &&
        supported &&
        !controller.sensorTracking &&
        !controller.sensorStatus.startsWith('Waiting') &&
        !controller.sensorStatus.startsWith('Starting') &&
        !controller.sensorStatus.startsWith('Checking') &&
        !controller.sensorStatus.startsWith('Hardware step counting');
    final status = automatic
        ? supported
            ? controller.sensorStatus
            : 'Automatic counting needs an Android phone. Manual step entry works on this device.'
        : 'Manual mode is on. Add the steps from each walk to update your daily total.';

    return SketchCard(
      seed: 3.4,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Step counting', style: ToadText.h2),
          const SizedBox(height: 3),
          Text(
            'Choose how your daily steps are collected.',
            style: ToadText.label,
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _modeButton(
                ToadIcon.run,
                'Automatic',
                automatic,
                () => controller.setStepTrackingEnabled(true),
                enabled: supported && !controller.sensorTransitioning,
              ),
              const SizedBox(width: 10),
              _modeButton(
                ToadIcon.paws,
                'Manual',
                !automatic,
                () => controller.setStepTrackingEnabled(false),
                enabled: !controller.sensorTransitioning,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                automatic
                    ? supported
                        ? (controller.sensorTracking
                            ? Icons.sensors_rounded
                            : Icons.sensors_off_rounded)
                        : Icons.info_outline_rounded
                    : Icons.edit_note_rounded,
                color: automatic && supported
                    ? ToadColors.toadDeep
                    : ToadColors.inkSoft,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(status, style: ToadText.body)),
            ],
          ),
          if (needsRetry)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: controller.sensorTransitioning
                    ? null
                    : controller.retrySensor,
                child: const Text('Try again'),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTrendCard() {
    final values = HealthData.weekSteps;
    final today = DateTime.now();
    final labels = [
      for (var i = 6; i >= 0; i--)
        DateTime(today.year, today.month, today.day - i),
    ];

    return SketchCard(
      seed: 4.0,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(title: 'Pond-side trends', accent: ToadColors.pond),
          const SizedBox(height: 12),
          Row(
            children: [
              _trendMetric(fmtNumber(HealthData.avgSteps7), '7-day avg'),
              const SizedBox(width: 8),
              _trendMetric(fmtNumber(HealthData.avgSteps30), '30-day avg'),
              const SizedBox(width: 8),
              _trendMetric('${HealthData.streakDays}', 'day streak'),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < values.length; i++)
                Column(
                  children: [
                    Container(
                      width: 22,
                      height: 48,
                      alignment: Alignment.bottomCenter,
                      decoration: BoxDecoration(
                        color: ToadColors.toadLight.withOpacity(0.35),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Container(
                        width: 22,
                        height: (48 * values[i].clamp(0.0, 1.0))
                            .clamp(3.0, 48.0)
                            .toDouble(),
                        decoration: BoxDecoration(
                          color: ToadColors.toad,
                          borderRadius: BorderRadius.circular(9),
                        ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      ['M', 'T', 'W', 'T', 'F', 'S', 'S'][labels[i].weekday - 1],
                      style: ToadText.label,
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            '${fmtNumber(HealthData.totalSteps30)} steps across the last 30 days',
            style: ToadText.label,
          ),
        ],
      ),
    );
  }

  Widget _trendMetric(String value, String label) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: ToadText.h2),
          ),
          Text(label, style: ToadText.label),
        ],
      ),
    );
  }

  Widget _buildStats() {
    final steps = HealthData.steps.value;
    final distanceKm = steps * 0.0007; // ~0.7 m stride, honest estimate
    final kcal = steps * 0.04; // ~0.04 kcal per step, honest estimate
    return Row(
      children: [
        _miniStat(fmtNumber(steps), 'hops today', 1.1),
        const SizedBox(width: 10),
        _miniStat('${distanceKm.toStringAsFixed(2)} km', 'distance', 2.3),
        const SizedBox(width: 10),
        _miniStat('${kcal.round()} kcal', 'est. energy', 3.5),
      ],
    );
  }

  Widget _buildRecent() {
    final hops = HealthData.recentHops;
    if (hops.isEmpty) {
      return SketchCard(
        seed: 6.0,
        child: Text(
          'No hops logged yet - take a walk, tap the toad on Home, or log '
          'one by hand. Everything lands here.',
          style: ToadText.body.copyWith(color: ToadColors.inkSoft),
        ),
      );
    }
    return Column(
      children: [
        for (var i = 0; i < hops.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SketchCard(
              seed: 6.0 + i,
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  SketchIcon(
                    icon: hops[i].icon,
                    size: 22,
                    color: ToadColors.toadDeep,
                    seed: 8.0 + i,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(hops[i].label, style: ToadText.body),
                  ),
                  Text(hops[i].time, style: ToadText.label),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _miniStat(String value, String label, double seed) {
    return Expanded(
      child: SketchCard(
        seed: seed,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value, style: ToadText.h2),
            ),
            const SizedBox(height: 2),
            Text(label, style: ToadText.label),
          ],
        ),
      ),
    );
  }

  Widget _modeButton(
    ToadIcon icon,
    String label,
    bool active,
    VoidCallback onTap, {
    bool enabled = true,
  }) {
    return SketchButton(
      onTap: enabled ? onTap : null,
      seed: label.length * 1.7,
      radius: 22,
      background: active ? ToadColors.toadLight : ToadColors.paper,
      borderColor: active ? ToadColors.toadDeep : ToadColors.ink,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SketchIcon(
            icon: icon,
            size: 20,
            color: active ? ToadColors.toadDeep : ToadColors.inkSoft,
            seed: label.length * 2.1,
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontFamily: 'PatrickHand',
              fontSize: 15,
              color: active ? ToadColors.toadDeep : ToadColors.inkSoft,
            ),
          ),
        ],
      ),
    );
  }
}
