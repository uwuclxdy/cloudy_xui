// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The focused state (keyboard focus). Focus is single-primary, so each golden
// holds one focused control on a fine pointer (macOS so the ladder shows); the
// corner (brightness x text scale) is part of the file name.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/src/button.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/button_samples.dart';
import 'helpers/golden_harness.dart';

class _FocusedButton extends StatefulWidget {
  /// Constructs the auto-focused sample.
  // ignore: unnecessary_type_name_in_constructor
  const _FocusedButton({required this.appearance, required this.size});

  final CloudyButtonAppearance appearance;
  final CloudyButtonSize size;

  @override
  State<_FocusedButton> createState() => _FocusedButtonState();
}

class _FocusedButtonState extends State<_FocusedButton> {
  final FocusNode _node = FocusNode();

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
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return cloudyButtonSample(
      appearance: widget.appearance,
      size: widget.size,
      focusNode: _node,
      autofocus: true,
    );
  }
}

void main() {
  for (final appearance in cloudyButtonAppearances) {
    final sizes = appearance == CloudyButtonAppearance.icon
        ? const [CloudyButtonSize.md]
        : cloudyButtonSizes;
    for (final size in sizes) {
      for (final brightness in Brightness.values) {
        for (final (scaleLabel, scaler) in cloudyGoldenScales) {
          goldenTest(
            '${appearance.name} ${size.name} focused '
            '${brightness.name} $scaleLabel',
            fileName:
                'button_focused_${appearance.name}_${size.name}_'
                '${brightness.name}_$scaleLabel',
            builder: () => GoldenTestGroup(
              children: [
                cloudyScenario(
                  name: 'focused',
                  brightness: brightness,
                  textScaler: scaler,
                  platform: TargetPlatform.macOS,
                  singleGround: true,
                  childBuilder: () =>
                      _FocusedButton(appearance: appearance, size: size),
                ),
              ],
            ),
          );
        }
      }
    }
  }
}
