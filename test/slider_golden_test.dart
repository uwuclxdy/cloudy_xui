// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The slider at rest, at half value, in a fixed 200px box with its readout
// beside a shorter track: both brightnesses, both text scales, on the page and
// card grounds. One golden family; sliders are covered by widget tests for
// behaviour.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

void main() {
  goldenTest(
    'slider rest',
    fileName: 'slider_static',
    builder: () => GoldenTestGroup(
      columns: 5,
      children: [
        ...cloudyCorners(
          namePrefix: 'rest',
          platform: TargetPlatform.macOS,
          childBuilder: () => SizedBox(
            width: 200,
            child: CloudySlider(value: 50, onChanged: (_) {}),
          ),
        ),
      ],
    ),
  );
}
