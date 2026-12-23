// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Ring progress, the reference sheet's specimens: a reading with its label,
// the small ring with the reading alone, warn, over (closed), unknown and
// empty, both brightnesses, both text scales, on the page and card grounds.
// The loading ring is pinned at 700ms on its own clocks: the turning arc
// half a turn round with its tail mid-breath, and under reduced motion the
// held 31 percent arc at the trough of its pulse.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';

import 'helpers/golden_harness.dart';

void main() {
  goldenTest(
    'ring states',
    fileName: 'ring',
    builder: () => GoldenTestGroup(
      columns: 4,
      children: [
        for (final (name, ring) in _rings)
          ...cloudyCorners(namePrefix: name, childBuilder: () => ring),
      ],
    ),
  );

  goldenTest(
    'ring loading at 700ms',
    fileName: 'ring_loading',
    pumpBeforeTest: pumpNTimes(1, const Duration(milliseconds: 700)),
    builder: () => GoldenTestGroup(
      columns: 4,
      children: [
        for (final reduce in [false, true])
          ...cloudyCorners(
            namePrefix: reduce ? 'reduced' : 'turning',
            disableAnimations: reduce,
            childBuilder: () => const CloudyRing(
              value: 0,
              semanticLabel: 'Sync',
              variant: CloudyRingVariant.loading,
              valueText: '…',
              label: 'syncing',
            ),
          ),
      ],
    ),
  );
}

const _rings = <(String, CloudyRing)>[
  (
    'reading',
    CloudyRing(
      value: 0.72,
      semanticLabel: 'Quota used',
      valueText: '72%',
      label: 'of quota',
    ),
  ),
  (
    'small',
    CloudyRing(
      value: 0.38,
      semanticLabel: 'Disk cache',
      size: CloudyRingSize.sm,
      valueText: '38%',
    ),
  ),
  (
    'warn',
    CloudyRing(
      value: 0.86,
      semanticLabel: 'Soft limit',
      variant: CloudyRingVariant.warn,
      valueText: '86%',
      label: 'of soft limit',
    ),
  ),
  (
    'over',
    CloudyRing(
      value: 1.28,
      semanticLabel: 'Quota',
      variant: CloudyRingVariant.over,
      valueText: '128%',
      label: 'of quota',
    ),
  ),
  (
    'unknown',
    CloudyRing(
      value: 0,
      semanticLabel: 'Edge coverage',
      variant: CloudyRingVariant.unknown,
      valueText: '–',
      label: 'no reading',
    ),
  ),
];
