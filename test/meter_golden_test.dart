// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The meter family's state table, the reference sheet's specimens: a reading
// under its limit tick, warn past the limit, over capacity, no reading,
// loading, and disabled at rest and in warn, both brightnesses, both text
// scales, on the page and card grounds.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

void main() {
  goldenTest(
    'meter states',
    fileName: 'meter',
    builder: () => GoldenTestGroup(
      columns: 4,
      children: [
        for (final (name, meter) in _meters)
          ...cloudyCorners(
            namePrefix: name,
            childBuilder: () => SizedBox(width: 240, child: meter),
          ),
      ],
    ),
  );
}

const _meters = <(String, CloudyMeter)>[
  (
    'rest',
    CloudyMeter(
      label: 'Object storage',
      value: 0.62,
      valueText: '9.2 / 15 GB',
      limit: 0.8,
      hint: 'Soft limit at 12 GB. Above it, uploads queue instead of failing.',
    ),
  ),
  (
    'warn',
    CloudyMeter(
      label: 'Build minutes',
      value: 0.72,
      valueText: '7.2 / 10k',
      variant: CloudyMeterVariant.warn,
      limit: 0.8,
      hint: 'Past the soft limit at 8k. Builds queue above it.',
    ),
  ),
  (
    'over',
    CloudyMeter(
      label: 'Bandwidth, october',
      value: 1.05,
      valueText: '10.5 / 10 TB',
      variant: CloudyMeterVariant.over,
      hint: 'Over the hard limit. Deploys are paused until the first.',
    ),
  ),
  (
    'unknown',
    CloudyMeter(
      label: 'Edge cache',
      value: 0,
      valueText: '–',
      variant: CloudyMeterVariant.unknown,
      hint: 'The collector restarted. The next reading lands in a minute.',
    ),
  ),
  (
    'loading',
    CloudyMeter(
      label: 'Object storage',
      value: 0,
      valueText: '9.2 / 15 GB',
      variant: CloudyMeterVariant.loading,
    ),
  ),
  (
    'disabled',
    CloudyMeter(
      label: 'Bandwidth',
      value: 0.38,
      valueText: '3.8 / 10 TB',
      enabled: false,
      hint: 'A snapshot from October 1, not a live reading.',
    ),
  ),
  (
    'disabled warn',
    CloudyMeter(
      label: 'Build minutes',
      value: 0.86,
      valueText: '8.6 / 10k',
      variant: CloudyMeterVariant.warn,
      limit: 0.8,
      enabled: false,
    ),
  ),
];
