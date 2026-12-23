// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The eyebrow label in both tones, both brightnesses, both text scales, on the
// page and card grounds.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';

import 'helpers/golden_harness.dart';

void main() {
  goldenTest(
    'label tones',
    fileName: 'label',
    builder: () => GoldenTestGroup(
      children: [
        for (final tone in CloudyLabelTone.values)
          ...cloudyCorners(
            namePrefix: tone.name,
            childBuilder: () => CloudyLabel('Components', tone: tone),
          ),
      ],
    ),
  );
}
