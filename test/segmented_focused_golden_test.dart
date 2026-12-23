// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The focused state (keyboard focus on the selected segment): the 2px accent
// outline at a 3px offset. One focused segment per golden.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';
import 'helpers/segmented_samples.dart';

class _FocusedSegmented extends StatefulWidget {
  /// Constructs the auto-focused sample.
  // ignore: unnecessary_type_name_in_constructor
  const _FocusedSegmented({required this.selectedIndex});

  final int selectedIndex;

  @override
  State<_FocusedSegmented> createState() => _FocusedSegmentedState();
}

class _FocusedSegmentedState extends State<_FocusedSegmented> {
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
    return cloudySegmentedSample(
      selectedIndex: widget.selectedIndex,
      autofocus: true,
    );
  }
}

void main() {
  for (final brightness in Brightness.values) {
    for (final (scaleLabel, scaler) in cloudyGoldenScales) {
      goldenTest(
        'segmented control focused ${brightness.name} $scaleLabel',
        fileName: 'segmented_focused_${brightness.name}_$scaleLabel',
        builder: () => GoldenTestGroup(
          children: [
            cloudyScenario(
              name: 'focused',
              brightness: brightness,
              textScaler: scaler,
              platform: TargetPlatform.macOS,
              singleGround: true,
              childBuilder: () => const _FocusedSegmented(selectedIndex: 0),
            ),
          ],
        ),
      );
    }
  }
}
