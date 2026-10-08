// The rest states (expanded: group labels, the active row's band and grown
// dot, a dimmed glyph; folded: the 66px rail, every dot 6px, the active
// row's band as its pill): both brightnesses, both text scales, plus one
// coarse column (iOS) with its rows at the 44px floor. The rail is its own
// surface, so each sample sits on the page ground alone.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';
import 'helpers/nav_rail_samples.dart';

List<Widget> _corners(String prefix, Widget Function() child) => [
  for (final brightness in Brightness.values)
    for (final (label, scaler) in cloudyGoldenScales)
      cloudyScenario(
        name: '$prefix ${brightness.name} $label',
        brightness: brightness,
        textScaler: scaler,
        platform: TargetPlatform.macOS,
        singleGround: true,
        childBuilder: child,
      ),
];

void main() {
  goldenTest(
    'nav rail rest',
    fileName: 'nav_rail_static',
    builder: () => GoldenTestGroup(
      columns: 5,
      children: [
        ..._corners('expanded', cloudyNavRailSample),
        cloudyScenario(
          name: 'expanded coarse dark 1.0x',
          brightness: Brightness.dark,
          textScaler: TextScaler.noScaling,
          platform: TargetPlatform.iOS,
          singleGround: true,
          childBuilder: () =>
              SizedBox(height: 360, child: cloudyNavRailSample()),
        ),
        ..._corners('rail', () => cloudyNavRailSample(collapsed: true)),
      ],
    ),
  );
}
