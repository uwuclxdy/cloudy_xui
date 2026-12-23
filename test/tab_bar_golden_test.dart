// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The tab bar off glass (Android and Linux here, and everywhere native glass
// is off): one capsule on `--bg` with its line-soft edge, four items, the
// first selected on accent-quiet, then the badged one selected (its chip's
// label on the item's own fill). Coarse (Android) and fine (Linux), both
// brightnesses, both text scales.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/bar_samples.dart';
import 'helpers/golden_harness.dart';
import 'helpers/setting_row_samples.dart' show windowSample;

Widget _bar(int selected) => windowSample(
  390,
  SizedBox(
    width: 390,
    child: CloudyTabBar(
      items: tabItems,
      selectedIndex: selected,
      onSelected: (_) {},
    ),
  ),
);

void main() {
  goldenTest(
    'tab bar, tonal',
    fileName: 'tab_bar_tonal',
    builder: () => GoldenTestGroup(
      columns: 4,
      children: [
        for (final selected in [0, 1])
          for (final (pointer, platform) in [
            ('coarse', TargetPlatform.android),
            ('fine', TargetPlatform.linux),
          ])
            for (final brightness in Brightness.values)
              for (final (label, scaler) in cloudyGoldenScales)
                cloudyScenario(
                  name: 'selected $selected $pointer ${brightness.name} $label',
                  brightness: brightness,
                  textScaler: scaler,
                  platform: platform,
                  singleGround: true,
                  childBuilder: () => _bar(selected),
                ),
      ],
    ),
  );
}
