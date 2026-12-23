// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The chart's interactive states, one pointer per golden so each corner is its
// own file: the hover readout on the middle sample (crosshair, the 11px active
// points, the plate settled through --dur-near), the readout on the last
// sample (the plate clamped inside the plot), a long series name wrapping
// inside the plate's 240px cap, and the legend with its second
// series switched off (the series faded through --dur-out, the key hollowed).
// Fine pointer (macOS).
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'dart:math' as math;

import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/chart_samples.dart';
import 'helpers/golden_harness.dart';

final Finder _plot = find.byKey(const ValueKey('cloudyChartPlot'));

/// Hovers the plot at [fraction] of its inner width (a pixel inside its right
/// edge at 1, which a hit test excludes) and settles the plate's entrance.
Interaction _hoverAt(double fraction) => (tester) async {
  final rect = tester.getRect(_plot);
  final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await gesture.addPointer(location: Offset.zero);
  final x = rect.left + 1 + (rect.width - 1) * fraction;
  await gesture.moveTo(Offset(math.min(x, rect.right - 1), rect.center.dy));
  await tester.pump();
  await tester.pump(CloudyMotion.near);
  return gesture.removePointer;
};

/// Taps the second legend key and settles the series' fade.
Future<void> _switchOff(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('cloudyChartLegend.errors')));
  await tester.pump();
  await tester.pump(CloudyMotion.far);
}

void main() {
  for (final brightness in Brightness.values) {
    for (final (scaleLabel, scaler) in cloudyGoldenScales) {
      final corner = '${brightness.name}_$scaleLabel';
      Widget scenario(String name) => GoldenTestGroup(
        children: [
          cloudyScenario(
            name: name,
            brightness: brightness,
            textScaler: scaler,
            platform: TargetPlatform.macOS,
            singleGround: true,
            childBuilder: () => SizedBox(width: 560, child: chartLineSample()),
          ),
        ],
      );
      goldenTest(
        'chart readout $corner',
        fileName: 'chart_readout_$corner',
        whilePerforming: _hoverAt(0.5),
        builder: () => scenario('readout'),
      );
      goldenTest(
        'chart legend off $corner',
        fileName: 'chart_legend_off_$corner',
        whilePerforming: (tester) async {
          await _switchOff(tester);
          return null;
        },
        builder: () => scenario('legend off'),
      );
    }
  }
  goldenTest(
    'chart readout with a long series name',
    fileName: 'chart_readout_long_name',
    whilePerforming: _hoverAt(0.5),
    builder: () => GoldenTestGroup(
      children: [
        cloudyScenario(
          name: 'readout long name',
          brightness: Brightness.dark,
          textScaler: TextScaler.noScaling,
          platform: TargetPlatform.macOS,
          singleGround: true,
          childBuilder: () => const SizedBox(
            width: 560,
            child: CloudyChart(
              semanticLabel: 'latency',
              xLabels: chartDays,
              yAxis: chartAxis,
              series: [
                CloudyChartSeries(
                  name: 'eu-central-1 primary cluster, p95 latency ms',
                  values: [18.2, 22, 15.4, 26, 28.5, 31, 34.6],
                ),
                CloudyChartSeries(
                  name: 'errors',
                  values: [6, 7.5, 5, 9, 8, 10.5, 12],
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
  goldenTest(
    'chart readout at the last sample',
    fileName: 'chart_readout_end',
    whilePerforming: _hoverAt(1),
    builder: () => GoldenTestGroup(
      children: [
        cloudyScenario(
          name: 'readout end',
          brightness: Brightness.dark,
          textScaler: TextScaler.noScaling,
          platform: TargetPlatform.macOS,
          singleGround: true,
          childBuilder: () => SizedBox(width: 560, child: chartLineSample()),
        ),
      ],
    ),
  );
}
