// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The hover state (a fine pointer over an inactive row: the surface-2 band, a
// text-2 label and a text-3 dot beside the active row). One hovered row per
// golden, and the chevron's own hover: text-2 on the surface-2 box.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';
import 'helpers/nav_rail_samples.dart';

void main() {
  for (final brightness in Brightness.values) {
    for (final (scaleLabel, scaler) in cloudyGoldenScales) {
      goldenTest(
        'nav rail hover ${brightness.name} $scaleLabel',
        fileName: 'nav_rail_hover_${brightness.name}_$scaleLabel',
        whilePerforming: hoverNavRow(find.byType(CloudyPress).at(1)),
        builder: () => GoldenTestGroup(
          children: [
            cloudyScenario(
              name: 'hover',
              brightness: brightness,
              textScaler: scaler,
              platform: TargetPlatform.macOS,
              singleGround: true,
              childBuilder: cloudyNavRailSample,
            ),
          ],
        ),
      );
    }
    goldenTest(
      'nav rail chevron hover ${brightness.name}',
      fileName: 'nav_rail_head_hover_${brightness.name}',
      whilePerforming: hoverNavRow(
        find.byKey(const ValueKey('cloudyNavCollapse')),
      ),
      builder: () => GoldenTestGroup(
        children: [
          cloudyScenario(
            name: 'chevron hover',
            brightness: brightness,
            textScaler: TextScaler.noScaling,
            platform: TargetPlatform.macOS,
            singleGround: true,
            childBuilder: cloudyNavRailHeadSample,
          ),
        ],
      ),
    );
  }
}
