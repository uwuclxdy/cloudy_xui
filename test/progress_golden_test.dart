// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The progress family, both brightnesses, both text scales, on the page and
// card grounds.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

void main() {
  goldenTest(
    'progress bars',
    fileName: 'progress',
    builder: () => GoldenTestGroup(
      children: [
        ...cloudyCorners(
          namePrefix: 'partial',
          childBuilder: () => const SizedBox(
            width: 200,
            child: CloudyProgress(value: 0.64, semanticLabel: 'Uploading'),
          ),
        ),
        ...cloudyCorners(
          namePrefix: 'full',
          childBuilder: () => const SizedBox(
            width: 200,
            child: CloudyProgress(value: 1, semanticLabel: 'Done'),
          ),
        ),
      ],
    ),
  );
}
