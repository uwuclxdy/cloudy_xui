// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The hover state (a fine pointer over an unselected segment, so the surface2
// fill and text2 label show against the selected pill). One hovered segment
// per golden; the corner (brightness x text scale) is part of the file name.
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
        'segmented control hover ${brightness.name} $scaleLabel',
        fileName: 'segmented_hover_${brightness.name}_$scaleLabel',
        whilePerforming: hoverSegment(find.byType(CloudyPress).at(1)),
        builder: () => GoldenTestGroup(
          children: [
            cloudyScenario(
              name: 'hover',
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
