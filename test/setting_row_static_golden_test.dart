// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The setting rows at rest: the four-row card, the header/footer card and the
// slider card, beside the text on a fine pointer (macOS) and under 768px (a
// switch still trailing, the rest stacked), both
// brightnesses, both text scales, on the page; one coarse (iOS) card shows the
// 44x26 switch.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';
import 'helpers/setting_row_samples.dart';

Widget _both() => Column(
  mainAxisSize: MainAxisSize.min,
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    settingRowsSample(),
    const SizedBox(height: 20),
    settingCardSample(),
    const SizedBox(height: 20),
    settingSliderSample(),
  ],
);

void main() {
  goldenTest(
    'setting rows at rest',
    fileName: 'setting_row_static',
    builder: () => GoldenTestGroup(
      columns: 4,
      children: [
        for (final stacked in [false, true])
          for (final brightness in Brightness.values)
            for (final (label, scaler) in cloudyGoldenScales)
              cloudyScenario(
                name:
                    '${stacked ? 'stacked' : 'wide'} ${brightness.name} $label',
                brightness: brightness,
                textScaler: scaler,
                platform: TargetPlatform.macOS,
                singleGround: true,
                childBuilder: () => windowSample(stacked ? 700 : 1280, _both()),
              ),
        cloudyScenario(
          name: 'coarse dark 1.0x',
          brightness: Brightness.dark,
          textScaler: TextScaler.noScaling,
          platform: TargetPlatform.iOS,
          singleGround: true,
          childBuilder: () => windowSample(1280, settingRowsSample()),
        ),
      ],
    ),
  );
}
