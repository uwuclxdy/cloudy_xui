// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The checkbox/radio family's rest costumes: unchecked, checked and the
// checkbox's indeterminate bar, plus the disabled form (the label dims to
// textDisabled, a checked box goes quiet: accentQuiet fill, text4 mark), both
// brightnesses, both text scales, on the page and card grounds, under a fine
// pointer (macOS) so the 16px box shows; coarse rows (iOS) show the 20px box.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

void _noop(bool value) {}

CloudyCheckbox _sample(
  CloudyCheckboxVariant variant,
  bool? value, {
  bool disabled = false,
}) {
  return CloudyCheckbox(
    variant: variant,
    value: value,
    onChanged: disabled ? null : _noop,
    label: variant == CloudyCheckboxVariant.radio
        ? 'Production'
        : 'Auto-deploy',
  );
}

void main() {
  goldenTest(
    'checkbox and radio rest states',
    fileName: 'checkbox_static',
    builder: () => GoldenTestGroup(
      columns: 4,
      children: [
        for (final (name, variant, value) in _states)
          ...cloudyCorners(
            namePrefix: name,
            platform: TargetPlatform.macOS,
            childBuilder: () => _sample(variant, value),
          ),
        for (final (name, variant, value) in _disabledStates)
          ...cloudyCorners(
            namePrefix: name,
            platform: TargetPlatform.macOS,
            childBuilder: () => _sample(variant, value, disabled: true),
          ),
        // Coarse rows: the box grows to 20px and the row clears its tap floor.
        for (final (name, variant, value) in _coarseStates)
          cloudyScenario(
            name: '$name coarse dark 1.0x',
            brightness: Brightness.dark,
            textScaler: TextScaler.noScaling,
            platform: TargetPlatform.iOS,
            childBuilder: () => _sample(variant, value),
          ),
      ],
    ),
  );
}

const _states = <(String, CloudyCheckboxVariant, bool?)>[
  ('checkbox unchecked', CloudyCheckboxVariant.checkbox, false),
  ('checkbox checked', CloudyCheckboxVariant.checkbox, true),
  ('checkbox indeterminate', CloudyCheckboxVariant.checkbox, null),
  ('radio unchecked', CloudyCheckboxVariant.radio, false),
  ('radio checked', CloudyCheckboxVariant.radio, true),
];

const _disabledStates = <(String, CloudyCheckboxVariant, bool?)>[
  ('checkbox disabled', CloudyCheckboxVariant.checkbox, false),
  ('checkbox checked-disabled', CloudyCheckboxVariant.checkbox, true),
  ('radio disabled', CloudyCheckboxVariant.radio, false),
];

const _coarseStates = <(String, CloudyCheckboxVariant, bool?)>[
  ('checkbox checked', CloudyCheckboxVariant.checkbox, true),
  ('checkbox unchecked', CloudyCheckboxVariant.checkbox, false),
  ('radio checked', CloudyCheckboxVariant.radio, true),
];
