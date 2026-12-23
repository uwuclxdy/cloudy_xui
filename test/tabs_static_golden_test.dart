// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The rest state (the first tab selected, the ink resting under it, the second
// tab's count chip at rest) and the selected chip: both brightnesses, both
// text scales, on the page and card grounds, plus one coarse row (iOS) at the
// 44px floor.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';
import 'helpers/tabs_samples.dart';

void main() {
  goldenTest(
    'underline tabs rest',
    fileName: 'tabs_static',
    builder: () => GoldenTestGroup(
      columns: 5,
      children: [
        ...cloudyCorners(
          namePrefix: 'rest',
          platform: TargetPlatform.macOS,
          childBuilder: cloudyTabsSample,
        ),
        cloudyScenario(
          name: 'rest coarse dark 1.0x',
          brightness: Brightness.dark,
          textScaler: TextScaler.noScaling,
          platform: TargetPlatform.iOS,
          childBuilder: cloudyTabsSample,
        ),
        ...cloudyCorners(
          namePrefix: 'chip selected',
          platform: TargetPlatform.macOS,
          childBuilder: () => cloudyTabsSample(selectedIndex: 1),
        ),
      ],
    ),
  );
}
