// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The filter bar: the search field and three chips on one line (the search
// grown to its 320 cap), the bar at 330 where a chip wraps to the next line
// and the search grows into what its line has left, an empty bar, and the
// coarse bar (44 search, 24 chips) on iOS. The chips' hover and focus are the
// tag family's goldens. Fine pointer (macOS) unless named; both brightnesses,
// both text scales, on the page and card grounds.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

void _noop(CloudyFilter _) {}

const _filters = [
  CloudyFilter(id: 'live', label: 'live'),
  CloudyFilter(id: 'pending', label: 'pending'),
  CloudyFilter(id: 'us-east-1', label: 'us-east-1'),
];

Widget _bar({double width = 640, List<CloudyFilter> filters = _filters}) =>
    SizedBox(
      width: width,
      child: CloudyFilterBar(
        filters: filters,
        onRemove: _noop,
        searchPlaceholder: 'search services',
        searchLabel: 'Search services',
      ),
    );

void main() {
  goldenTest(
    'filter bar',
    fileName: 'filter_bar',
    builder: () => GoldenTestGroup(
      columns: 2,
      children: [
        ...cloudyCorners(
          namePrefix: 'one line',
          platform: TargetPlatform.macOS,
          childBuilder: _bar,
        ),
        ...cloudyCorners(
          namePrefix: 'wrap 330',
          platform: TargetPlatform.macOS,
          childBuilder: () => _bar(width: 330),
        ),
        for (final brightness in Brightness.values) ...[
          cloudyScenario(
            name: 'empty ${brightness.name} 1.0x',
            brightness: brightness,
            textScaler: TextScaler.noScaling,
            platform: TargetPlatform.macOS,
            childBuilder: () => _bar(filters: const []),
          ),
          cloudyScenario(
            name: 'coarse ${brightness.name} 1.0x',
            brightness: brightness,
            textScaler: TextScaler.noScaling,
            platform: TargetPlatform.iOS,
            childBuilder: _bar,
          ),
        ],
      ],
    ),
  );
}
