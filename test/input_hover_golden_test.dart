// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The input hover state (fine pointer, macOS so the ladder shows). A mouse is
// single-pointer, so each golden holds one hovered input; the corner
// (brightness x text scale) is part of the file name.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/button_samples.dart' show hoverAll;
import 'helpers/golden_harness.dart';
import 'helpers/input_samples.dart';

void main() {
  for (final brightness in Brightness.values) {
    for (final (scaleLabel, scaler) in cloudyGoldenScales) {
      goldenTest(
        'input hover ${brightness.name} $scaleLabel',
        fileName: 'input_hover_${brightness.name}_$scaleLabel',
        whilePerforming: hoverAll(find.byType(CloudyInput)),
        builder: () => GoldenTestGroup(
          children: [
            cloudyScenario(
              name: 'hover',
              brightness: brightness,
              textScaler: scaler,
              platform: TargetPlatform.macOS,
              singleGround: true,
              childBuilder: () => const SizedBox(
                width: 220,
                child: InputSample(value: 'my-project'),
              ),
            ),
          ],
        ),
      );
    }
  }
}
