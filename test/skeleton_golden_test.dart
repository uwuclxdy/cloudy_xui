// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The skeleton family, both brightnesses, both text scales, on the page and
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
    'skeleton blocks',
    fileName: 'skeleton',
    builder: () => GoldenTestGroup(
      children: [
        ...cloudyCorners(
          namePrefix: 'blocks',
          childBuilder: () => const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CloudySkeleton(width: 200, height: 14),
              SizedBox(height: CloudySpace.s2),
              CloudySkeleton(width: 120, height: 14),
            ],
          ),
        ),
      ],
    ),
  );
}
