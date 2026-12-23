// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The notice strip on a 393 phone column: one strip and two stacked, each
// variant with its action, both brightnesses at text scale 1.0 and 2.0 (the
// render's two scales), on the page ground, the coarse pointer's ring.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

void _noop() {}

/// The strips on a 393 phone's window: the strip reads the window's width
/// for its gutter, which the golden's own canvas would otherwise set.
Widget _strips(List<(CloudyCalloutVariant, String, String)> strips) => Builder(
  builder: (context) => MediaQuery(
    data: MediaQuery.of(context).copyWith(size: const Size(393, 852)),
    child: SizedBox(
      width: 393,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (variant, body, action) in strips)
            CloudyCallout(
              strip: true,
              variant: variant,
              body: body,
              actions: [CloudyButton(label: action, onPressed: _noop)],
            ),
        ],
      ),
    ),
  ),
);

void main() {
  goldenTest(
    'notice strip',
    fileName: 'callout_strip',
    builder: () => GoldenTestGroup(
      columns: 2,
      children: [
        for (final brightness in Brightness.values)
          for (final (label, scale) in [('1.0x', 1.0), ('2.0x', 2.0)]) ...[
            cloudyScenario(
              name: 'one ${brightness.name} $label',
              brightness: brightness,
              textScaler: TextScaler.linear(scale),
              platform: TargetPlatform.android,
              singleGround: true,
              childBuilder: () => _strips(const [
                (
                  CloudyCalloutVariant.warning,
                  'Could not check for missed messages',
                  'Retry',
                ),
              ]),
            ),
            cloudyScenario(
              name: 'stacked ${brightness.name} $label',
              brightness: brightness,
              textScaler: TextScaler.linear(scale),
              platform: TargetPlatform.android,
              singleGround: true,
              childBuilder: () => _strips(const [
                (
                  CloudyCalloutVariant.warning,
                  'Could not check for missed messages',
                  'Retry',
                ),
                (
                  CloudyCalloutVariant.danger,
                  'A long message did not load',
                  'Reload',
                ),
                (CloudyCalloutVariant.success, 'Back online', 'Show'),
                (CloudyCalloutVariant.neutral, 'Read only session', 'Why'),
              ]),
            ),
          ],
      ],
    ),
  );
}
