// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The hover state (a fine pointer over a shut summary: the surface-2 band
// under a text label and chevron). One hovered summary per golden.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/disclosure_samples.dart';
import 'helpers/golden_harness.dart';

void main() {
  for (final brightness in Brightness.values) {
    for (final (scaleLabel, scaler) in cloudyGoldenScales) {
      goldenTest(
        'disclosure hover ${brightness.name} $scaleLabel',
        fileName: 'disclosure_hover_${brightness.name}_$scaleLabel',
        whilePerforming: hoverSummary(find.byType(CloudyPress)),
        builder: () => GoldenTestGroup(
          children: [
            cloudyScenario(
              name: 'hover',
              brightness: brightness,
              textScaler: scaler,
              platform: TargetPlatform.macOS,
              singleGround: true,
              childBuilder: () => cloudyDisclosureSample(open: false),
            ),
          ],
        ),
      );
    }
  }
}
