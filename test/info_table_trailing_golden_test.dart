// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The info table's trailing layout with its three row kinds and a copy chip,
// both brightnesses, both text scales, on the page and card grounds, at the
// 359 width of the zero-inset card on a 393 phone; a host too long for the row
// wraps inside its chip at a dot.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

Widget _table(String host) => SizedBox(
  width: 359,
  child: CloudyInfoTable(
    layout: CloudyInfoLayout.trailing,
    rows: [
      const CloudyInfoRow(key: 'Name', value: 'phone'),
      const CloudyInfoRow.text(
        key: 'Access',
        text: 'Switches accounts and edits the chain',
      ),
      CloudyInfoRow.child(
        key: 'Computer',
        child: CloudyCopyChip(value: host, onCopy: () {}),
      ),
    ],
  ),
);

void main() {
  goldenTest(
    'info table trailing',
    fileName: 'info_table_trailing',
    builder: () => GoldenTestGroup(
      children: [
        ...cloudyCorners(
          namePrefix: 'trailing',
          platform: TargetPlatform.android,
          childBuilder: () => _table('box.example.ts.net:8443'),
        ),
        ...cloudyCorners(
          namePrefix: 'long host',
          platform: TargetPlatform.android,
          childBuilder: () =>
              _table('aaaaaaaaaaaaaaaa.tail1234abcd.ts.net:8443'),
        ),
      ],
    ),
  );
}
