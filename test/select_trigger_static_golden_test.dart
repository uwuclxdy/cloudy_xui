// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The CloudySelect trigger's rest, disabled and invalid states, both
// brightnesses, both text scales, on the page and card grounds, under a fine
// pointer (macOS) so the 36px ladder shows; one coarse row (iOS) renders the
// 44px floor. One select is open at a time, so the open state is its own
// golden per corner, with its panel (select_panel_golden_test.dart).
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

void _noPick(String value) {}

const List<CloudySelectOption<String>> _options = [
  CloudySelectOption(value: 'Production', label: 'Production'),
  CloudySelectOption(value: 'Staging', label: 'Staging'),
];

Widget _bounded({bool enabled = true, bool invalid = false}) => SizedBox(
  width: 220,
  child: CloudySelect<String>(
    value: 'Production',
    options: _options,
    onChanged: enabled ? _noPick : null,
    error: invalid ? 'Pick another.' : null,
    semanticLabel: 'Environment',
  ),
);

void main() {
  goldenTest(
    'select trigger rest, disabled and invalid',
    fileName: 'select_trigger_static',
    builder: () => GoldenTestGroup(
      columns: 6,
      children: [
        ...cloudyCorners(
          namePrefix: 'rest',
          platform: TargetPlatform.macOS,
          childBuilder: _bounded,
        ),
        ...cloudyCorners(
          namePrefix: 'disabled',
          platform: TargetPlatform.macOS,
          childBuilder: () => _bounded(enabled: false),
        ),
        ...cloudyCorners(
          namePrefix: 'invalid',
          platform: TargetPlatform.macOS,
          childBuilder: () => _bounded(invalid: true),
        ),
        cloudyScenario(
          name: 'coarse dark 1.0x',
          brightness: Brightness.dark,
          textScaler: TextScaler.noScaling,
          platform: TargetPlatform.iOS,
          childBuilder: _bounded,
        ),
      ],
    ),
  );
}
