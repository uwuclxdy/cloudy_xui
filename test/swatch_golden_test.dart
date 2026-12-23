// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The swatch family: five pickable colours with their labels, both
// brightnesses, both text scales, on the page and card grounds.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

void main() {
  goldenTest(
    'swatches',
    fileName: 'swatch',
    builder: () => GoldenTestGroup(
      children: [
        ...cloudyCorners(
          namePrefix: 'palette',
          childBuilder: () => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CloudySwatch(color: cloudyMocha.accent, label: '--accent'),
              const SizedBox(width: CloudySpace.s3),
              CloudySwatch(color: cloudyMocha.success, label: '--success'),
              const SizedBox(width: CloudySpace.s3),
              CloudySwatch(color: cloudyMocha.accent2, label: '--accent-2'),
            ],
          ),
        ),
      ],
    ),
  );
}
