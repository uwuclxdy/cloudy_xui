// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The CloudySelect trigger's hover state (fine pointer). A mouse is
// single-pointer, so each golden holds one hovered trigger; the corner
// (brightness x text scale) is part of the file name.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/button_samples.dart' show hoverAll;
import 'helpers/golden_harness.dart';

void _noPick(String value) {}

// The caret's colour fades on the tint clock: capture it settled, never on
// the frame the fade starts.
Interaction _hoverSettled(Finder finder) => (tester) async {
  final restore = await hoverAll(finder)(tester);
  await tester.pump(CloudyMotion.tint);
  return restore;
};

void main() {
  for (final brightness in Brightness.values) {
    for (final (scaleLabel, scaler) in cloudyGoldenScales) {
      goldenTest(
        'select trigger hover ${brightness.name} $scaleLabel',
        fileName: 'select_trigger_hover_${brightness.name}_$scaleLabel',
        whilePerforming: _hoverSettled(find.byType(CloudySelect<String>)),
        builder: () => GoldenTestGroup(
          children: [
            cloudyScenario(
              name: 'hover',
              brightness: brightness,
              textScaler: scaler,
              platform: TargetPlatform.macOS,
              singleGround: true,
              childBuilder: () => const SizedBox(
                width: 220,
                child: CloudySelect<String>(
                  value: 'Production',
                  options: [
                    CloudySelectOption(
                      value: 'Production',
                      label: 'Production',
                    ),
                  ],
                  onChanged: _noPick,
                ),
              ),
            ),
          ],
        ),
      );
    }
  }
}
