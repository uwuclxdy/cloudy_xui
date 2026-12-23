// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The keycap family: a row of key chips, both brightnesses, both text scales,
// on the page and card grounds.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

void main() {
  goldenTest(
    'keycap row',
    fileName: 'keycap',
    builder: () => GoldenTestGroup(
      children: [
        ...cloudyCorners(
          namePrefix: 'keys',
          childBuilder: () => const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CloudyKeycap(label: 'Ctrl'),
              SizedBox(width: CloudySpace.s2),
              CloudyKeycap(label: 'K'),
            ],
          ),
        ),
      ],
    ),
  );
}
