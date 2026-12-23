// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The pressed state (a touch squash on the selected segment, no hover), held
// past the spring settle. One pressed segment per golden.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';
import 'helpers/segmented_samples.dart';

void main() {
  for (final brightness in Brightness.values) {
    for (final (scaleLabel, scaler) in cloudyGoldenScales) {
      goldenTest(
        'segmented control pressed ${brightness.name} $scaleLabel',
        fileName: 'segmented_pressed_${brightness.name}_$scaleLabel',
        whilePerforming: pressSegment(find.byType(CloudyPress).at(0)),
        builder: () => GoldenTestGroup(
          children: [
            cloudyScenario(
              name: 'pressed',
              brightness: brightness,
              textScaler: scaler,
              platform: TargetPlatform.macOS,
              singleGround: true,
              childBuilder: cloudySegmentedSample,
            ),
          ],
        ),
      );
    }
  }
}
