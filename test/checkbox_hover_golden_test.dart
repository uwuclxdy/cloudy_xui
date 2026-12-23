// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The checkbox/radio hover state (fine pointer): the label steps to text.
// A mouse is a single-pointer device, so each golden holds one hovered control;
// the corner (brightness x text scale) is part of the file name.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/button_samples.dart' show hoverAll;
import 'helpers/golden_harness.dart';

void main() {
  const states = <(String, CloudyCheckboxVariant)>[
    ('checkbox unchecked', CloudyCheckboxVariant.checkbox),
    ('radio unchecked', CloudyCheckboxVariant.radio),
  ];
  for (final (name, variant) in states) {
    for (final brightness in Brightness.values) {
      for (final (scaleLabel, scaler) in cloudyGoldenScales) {
        goldenTest(
          '$name hover ${brightness.name} $scaleLabel',
          fileName:
              'checkbox_hover_${name.replaceAll(' ', '_')}_'
              '${brightness.name}_$scaleLabel',
          whilePerforming: hoverAll(find.byType(CloudyCheckbox)),
          builder: () => GoldenTestGroup(
            children: [
              cloudyScenario(
                name: 'hover',
                brightness: brightness,
                textScaler: scaler,
                platform: TargetPlatform.macOS,
                singleGround: true,
                childBuilder: () => CloudyCheckbox(
                  variant: variant,
                  value: false,
                  onChanged: (_) {},
                  label: variant == CloudyCheckboxVariant.radio
                      ? 'Production'
                      : 'Auto-deploy',
                ),
              ),
            ],
          ),
        );
      }
    }
  }
}
