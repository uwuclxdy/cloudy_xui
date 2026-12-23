// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The zoom image family: at rest (both grounds) and on a fine pointer's hover
// (the 2 percent lean, one golden per corner on the page ground, since a mouse
// is single-pointer).
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/button_samples.dart' show hoverAll;
import 'helpers/golden_harness.dart';

const _image = SizedBox(
  width: 160,
  height: 100,
  child: ColoredBox(color: Color(0xFF434555)),
);

void main() {
  goldenTest(
    'zoom image rest',
    fileName: 'zoom_image',
    builder: () => GoldenTestGroup(
      children: [
        ...cloudyCorners(
          namePrefix: 'rest',
          childBuilder: () => const CloudyZoomImage(child: _image),
        ),
      ],
    ),
  );

  for (final brightness in Brightness.values) {
    for (final (scaleLabel, scaler) in cloudyGoldenScales) {
      goldenTest(
        'zoom image hover ${brightness.name} $scaleLabel',
        fileName: 'zoom_image_hover_${brightness.name}_$scaleLabel',
        whilePerforming: hoverAll(find.byType(CloudyZoomImage)),
        builder: () => GoldenTestGroup(
          children: [
            cloudyScenario(
              name: 'hover',
              brightness: brightness,
              textScaler: scaler,
              singleGround: true,
              childBuilder: () => const CloudyZoomImage(child: _image),
            ),
          ],
        ),
      );
    }
  }
}
