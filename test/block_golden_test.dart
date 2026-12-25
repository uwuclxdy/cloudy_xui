// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The block: its four tones with rows cut apart, a nested block, a row under a
// finger, and a bare row beside them.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

Widget _row(String label, CloudyPalette p, {bool pressable = true}) {
  final text = Text(label, style: CloudyType.row.copyWith(color: p.text));
  return pressable
      ? CloudyBlockRow.pressable(
          onPressed: () {},
          semanticLabel: label,
          child: text,
        )
      : CloudyBlockRow(child: text);
}

Widget _blocks(CloudyPalette p) => SizedBox(
  width: 220,
  child: Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: CloudySpace.between,
    children: [
      for (final tone in CloudyTone.values)
        CloudyBlock(
          tone: tone,
          children: [
            _row('First', p),
            CloudyBlockRow(
              padding: const EdgeInsets.all(CloudySpace.nested),
              child: CloudyBlock(
                children: [_row('Nested', p), _row('Nested', p)],
              ),
            ),
            _row('Last', p, pressable: false),
          ],
        ),
      _row('Bare', p),
    ],
  ),
);

void main() {
  for (final brightness in Brightness.values) {
    final p = brightness == Brightness.dark ? cloudyMocha : cloudyLatte;
    for (final (label, scaler) in cloudyGoldenScales) {
      goldenTest(
        'block ${brightness.name} $label',
        fileName: 'block_${brightness.name}_$label',
        builder: () => cloudyScenario(
          name: 'block',
          brightness: brightness,
          textScaler: scaler,
          singleGround: true,
          childBuilder: () => _blocks(p),
        ),
      );
    }
    goldenTest(
      'block pressed ${brightness.name}',
      fileName: 'block_pressed_${brightness.name}',
      whilePerforming: (tester) async {
        final finger = await tester.startGesture(
          tester.getCenter(find.text('First').first),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        return finger.up;
      },
      builder: () => cloudyScenario(
        name: 'pressed',
        brightness: brightness,
        textScaler: TextScaler.noScaling,
        singleGround: true,
        childBuilder: () => _blocks(p),
      ),
    );
  }
}
