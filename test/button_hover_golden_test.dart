// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The hover state (fine pointer, macOS so the ladder shows). A mouse is a
// single-pointer device, so each golden holds one hovered control; the corner
// (brightness x text scale) is part of the file name.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/src/button.dart';
import 'package:cloudy_xui/src/tokens.dart' show CloudyMotion;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/button_samples.dart';
import 'helpers/golden_harness.dart';

// `.btn`'s fill, edge and label fade on the tint clock and the hover grow
// settles on the press spring: capture both settled, never mid-run.
Interaction _hoverSettled(Finder finder) => (tester) async {
  final restore = await hoverAll(finder)(tester);
  // the press spring (380ms) outlasts the tint (120ms)
  await tester.pump(CloudyMotion.press);
  return restore;
};

void main() {
  for (final appearance in cloudyButtonAppearances) {
    final sizes = appearance == CloudyButtonAppearance.icon
        ? const [CloudyButtonSize.md]
        : cloudyButtonSizes;
    for (final size in sizes) {
      for (final brightness in Brightness.values) {
        for (final (scaleLabel, scaler) in cloudyGoldenScales) {
          goldenTest(
            '${appearance.name} ${size.name} hover '
            '${brightness.name} $scaleLabel',
            fileName:
                'button_hover_${appearance.name}_${size.name}_'
                '${brightness.name}_$scaleLabel',
            whilePerforming: _hoverSettled(find.byType(CloudyButton)),
            builder: () => GoldenTestGroup(
              children: [
                cloudyScenario(
                  name: 'hover',
                  brightness: brightness,
                  textScaler: scaler,
                  platform: TargetPlatform.macOS,
                  singleGround: true,
                  childBuilder: () =>
                      cloudyButtonSample(appearance: appearance, size: size),
                ),
              ],
            ),
          );
        }
      }
    }
  }
}
