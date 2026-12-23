// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The focused state (keyboard focus on the selected tab): the 2px accent
// outline at a 3px offset over the bg keyline. One focused tab per golden.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';
import 'helpers/tabs_samples.dart';

class _FocusedTabs extends StatefulWidget {
  /// Constructs the auto-focused sample.
  // ignore: unnecessary_type_name_in_constructor
  const _FocusedTabs();

  @override
  State<_FocusedTabs> createState() => _FocusedTabsState();
}

class _FocusedTabsState extends State<_FocusedTabs> {
  @override
  void initState() {
    super.initState();
    // Keyboard focus: the ring shows only under the traditional highlight mode
    // (the web's :focus-visible).
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
  }

  @override
  void dispose() {
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => cloudyTabsSample(autofocus: true);
}

void main() {
  for (final brightness in Brightness.values) {
    for (final (scaleLabel, scaler) in cloudyGoldenScales) {
      goldenTest(
        'underline tabs focused ${brightness.name} $scaleLabel',
        fileName: 'tabs_focused_${brightness.name}_$scaleLabel',
        builder: () => GoldenTestGroup(
          children: [
            cloudyScenario(
              name: 'focused',
              brightness: brightness,
              textScaler: scaler,
              platform: TargetPlatform.macOS,
              singleGround: true,
              childBuilder: () => const _FocusedTabs(),
            ),
          ],
        ),
      );
    }
  }
}
