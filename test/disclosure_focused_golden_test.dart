// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The focused state (keyboard focus on an open summary): the 2px accent ring
// 2px inside the row's own corners, no keyline. One focused summary per
// golden.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/disclosure_samples.dart';
import 'helpers/golden_harness.dart';

class _FocusedDisclosure extends StatefulWidget {
  /// Constructs the auto-focused sample.
  // ignore: unnecessary_type_name_in_constructor
  const _FocusedDisclosure();

  @override
  State<_FocusedDisclosure> createState() => _FocusedDisclosureState();
}

class _FocusedDisclosureState extends State<_FocusedDisclosure> {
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
  Widget build(BuildContext context) => cloudyDisclosureSample(autofocus: true);
}

void main() {
  for (final brightness in Brightness.values) {
    for (final (scaleLabel, scaler) in cloudyGoldenScales) {
      goldenTest(
        'disclosure focused ${brightness.name} $scaleLabel',
        fileName: 'disclosure_focused_${brightness.name}_$scaleLabel',
        builder: () => GoldenTestGroup(
          children: [
            cloudyScenario(
              name: 'focused',
              brightness: brightness,
              textScaler: scaler,
              platform: TargetPlatform.macOS,
              singleGround: true,
              childBuilder: () => const _FocusedDisclosure(),
            ),
          ],
        ),
      );
    }
  }
}
