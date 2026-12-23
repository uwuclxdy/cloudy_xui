// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The hover state (a fine pointer over the first link, its label in text
// beside the text-3 rest of the trail). One hovered link per golden.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/breadcrumb_samples.dart';
import 'helpers/golden_harness.dart';

void main() {
  for (final brightness in Brightness.values) {
    for (final (scaleLabel, scaler) in cloudyGoldenScales) {
      goldenTest(
        'breadcrumb hover ${brightness.name} $scaleLabel',
        fileName: 'breadcrumb_hover_${brightness.name}_$scaleLabel',
        whilePerforming: hoverCrumb(find.byType(CloudyPress).first),
        builder: () => GoldenTestGroup(
          children: [
            cloudyScenario(
              name: 'hover',
              brightness: brightness,
              textScaler: scaler,
              platform: TargetPlatform.macOS,
              singleGround: true,
              childBuilder: cloudyBreadcrumbSample,
            ),
          ],
        ),
      );
    }
  }
}
