// The toggle family's rest and disabled costumes: off / on / disabled off /
// disabled on, the bare track and the labelled row, both brightnesses, both
// text scales, on the page and card grounds, under a fine pointer (macOS) so
// the 38x22 track shows; two coarse rows (iOS) show the 44x26 track and the
// row's tap floor.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

void _noop(bool value) {}

void main() {
  goldenTest(
    'toggle rest and disabled',
    fileName: 'toggle_static',
    builder: () => GoldenTestGroup(
      columns: 4,
      children: [
        for (final (name, on, disabled) in _states)
          for (final labelled in [false, true])
            ...cloudyCorners(
              namePrefix: '${labelled ? 'labelled' : 'bare'} $name',
              platform: TargetPlatform.macOS,
              childBuilder: () => CloudyToggle(
                value: on,
                onChanged: disabled ? null : _noop,
                label: labelled ? 'Auto-scale' : null,
                semanticLabel: labelled ? null : 'Auto-scale',
              ),
            ),
        for (final on in [false, true])
          cloudyScenario(
            name: 'labelled ${on ? 'on' : 'off'} coarse dark 1.0x',
            brightness: Brightness.dark,
            textScaler: TextScaler.noScaling,
            platform: TargetPlatform.iOS,
            childBuilder: () =>
                CloudyToggle(value: on, onChanged: _noop, label: 'Auto-scale'),
          ),
      ],
    ),
  );
}

const _states = <(String, bool, bool)>[
  ('off', false, false),
  ('on', true, false),
  ('off-disabled', false, true),
  ('on-disabled', true, true),
];
