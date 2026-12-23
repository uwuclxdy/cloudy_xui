// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The focused state (keyboard focus): the 2px accent outline at a 4px offset
// around the 14px track. Focus is single-primary, so each golden holds one
// focused slider; the corner (brightness x text scale) is part of the file
// name.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

class _FocusedSlider extends StatefulWidget {
  /// Constructs the auto-focused sample.
  // ignore: unnecessary_type_name_in_constructor
  const _FocusedSlider();

  @override
  State<_FocusedSlider> createState() => _FocusedSliderState();
}

class _FocusedSliderState extends State<_FocusedSlider> {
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
  Widget build(BuildContext context) {
    return SizedBox(
      width: 200,
      child: CloudySlider(value: 50, onChanged: (_) {}, autofocus: true),
    );
  }
}

void main() {
  for (final brightness in Brightness.values) {
    for (final (scaleLabel, scaler) in cloudyGoldenScales) {
      goldenTest(
        'slider focused ${brightness.name} $scaleLabel',
        fileName: 'slider_focused_${brightness.name}_$scaleLabel',
        builder: () => GoldenTestGroup(
          children: [
            cloudyScenario(
              name: 'focused',
              brightness: brightness,
              textScaler: scaler,
              platform: TargetPlatform.macOS,
              singleGround: true,
              childBuilder: () => const _FocusedSlider(),
            ),
          ],
        ),
      );
    }
  }
}
