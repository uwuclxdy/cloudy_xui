// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The rest states (open, the chevron turned and the body showing; shut, the
// chevron flat): both brightnesses, both text scales, on the page and card
// grounds, plus one coarse summary (iOS) at the 44px floor.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/disclosure_samples.dart';
import 'helpers/golden_harness.dart';

void main() {
  goldenTest(
    'disclosure rest',
    fileName: 'disclosure_static',
    builder: () => GoldenTestGroup(
      columns: 5,
      children: [
        ...cloudyCorners(
          namePrefix: 'open',
          platform: TargetPlatform.macOS,
          childBuilder: cloudyDisclosureSample,
        ),
        cloudyScenario(
          name: 'open coarse dark 1.0x',
          brightness: Brightness.dark,
          textScaler: TextScaler.noScaling,
          platform: TargetPlatform.iOS,
          childBuilder: cloudyDisclosureSample,
        ),
        ...cloudyCorners(
          namePrefix: 'shut',
          platform: TargetPlatform.macOS,
          childBuilder: () => cloudyDisclosureSample(open: false),
        ),
      ],
    ),
  );
}
