// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The ring in its four sizes and each of its states, and the beads on every
// tone a block has.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

Widget _rings() => Row(
  mainAxisSize: MainAxisSize.min,
  spacing: CloudySpace.part,
  children: [
    const CloudyRing(
      value: 0.72,
      semanticLabel: 'a',
      valueText: '72%',
      label: 'of quota',
    ),
    const CloudyRing(
      value: 1.28,
      semanticLabel: 'a',
      variant: CloudyLevel.over,
      size: CloudyRingSize.sm,
      valueText: '128%',
    ),
    for (final size in [CloudyRingSize.head, CloudyRingSize.row])
      for (final variant in CloudyLevel.values)
        if (variant != CloudyLevel.loading && variant != CloudyLevel.quiet)
          CloudyRing(
            value: 0.85,
            semanticLabel: 'a',
            size: size,
            variant: variant,
          ),
  ],
);

Widget _beads() => SizedBox(
  width: 220,
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: CloudySpace.between,
    children: [
      for (final tone in CloudyTone.values)
        CloudyBlock(
          tone: tone,
          children: const [
            CloudyBlockRow(
              child: CloudyBeads(count: 6, done: 4, semanticLabel: 'a'),
            ),
          ],
        ),
    ],
  ),
);

void main() {
  goldenTest(
    'rings and beads',
    fileName: 'ring',
    builder: () => GoldenTestGroup(
      columns: 4,
      children: [
        ...cloudyCorners(namePrefix: 'rings', childBuilder: _rings),
        ...cloudyCorners(namePrefix: 'beads', childBuilder: _beads),
      ],
    ),
  );
}
