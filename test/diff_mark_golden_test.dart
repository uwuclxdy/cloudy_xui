// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The diff mark family: an add and a remove line, both brightnesses, both
// text scales, on the page and card grounds.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

void main() {
  goldenTest(
    'diff marks',
    fileName: 'diff_mark',
    builder: () => GoldenTestGroup(
      children: [
        ...cloudyCorners(
          namePrefix: 'pair',
          childBuilder: () => const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CloudyDiffMark(
                text: '- timeout = 30s',
                variant: CloudyDiffVariant.remove,
              ),
              CloudyDiffMark(
                text: '+ timeout = 60s',
                variant: CloudyDiffVariant.add,
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
