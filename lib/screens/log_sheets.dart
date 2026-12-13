import 'package:flutter/material.dart';

import '../data.dart';
import '../state/app_services.dart';
import '../theme.dart';
import '../widgets.dart';

/// Bottom sheets for honest manual logging (used on devices without the
/// hardware step sensor, and for anything the sensor cannot see).

Future<void> showLogStepsSheet(BuildContext context) async {
  String stepEntry = '500';
  final entryController = TextEditingController(text: stepEntry);
  try {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: ToadColors.cream,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheet) {
            final hops = int.tryParse(stepEntry);
            final valid = hops != null && hops > 0 && hops <= 100000;
            return SingleChildScrollView(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  20,
                  20,
                  20 + MediaQuery.of(context).viewInsets.bottom,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Add steps', style: ToadText.h2),
                    const SizedBox(height: 4),
                    Text(
                      'Enter the steps from your walk. Use a quick amount or type an exact count.',
                      style: ToadText.label,
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      key: const ValueKey('manual-step-count'),
                      controller: entryController,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      onChanged: (value) => setSheet(() => stepEntry = value),
                      decoration: InputDecoration(
                        labelText: 'Steps walked',
                        hintText: 'e.g. 1840',
                        helperText: 'Enter 1 to 100,000 steps',
                        filled: true,
                        fillColor: ToadColors.paper,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final v in const [100, 250, 500, 1000, 2500])
                          SketchButton(
                            onTap: () => setSheet(() {
                              stepEntry = '$v';
                              entryController.text = stepEntry;
                            }),
                            background: stepEntry == '$v'
                                ? ToadColors.toadLight
                                : ToadColors.paper,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            child: Text(
                              '+$v',
                              style: TextStyle(
                                fontFamily: 'PatrickHand',
                                fontSize: 15,
                                color: ToadColors.ink,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    SketchButton(
                      onTap: valid
                          ? () {
                              AppServices.controller.addSteps(
                                hops!,
                                manual: true,
                              );
                              Navigator.of(context).pop();
                            }
                          : null,
                      background: valid ? ToadColors.toad : ToadColors.inkSoft,
                      borderColor: ToadColors.toadDeep,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Center(
                        child: Text(
                          valid
                              ? 'Add ${fmtNumber(hops)} steps'
                              : 'Enter a valid step count',
                          style: TextStyle(
                            fontFamily: 'PatrickHand',
                            fontSize: 16,
                            color: ToadColors.paper,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  } finally {
    entryController.dispose();
  }
}
Future<void> showLogSleepSheet(BuildContext context) async {
  int hours = 7;
  int minutes = 30;
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: ToadColors.cream,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) {
      return StatefulBuilder(
        builder: (context, setSheet) {
          return Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Log last night', style: ToadText.h2),
                const SizedBox(height: 4),
                Text('rest is real data too', style: ToadText.label),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SketchButton(
                      onTap: () =>
                          setSheet(() => hours = (hours - 1).clamp(0, 16)),
                      padding: const EdgeInsets.all(10),
                      radius: 20,
                      child: Text(
                        '-',
                        style: TextStyle(
                            fontFamily: 'Caveat',
                            fontSize: 20,
                            color: ToadColors.ink),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Text('$hours h', style: ToadText.h1),
                    const SizedBox(width: 14),
                    SketchButton(
                      onTap: () =>
                          setSheet(() => hours = (hours + 1).clamp(0, 16)),
                      padding: const EdgeInsets.all(10),
                      radius: 20,
                      child: Text(
                        '+',
                        style: TextStyle(
                            fontFamily: 'Caveat',
                            fontSize: 20,
                            color: ToadColors.ink),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SketchButton(
                      onTap: () => setSheet(
                          () => minutes = ((minutes - 15) % 60 + 60) % 60),
                      padding: const EdgeInsets.all(10),
                      radius: 20,
                      child: Text(
                        '-',
                        style: TextStyle(
                            fontFamily: 'Caveat',
                            fontSize: 20,
                            color: ToadColors.ink),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Text('${minutes.toString().padLeft(2, '0')} m',
                        style: ToadText.h1),
                    const SizedBox(width: 14),
                    SketchButton(
                      onTap: () => setSheet(() => minutes = (minutes + 15) % 60),
                      padding: const EdgeInsets.all(10),
                      radius: 20,
                      child: Text(
                        '+',
                        style: TextStyle(
                            fontFamily: 'Caveat',
                            fontSize: 20,
                            color: ToadColors.ink),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SketchButton(
                  onTap: () {
                    AppServices.controller.logSleep(hours * 60 + minutes);
                    Navigator.of(context).pop();
                  },
                  background: ToadColors.moss,
                  borderColor: ToadColors.ink,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Center(
                    child: Text(
                      'Save ${hours}h ${minutes.toString().padLeft(2, '0')}m',
                      style: TextStyle(
                        fontFamily: 'PatrickHand',
                        fontSize: 16,
                        color: ToadColors.cream,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
              ],
            ),
          );
        },
      );
    },
  );
}

/// Weight (v1.7): one honest number a day, one decimal at a time.
Future<void> showLogWeightSheet(BuildContext context,
    {double? initialKg}) async {
  double kg = (initialKg ?? 70.0).clamp(25.0, 300.0);
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: ToadColors.cream,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) {
      return StatefulBuilder(
        builder: (context, setSheet) {
          // Keep the value at one honest decimal through every tap, so
          // float noise never leaks into the vault.
          double step(double delta) =>
              (((kg + delta) * 10).round() / 10).clamp(25.0, 300.0);
          return Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Log weight', style: ToadText.h2),
                const SizedBox(height: 4),
                Text('one honest number, sealed in the vault',
                    style: ToadText.label),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SketchButton(
                      onTap: () => setSheet(() => kg = step(-1)),
                      padding: const EdgeInsets.all(10),
                      radius: 20,
                      child: Text(
                        '-',
                        style: TextStyle(
                            fontFamily: 'Caveat',
                            fontSize: 20,
                            color: ToadColors.ink),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Text('${kg.toStringAsFixed(1)} kg', style: ToadText.h1),
                    const SizedBox(width: 14),
                    SketchButton(
                      onTap: () => setSheet(() => kg = step(1)),
                      padding: const EdgeInsets.all(10),
                      radius: 20,
                      child: Text(
                        '+',
                        style: TextStyle(
                            fontFamily: 'Caveat',
                            fontSize: 20,
                            color: ToadColors.ink),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SketchButton(
                      onTap: () => setSheet(() => kg = step(-0.1)),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      radius: 18,
                      child: Text(
                        '-0.1',
                        style: TextStyle(
                            fontFamily: 'Caveat',
                            fontSize: 17,
                            color: ToadColors.ink),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Text('fine tune', style: ToadText.label),
                    const SizedBox(width: 14),
                    SketchButton(
                      onTap: () => setSheet(() => kg = step(0.1)),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      radius: 18,
                      child: Text(
                        '+0.1',
                        style: TextStyle(
                            fontFamily: 'Caveat',
                            fontSize: 17,
                            color: ToadColors.ink),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SketchButton(
                  onTap: () {
                    AppServices.controller.setWeight(kg);
                    Navigator.of(context).pop();
                  },
                  background: ToadColors.sun,
                  borderColor: ToadColors.ink,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Center(
                    child: Text(
                      'Save ${kg.toStringAsFixed(1)} kg',
                      style: TextStyle(
                        fontFamily: 'PatrickHand',
                        fontSize: 16,
                        color: ToadColors.ink,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
              ],
            ),
          );
        },
      );
    },
  );
}

/// Resting heart rate (v1.7): measured at rest, logged by hand.
Future<void> showLogRestHrSheet(BuildContext context, {int? initialBpm}) async {
  int bpm = (initialBpm ?? 62).clamp(25, 220);
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: ToadColors.cream,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) {
      return StatefulBuilder(
        builder: (context, setSheet) {
          return Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Log resting heart rate', style: ToadText.h2),
                const SizedBox(height: 4),
                Text('measured at rest, not mid-hop', style: ToadText.label),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SketchButton(
                      onTap: () =>
                          setSheet(() => bpm = (bpm - 1).clamp(25, 220)),
                      padding: const EdgeInsets.all(10),
                      radius: 20,
                      child: Text(
                        '-',
                        style: TextStyle(
                            fontFamily: 'Caveat',
                            fontSize: 20,
                            color: ToadColors.ink),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Text('$bpm bpm', style: ToadText.h1),
                    const SizedBox(width: 14),
                    SketchButton(
                      onTap: () =>
                          setSheet(() => bpm = (bpm + 1).clamp(25, 220)),
                      padding: const EdgeInsets.all(10),
                      radius: 20,
                      child: Text(
                        '+',
                        style: TextStyle(
                            fontFamily: 'Caveat',
                            fontSize: 20,
                            color: ToadColors.ink),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final v in const [50, 55, 60, 65, 70, 75, 80])
                      SketchButton(
                        onTap: () => setSheet(() => bpm = v),
                        background:
                            bpm == v ? ToadColors.toadLight : ToadColors.paper,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        child: Text(
                          '$v',
                          style: TextStyle(
                            fontFamily: 'PatrickHand',
                            fontSize: 15,
                            color: ToadColors.ink,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                SketchButton(
                  onTap: () {
                    AppServices.controller.setRestHr(bpm);
                    Navigator.of(context).pop();
                  },
                  background: ToadColors.coral,
                  borderColor: ToadColors.ink,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Center(
                    child: Text(
                      'Save $bpm bpm',
                      style: TextStyle(
                        fontFamily: 'PatrickHand',
                        fontSize: 16,
                        color: ToadColors.paper,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
              ],
            ),
          );
        },
      );
    },
  );
}

/// Blood pressure (v1.7): two honest numbers, logged as a pair.
Future<void> showLogBpSheet(BuildContext context,
    {int? initialSys, int? initialDia}) async {
  int sys = (initialSys ?? 120).clamp(60, 260);
  int dia = (initialDia ?? 78).clamp(30, 180);
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: ToadColors.cream,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) {
      return StatefulBuilder(
        builder: (context, setSheet) {
          final valid = dia < sys;
          return Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Log blood pressure', style: ToadText.h2),
                const SizedBox(height: 4),
                Text('measured at rest, both numbers', style: ToadText.label),
                const SizedBox(height: 12),
                Text('top (systolic)',
                    style: ToadText.label, textAlign: TextAlign.center),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SketchButton(
                      onTap: () =>
                          setSheet(() => sys = (sys - 1).clamp(60, 260)),
                      padding: const EdgeInsets.all(10),
                      radius: 20,
                      child: Text(
                        '-',
                        style: TextStyle(
                            fontFamily: 'Caveat',
                            fontSize: 20,
                            color: ToadColors.ink),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Text('$sys', style: ToadText.h1),
                    const SizedBox(width: 14),
                    SketchButton(
                      onTap: () =>
                          setSheet(() => sys = (sys + 1).clamp(60, 260)),
                      padding: const EdgeInsets.all(10),
                      radius: 20,
                      child: Text(
                        '+',
                        style: TextStyle(
                            fontFamily: 'Caveat',
                            fontSize: 20,
                            color: ToadColors.ink),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text('bottom (diastolic)',
                    style: ToadText.label, textAlign: TextAlign.center),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SketchButton(
                      onTap: () =>
                          setSheet(() => dia = (dia - 1).clamp(30, 180)),
                      padding: const EdgeInsets.all(10),
                      radius: 20,
                      child: Text(
                        '-',
                        style: TextStyle(
                            fontFamily: 'Caveat',
                            fontSize: 20,
                            color: ToadColors.ink),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Text('$dia', style: ToadText.h1),
                    const SizedBox(width: 14),
                    SketchButton(
                      onTap: () =>
                          setSheet(() => dia = (dia + 1).clamp(30, 180)),
                      padding: const EdgeInsets.all(10),
                      radius: 20,
                      child: Text(
                        '+',
                        style: TextStyle(
                            fontFamily: 'Caveat',
                            fontSize: 20,
                            color: ToadColors.ink),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SketchButton(
                  onTap: valid
                      ? () {
                          AppServices.controller.setBp(sys, dia);
                          Navigator.of(context).pop();
                        }
                      : null,
                  background:
                      valid ? ToadColors.pondDeep : ToadColors.inkSoft,
                  borderColor: ToadColors.ink,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Center(
                    child: Text(
                      'Save $sys/$dia mmHg',
                      style: TextStyle(
                        fontFamily: 'PatrickHand',
                        fontSize: 16,
                        color: ToadColors.paper,
                      ),
                    ),
                  ),
                ),
                if (!valid) ...[
                  const SizedBox(height: 8),
                  Text(
                    'the bottom number must sit below the top one',
                    style: ToadText.label,
                    textAlign: TextAlign.center,
                  ),
                ],
                const SizedBox(height: 6),
              ],
            ),
          );
        },
      );
    },
  );
}
