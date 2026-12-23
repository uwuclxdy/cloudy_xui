// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The chart family at rest, after its entrance: the titled line chart with a
// toggling legend at 560px, the bar chart with a static key at 360px (under
// the 480px container rule, so every second band label drops), and the empty,
// loading and error plots. Both brightnesses, both text scales, page and card
// grounds, under a fine pointer (macOS); one coarse row (iOS) shows the legend
// toggle at its own line, the card's 20px padding below it.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/chart_samples.dart';
import 'helpers/golden_harness.dart';

Widget _sized(double width, Widget child) =>
    SizedBox(width: width, child: child);

void main() {
  goldenTest(
    'chart line at rest',
    fileName: 'chart_static_line',
    builder: () => GoldenTestGroup(
      columns: 2,
      children: [
        ...cloudyCorners(
          namePrefix: 'line',
          platform: TargetPlatform.macOS,
          childBuilder: () => _sized(560, chartLineSample()),
        ),
        cloudyScenario(
          name: 'line coarse dark 1.0x',
          brightness: Brightness.dark,
          textScaler: TextScaler.noScaling,
          platform: TargetPlatform.iOS,
          childBuilder: () => _sized(560, chartLineSample()),
        ),
      ],
    ),
  );

  goldenTest(
    'chart bar at rest',
    fileName: 'chart_static_bar',
    builder: () => GoldenTestGroup(
      columns: 2,
      children: cloudyCorners(
        namePrefix: 'bar',
        platform: TargetPlatform.macOS,
        childBuilder: () => _sized(360, chartBarSample()),
      ),
    ),
  );

  goldenTest(
    'chart off-states',
    fileName: 'chart_static_states',
    builder: () => GoldenTestGroup(
      columns: 3,
      children: [
        for (final (name, chart) in _states)
          ...cloudyCorners(
            namePrefix: name,
            platform: TargetPlatform.macOS,
            childBuilder: () => _sized(360, chart),
          ),
      ],
    ),
  );
}

final _states = <(String, CloudyChart)>[
  (
    'empty',
    const CloudyChart(
      semanticLabel: 'Requests served',
      xLabels: [],
      yAxis: chartAxis,
      emptyMessage: 'no requests in this range',
    ),
  ),
  (
    'loading',
    const CloudyChart(
      semanticLabel: 'Requests served',
      xLabels: [],
      yAxis: chartAxis,
      loading: 'Loading requests',
    ),
  ),
  (
    'error',
    const CloudyChart(
      semanticLabel: 'Requests served',
      xLabels: [],
      yAxis: chartAxis,
      error: (
        title: 'This range is missing data',
        body: 'Pick a range that ends before today, or reload to try again.',
      ),
    ),
  ),
];
