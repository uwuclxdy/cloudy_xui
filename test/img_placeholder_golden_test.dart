// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The image placeholder at its default 16 / 9 and as a 5 / 2 logo-wall cell,
// both brightnesses, both text scales, on the page and card grounds.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/widgets.dart';

import 'helpers/golden_harness.dart';

void main() {
  goldenTest(
    'image placeholder',
    fileName: 'img_placeholder',
    builder: () => GoldenTestGroup(
      children: [
        ...cloudyCorners(
          namePrefix: 'default',
          childBuilder: () => const SizedBox(
            width: 240,
            child: CloudyImagePlaceholder(label: 'hero.jpg 1600x900'),
          ),
        ),
        ...cloudyCorners(
          namePrefix: 'logo cell',
          childBuilder: () => const SizedBox(
            width: 160,
            child: CloudyImagePlaceholder(
              label: 'logo 120x32',
              aspectRatio: 5 / 2,
            ),
          ),
        ),
      ],
    ),
  );
}
