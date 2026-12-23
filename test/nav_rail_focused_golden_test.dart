// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The focused state (keyboard focus on an inactive row): the 2px accent ring
// at a 3px offset over the bg keyline, inside the list's own inset. One
// focused row per golden. The head's two targets: the chevron's ring inside its
// box with no keyline, the wordmark link's outside on the keyline.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';
import 'helpers/nav_rail_samples.dart';

/// Focuses [press]'s own node under the traditional highlight mode (the web's
/// `:focus-visible`).
Interaction _focus(Finder press) => (tester) async {
  FocusManager.instance.highlightStrategy =
      FocusHighlightStrategy.alwaysTraditional;
  tester.widget<CloudyPress>(press).focusNode.requestFocus();
  await tester.pumpAndSettle();
  return () async {
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
  };
};

void main() {
  for (final brightness in Brightness.values) {
    for (final (scaleLabel, scaler) in cloudyGoldenScales) {
      goldenTest(
        'nav rail focused ${brightness.name} $scaleLabel',
        fileName: 'nav_rail_focused_${brightness.name}_$scaleLabel',
        whilePerforming: _focus(find.byType(CloudyPress).at(1)),
        builder: () => GoldenTestGroup(
          children: [
            cloudyScenario(
              name: 'focused',
              brightness: brightness,
              textScaler: scaler,
              platform: TargetPlatform.macOS,
              singleGround: true,
              childBuilder: cloudyNavRailSample,
            ),
          ],
        ),
      );
    }
    for (final (target, press) in [
      ('chevron', find.byKey(const ValueKey('cloudyNavCollapse'))),
      ('link', find.byType(CloudyPress).first),
    ]) {
      goldenTest(
        'nav rail $target focused ${brightness.name}',
        fileName: 'nav_rail_head_focused_${target}_${brightness.name}',
        whilePerforming: _focus(press),
        builder: () => GoldenTestGroup(
          children: [
            cloudyScenario(
              name: '$target focused',
              brightness: brightness,
              textScaler: TextScaler.noScaling,
              platform: TargetPlatform.macOS,
              singleGround: true,
              childBuilder: cloudyNavRailHeadSample,
            ),
          ],
        ),
      );
    }
  }
}
