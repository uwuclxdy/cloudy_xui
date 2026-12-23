// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The `.sona` slot, both brightnesses, both text scales, on the page and card
// grounds. Renders the striped placeholder (the brand art is the app's, never
// drawn here).
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';

import 'helpers/golden_harness.dart';

void main() {
  goldenTest(
    'sona slot',
    fileName: 'sona',
    builder: () => GoldenTestGroup(
      children: [
        ...cloudyCorners(
          namePrefix: 'placeholder',
          childBuilder: () => const CloudySona(),
        ),
      ],
    ),
  );
}
