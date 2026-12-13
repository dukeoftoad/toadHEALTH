import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'charts.dart';
import 'data.dart';
import 'icon_painter.dart';
import 'screens/log_sheets.dart';
import 'sketchy.dart';
import 'state/app_services.dart';
import 'theme.dart';
import 'toad_painter.dart';
import 'widgets.dart';

/// Body: the honest manual vitals - weight, BMI, resting heart rate and
/// blood pressure. No sensor on the pond can see these; the toad simply
/// writes down what you tell it and keeps the page sealed in the vault.
class BodyScreen extends StatefulWidget {
  const BodyScreen({super.key});

  @override
  State<BodyScreen> createState() => _BodyScreenState();
}

class _BodyScreenState extends State<BodyScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _breathe = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  )..repeat();

  @override
  void dispose() {
    _breathe.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: WavePainter(
                color: ToadColors.sun.withOpacity(0.14),
                base: 0.08,
                amp: 10,
                phase: 0.9,
              ),
            ),
          ),
          SafeArea(
            child: AnimatedBuilder(
              animation: AppServices.controller,
              builder: (context, _) {
                return ListView(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 40),
                  children: [
                    _buildHeader(),
                    const SizedBox(height: 16),
                    _buildWeightCard(),
                    const SizedBox(height: 12),
                    _buildWeightTrend(),
                    const SizedBox(height: 20),
                    SectionHeader(title: 'Heart', accent: ToadColors.coral),
                    const SizedBox(height: 10),
                    _buildRestHrCard(),
                    const SizedBox(height: 12),
                    _buildBpCard(),
                    const SizedBox(height: 16),
                    _buildDisclaimer(),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        SketchButton(
          onTap: () => Navigator.of(context).pop(),
          padding: const EdgeInsets.all(8),
          radius: 24,
          seed: 4.2,
          child: const SizedBox(
            width: 16,
            height: 16,
            child: CustomPaint(painter: _CrossPainter()),
          ),
        ),
        const SizedBox(width: 12),
        SketchIcon(
          icon: ToadIcon.scale,
          size: 26,
          color: ToadColors.toadDeep,
          seed: 3,
        ),
        const SizedBox(width: 8),
        Text('Body', style: ToadText.h1),
        const Spacer(),
        Text('the toad weighs in', style: ToadText.label),
      ],
    );
  }

  Widget _buildWeightCard() {
    final kg = HealthData.todayWeightKg;
    final bmi = bmiFor(kg, HealthData.heightCm);
    final change = HealthData.weightChange7;
    final loggedCount =
        [for (final w in HealthData.weekWeight) if (w != null) w].length;
    final changeText = kg == null
        ? 'log your first number to start the story'
        : loggedCount < 2
            ? 'your first entry - the line starts tomorrow'
            : change.abs() < 0.05
                ? 'holding steady this week'
                : change < 0
                    ? '${change.abs().toStringAsFixed(1)} kg lighter this week'
                    : '${change.toStringAsFixed(1)} kg heavier this week';
    return SketchCard(
      seed: 2.2,
      padding: const EdgeInsets.all(18),
      child: Column(
        children: [
          Row(
            children: [
              SizedBox(
                width: 86,
                height: 86,
                child: AnimatedBuilder(
                  animation: _breathe,
                  builder: (context, _) => CustomPaint(
                    painter: ToadPainter(
                      pose: ToadPose.idle,
                      phase: _breathe.value,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('TODAY',
                        style:
                            ToadText.label.copyWith(letterSpacing: 1.2)),
                    Text(
                      kg == null ? 'not logged' : '${fmtKg(kg)} kg',
                      style: ToadText.number.copyWith(fontSize: 34),
                    ),
                    const SizedBox(height: 2),
                    Text(changeText, style: ToadText.label),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _bmiBlock(bmi)),
              const SizedBox(width: 12),
              SketchButton(
                onTap: () => showLogWeightSheet(context, initialKg: kg),
                background: ToadColors.sun,
                borderColor: ToadColors.ink,
                padding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: 10),
                child: Text(
                  'Log weight',
                  style: TextStyle(
                    fontFamily: 'PatrickHand',
                    fontSize: 15,
                    color: ToadColors.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: SketchButton(
              onTap: _editHeight,
              background: ToadColors.paper,
              borderColor: ToadColors.inkSoft,
              padding: const EdgeInsets.symmetric(
                  horizontal: 10, vertical: 6),
              child: Text(
                'Height: ${HealthData.heightCm} cm - adjust',
                style: ToadText.label.copyWith(color: ToadColors.ink),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bmiBlock(double? bmi) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('BMI - a rough guide', style: ToadText.label),
        Text(
          bmi == null ? '-' : bmi.toStringAsFixed(1),
          style: ToadText.h2,
        ),
        Text(
          bmi == null ? 'needs a weight and your height' : bmiLabel(bmi),
          style: ToadText.label,
        ),
      ],
    );
  }

  Widget _buildWeightTrend() {
    final week = HealthData.weekWeight;
    final logged = [for (final w in week) if (w != null) w];
    if (logged.length < 2) {
      return SketchCard(
        seed: 4.4,
        padding: const EdgeInsets.all(16),
        child: Text(
          'Log at least two days of weight and the pond '
          'will draw the line between them.',
          style: ToadText.body.copyWith(color: ToadColors.inkSoft),
        ),
      );
    }
    var min = logged.reduce(math.min);
    var max = logged.reduce(math.max);
    if (max - min < 0.8) {
      // A flat week deserves a flat, honest line - give it some room.
      min -= 0.4;
      max += 0.4;
    }
    final points = <double>[];
    var carry = logged.first;
    for (final w in week) {
      carry = w ?? carry;
      points.add(
          ((carry - min) / (max - min)).clamp(0.0, 1.0).toDouble());
    }
    return SketchCard(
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
                  seed: 7),
              const SizedBox(width: 8),
              Text('this week on the scale', style: ToadText.body),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 130,
            width: double.infinity,
            child: CustomPaint(
              painter: SketchLinePainter(
                points: points,
                ink: ToadColors.ink,
                accent: ToadColors.sun,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${fmtKg(min)} - ${fmtKg(max)} kg across the week',
            style: ToadText.label,
          ),
        ],
      ),
    );
  }

  Widget _buildRestHrCard() {
    final bpm = HealthData.todayRestHr;
    final avg = HealthData.avgRestHr7;
    return SketchCard(
      seed: 5.2,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SketchIcon(
                  icon: ToadIcon.heart,
                  size: 24,
                  color: ToadColors.coral,
                  seed: 2),
              const SizedBox(width: 10),
              Text('Resting heart rate', style: ToadText.h2),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                bpm == null ? 'not logged' : '$bpm',
                style: ToadText.number.copyWith(
                    fontSize: 40, color: ToadColors.coral),
              ),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(bpm == null ? '' : 'bpm', style: ToadText.label),
              ),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('$avg', style: ToadText.h2),
                  Text('7-day average', style: ToadText.label),
                ],
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            bpm == null
                ? 'measured at rest - the pond will say more once you log it'
                : restHrLabel(bpm),
            style: ToadText.body.copyWith(color: ToadColors.inkSoft),
          ),
          const SizedBox(height: 12),
          SketchButton(
            onTap: () => showLogRestHrSheet(context, initialBpm: bpm),
            background: ToadColors.coral,
            borderColor: ToadColors.ink,
            padding: const EdgeInsets.symmetric(
                horizontal: 14, vertical: 10),
            child: Text(
              'Log resting heart rate',
              style: TextStyle(
                fontFamily: 'PatrickHand',
                fontSize: 15,
                color: ToadColors.paper,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBpCard() {
    final sys = HealthData.todayBpSys;
    final dia = HealthData.todayBpDia;
    final hasPair = sys != null && dia != null;
    return SketchCard(
      seed: 6.4,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SketchIcon(
                  icon: ToadIcon.gauge,
                  size: 24,
                  color: ToadColors.pondDeep,
                  seed: 3),
              const SizedBox(width: 10),
              Text('Blood pressure', style: ToadText.h2),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                hasPair ? '$sys / $dia' : 'not logged',
                style: ToadText.number.copyWith(
                    fontSize: 40, color: ToadColors.pondDeep),
              ),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child:
                    Text(hasPair ? 'mmHg' : '', style: ToadText.label),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            hasPair
                ? bpLabel(sys, dia)
                : 'two honest numbers, measured at rest',
            style: ToadText.body.copyWith(color: ToadColors.inkSoft),
          ),
          const SizedBox(height: 12),
          SketchButton(
            onTap: () =>
                showLogBpSheet(context, initialSys: sys, initialDia: dia),
            background: ToadColors.pondDeep,
            borderColor: ToadColors.ink,
            padding: const EdgeInsets.symmetric(
                horizontal: 14, vertical: 10),
            child: Text(
              'Log blood pressure',
              style: TextStyle(
                fontFamily: 'PatrickHand',
                fontSize: 15,
                color: ToadColors.paper,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDisclaimer() {
    return SpeechBubble(
      text: 'Body vitals are logged by hand and stay sealed in your '
          'encrypted vault. The band labels are gentle wellness guides, '
          'never a diagnosis.',
    );
  }

  Future<void> _editHeight() async {
    var selectedCm = HealthData.heightCm.clamp(100, 250).toInt();
    final result = await showDialog<int>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('Your height', style: ToadText.h2),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('$selectedCm cm',
                  style: ToadText.number.copyWith(fontSize: 30)),
              Slider(
                value: selectedCm.toDouble(),
                min: 100,
                max: 250,
                divisions: 30,
                label: '$selectedCm cm',
                onChanged: (v) =>
                    setDialogState(() => selectedCm = v.round()),
              ),
              Text(
                'Height feeds the BMI estimate. Saved only in your '
                'encrypted vault.',
                style: ToadText.label,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, selectedCm),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (!mounted || result == null) return;
    await AppServices.controller.setHeight(result);
  }
}

/// The little hand-drawn close cross, same ink as every other button.
class _CrossPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final a = size.width * 0.15;
    final b = size.width * 0.85;
    drawSketchStroke(
      canvas,
      sketchLine(Offset(a, a), Offset(b, b), seed: 1.2, amp: 0.3),
      color: ToadColors.ink,
      width: 2.0,
      ghost: false,
    );
    drawSketchStroke(
      canvas,
      sketchLine(Offset(b, a), Offset(a, b), seed: 2.1, amp: 0.3),
      color: ToadColors.ink,
      width: 2.0,
      ghost: false,
    );
  }

  @override
  bool shouldRepaint(covariant _CrossPainter oldDelegate) => false;
}
