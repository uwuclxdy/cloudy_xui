// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The code block family: the label strip over the pre, at rest (copy hidden)
// and hovered (copy visible), plus a file name too wide for a 280px strip
// ending in … beside the language. Both brightnesses, both text scales, on
// the page and card grounds, pinned to a fine pointer so the copy affordance
// follows hover.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/button_samples.dart' show hoverAll;
import 'helpers/golden_harness.dart';

// The copy button's fade and the hover tints ride the tint clock: capture
// the hover settled, never mid-run.
Interaction _hoverSettled(Finder finder) => (tester) async {
  final restore = await hoverAll(finder)(tester);
  await tester.pump(CloudyMotion.tint);
  return restore;
};

void main() {
  goldenTest(
    'code block rest',
    fileName: 'code_block',
    builder: () => GoldenTestGroup(
      children: [
        ...cloudyCorners(
          namePrefix: 'rest',
          platform: TargetPlatform.macOS,
          childBuilder: () => const CloudyCodeBlock(
            code: 'cargo build --release && scp target/release/svc edge-1:/opt/svc',
            fileName: 'deploy.sh',
            language: 'bash',
            onCopy: _noop,
          ),
        ),
      ],
    ),
  );

  goldenTest(
    'code block long name',
    fileName: 'code_block_long_name',
    builder: () => GoldenTestGroup(
      children: [
        ...cloudyCorners(
          namePrefix: 'long name',
          platform: TargetPlatform.macOS,
          childBuilder: () => const SizedBox(
            width: 280,
            child: CloudyCodeBlock(
              code: 'cargo build --release',
              fileName: 'deploy/edge-nodes/healthcheck-runner.log',
              language: 'bash',
              onCopy: _noop,
            ),
          ),
        ),
      ],
    ),
  );

  for (final brightness in Brightness.values) {
    for (final (scaleLabel, scaler) in cloudyGoldenScales) {
      goldenTest(
        'code block hover ${brightness.name} $scaleLabel',
        fileName: 'code_block_hover_${brightness.name}_$scaleLabel',
        whilePerforming: _hoverSettled(find.byType(CloudyCodeBlock)),
        builder: () => GoldenTestGroup(
          children: [
            cloudyScenario(
              name: 'hover',
              brightness: brightness,
              textScaler: scaler,
              platform: TargetPlatform.macOS,
              singleGround: true,
              childBuilder: () => const CloudyCodeBlock(
                code: 'cargo build --release',
                fileName: 'deploy.sh',
                language: 'bash',
                onCopy: _noop,
              ),
            ),
          ],
        ),
      );
    }
  }
}

void _noop() {}
