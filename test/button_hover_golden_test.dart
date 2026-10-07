// The hover state (fine pointer, macOS so the ladder shows). A mouse is a
// single-pointer device, so each golden holds one hovered control; the corner
// (brightness x text scale) is part of the file name.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/src/button.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/button_samples.dart';
import 'helpers/golden_harness.dart';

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
            whilePerforming: hoverAll(find.byType(CloudyButton)),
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
