// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The rest state (two links in text-3, the current page in text, the `›`
// separators on text-4): both brightnesses, both text scales, on the page and
// card grounds, plus one coarse row (iOS) at the same 18.6px line.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/breadcrumb_samples.dart';
import 'helpers/golden_harness.dart';

void main() {
  goldenTest(
    'breadcrumb rest',
    fileName: 'breadcrumb_static',
    builder: () => GoldenTestGroup(
      columns: 5,
      children: [
        ...cloudyCorners(
          namePrefix: 'rest',
          platform: TargetPlatform.macOS,
          childBuilder: cloudyBreadcrumbSample,
        ),
        cloudyScenario(
          name: 'rest coarse dark 1.0x',
          brightness: Brightness.dark,
          textScaler: TextScaler.noScaling,
          platform: TargetPlatform.iOS,
          childBuilder: cloudyBreadcrumbSample,
        ),
      ],
    ),
  );
}
