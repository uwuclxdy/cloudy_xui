// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The rest state (one selected segment, the ink pill resting on it): both
// brightnesses, both text scales, on the page and card grounds, plus one
// coarse row (iOS) at the same height.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';
import 'helpers/segmented_samples.dart';

void main() {
  goldenTest(
    'segmented control rest',
    fileName: 'segmented_static',
    builder: () => GoldenTestGroup(
      columns: 5,
      children: [
        ...cloudyCorners(
          namePrefix: 'rest',
          platform: TargetPlatform.macOS,
          childBuilder: cloudySegmentedSample,
        ),
        cloudyScenario(
          name: 'rest coarse dark 1.0x',
          brightness: Brightness.dark,
          textScaler: TextScaler.noScaling,
          platform: TargetPlatform.iOS,
          childBuilder: cloudySegmentedSample,
        ),
      ],
    ),
  );
}
