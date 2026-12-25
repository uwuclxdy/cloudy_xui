// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The facts of one thing: with a sign, a value that is copied, one too long for
// its row, words for people and a widget, once with every value at its row's
// end and once in a column.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

Widget _facts(CloudyInfoLayout layout) => SizedBox(
  width: 377,
  child: CloudyInfoTable(
    layout: layout,
    rows: [
      const CloudyInfoRow.text(
        key: 'State',
        text: 'Not reached',
        mark: CloudyStateMark(CloudyMarkState.stopped),
      ),
      CloudyInfoRow(key: 'Commit', value: '3f8a2c1', onCopy: () {}),
      const CloudyInfoRow(
        key: 'Folder',
        value: '/srv/checkout/releases/2026-12-03/packages/api/src',
      ),
      const CloudyInfoRow.text(
        key: 'Access',
        text: 'Reads every service and restarts the ones it owns',
      ),
      const CloudyInfoRow.child(key: 'Plan', child: CloudyTag('Team')),
    ],
  ),
);

void main() {
  goldenTest(
    'info table',
    fileName: 'info_table',
    builder: () => GoldenTestGroup(
      children: [
        for (final layout in CloudyInfoLayout.values)
          ...cloudyCorners(
            namePrefix: layout.name,
            platform: TargetPlatform.android,
            childBuilder: () => _facts(layout),
          ),
      ],
    ),
  );
}
