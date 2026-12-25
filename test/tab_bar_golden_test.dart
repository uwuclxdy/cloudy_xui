// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The drawn tab bar: a block on the page with the open tab on its tile, beside
// a tab with something waiting in it, then that one open.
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
    'tab bar, drawn',
    fileName: 'tab_bar_tonal',
    builder: () => GoldenTestGroup(
      columns: 2,
      children: [
        for (final selected in [0, 1])
          for (final brightness in Brightness.values)
            for (final (label, scaler) in cloudyGoldenScales)
              cloudyScenario(
                name: 'selected $selected ${brightness.name} $label',
                brightness: brightness,
                textScaler: scaler,
                singleGround: true,
                childBuilder: () => _bar(selected),
              ),
      ],
    ),
  );
}
