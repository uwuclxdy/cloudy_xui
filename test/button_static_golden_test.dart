// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The rest, disabled and loading states: every variant and size, both
// brightnesses, both text scales, on the page and card grounds. The size
// matrix renders under a fine pointer (macOS) so the 30 / 36 / 44 ladder
// shows; one coarse row (iOS) renders every size at the 44 floor. The loading
// scenarios rest their spinner under disableAnimations (the web's
// reduced-motion replacement) so the busy cue is deterministic and the golden
// still settles.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/src/button.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/button_samples.dart';
import 'helpers/golden_harness.dart';

const _states = <({String label, bool disabled, bool loading})>[
  (label: 'rest', disabled: false, loading: false),
  (label: 'disabled', disabled: true, loading: false),
  (label: 'loading', disabled: false, loading: true),
];

void main() {
  for (final appearance in cloudyButtonAppearances) {
    final sizes = appearance == CloudyButtonAppearance.icon
        ? const [CloudyButtonSize.md]
        : cloudyButtonSizes;
    goldenTest(
      '${appearance.name} button rest, disabled and loading',
      fileName: 'button_static_${appearance.name}',
      builder: () => GoldenTestGroup(
        columns: 6,
        children: [
          for (final size in sizes)
            for (final state in _states)
              ...cloudyCorners(
                namePrefix: '${appearance.name} ${size.name} ${state.label}',
                platform: TargetPlatform.macOS,
                disableAnimations: state.loading,
                childBuilder: () => cloudyButtonSample(
                  appearance: appearance,
                  size: size,
                  disabled: state.disabled,
                  loading: state.loading,
                ),
              ),
          // The coarse row: every size collapses onto the 44 floor.
          for (final size in sizes)
            cloudyScenario(
              name: '${appearance.name} ${size.name} coarse dark 1.0x',
              brightness: Brightness.dark,
              textScaler: TextScaler.noScaling,
              platform: TargetPlatform.iOS,
              childBuilder: () =>
                  cloudyButtonSample(appearance: appearance, size: size),
            ),
        ],
      ),
    );
  }
}
