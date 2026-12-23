// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The KPI tile: the full form (label, value, up delta, sparkline), a down
// delta, and a neutral tile. Both brightnesses, both text scales, on the page
// and card grounds.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

const _spark = [
  Offset(0, 0.7),
  Offset(0.3, 0.5),
  Offset(0.6, 0.6),
  Offset(1, 0.2),
];

void main() {
  goldenTest(
    'stat card variants',
    fileName: 'stat_card',
    builder: () => GoldenTestGroup(
      children: [
        ...cloudyCorners(
          namePrefix: 'up sparkline',
          childBuilder: () => const CloudyStatCard(
            label: 'Deployments',
            value: '1,284',
            delta: '12% vs last month',
            deltaTone: CloudyDeltaTone.up,
            sparkline: _spark,
          ),
        ),
        ...cloudyCorners(
          namePrefix: 'down',
          childBuilder: () => const CloudyStatCard(
            label: 'Error rate',
            value: '0.04%',
            delta: 'from 0.06%',
            deltaTone: CloudyDeltaTone.down,
          ),
        ),
        ...cloudyCorners(
          namePrefix: 'neutral',
          childBuilder: () =>
              const CloudyStatCard(label: 'Active users', value: '48,391'),
        ),
      ],
    ),
  );
}
