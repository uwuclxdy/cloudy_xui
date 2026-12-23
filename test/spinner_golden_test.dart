// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The two web rings, both brightnesses, both text scales, on the page and card
// grounds. The ring loops forever, so the harness rests it (the web's
// reduced-motion frame, which is also the spin's unturned frame).
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';

import 'helpers/golden_harness.dart';

void main() {
  goldenTest(
    'spinner variants',
    fileName: 'spinner',
    builder: () => GoldenTestGroup(
      children: [
        for (final variant in CloudySpinnerVariant.values)
          ...cloudyCorners(
            namePrefix: variant.name,
            disableAnimations: true,
            childBuilder: () => CloudySpinner(variant: variant),
          ),
      ],
    ),
  );
}
