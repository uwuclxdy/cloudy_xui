// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The top bar off glass (Android and Linux here, and everywhere native glass
// is off): the web's slab at 52 (a 390px window) and 56 (a 900px window), the
// title, two actions and the filled CTA on its row, and `< Back` at its start
// on Linux only (Android goes back by the system back). Coarse (Android, 44px
// controls) and fine (Linux, 36px), both brightnesses, both text scales.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/bar_samples.dart';
import 'helpers/golden_harness.dart';
import 'helpers/setting_row_samples.dart' show windowSample;

Widget _bar(double width) =>
    windowSample(width, SizedBox(width: width, child: fullTopBar()));

void main() {
  goldenTest(
    'top bar, tonal',
    fileName: 'top_bar_tonal',
    builder: () => GoldenTestGroup(
      columns: 2,
      children: [
        for (final (form, width) in [('52', 390.0), ('56', 900.0)])
          for (final (pointer, platform) in [
            ('coarse', TargetPlatform.android),
            ('fine', TargetPlatform.linux),
          ])
            for (final brightness in Brightness.values)
              for (final (label, scaler) in cloudyGoldenScales)
                cloudyScenario(
                  name: '$form $pointer ${brightness.name} $label',
                  brightness: brightness,
                  textScaler: scaler,
                  platform: platform,
                  singleGround: true,
                  childBuilder: () => _bar(width),
                ),
      ],
    ),
  );
}
