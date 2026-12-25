// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The drawn top bar on the page: a tab's large heading beside the menu button,
// the head of one thing with its mark, its meta line and the arrow of its
// details, and a bar with two actions and the filled one.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/top_bar.dart' show CloudyTopBarMenu;
import 'package:material_ui/material_ui.dart';

import 'helpers/bar_samples.dart';
import 'helpers/golden_harness.dart';
import 'helpers/setting_row_samples.dart' show windowSample;

final List<(String, CloudyTopBar)> _bars = [
  (
    'tab',
    CloudyTopBar(
      title: 'Sessions',
      end: const Text('85 tok/s'),
      actions: [
        CloudyBarItem(
          icon: CloudyIcons.search,
          label: 'Search',
          onPressed: () {},
        ),
      ],
    ),
  ),
  (
    'one thing',
    CloudyTopBar(
      title: 'Fix the login loop',
      mark: const CloudyIcon(CloudyIcons.check),
      meta: const Text('web-shop'),
      details: const SizedBox(),
      onBack: () {},
    ),
  ),
  ('actions', fullTopBar()),
];

void main() {
  goldenTest(
    'top bar, drawn',
    fileName: 'top_bar_tonal',
    builder: () => GoldenTestGroup(
      columns: 2,
      children: [
        for (final (name, bar) in _bars)
          for (final brightness in Brightness.values)
            for (final (label, scaler) in cloudyGoldenScales)
              cloudyScenario(
                name: '$name ${brightness.name} $label',
                brightness: brightness,
                textScaler: scaler,
                singleGround: true,
                childBuilder: () => windowSample(
                  320,
                  SizedBox(
                    width: 320,
                    child: CloudyTopBarMenu(
                      item: name == 'tab'
                          ? CloudyBarItem(
                              icon: CloudyIcons.menu,
                              label: 'Menu',
                              onPressed: () {},
                            )
                          : null,
                      child: bar,
                    ),
                  ),
                ),
              ),
      ],
    ),
  );
}
