// The focused state (keyboard focus on an inactive row): the 2px accent ring
// at a 3px offset over the bg keyline, inside the list's own inset. One
// focused row per golden.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';
import 'helpers/nav_rail_samples.dart';

/// Focuses the second row's own node under the traditional highlight mode
/// (the web's `:focus-visible`).
Interaction _focusRow() => (tester) async {
  FocusManager.instance.highlightStrategy =
      FocusHighlightStrategy.alwaysTraditional;
  tester
      .widget<CloudyPress>(find.byType(CloudyPress).at(1))
      .focusNode
      .requestFocus();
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
        whilePerforming: _focusRow(),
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
  }
}
