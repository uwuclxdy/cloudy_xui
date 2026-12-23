// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Shared chart fixtures: the reference sheet's seven-day line chart and a
// six-week bar chart, so the golden files and the behaviour tests draw the
// same data.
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

/// The y axis the line chart reads: 0 to 40, titled.
const CloudyChartAxis chartAxis = CloudyChartAxis(
  min: 0,
  max: 40,
  title: 'Requests, thousands',
);

/// Two line series over [chartDays].
const List<CloudyChartSeries> chartLines = [
  CloudyChartSeries(
    name: 'requests',
    values: [18.2, 22, 15.4, 26, 28.5, 31, 34.6],
  ),
  CloudyChartSeries(name: 'errors', values: [6, 7.5, 5, 9, 8, 10.5, 12]),
];

/// Six week labels for the bar chart.
const List<String> chartWeeks = ['W1', 'W2', 'W3', 'W4', 'W5', 'W6'];

/// Two bar series over [chartWeeks].
const List<CloudyChartSeries> chartBars = [
  CloudyChartSeries(name: 'staged', values: [11, 14, 12.4, 17.6, 9, 15]),
  CloudyChartSeries(name: 'direct', values: [8, 9.6, 11.6, 13.4, 6, 10]),
];

/// The bar chart's axis: 0 to 20, untitled.
const CloudyChartAxis chartBarAxis = CloudyChartAxis(min: 0, max: 20);

/// The line chart with both titles and a toggling legend.
CloudyChart chartLineSample({
  CloudyChartLegend legend = CloudyChartLegend.toggle,
}) => CloudyChart(
  semanticLabel: 'Requests served, seven days',
  xLabels: chartDays,
  xTitle: 'Day',
  yAxis: chartAxis,
  series: chartLines,
  legend: legend,
);

/// The bar chart with a static key.
CloudyChart chartBarSample() => const CloudyChart(
  semanticLabel: 'Rollouts per week, staged and direct',
  variant: CloudyChartVariant.bar,
  xLabels: chartWeeks,
  yAxis: chartBarAxis,
  series: chartBars,
  aspectRatio: 16 / 7,
  legend: CloudyChartLegend.key,
);
