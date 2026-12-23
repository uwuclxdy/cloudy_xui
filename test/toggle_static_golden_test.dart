// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The toggle family's rest and disabled costumes: off / on / disabled off /
// disabled on, both brightnesses, both text scales, on the page and card
// grounds, under a fine pointer (macOS) so the 38x22 track shows; two coarse
// switches (iOS) show the 44x26 track.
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
          ...cloudyCorners(
            namePrefix: 'bare $name',
            platform: TargetPlatform.macOS,
            childBuilder: () => CloudyToggle(
              value: on,
              onChanged: disabled ? null : _noop,
              semanticLabel: 'Auto-scale',
            ),
          ),
        for (final on in [false, true])
          cloudyScenario(
            name: 'bare ${on ? 'on' : 'off'} coarse dark 1.0x',
            brightness: Brightness.dark,
            textScaler: TextScaler.noScaling,
            platform: TargetPlatform.iOS,
            childBuilder: () => CloudyToggle(
              value: on,
              onChanged: _noop,
              semanticLabel: 'Auto-scale',
            ),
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
