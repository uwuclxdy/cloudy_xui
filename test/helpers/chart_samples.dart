// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Shared chart fixtures: a week of lines and six weeks of bars, so the golden
// files and the behaviour tests draw the same data.
import 'package:cloudy_xui/cloudy_xui.dart';

/// Seven day labels, Mar 03 to Mar 09.
const List<String> chartDays = [
  'Mar 03',
  'Mar 04',
  'Mar 05',
  'Mar 06',
  'Mar 07',
  'Mar 08',
  'Mar 09',
];

/// The axis of the lines: 0 to 40, titled.
const CloudyChartAxis chartAxis = CloudyChartAxis(
  min: 0,
  max: 40,
  title: 'Requests, thousands',
);

/// Two series over [chartDays].
const List<CloudyChartSeries> chartLines = [
  CloudyChartSeries(
    name: 'requests',
    values: [18.2, 22, 15.4, 26, 28.5, 31, 34.6],
  ),
  CloudyChartSeries(name: 'errors', values: [6, 7.5, 5, 9, 8, 10.5, 12]),
];

/// Two lines that can be taken out, with both titles.
CloudyChart chartLineSample() => const CloudyChart(
  semanticLabel: 'Requests served, seven days',
  xLabels: chartDays,
  xTitle: 'Day',
  yAxis: chartAxis,
  series: chartLines,
  legend: CloudyChartLegend.toggle,
);

/// Bars of two series under their names.
CloudyChart chartBarSample() => const CloudyChart(
  semanticLabel: 'Rollouts per week, staged and direct',
  variant: CloudyChartVariant.bar,
  xLabels: ['W1', 'W2', 'W3', 'W4', 'W5', 'W6'],
  yAxis: CloudyChartAxis(min: 0, max: 20),
  series: [
    CloudyChartSeries(name: 'staged', values: [11, 14, 12.4, 17.6, 9, 15]),
    CloudyChartSeries(name: 'direct', values: [8, 9.6, 11.6, 13.4, 6, 10]),
  ],
  legend: CloudyChartLegend.key,
);

/// One line under a name of the app's own, with a gap in it.
CloudyChart chartGapSample() => CloudyChart(
  semanticLabel: 'Requests served, seven days',
  xLabels: chartDays,
  yAxis: CloudyChartAxis(
    min: 0,
    max: 40,
    format: (value) => '${value.round()}k',
  ),
  series: const [
    CloudyChartSeries(
      name: 'requests',
      values: [18.2, 22, null, 26, null, 31, 34.6],
    ),
  ],
);
