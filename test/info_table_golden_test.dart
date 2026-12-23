// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The info table family, both brightnesses, both text scales, on the page and
// card grounds.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';

import 'helpers/golden_harness.dart';

void main() {
  goldenTest(
    'info table',
    fileName: 'info_table',
    builder: () => GoldenTestGroup(
      children: [
        ...cloudyCorners(
          namePrefix: 'rows',
          childBuilder: () => const CloudyInfoTable(
            rows: [
              CloudyInfoRow(key: 'Branch', value: 'main'),
              CloudyInfoRow(key: 'Commit', value: '3f8a2c1'),
              CloudyInfoRow(key: 'Region', value: 'us-east-1'),
            ],
          ),
        ),
      ],
    ),
  );
}
