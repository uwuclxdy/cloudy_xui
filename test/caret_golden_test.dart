// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// Caret for every state of a mark, in the order of `CloudyMarkState`, not from
// now in the second row, and large in the third. He stands still, so the
// pictures do not hang on a clock.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/mark_drawing.dart';
import 'package:flutter/widgets.dart';

import 'helpers/golden_harness.dart';

Widget _row(double size, {bool stale = false}) => Builder(
  builder: (context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 8,
    children: [
      for (final state in CloudyMarkState.values)
        SizedBox.square(
          dimension: size,
          child: CloudyMarkDrawing.maybeOf(context)!
              .mark!(context, state, size, stale: stale),
        ),
    ],
  ),
);

void main() {
  for (final brightness in Brightness.values) {
    goldenTest(
      'caret ${brightness.name}',
      fileName: 'caret_${brightness.name}',
      builder: () => cloudyScenario(
        name: 'caret',
        brightness: brightness,
        textScaler: TextScaler.noScaling,
        disableAnimations: true,
        singleGround: true,
        childBuilder: () => CloudyMascot(
          marks: true,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [_row(20), _row(20, stale: true), _row(40)],
          ),
        ),
      ),
    );
  }
}
