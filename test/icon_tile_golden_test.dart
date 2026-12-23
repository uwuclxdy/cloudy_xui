// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The icon tile family: the five levels in one row, both brightnesses, both
// text scales, on the page and card grounds.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

void main() {
  goldenTest(
    'icon tile levels',
    fileName: 'icon_tile',
    builder: () => GoldenTestGroup(
      columns: 2,
      children: [
        ...cloudyCorners(
          namePrefix: 'levels',
          childBuilder: () => const Row(
            mainAxisSize: MainAxisSize.min,
            spacing: CloudySpace.s3,
            children: [
              CloudyIconTile(CloudyIcons.terminal),
              CloudyIconTile(
                CloudyIcons.chart,
                variant: CloudyIconTileVariant.accent2,
              ),
              CloudyIconTile(
                CloudyIcons.success,
                variant: CloudyIconTileVariant.success,
              ),
              CloudyIconTile(
                CloudyIcons.warning,
                variant: CloudyIconTileVariant.warning,
              ),
              CloudyIconTile(
                CloudyIcons.error,
                variant: CloudyIconTileVariant.danger,
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
