// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The chart once it stands: lines, bars and a line with gaps, one with a finger
// on it, and what stands in its place while there is nothing to draw.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/chart_samples.dart';
import 'helpers/golden_harness.dart';

Widget _wide(Widget child) => SizedBox(width: 353, child: child);

void main() {
  goldenTest(
    'chart',
    fileName: 'chart',
    builder: () => GoldenTestGroup(
      columns: 4,
      children: [
        for (final (name, chart) in <(String, Widget Function())>[
          ('lines', chartLineSample),
          ('bars', chartBarSample),
          ('gaps', chartGapSample),
        ])
          ...cloudyCorners(
            namePrefix: name,
            platform: TargetPlatform.android,
            childBuilder: () => _wide(chart()),
          ),
      ],
    ),
  );

  goldenTest(
    'chart with nothing to draw',
    fileName: 'chart_states',
    builder: () => GoldenTestGroup(
      columns: 4,
      children: [
        for (final (name, chart) in _states)
          ...cloudyCorners(
            namePrefix: name,
            platform: TargetPlatform.android,
            childBuilder: () => _wide(chart),
          ),
      ],
    ),
  );

  for (final brightness in Brightness.values) {
    goldenTest(
      'chart under a finger ${brightness.name}',
      fileName: 'chart_read_${brightness.name}',
      whilePerforming: (tester) async {
        final finger = await tester.startGesture(
          tester.getCenter(find.byType(CloudyChart)) + const Offset(20, 40),
        );
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();
        return finger.up;
      },
      builder: () => GoldenTestGroup(
        children: [
          cloudyScenario(
            name: 'read',
            brightness: brightness,
            textScaler: TextScaler.noScaling,
            platform: TargetPlatform.android,
            singleGround: true,
            childBuilder: () => _wide(chartLineSample()),
          ),
        ],
      ),
    );
  }
}

final _states = <(String, CloudyChart)>[
  (
    'empty',
    const CloudyChart(
      semanticLabel: 'Requests served',
      xLabels: [],
      yAxis: chartAxis,
      emptyMessage: 'No requests in this range',
    ),
  ),
  (
    'waiting',
    const CloudyChart(
      semanticLabel: 'Requests served',
      xLabels: [],
      yAxis: chartAxis,
      loading: 'Loading requests',
    ),
  ),
  (
    'failed',
    CloudyChart(
      semanticLabel: 'Requests served',
      xLabels: const [],
      yAxis: chartAxis,
      error: (
        title: 'The requests could not be read',
        body: 'The server did not answer in time.',
      ),
      errorActions: [CloudyButton(label: 'Try again', onPressed: () {})],
    ),
  ),
];
