// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The chart: every value can be read by a finger, a keyboard and a screen
// reader; a finger that scrolls the page is the page's; a sample without a
// value says so; it draws itself once; and what an app hands in wrongly is
// refused by name.
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/chart_marks.dart'
    show CloudyChartCurve, CloudyChartMarks;
import 'package:cloudy_xui/src/chart_plot.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/rendering.dart' show SemanticsNode;
import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/chart_samples.dart';
import 'helpers/frame_counts.dart';

Widget _page(Widget child, {bool still = false}) => MaterialApp(
  theme: buildCloudyTheme(),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: still),
    child: child!,
  ),
  home: Scaffold(
    body: ListView(
      children: [
        SizedBox(width: 377, child: child),
        const SizedBox(height: 1200),
      ],
    ),
  ),
);

final Finder _plot = find.byWidgetPredicate(
  (widget) =>
      widget is CloudyChartPlot && widget.scene == CloudyChartScene.marks,
);
final Finder _live = find.byKey(const ValueKey('cloudyChartLive'));

CloudyChartMarks _marks(WidgetTester tester) =>
    tester.widget<CloudyChartPlot>(_plot).marks!;

String? _said(WidgetTester tester) => _live.evaluate().isEmpty
    ? null
    : tester.widget<Semantics>(_live).properties.label;

/// What a screen reader is told by itself anywhere on the page.
List<String> _told(WidgetTester tester) {
  final told = <String>[];
  void walk(SemanticsNode node) {
    if (node.flagsCollection.isLiveRegion) {
      told.add(node.getSemanticsData().label);
    }
    node.visitChildren((child) {
      walk(child);
      return true;
    });
  }

  var root = tester.getSemantics(_plot);
  while (root.parent != null) {
    root = root.parent!;
  }
  walk(root);
  return told;
}

CloudyChart _chart(
  List<double?> values, {
  List<String>? labels,
  String? loading,
}) => CloudyChart(
  semanticLabel: 'Requests',
  xLabels: labels ?? [for (var i = 0; i < values.length; i++) 'S$i'],
  yAxis: const CloudyChartAxis(min: 0, max: 40),
  series: [CloudyChartSeries(name: 'requests', values: values)],
  loading: loading,
);

void main() {
  testWidgets('a finger that rests reads the value under it, moves along and '
      'lets go; one that scrolls reads nothing', (tester) async {
    await tester.pumpWidget(_page(chartLineSample()));
    await tester.pumpAndSettle();
    final box = tester.getRect(_plot);
    final finger = await tester.startGesture(box.centerLeft);
    await tester.pump(const Duration(milliseconds: 200));
    expect(_said(tester), 'Mar 03: requests 18.2, errors 6.0');
    // Straight down with it: the chart has it, not the page.
    await finger.moveBy(const Offset(0, 60));
    await finger.moveTo(box.centerRight);
    await tester.pump();
    expect(_said(tester), 'Mar 09: requests 34.6, errors 12.0');
    expect(tester.getRect(_plot), box);
    await finger.up();
    await tester.pumpAndSettle();
    expect(_said(tester), isNull);

    await tester.dragFrom(box.center, const Offset(0, -100));
    await tester.pump();
    expect(_said(tester), isNull);
    expect(tester.getRect(_plot).top, lessThan(box.top - 50));
  });

  testWidgets('a finger lets go when the system takes it away, and in a '
      'browser that hovers where it was', (tester) async {
    await tester.pumpWidget(_page(chartLineSample()));
    await tester.pumpAndSettle();
    final at = tester.getCenter(_plot);
    for (final leaves in <Future<void> Function(TestGesture)>[
      (finger) => finger.cancel(),
      (finger) async {
        await finger.up();
        await tester.sendEventToBinding(PointerHoverEvent(position: at));
      },
    ]) {
      final finger = await tester.startGesture(at);
      await tester.pump(const Duration(milliseconds: 200));
      expect(_said(tester), 'Mar 06: requests 26.0, errors 9.0');
      await leaves(finger);
      await tester.pumpAndSettle();
      expect(_said(tester), isNull);
    }
  });

  testWidgets('the way from one sample to the next builds and lays out '
      'nothing', (tester) async {
    await tester.pumpWidget(_page(chartLineSample()));
    await tester.pumpAndSettle();
    final box = tester.getRect(_plot);
    final finger = await tester.startGesture(box.center);
    await tester.pump(const Duration(milliseconds: 200));
    await finger.moveBy(const Offset(60, 0));
    await tester.pump();
    expect(await costOf(tester, frames: 4), (builds: 0, layouts: 0));
    await finger.up();
    await tester.pumpAndSettle();
  });

  testWidgets('the mark stays under a finger that moves in every frame', (
    tester,
  ) async {
    await tester.pumpWidget(
      _page(_chart([for (var i = 0; i < 300; i++) 20 + i / 20])),
    );
    await tester.pumpAndSettle();
    final finger = await tester.startGesture(tester.getRect(_plot).centerLeft);
    await tester.pump(const Duration(milliseconds: 200));
    for (var i = 0; i < 30; i++) {
      await finger.moveBy(const Offset(6, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    final at = tester.widget<CloudyChartPlot>(_plot).cursor!.at();
    expect(_said(tester), startsWith('S${at.round()}:'));
    await finger.up();
    await tester.pumpAndSettle();
  });

  testWidgets('a tap leaves its value for a moment, and nothing of it is left '
      'when the page goes meanwhile', (tester) async {
    await tester.pumpWidget(_page(chartLineSample()));
    await tester.pumpAndSettle();
    await tester.tap(_plot);
    await tester.pump();
    expect(_said(tester), 'Mar 06: requests 26.0, errors 9.0');
    await tester.pump(CloudyMotion.reopen);
    await tester.pump();
    expect(_said(tester), isNull);
    await tester.tap(_plot);
    await tester.pump();
    // A timer that outlives it fails the test at its end.
    await tester.pumpWidget(_page(const SizedBox()));
  });

  testWidgets('the arrow keys walk the samples and say each', (tester) async {
    await tester.pumpWidget(_page(chartLineSample()));
    await tester.pumpAndSettle();
    Focus.of(tester.element(_plot)).requestFocus();
    await tester.pump();
    for (final (key, said) in [
      (LogicalKeyboardKey.arrowRight, 'Mar 03: requests 18.2, errors 6.0'),
      (LogicalKeyboardKey.arrowRight, 'Mar 04: requests 22.0, errors 7.5'),
      (LogicalKeyboardKey.arrowLeft, 'Mar 03: requests 18.2, errors 6.0'),
      (LogicalKeyboardKey.arrowLeft, 'Mar 03: requests 18.2, errors 6.0'),
    ]) {
      await tester.sendKeyEvent(key);
      await tester.pump();
      expect(_said(tester), said);
    }
  });

  testWidgets('a screen reader hears the last value at rest, steps to the '
      'others, and is told nothing by itself but what a finger reads', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_page(_chart(const [10, null, 30])));
    await tester.pumpAndSettle();
    final node = find.semantics.byLabel('Requests');
    void expectValue(String value) => expect(node, isSemantics(value: value));
    expectValue('S2: requests 30.0');
    expect(_told(tester), isEmpty);
    tester.semantics.performAction(node, SemanticsAction.decrease);
    await tester.pump();
    expectValue('S1: requests no value');
    // The platform says the new value of what it stepped.
    expect(_told(tester), isEmpty);
    final finger = await tester.startGesture(tester.getRect(_plot).centerLeft);
    await tester.pump(const Duration(milliseconds: 200));
    expect(_told(tester), ['S0: requests 10.0']);
    await finger.up();
    await tester.pumpAndSettle();
    expect(_told(tester), isEmpty);
    handle.dispose();
  });

  testWidgets('a series that is taken out leaves the reading, and stays out '
      'wherever it moves to', (tester) async {
    Widget chart(List<String> names) => _page(
      CloudyChart(
        semanticLabel: 'three',
        xLabels: const ['x', 'y'],
        yAxis: chartAxis,
        legend: CloudyChartLegend.toggle,
        series: [
          for (final name in names)
            CloudyChartSeries(name: name, values: const [1, 2]),
        ],
      ),
    );
    Future<String?> reads() async {
      final finger = await tester.startGesture(
        tester.getRect(_plot).centerLeft,
      );
      await tester.pump(const Duration(milliseconds: 200));
      final said = _said(tester);
      await finger.up();
      await tester.pumpAndSettle();
      return said;
    }

    await tester.pumpWidget(chart(['a', 'b', 'c']));
    await tester.pumpAndSettle();
    await tester.tap(find.text('b'));
    await tester.pumpAndSettle();
    expect(await reads(), 'x: a 1.0, c 1.0');
    await tester.pumpWidget(chart(['b', 'c']));
    await tester.pumpAndSettle();
    expect(await reads(), 'x: c 1.0');
  });

  testWidgets('samples that go while the last of them is read let go of it', (
    tester,
  ) async {
    await tester.pumpWidget(_page(_chart(const [1, 2, 3, 4])));
    await tester.pumpAndSettle();
    final finger = await tester.startGesture(
      tester.getRect(_plot).centerRight - const Offset(1, 0),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(_said(tester), 'S3: requests 4.0');
    await tester.pumpWidget(_page(_chart(const [1, 2])));
    await tester.pump();
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(_said(tester), isNull);
    await finger.up();
    await tester.pumpAndSettle();
  });

  testWidgets('a value that arrives moves the others on and draws none of '
      'them anew', (tester) async {
    await tester.pumpWidget(
      _page(_chart(const [10, 20, 30], labels: ['a', 'b', 'c'])),
    );
    await tester.pumpAndSettle();
    final marks = _marks(tester);
    await tester.pumpWidget(
      _page(_chart(const [20, 30, 40], labels: ['b', 'c', 'd'])),
    );
    // In the frame it arrives everything stands where it did.
    expect(_marks(tester), same(marks));
    expect(
      [
        for (final n in [0, 1, 2]) marks.along(n.toDouble()),
      ],
      [0, .5, 1],
    );
    await tester.pumpAndSettle();
    expect(
      [
        for (final n in [1, 2, 3]) marks.along(n.toDouble()),
      ],
      [0, .5, 1],
    );
    expect(
      [
        for (final n in [0, 1, 2, 3]) marks.runs['requests']!.height(n),
      ],
      [null, 0.5, 0.75, 1],
    );
  });

  testWidgets('it draws itself once: not while it waits for its values, and '
      'not again for others', (tester) async {
    double drawn() => _marks(tester).entrance.value;
    await tester.pumpWidget(_page(_chart(const [], loading: 'Loading')));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(_page(_chart(const [10, 20])));
    expect(drawn(), 0);
    // The chart comes up over what held its place, and is seen then.
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(drawn(), inExclusiveRange(0, 1));
    await tester.pumpAndSettle();
    expect(drawn(), 1);
    await tester.pumpWidget(_page(_chart(const [], loading: 'Loading')));
    await tester.pumpAndSettle();
    await tester.pumpWidget(_page(_chart(const [30, 20])));
    expect(drawn(), 1);
    await tester.pumpAndSettle();
  });

  testWidgets('under reduced motion the marks stand where they belong and '
      'only fade in', (tester) async {
    await tester.pumpWidget(_page(_chart(const [10, 20]), still: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final marks = _marks(tester);
    expect(marks.rise(0), 1);
    expect(marks.entrance.value, inExclusiveRange(0, 1));
    await tester.pumpWidget(_page(_chart(const [30, 20]), still: true));
    expect(marks.runs['requests']!.height(0), 0.75);
    await tester.pumpAndSettle();
  });

  test('the line between two values never leaves the room between them', () {
    for (final heights in <List<double>>[
      [0.2, 0.2, 0.9, 0.9, 0.1],
      [0.5, 0.52, 1, 0, 0.01, 0.4],
    ]) {
      final curve = CloudyChartCurve(3, heights);
      for (var i = 0; i < heights.length - 1; i++) {
        final low = math.min(heights[i], heights[i + 1]);
        final high = math.max(heights[i], heights[i + 1]);
        expect(curve.at(3.0 + i), closeTo(heights[i], 1e-9));
        for (var t = 0.05; t < 1; t += 0.05) {
          expect(
            curve.at(3 + i + t),
            inInclusiveRange(low - 1e-9, high + 1e-9),
            reason: '$heights at ${i + t}',
          );
        }
      }
    }
  });

  testWidgets('what cannot be drawn is refused by its name', (tester) async {
    CloudyChart chart(
      List<CloudyChartSeries> series, {
      double max = 40,
      List<String> labels = const ['a', 'b'],
    }) => CloudyChart(
      semanticLabel: 'bad',
      xLabels: labels,
      yAxis: CloudyChartAxis(min: 0, max: max),
      series: series,
    );
    CloudyChartSeries series(String name, List<double?> values) =>
        CloudyChartSeries(name: name, values: values);
    for (final (bad, message) in [
      (
        chart([
          series('errors', [1, double.nan]),
        ]),
        "CloudyChart: series 'errors' value 1 is NaN; "
            'pass a finite number, or null for a gap',
      ),
      (
        chart([
          series('errors', [1, 2]),
        ], max: double.infinity),
        'CloudyChart: yAxis.max is Infinity; pass finite axis bounds',
      ),
      (
        chart([
          series("it's", [1]),
        ]),
        r"CloudyChart: series 'it\'s' has 1 values for 2 x labels; "
            'pass one value per x label',
      ),
      (
        chart([
          series('errors', [1, 2]),
          series('errors', [3, 4]),
        ]),
        "CloudyChart: two series are named 'errors'; "
            'a series is known by its name, so make them unique',
      ),
      (
        chart([
          for (var i = 0; i < 5; i++) series('s$i', [1, 2]),
        ]),
        'CloudyChart: 5 series, past the cap of 4; drop or merge one',
      ),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_page(bad));
      final error = tester.takeException();
      expect(error, isA<ArgumentError>());
      expect((error as ArgumentError).message, message);
    }
  });
}
