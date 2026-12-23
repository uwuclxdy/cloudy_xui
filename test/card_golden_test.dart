// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The card family: static, interactive at rest, and the interactive hover
// (fine pointer) with its 2px lift and the deeper contact-2 coats. Static and
// rest cover both brightnesses, both text scales, on the page and card
// grounds; the hover corner is one golden each (a mouse is single-pointer, so
// a hovered golden holds one card, on the page ground).
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/button_samples.dart' show hoverAll;
import 'helpers/golden_harness.dart';

const _content = SizedBox(width: 160, height: 72);

void main() {
  goldenTest(
    'card static',
    fileName: 'card_static',
    builder: () => GoldenTestGroup(
      children: [
        ...cloudyCorners(
          namePrefix: 'static',
          childBuilder: () => const CloudyCard(child: _content),
        ),
      ],
    ),
  );

  goldenTest(
    'card interactive rest',
    fileName: 'card_interactive',
    builder: () => GoldenTestGroup(
      children: [
        ...cloudyCorners(
          namePrefix: 'interactive rest',
          childBuilder: () => CloudyCard(onTap: () {}, child: _content),
        ),
      ],
    ),
  );

  for (final brightness in Brightness.values) {
    for (final (scaleLabel, scaler) in cloudyGoldenScales) {
      goldenTest(
        'card interactive hover ${brightness.name} $scaleLabel',
        fileName: 'card_interactive_hover_${brightness.name}_$scaleLabel',
        whilePerforming: hoverAll(find.byType(CloudyCard)),
        builder: () => GoldenTestGroup(
          children: [
            cloudyScenario(
              name: 'hover',
              brightness: brightness,
              textScaler: scaler,
              singleGround: true,
              childBuilder: () => CloudyCard(onTap: () {}, child: _content),
            ),
          ],
        ),
      );
    }
  }
}
