// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The meter in its four shapes, and in each of its states.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

const _shapes = Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  spacing: CloudySpace.part,
  children: [
    CloudyMeter(
      label: 'Object storage',
      note: 'Resets in 3 days',
      value: 0.62,
      valueText: '62%',
      limit: 0.8,
      hint: 'Above 12 GB uploads wait.',
    ),
    CloudyMeter.line(
      label: '5h',
      value: 0.62,
      valueText: '62%',
      limit: 0.95,
      hint: 'Resets in 1 h 40 min',
    ),
    CloudyMeter.small(label: '7d', value: 0.41, limit: 0.8),
    CloudyMeter.bar(label: 'Spent', value: 0.41),
  ],
);

final _states = Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  spacing: CloudySpace.part,
  children: [
    for (final variant in CloudyMeterVariant.values)
      CloudyMeter(
        label: variant.name,
        value: variant == CloudyMeterVariant.over ? 1.05 : 0.7,
        valueText: '70%',
        variant: variant,
      ),
    const CloudyMeter(
      label: 'stale',
      value: 0.7,
      valueText: '70%',
      variant: CloudyMeterVariant.quiet,
      stale: true,
    ),
    const CloudyMeter(
      label: 'off',
      value: 0.38,
      valueText: '38%',
      enabled: false,
    ),
  ],
);

void main() {
  goldenTest(
    'meter shapes and states',
    fileName: 'meter',
    builder: () => GoldenTestGroup(
      columns: 4,
      children: [
        for (final (name, meters) in [('shapes', _shapes), ('states', _states)])
          ...cloudyCorners(
            namePrefix: name,
            childBuilder: () => SizedBox(width: 300, child: meters),
          ),
      ],
    ),
  );
}
