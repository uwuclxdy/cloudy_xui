// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The input family rest, disabled and invalid states: text, number, multiline
// and the leading icon, both brightnesses, both text scales, on the page and
// card grounds, under a fine pointer (macOS) so the 36px ladder shows; one
// coarse row (iOS) renders the 44px floor.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';
import 'helpers/input_samples.dart';

Widget _bounded(Widget child) => SizedBox(width: 220, child: child);

void main() {
  goldenTest(
    'input rest, disabled and invalid',
    fileName: 'input_static',
    builder: () => GoldenTestGroup(
      columns: 6,
      children: [
        ...cloudyCorners(
          namePrefix: 'text value',
          platform: TargetPlatform.macOS,
          childBuilder: () => _bounded(const InputSample(value: 'my-project')),
        ),
        ...cloudyCorners(
          namePrefix: 'text placeholder',
          platform: TargetPlatform.macOS,
          childBuilder: () =>
              _bounded(const InputSample(placeholder: 'my-project')),
        ),
        ...cloudyCorners(
          namePrefix: 'number',
          platform: TargetPlatform.macOS,
          childBuilder: () => _bounded(
            const InputSample(
              value: '1284',
              variant: CloudyInputVariant.number,
            ),
          ),
        ),
        ...cloudyCorners(
          namePrefix: 'multiline',
          platform: TargetPlatform.macOS,
          childBuilder: () => _bounded(
            const InputSample(
              value: 'A short note that wraps over two lines.',
              variant: CloudyInputVariant.multiline,
            ),
          ),
        ),
        ...cloudyCorners(
          namePrefix: 'leading icon',
          platform: TargetPlatform.macOS,
          childBuilder: () =>
              _bounded(const InputSample(value: 'repositories', leading: true)),
        ),
        ...cloudyCorners(
          namePrefix: 'disabled',
          platform: TargetPlatform.macOS,
          childBuilder: () =>
              _bounded(const InputSample(value: 'my-project', enabled: false)),
        ),
        ...cloudyCorners(
          namePrefix: 'invalid',
          platform: TargetPlatform.macOS,
          childBuilder: () =>
              _bounded(const InputSample(value: 'not-an-email', invalid: true)),
        ),
        cloudyScenario(
          name: 'text coarse dark 1.0x',
          brightness: Brightness.dark,
          textScaler: TextScaler.noScaling,
          platform: TargetPlatform.iOS,
          childBuilder: () => _bounded(const InputSample(value: 'my-project')),
        ),
      ],
    ),
  );
}
