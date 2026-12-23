// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The pressed state (a touch squash, no hover): every variant and size, both
// brightnesses, both text scales, on a fine pointer (macOS so the ladder
// shows), held past the spring settle so the golden pins the settled token
// scales.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/src/button.dart';
import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';

import 'helpers/button_samples.dart';
import 'helpers/golden_harness.dart';

void main() {
  for (final appearance in cloudyButtonAppearances) {
    final sizes = appearance == CloudyButtonAppearance.icon
        ? const [CloudyButtonSize.md]
        : cloudyButtonSizes;
    goldenTest(
      '${appearance.name} button pressed',
      fileName: 'button_pressed_${appearance.name}',
      whilePerforming: pressAll(find.byType(CloudyButton)),
      builder: () => GoldenTestGroup(
        children: [
          for (final size in sizes)
            ...cloudyCorners(
              namePrefix: '${appearance.name} ${size.name}',
              platform: TargetPlatform.macOS,
              childBuilder: () =>
                  cloudyButtonSample(appearance: appearance, size: size),
            ),
        ],
      ),
    );
  }
}
