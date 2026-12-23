// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The checkbox/radio focused state (keyboard focus on the row, the ring on the
// box). Focus is single-primary, so each golden holds one control on a fine
// pointer (macOS); the corner (brightness x text scale) is part of the file
// name. The checked box shows the page keyline separating the accent fill from
// the accent ring.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

class _FocusedCheckbox extends StatefulWidget {
  /// Constructs the auto-focused sample.
  // ignore: unnecessary_type_name_in_constructor
  const _FocusedCheckbox({required this.variant, required this.value});

  final CloudyCheckboxVariant variant;
  final bool? value;

  @override
  State<_FocusedCheckbox> createState() => _FocusedCheckboxState();
}

class _FocusedCheckboxState extends State<_FocusedCheckbox> {
  final FocusNode _node = FocusNode();

  @override
  void initState() {
    super.initState();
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
    return CloudyCheckbox(
      variant: widget.variant,
      value: widget.value,
      onChanged: (_) {},
      label: widget.variant == CloudyCheckboxVariant.radio
          ? 'Production'
          : 'Auto-deploy',
      focusNode: _node,
      autofocus: true,
    );
  }
}

void main() {
  const states = <(String, CloudyCheckboxVariant, bool?)>[
    ('checkbox unchecked', CloudyCheckboxVariant.checkbox, false),
    ('checkbox checked', CloudyCheckboxVariant.checkbox, true),
    ('radio checked', CloudyCheckboxVariant.radio, true),
  ];
  for (final (name, variant, value) in states) {
    for (final brightness in Brightness.values) {
      for (final (scaleLabel, scaler) in cloudyGoldenScales) {
        goldenTest(
          '$name focused ${brightness.name} $scaleLabel',
          fileName:
              'checkbox_focused_${name.replaceAll(' ', '_')}_'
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
                    _FocusedCheckbox(variant: variant, value: value),
              ),
            ],
          ),
        );
      }
    }
  }
}
