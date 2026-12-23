// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The focused state (keyboard focus on the first link): the 2px accent
// outline at a 3px offset over the bg keyline. One focused link per golden.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/breadcrumb_samples.dart';
import 'helpers/golden_harness.dart';

void main() {
  for (final brightness in Brightness.values) {
    for (final (scaleLabel, scaler) in cloudyGoldenScales) {
      goldenTest(
        'breadcrumb focused ${brightness.name} $scaleLabel',
        fileName: 'breadcrumb_focused_${brightness.name}_$scaleLabel',
        whilePerforming: focusFirstCrumb(),
        builder: () => GoldenTestGroup(
          children: [
            cloudyScenario(
              name: 'focused',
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
