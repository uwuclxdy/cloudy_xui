// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The pointer trail mid-stroke, per theme, once over the page ground's button
// and once over the card ground's: the mouse sweeps across the button, so the
// halo sits at its peak over the control with the comet's tail behind the
// pointer. Each ground holds its own trail, drawn inside its own box, so the
// other ground shows the screen the trail leaves alone.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'dart:math' as math;

import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

Widget _sample() => SizedBox(
  width: 280,
  height: 96,
  child: CloudyPointerTrail(
    child: Align(
      alignment: const Alignment(0.5, 0),
      child: CloudyButton(label: 'Deploy', onPressed: () {}),
    ),
  ),
);

// Sweeps the mouse across the button on one ground ([at] 0 the page, 1 the
// card): two frames in from the left, then thirteen across the button, past
// the halo's 180ms arrival and inside the comet's 260ms tail.
Interaction _sweep(int at) => (tester) async {
  final button = tester.getRect(find.byType(CloudyButton).at(at));
  final start = button.centerLeft - const Offset(48, 10);
  final enter = button.centerLeft + const Offset(4, 0);
  final leave = button.centerRight - const Offset(4, 0);
  final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await gesture.addPointer(location: start);
  const frame = Duration(milliseconds: 16);
  await gesture.moveTo(start);
  await tester.pump(frame);
  for (var i = 1; i <= 2; i++) {
    await gesture.moveTo(Offset.lerp(start, enter, i / 2)!);
    await tester.pump(frame);
  }
  for (var i = 1; i <= 13; i++) {
    final t = i / 13;
    await gesture.moveTo(
      Offset.lerp(enter, leave, t)! + Offset(0, 6 * math.sin(t * math.pi)),
    );
    await tester.pump(frame);
  }
  return gesture.removePointer;
};

void main() {
  for (final brightness in Brightness.values) {
    for (final (ground, at) in [('page', 0), ('card', 1)]) {
      goldenTest(
        'pointer trail ${brightness.name} over the $ground',
        fileName: 'pointer_trail_${brightness.name}_$ground',
        whilePerforming: _sweep(at),
        builder: () => GoldenTestGroup(
          children: [
            cloudyScenario(
              name: 'mid-stroke',
              brightness: brightness,
              textScaler: TextScaler.noScaling,
              platform: TargetPlatform.macOS,
              childBuilder: _sample,
            ),
          ],
        ),
      );
    }
  }
}
