// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The list row: every mark, a line of facts that gives way, buttons at the end,
// in blocks and on the page.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

Widget _row(CloudyMarkState state, {Widget? end, bool story = false}) =>
    CloudyListRow(
      mark: CloudyStateMark(state),
      title: 'A name of a session',
      time: '2 min',
      note: story ? 'Copying 1,204 of 3,310 files' : null,
      facts: const [
        CloudyLinePart(gives: 1, child: Text('web-shop')),
        CloudyLinePart(parted: true, child: Text('a-branch-with-a-long-name')),
        CloudyLinePart.end(child: Text('48%')),
      ],
      end: end,
      onPressed: () {},
    );

Widget _list() => SizedBox(
  width: 320,
  child: Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      CloudyBlock(
        tone: CloudyTone.needsYou,
        children: [
          _row(
            CloudyMarkState.waiting,
            story: true,
            end: const SizedBox(
              width: 60,
              child: CloudyIcon(CloudyIcons.check),
            ),
          ),
        ],
      ),
      const SizedBox(height: CloudySpace.between),
      CloudyBlock(
        children: [
          _row(CloudyMarkState.working, story: true),
          _row(CloudyMarkState.stopped, story: true),
        ],
      ),
      for (final state in const [
        CloudyMarkState.unread,
        CloudyMarkState.done,
        CloudyMarkState.ended,
        CloudyMarkState.unknown,
      ])
        _row(state),
    ],
  ),
);

void main() {
  for (final brightness in Brightness.values) {
    for (final (label, scaler) in cloudyGoldenScales) {
      goldenTest(
        'list row ${brightness.name} $label',
        fileName: 'list_row_${brightness.name}_$label',
        builder: () => cloudyScenario(
          name: 'list row',
          brightness: brightness,
          textScaler: scaler,
          singleGround: true,
          // The mark at work rests.
          disableAnimations: true,
          childBuilder: _list,
        ),
      );
    }
  }
}
