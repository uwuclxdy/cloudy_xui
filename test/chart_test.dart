// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyChart behaviour pins. Expected values come from the web kit, not the
// widget: charts.md's tick rule (one x label per 64px of plot, clamped 3..7,
// stepped down to divide the samples; one y gridline per 48px, 3 or 5),
// components.css's `.chart-*` blocks (11px mono tabular ticks on --text-4,
// 12px sans titles on --text-3, the axis lines as the plot's left and bottom
// borders, the 0.16 area, the 7px point, 11px active point), tokens.css's
// motion (--dur-far 260ms, --dur-out 72ms, --stagger 40ms, --ease-out
// cubic-bezier(0.16, 1, 0.3, 1), --ease cubic-bezier(0.2, 0, 0, 1)) and the
// legend toggle's line, which no pointer floors. The package fonts load in
// tests; JetBrains Mono advances 0.6em, so an 11px tick of n characters is
// 6.6n wide and the "40.0" column is 26.4 + 7 + 8 = 41.4.
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'dart:ui' show Tristate;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/chart.dart'
    show
        CloudyChartSeriesPainter,
        cloudyChartXTickCount,
        cloudyChartXTickIndices,
        cloudyChartYTickCount,
        debugChartEntranceProbeChecks;
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/stat_card.dart' show cloudyLineMarks;
import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart' show SemanticsNode, SemanticsRole;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/chart_samples.dart';
import 'helpers/content_inset.dart';
import 'helpers/focus_probe.dart';
import 'helpers/hit_ring.dart';
import 'helpers/os_flags.dart';
import 'helpers/spring_oracle.dart';

// The web's motion, read off tokens.css rather than the generated table.
const Duration _far = Duration(milliseconds: 260);
const Duration _out = Duration(milliseconds: 72);
const Duration _stagger = Duration(milliseconds: 40);
const Cubic _easeOut = Cubic(0.16, 1, 0.3, 1);
const Cubic _ease = Cubic(0.2, 0, 0, 1);

// A platform whose entrance rides the web's cubic: the viewport tests pin
// when the entrance starts, read on the cubic's numbers.
final ThemeData _cubicTheme = buildCloudyTheme().copyWith(
  platform: TargetPlatform.macOS,
);

/// A bounded loose host: the card at the top left of the 800x600 view.
Widget _loose(Widget card) => Align(alignment: Alignment.topLeft, child: card);

Widget _app(
  Widget child, {
  double width = 560,
  TargetPlatform? platform,
  bool reduceMotion = false,
}) {
  final theme = buildCloudyTheme();
  return MaterialApp(
    theme: platform == null ? theme : theme.copyWith(platform: platform),
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
        child: Center(
          child: SizedBox(width: width, child: child),
        ),
      ),
    ),
  );
}

// Thirteen samples, so 3, 5, 7 and 13 labels divide the axis.
final List<String> _thirteen = [for (var i = 0; i < 13; i++) 'S$i'];
final CloudyChart _thirteenChart = CloudyChart(
  semanticLabel: 'thirteen samples',
  xLabels: _thirteen,
  yAxis: chartAxis.copyWithoutTitle,
  series: [
    CloudyChartSeries(
      name: 'a',
      values: [for (var i = 0; i < 13; i++) i * 3.0],
    ),
  ],
);

extension on CloudyChartAxis {
  CloudyChartAxis get copyWithoutTitle => CloudyChartAxis(min: min, max: max);
}

final Finder _plot = find.byKey(const ValueKey('cloudyChartPlot'));

List<int> _visibleXTicks(int samples) => [
  for (var i = 0; i < samples; i++)
    if (find.byKey(ValueKey('cloudyChartXTick$i')).evaluate().isNotEmpty) i,
];

List<CloudyChartSeriesPainter> _painters(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint, skipOffstage: false))
    .map((c) => c.painter)
    .whereType<CloudyChartSeriesPainter>()
    .toList();

Future<TestGesture> _hover(
  WidgetTester tester,
  double fraction, {
  TestGesture? mouse,
}) async {
  final rect = tester.getRect(_plot);
  var gesture = mouse;
  if (gesture == null) {
    gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
  }
  final x = rect.left + 1 + (rect.width - 1) * fraction;
  await gesture.moveTo(
    Offset(x.clamp(rect.left, rect.right - 1), rect.center.dy),
  );
  await tester.pump();
  return gesture;
}

String? _live(WidgetTester tester) => tester
    .widget<Semantics>(find.byKey(const ValueKey('cloudyChartLive')))
    .properties
    .label;

void main() {
  group('the tick rule', () {
    test(
      'one x label per 64px of plot, clamped 3..7, dividing the samples',
      () {
        // 13 samples: 12 intervals divide into 2, 3, 4, 6 and 12 strides.
        expect(cloudyChartXTickCount(741, 13), 7); // 11 earned, clamped to 7
        expect(cloudyChartXTickCount(448, 13), 7);
        expect(cloudyChartXTickCount(401, 13), 5); // 6 earned, 5 divides
        expect(cloudyChartXTickCount(301, 13), 4); // 4 earned, divides
        expect(cloudyChartXTickCount(100, 13), 3); // 1 earned, clamped up
        // 12 samples: 11 intervals divide only into 1 or 11, so 2 labels.
        expect(cloudyChartXTickCount(448, 12), 2);
        // a sample count under the clamp labels every sample
        expect(cloudyChartXTickCount(741, 2), 2);
        // a larger pitch (the text scale's) earns fewer
        expect(cloudyChartXTickCount(448, 13, pitch: 83.2), 5);
      },
    );

    test('one y gridline per 48px of plot height, 3 or 5', () {
      expect(cloudyChartYTickCount(240), 5);
      expect(cloudyChartYTickCount(239), 3);
      expect(cloudyChartYTickCount(100), 3);
    });

    test('under 480px of chart five or more drop every second label', () {
      expect(cloudyChartXTickIndices(samples: 13, count: 7, chartWidth: 800), [
        0,
        2,
        4,
        6,
        8,
        10,
        12,
      ]);
      expect(cloudyChartXTickIndices(samples: 13, count: 5, chartWidth: 480), [
        0,
        6,
        12,
      ]);
      expect(cloudyChartXTickIndices(samples: 13, count: 4, chartWidth: 300), [
        0,
        4,
        8,
        12,
      ]);
    });

    testWidgets('the label count follows the laid-out width', (tester) async {
      // Wide: plot 800 - 41.4 = 758.6 earns 11, clamped to 7.
      await tester.pumpWidget(_app(_thirteenChart, width: 800));
      expect(tester.getSize(_plot).width, closeTo(758.6, 1e-3));
      expect(_visibleXTicks(13), [0, 2, 4, 6, 8, 10, 12]);
      expect(find.byKey(const ValueKey('cloudyChartYTick4')), findsOneWidget);

      // Narrow: plot 318.6 earns four; under 480 but under five, none drop.
      await tester.pumpWidget(_app(_thirteenChart, width: 360));
      expect(tester.getSize(_plot).width, closeTo(318.6, 1e-3));
      expect(_visibleXTicks(13), [0, 4, 8, 12]);
      // 318.6 * 6 / 16 = 119.5: under five 48px pitches, so three y ticks.
      expect(find.byKey(const ValueKey('cloudyChartYTick2')), findsOneWidget);
      expect(find.byKey(const ValueKey('cloudyChartYTick3')), findsNothing);

      // 460: plot 418.6 earns 6, steps to 5, and the container rule halves
      // it to 3.
      await tester.pumpWidget(_app(_thirteenChart, width: 460));
      expect(_visibleXTicks(13), [0, 6, 12]);
    });

    testWidgets('the x pitch grows with the text scale its labels do', (
      tester,
    ) async {
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
          child: _app(_thirteenChart),
        ),
      );
      // the "40.0" column at 1.3x: 26.4 * 1.3 + 15 = 49.32, plot 510.68;
      // a 64 * 1.3 = 83.2 pitch earns 6, stepped to 5 (an unscaled 64 earns
      // 7); 560 is over the 480 rule, so all five draw
      expect(tester.getSize(_plot).width, closeTo(510.68, 1e-2));
      expect(_visibleXTicks(13), [0, 3, 6, 9, 12]);
    });

    testWidgets('the end labels pull flush with the plot', (tester) async {
      await tester.pumpWidget(_app(_thirteenChart, width: 800));
      final plot = tester.getRect(_plot);
      final first = tester.getRect(
        find.byKey(const ValueKey('cloudyChartXTick0')),
      );
      final last = tester.getRect(
        find.byKey(const ValueKey('cloudyChartXTick12')),
      );
      final mid = tester.getRect(
        find.byKey(const ValueKey('cloudyChartXTick6')),
      );
      expect(first.left, plot.left);
      expect(last.right, plot.right);
      expect(mid.center.dx, plot.left + plot.width / 2);
      // below the plot by --space-2
      expect(first.top, plot.bottom + 8);
    });
  });

  group('the shell', () {
    testWidgets('ticks are 11px mono tabular text-4; titles 12px sans text-3', (
      tester,
    ) async {
      await tester.pumpWidget(_app(chartLineSample()));
      const p = cloudyMocha;
      final tick = tester
          .widget<Text>(find.byKey(const ValueKey('cloudyChartXTick0')))
          .style!;
      expect(tick.fontFamily, 'packages/cloudy_xui/JetBrainsMono');
      expect(tick.fontSize, 11);
      expect(tick.height, 1);
      expect(tick.fontWeight, FontWeight.w400);
      expect(tick.fontFeatures, const [ui.FontFeature.tabularFigures()]);
      expect(tick.color, p.text4);
      final yTick = tester
          .widget<Text>(find.byKey(const ValueKey('cloudyChartYTick0')))
          .style!;
      expect(yTick, tick);
      final title = tester.widget<Text>(find.text('Day')).style!;
      expect(title.fontFamily, 'packages/cloudy_xui/Onest');
      expect(title.fontSize, 12);
      expect(title.height, 1.4);
      expect(title.color, p.text3);
      expect(
        tester.widget<Text>(find.text('Requests, thousands')).style,
        title,
      );
    });

    testWidgets("the axis lines are the plot's 1px left and bottom borders", (
      tester,
    ) async {
      await tester.pumpWidget(_app(chartLineSample()));
      final box =
          tester.widget<DecoratedBox>(_plot).decoration as BoxDecoration;
      final border = box.border! as Border;
      expect(border.left, BorderSide(color: cloudyMocha.text4));
      expect(border.bottom, BorderSide(color: cloudyMocha.text4));
      expect(border.top, BorderSide.none);
      expect(border.right, BorderSide.none);
    });

    testWidgets('the plot keeps its aspect; the chart answers intrinsics', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(IntrinsicHeight(child: _thirteenChart), width: 800),
      );
      final plot = tester.getSize(_plot);
      expect(plot.height, closeTo(758.6 * 6 / 16, 1e-3));
      // the shell is the plot, the 8 + 11 tick row, and no x title
      expect(
        tester.getSize(find.byKey(const ValueKey('cloudyChartShell'))).height,
        closeTo(758.6 * 6 / 16 + 19, 1e-3),
      );
    });

    testWidgets('a y title longer than the plot wraps instead of clipping', (
      tester,
    ) async {
      const long = CloudyChart(
        semanticLabel: 'long title',
        xLabels: ['a', 'b'],
        yAxis: CloudyChartAxis(
          min: 0,
          max: 40,
          title: 'Requests served per region, thousands',
        ),
        series: [
          CloudyChartSeries(name: 'a', values: [1, 2]),
        ],
      );
      await tester.pumpWidget(_app(long, width: 360));
      final title = find.text('Requests served per region, thousands');
      final plot = tester.getRect(_plot);
      final rect = tester.getRect(title);
      // rotated: its height is its line length, held to the plot's height
      expect(rect.height, lessThanOrEqualTo(plot.height));
      // wrapped: more than one 16.8px line side by side
      expect(rect.width, greaterThan(2 * 12 * 1.4 - 1));
      expect(rect.right, lessThanOrEqualTo(plot.left));
    });
  });

  group('the marks', () {
    test("the area and the end mark derive from the line's own points", () {
      const points = [Offset(0, 30), Offset(50, 10), Offset(100, 20)];
      final marks = cloudyLineMarks(points, 50);
      expect(marks.end, const Offset(100, 20));
      expect(marks.area.getBounds(), const Rect.fromLTRB(0, 10, 100, 50));
      expect(marks.line.getBounds(), const Rect.fromLTRB(0, 10, 100, 30));
      expect(marks.area.contains(const Offset(50, 45)), isTrue);
      // the floor runs under both ends: down at the last x, back at the first
      expect(marks.area.contains(const Offset(99, 49.5)), isTrue);
      expect(marks.area.contains(const Offset(1, 49.5)), isTrue);
      expect(marks.area.contains(const Offset(50, 5)), isFalse);
    });

    test(
      'a line paints its 0.16 area, its 2px line and a 7px end point',
      () async {
        final color = cloudyMocha.chartSeries[0];
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, 110, 40));
        CloudyChartSeriesPainter(
          values: const [20, 20, 30, 19.5],
          min: 0,
          max: 40,
          variant: CloudyChartVariant.line,
          index: 0,
          count: 1,
          color: color,
          scale: 1,
          barScales: const [1, 1, 1, 1],
        ).paint(canvas, const Size(99, 40));
        final image = await recorder.endRecording().toImage(110, 40);
        final data = (await image.toByteData())!;
        Color at(int x, int y) {
          final i = (y * 110 + x) * 4;
          return Color.fromARGB(
            data.getUint8(i + 3),
            data.getUint8(i),
            data.getUint8(i + 1),
            data.getUint8(i + 2),
          );
        }

        // value 20 of 40 sits at y 20 (x 0 to 33): the 2px line covers rows 19
        // and 20, and the row under it is the area's tint
        expect(at(16, 19).toARGB32(), color.toARGB32());
        expect(at(16, 20).toARGB32(), color.toARGB32());
        expect(at(16, 21).a, closeTo(0.16, 0.01));
        // under the line, the 16 percent tint down to the floor
        expect(at(16, 38).a, closeTo(0.16, 0.01));
        // above the line, nothing
        expect(at(16, 10).a, 0);
        // the end point: value 19.5 at (99, 20.5), a 7px diameter. Past the
        // line's end, row 20: 2.5 out is inside, 3.5 out is the edge, 4.5 out
        // is clear (a 6px point would leave 3.5 out bare).
        expect(at(101, 20).toARGB32(), color.toARGB32());
        expect(at(102, 20).a, inExclusiveRange(0.2, 0.8));
        expect(at(103, 20).a, 0);
      },
    );

    testWidgets("series take the palette's chart slots in order", (
      tester,
    ) async {
      await tester.pumpWidget(_app(chartLineSample()));
      await tester.pump(_far);
      final colors = _painters(tester).map((p) => p.color).toList();
      expect(colors, [cloudyMocha.chartSeries[0], cloudyMocha.chartSeries[1]]);
      final marks = tester
          .widgetList<Container>(
            find.byKey(const ValueKey('cloudyChartLegendMark')),
          )
          .map((c) => (c.decoration! as BoxDecoration).color)
          .toList();
      expect(marks, [cloudyMocha.chartSeries[0], cloudyMocha.chartSeries[1]]);
    });

    testWidgets('legend marks: a 12x3 pill for lines, a 12x8 swatch for bars', (
      tester,
    ) async {
      await tester.pumpWidget(_app(chartLineSample()));
      final mark = find.byKey(const ValueKey('cloudyChartLegendMark')).first;
      expect(tester.getSize(mark), const Size(12, 3));
      await tester.pumpWidget(_app(chartBarSample(), width: 360));
      final swatch = find.byKey(const ValueKey('cloudyChartLegendMark')).first;
      expect(tester.getSize(swatch), const Size(12, 8));
      final corners =
          (tester.widget<Container>(swatch).decoration! as BoxDecoration)
                  .borderRadius!
              as BorderRadius;
      // `.legend-swatch { border-radius: calc(var(--r-1) * 0.3) }`:
      // 12 * 0.3, to the double's own rounding.
      for (final c in [
        corners.topLeft,
        corners.topRight,
        corners.bottomLeft,
        corners.bottomRight,
      ]) {
        expect(c, isA<Radius>().having((r) => r.x, 'x', closeTo(3.6, 1e-9)));
        expect(c.x, c.y);
      }
    });
  });

  group('the data entrance', () {
    testWidgets('lines grow from the floor and fade in over 260ms ease-out', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(chartLineSample(), platform: TargetPlatform.macOS),
      );
      expect(_painters(tester).first.scale, 0);
      expect(
        tester
            .widget<Opacity>(
              find.byKey(const ValueKey('cloudyChartEntrance.requests')),
            )
            .opacity,
        0,
      );
      // the frame that composites it on screen starts the entrance after it;
      // the next is the entrance's first tick
      await tester.pump();
      await tester.pump(_far ~/ 2);
      expect(
        _painters(tester).first.scale,
        closeTo(_easeOut.transform(0.5), 1e-9),
      );
      await tester.pump(_far ~/ 2);
      expect(_painters(tester).first.scale, 1);
      // it never replays
      await tester.pumpWidget(_app(chartLineSample()));
      expect(_painters(tester).first.scale, 1);
    });

    testWidgets('bars stagger by band at 40ms, capped at six', (tester) async {
      await tester.pumpWidget(
        _app(
          CloudyChart(
            semanticLabel: 'eight bands',
            variant: CloudyChartVariant.bar,
            xLabels: [for (var i = 0; i < 8; i++) 'B$i'],
            yAxis: chartBarAxis,
            series: [CloudyChartSeries(name: 'a', values: List.filled(8, 10))],
          ),
          platform: TargetPlatform.macOS,
        ),
      );
      // the frame that composites it on screen starts the entrance after it;
      // the next is the entrance's first tick
      await tester.pump();
      await tester.pump(_stagger * 6);
      final scales = _painters(tester).first.barScales;
      double at(Duration elapsed) =>
          _easeOut.transform(elapsed.inMicroseconds / _far.inMicroseconds);
      expect(scales[0], closeTo(at(_stagger * 6), 1e-9));
      expect(scales[1], closeTo(at(_stagger * 5), 1e-9));
      expect(scales[4], closeTo(at(_stagger * 2), 1e-9));
      // the sixth band onward share the fifth stagger
      for (final b in [5, 6, 7]) {
        expect(scales[b], closeTo(at(_stagger), 1e-9), reason: 'band $b');
      }
      // the line scale stays 1: bars carry their own geometry
      expect(_painters(tester).first.scale, 1);
    });

    testWidgets('android: lines grow on the default spring, the fade keeps '
        '260ms ease-out', (tester) async {
      await tester.pumpWidget(
        _app(chartLineSample(), platform: TargetPlatform.android),
      );
      // the frame that composites it on screen starts the entrance after it;
      // the next is the entrance's first tick
      await tester.pump();
      final fade = find.byKey(const ValueKey('cloudyChartEntrance.requests'));
      var elapsed = Duration.zero;
      for (final step in const [45, 45, 90, 90, 90]) {
        final d = Duration(milliseconds: step);
        await tester.pump(d);
        elapsed += d;
        final ms = elapsed.inMilliseconds;
        expect(
          _painters(tester).first.scale,
          closeTo(springAt(m3Default, elapsed), 1e-9),
          reason: 'scale at ${ms}ms',
        );
        expect(
          tester.widget<Opacity>(fade).opacity,
          closeTo(_easeOut.transform(math.min(1, ms / 260)), 1e-9),
          reason: 'fade at ${ms}ms',
        );
      }
      await tester.pumpAndSettle();
      expect(_painters(tester).first.scale, 1);
    });

    testWidgets('android: each bar rises on the default spring after its '
        'stagger', (tester) async {
      await tester.pumpWidget(
        _app(
          CloudyChart(
            semanticLabel: 'eight bands',
            variant: CloudyChartVariant.bar,
            xLabels: [for (var i = 0; i < 8; i++) 'B$i'],
            yAxis: chartBarAxis,
            series: [CloudyChartSeries(name: 'a', values: List.filled(8, 10))],
          ),
          platform: TargetPlatform.android,
        ),
      );
      await tester.pump();
      await tester.pump(_stagger * 6);
      final scales = _painters(tester).first.barScales;
      for (var b = 0; b < 8; b++) {
        expect(
          scales[b],
          closeTo(springAt(m3Default, _stagger * (6 - math.min(b, 5))), 1e-9),
          reason: 'band $b',
        );
      }
      await tester.pumpAndSettle();
      expect(_painters(tester).first.barScales, everyElement(1));
    });

    for (final os in [false, true]) {
      testWidgets('reduced motion snaps the geometry and keeps the fade'
          '${os ? ' (the OS flag)' : ''}', (tester) async {
        if (os) osRemoveAnimations(tester);
        await tester.pumpWidget(_app(chartLineSample(), reduceMotion: true));
        expect(_painters(tester).first.scale, 1);
        Finder fade() =>
            find.byKey(const ValueKey('cloudyChartEntrance.requests'));
        expect(tester.widget<Opacity>(fade()).opacity, 0);
        // the frame that composites it on screen starts the entrance after it;
        // the next is the entrance's first tick
        await tester.pump();
        await tester.pump(_far ~/ 2);
        expect(
          tester.widget<Opacity>(fade()).opacity,
          closeTo(_ease.transform(0.5), 1e-9),
        );
        await tester.pump(_far ~/ 2);
        expect(tester.widget<Opacity>(fade()).opacity, 1);
      });
    }
  });

  group('the legend toggle', () {
    testWidgets('a button whose pressed state is its series being on', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_app(chartLineSample()));
      final key = find.byKey(const ValueKey('cloudyChartLegend.errors'));
      var data = tester.getSemantics(key);
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.flagsCollection.isToggled, Tristate.isTrue);
      expect(data.label, 'errors');

      await tester.tap(key);
      await tester.pump();
      data = tester.getSemantics(key);
      expect(data.flagsCollection.isToggled, Tristate.isFalse);
      handle.dispose();
    });

    testWidgets('off fades the series over 72ms; on returns over 260ms', (
      tester,
    ) async {
      await tester.pumpWidget(_app(chartLineSample()));
      await tester.pump(_far);
      final key = find.byKey(const ValueKey('cloudyChartLegend.errors'));
      AnimatedOpacity series() => tester.widget<AnimatedOpacity>(
        find.byKey(const ValueKey('cloudyChartSeries.errors')),
      );
      await tester.tap(key);
      await tester.pump();
      expect(series().opacity, 0);
      expect(series().duration, _out);
      expect(series().curve, _ease);
      await tester.tap(key);
      await tester.pump();
      expect(series().opacity, 1);
      expect(series().duration, _far);
      expect(series().curve, _easeOut);
      // the other series never moved
      expect(
        tester
            .widget<AnimatedOpacity>(
              find.byKey(const ValueKey('cloudyChartSeries.requests')),
            )
            .opacity,
        1,
      );
    });

    testWidgets('label: text-3, hover text; off text-4, hover text-3; hollow', (
      tester,
    ) async {
      const p = cloudyMocha;
      await tester.pumpWidget(
        _app(chartLineSample(), platform: TargetPlatform.macOS),
      );
      final key = find.byKey(const ValueKey('cloudyChartLegend.errors'));
      Color? text() => tester
          .widget<AnimatedDefaultTextStyle>(
            find.descendant(
              of: key,
              matching: find.byType(AnimatedDefaultTextStylePreserved),
            ),
          )
          .style
          .color;
      BoxDecoration mark() =>
          tester
                  .widget<Container>(
                    find.descendant(
                      of: key,
                      matching: find.byKey(
                        const ValueKey('cloudyChartLegendMark'),
                      ),
                    ),
                  )
                  .decoration!
              as BoxDecoration;
      expect(text(), p.text3);
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await gesture.moveTo(tester.getCenter(key));
      await tester.pump();
      expect(text(), p.text);
      await tester.tap(key);
      await tester.pump();
      expect(text(), p.text3);
      await gesture.moveTo(Offset.zero);
      await tester.pump();
      expect(text(), p.text4);
      expect(mark().color, isNull);
      expect(mark().border, Border.all(color: p.chartSeries[1], width: 1.5));
      // nothing changes size
      expect(
        tester.getSize(
          find.descendant(
            of: key,
            matching: find.byKey(const ValueKey('cloudyChartLegendMark')),
          ),
        ),
        const Size(12, 3),
      );
    });

    testWidgets('a row is its own text line on every platform', (tester) async {
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      for (final platform in [
        TargetPlatform.macOS,
        TargetPlatform.iOS,
        TargetPlatform.android,
      ]) {
        debugDefaultTargetPlatformOverride = platform;
        await tester.pumpWidget(_app(chartLineSample()));
        // the item is its own text line (12px at the body's 1.55)
        final row = find.byKey(const ValueKey('cloudyChartLegend.requests'));
        expect(
          tester.getSize(row).height,
          tester
              .getSize(
                find.descendant(of: row, matching: find.text('requests')),
              )
              .height,
          reason: platform.name,
        );
        expect(tester.getSize(row).height, lessThan(44), reason: '$platform');
      }
      debugDefaultTargetPlatformOverride = null;
    });
  });

  group('the readout', () {
    testWidgets('a hover shows the crosshair, the plate and the live reading', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(chartLineSample(), platform: TargetPlatform.macOS),
      );
      await tester.pump(_far);
      await _hover(tester, 0.5);
      expect(
        find.byKey(const ValueKey('cloudyChartCrosshair')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('cloudyChartPlateHead')))
            .data,
        'Mar 06',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('cloudyChartPlateValue1')))
            .data,
        '9.0',
      );
      expect(_live(tester), 'Mar 06: requests 26.0, errors 9.0');
      expect(_painters(tester).map((p) => p.active), [3, 3]);
      // the value is mono tabular in --text, the head too
      final value = tester
          .widget<Text>(find.byKey(const ValueKey('cloudyChartPlateValue0')))
          .style!;
      expect(value.fontFamily, 'packages/cloudy_xui/JetBrainsMono');
      expect(value.fontFeatures, const [ui.FontFeature.tabularFigures()]);
      expect(value.color, cloudyMocha.text);
    });

    testWidgets("the plate's lit edge takes no layout: 5px in, both themes", (
      tester,
    ) async {
      // `.tooltip { padding: 5px 10px }` under `--elev-float`, whose `--lit-2`
      // is an inset box-shadow: a top edge dark, a bottom edge light.
      // One mouse for both passes: a second pointer added while the first is
      // still down trips the mouse tracker.
      TestGesture? mouse;
      for (final brightness in Brightness.values) {
        await tester.pumpWidget(
          MaterialApp(
            theme: buildCloudyTheme(brightness: brightness)
                .copyWith(platform: TargetPlatform.macOS),
            home: Center(child: SizedBox(width: 560, child: chartLineSample())),
          ),
        );
        await tester.pump(_far);
        mouse = await _hover(tester, 0.5, mouse: mouse);
        await tester.pump(const Duration(milliseconds: 180));
        final insets = contentInsets(
          tester,
          find.byKey(const ValueKey('cloudyChartPlate')),
        );
        expect(insets.top, 5, reason: brightness.name);
        expect(insets.bottom, 5, reason: brightness.name);
      }
    });

    testWidgets("the plate takes the tooltip's corner, 12", (tester) async {
      await tester.pumpWidget(
        _app(chartLineSample(), platform: TargetPlatform.macOS),
      );
      await tester.pump(_far);
      await _hover(tester, 0.5);
      await tester.pump(const Duration(milliseconds: 180));
      // `.popover.tooltip.chart-plate`: `.tooltip { border-radius:
      // var(--r-1) }` sits after `.popover`'s --r-2 at one weight.
      expect(
        (tester
                    .widget<Container>(
                      find.byKey(const ValueKey('cloudyChartPlate')),
                    )
                    .decoration!
                as BoxDecoration)
            .borderRadius,
        BorderRadius.circular(12),
      );
    });

    testWidgets('the plate never hangs past the plot', (tester) async {
      await tester.pumpWidget(
        _app(chartLineSample(), platform: TargetPlatform.macOS),
      );
      await tester.pump(_far);
      final mouse = await _hover(tester, 1);
      await tester.pump(const Duration(milliseconds: 180));
      final plate = tester.getRect(
        find.byKey(const ValueKey('cloudyChartPlate')),
      );
      final plot = tester.getRect(_plot);
      expect(plate.right, lessThanOrEqualTo(plot.right));
      expect(plate.top, plot.top + 8);
      await _hover(tester, 0, mouse: mouse);
      await tester.pump(const Duration(milliseconds: 180));
      expect(
        tester.getRect(find.byKey(const ValueKey('cloudyChartPlate'))).left,
        greaterThanOrEqualTo(plot.left + 1),
      );
    });

    testWidgets('only a reading is a live region: none at rest or after the '
        'pointer leaves', (tester) async {
      // iOS speaks a live region new to the tree, or one whose label
      // changed, whatever the label: a flag merged up into the plot's node
      // makes that node live, which posts the chart's name at mount, and a
      // region emptied as the pointer leaves posts again.
      final handle = tester.ensureSemantics();
      List<String> live() {
        final out = <String>[];
        void walk(SemanticsNode n) {
          if (n.flagsCollection.isLiveRegion) {
            out.add(n.getSemanticsData().label);
          }
          n.visitChildren((c) {
            walk(c);
            return true;
          });
        }

        var root = tester.getSemantics(find.byType(CloudyChart));
        while (root.parent != null) {
          root = root.parent!;
        }
        walk(root);
        return out;
      }

      await tester.pumpWidget(
        _app(chartLineSample(), platform: TargetPlatform.macOS),
      );
      await tester.pump(_far);
      expect(live(), isEmpty);
      final mouse = await _hover(tester, 0.5);
      expect(live(), ['Mar 06: requests 26.0, errors 9.0']);
      await mouse.moveTo(tester.getRect(_plot).topLeft - const Offset(40, 40));
      await tester.pump(_far);
      expect(live(), isEmpty);
      handle.dispose();
    });

    testWidgets('an off series leaves the plate and the reading', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(chartLineSample(), platform: TargetPlatform.macOS),
      );
      await tester.pump(_far);
      await tester.tap(find.byKey(const ValueKey('cloudyChartLegend.errors')));
      await tester.pump(_far);
      await _hover(tester, 0.5);
      expect(_live(tester), 'Mar 06: requests 26.0');
      expect(
        find.byKey(const ValueKey('cloudyChartPlateValue1')),
        findsNothing,
      );
    });

    testWidgets('data that shrinks under a closing plate drops it', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(chartLineSample(), platform: TargetPlatform.macOS),
      );
      await tester.pump(_far);
      final mouse = await _hover(tester, 1);
      await tester.pump(const Duration(milliseconds: 180));
      await mouse.moveTo(Offset.zero);
      await tester.pump();
      // the plate is closing on sample 6 when the data drops to three
      expect(find.byKey(const ValueKey('cloudyChartPlate')), findsOneWidget);
      await tester.pumpWidget(
        _app(
          CloudyChart(
            semanticLabel: 'three days',
            xLabels: chartDays.sublist(0, 3),
            yAxis: chartAxis,
            series: [
              for (final s in chartLines)
                CloudyChartSeries(name: s.name, values: s.values.sublist(0, 3)),
            ],
            legend: CloudyChartLegend.toggle,
          ),
          platform: TargetPlatform.macOS,
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('cloudyChartPlate')), findsNothing);
    });

    testWidgets('arrow keys walk the samples and write the live region', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(chartLineSample(), platform: TargetPlatform.macOS),
      );
      await tester.pump(_far);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(_live(tester), 'Mar 03: requests 18.2, errors 6.0');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(_live(tester), 'Mar 04: requests 22.0, errors 7.5');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(_live(tester), 'Mar 03: requests 18.2, errors 6.0');
    });

    testWidgets('a touch reads while held and lets go on lift', (tester) async {
      await tester.pumpWidget(_app(chartLineSample()));
      await tester.pump(_far);
      final rect = tester.getRect(_plot);
      final gesture = await tester.startGesture(
        Offset(rect.left + 1 + (rect.width - 1) / 6, rect.center.dy),
      );
      await tester.pump();
      expect(_live(tester), 'Mar 04: requests 22.0, errors 7.5');
      await gesture.up();
      await tester.pump();
      expect(find.byKey(const ValueKey('cloudyChartCrosshair')), findsNothing);
    });

    // A held finger's hit path keeps the plot's listener after the chart
    // leaves the tree, so the rest of the touch still reaches it.
    for (final (name, end) in <(String, Future<void> Function(TestGesture))>[
      ('lifted', (g) => g.up()),
      ('cancelled', (g) => g.cancel()),
      ('moved', (g) => g.moveBy(const Offset(60, 0))),
    ]) {
      testWidgets('a touch held while the chart is removed, then $name, '
          'reports nothing', (tester) async {
        await tester.pumpWidget(_app(chartLineSample()));
        await tester.pump(_far);
        final rect = tester.getRect(_plot);
        final gesture = await tester.startGesture(rect.center);
        await tester.pump();
        expect(
          find.byKey(const ValueKey('cloudyChartCrosshair')),
          findsOneWidget,
        );
        await tester.pumpWidget(_app(const SizedBox()));
        await end(gesture);
        await tester.pump(_far);
        expect(tester.takeException(), isNull);
        if (name == 'moved') {
          await gesture.up();
          await tester.pump();
          expect(tester.takeException(), isNull);
        }
      });
    }

    testWidgets('android: the plate settles on the fast spring and fades over '
        '180ms', (tester) async {
      await tester.pumpWidget(
        _app(chartLineSample(), platform: TargetPlatform.android),
      );
      await tester.pumpAndSettle();
      await _hover(tester, 0.5);
      final plate = find.byKey(const ValueKey('cloudyChartPlate'));
      final moves = find.ancestor(of: plate, matching: find.byType(Transform));
      var elapsed = Duration.zero;
      for (final step in const [30, 30, 60]) {
        final d = Duration(milliseconds: step);
        await tester.pump(d);
        elapsed += d;
        final x = springAt(m3Fast, elapsed);
        final ms = elapsed.inMilliseconds;
        final matrices = tester
            .widgetList<Transform>(moves)
            .map((t) => t.transform)
            .toList();
        expect(
          matrices.map((m) => m.getTranslation().y),
          contains(closeTo(-4 * (1 - x), 1e-9)),
          reason: 'rise at ${ms}ms',
        );
        expect(
          matrices.map((m) => m.entry(0, 0)),
          contains(closeTo(0.98 + 0.02 * x, 1e-6)),
          reason: 'scale at ${ms}ms',
        );
        expect(
          tester
              .widget<Opacity>(
                find.ancestor(of: plate, matching: find.byType(Opacity)).first,
              )
              .opacity,
          closeTo(_easeOut.transform(math.min(1, ms / 180)), 1e-9),
          reason: 'fade at ${ms}ms',
        );
      }
    });

    testWidgets('the plate enters on a 4px settle; reduced motion only fades', (
      tester,
    ) async {
      TestGesture? mouse;
      for (final reduce in [false, true]) {
        await tester.pumpWidget(
          _app(
            chartLineSample(),
            platform: TargetPlatform.macOS,
            reduceMotion: reduce,
          ),
        );
        await tester.pump(_far);
        mouse = await _hover(tester, 0.5, mouse: mouse);
        final moves = find.ancestor(
          of: find.byKey(const ValueKey('cloudyChartPlate')),
          matching: find.byType(Transform),
        );
        if (reduce) {
          expect(moves, findsNothing);
        } else {
          final matrices = tester
              .widgetList<Transform>(moves)
              .map((t) => t.transform)
              .toList();
          // translateY(-4px) scale(0.98) at the entrance's first frame
          expect(
            matrices.map((m) => m.getTranslation().y),
            contains(closeTo(-4, 1e-9)),
          );
          expect(
            matrices.map((m) => m.entry(0, 0)),
            contains(closeTo(0.98, 1e-6)),
          );
        }
        await mouse.moveTo(Offset.zero);
        await tester.pumpWidget(const SizedBox());
      }
    });

    for (final os in [false, true]) {
      testWidgets('reduced motion: the plate fades in over --dur-near on '
          'ease-out and out over --dur-out-near on ease'
          '${os ? ' (the OS flag)' : ''}', (tester) async {
        if (os) osRemoveAnimations(tester);
        await tester.pumpWidget(
          _app(
            chartLineSample(),
            platform: TargetPlatform.macOS,
            reduceMotion: true,
          ),
        );
        await tester.pump(_far);
        final mouse = await _hover(tester, 0.5);
        final plate = find.byKey(const ValueKey('cloudyChartPlate'));
        double opacity() => tester
            .widget<Opacity>(
              find.ancestor(of: plate, matching: find.byType(Opacity)).first,
            )
            .opacity;
        await tester.pump(const Duration(milliseconds: 90));
        expect(opacity(), closeTo(_easeOut.transform(0.5), 1e-9));
        await tester.pumpAndSettle();
        expect(opacity(), 1);
        await mouse.moveTo(Offset.zero);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 54));
        expect(opacity(), closeTo(1 - _ease.transform(0.5), 1e-9));
      });
    }
  });

  group('off-states', () {
    testWidgets('empty: no grid, no ticks, the axis lines and one line', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const CloudyChart(
            semanticLabel: 'Requests served',
            xLabels: [],
            yAxis: chartAxis,
            emptyMessage: 'no requests in this range',
          ),
        ),
      );
      expect(find.byKey(const ValueKey('cloudyChartGrid')), findsNothing);
      expect(find.byKey(const ValueKey('cloudyChartYTick0')), findsNothing);
      expect(find.byKey(const ValueKey('cloudyChartTickMarks')), findsNothing);
      expect(_plot, findsOneWidget);
      final style = tester
          .widget<Text>(find.text('no requests in this range'))
          .style!;
      expect(style.fontSize, 12);
      expect(style.color, cloudyMocha.text4);
      // centred on the plot
      expect(
        tester.getCenter(find.text('no requests in this range')),
        tester.getCenter(_plot) + const Offset(0.5, -0.5),
      );
    });

    testWidgets('loading: five skeleton columns and the status line', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(
          const CloudyChart(
            semanticLabel: 'Requests served',
            xLabels: [],
            yAxis: chartAxis,
            loading: 'Loading requests',
          ),
        ),
      );
      expect(find.byType(CloudySkeleton), findsNWidgets(5));
      expect(find.byKey(const ValueKey('cloudyChartGrid')), findsNothing);
      expect(find.bySemanticsLabel('Loading requests'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('error: the danger callout seated in the plot', (tester) async {
      await tester.pumpWidget(
        _app(
          const CloudyChart(
            semanticLabel: 'Requests served',
            xLabels: chartDays,
            yAxis: chartAxis,
            series: chartLines,
            error: (title: 'This range is missing data', body: 'Reload.'),
          ),
        ),
      );
      final callout = tester.widget<CloudyCallout>(find.byType(CloudyCallout));
      expect(callout.variant, CloudyCalloutVariant.danger);
      expect(callout.title, 'This range is missing data');
      expect(find.byKey(const ValueKey('cloudyChartGrid')), findsNothing);
      expect(_painters(tester), isEmpty);
      final plot = tester.getRect(_plot);
      expect(
        plot.contains(tester.getCenter(find.byType(CloudyCallout))),
        isTrue,
      );
    });

    group('an overlay taller than the plot', () {
      // The off-states golden's error cell: a 360 column on the card ground,
      // its 20px padding leaving the chart 320 wide, text at 1.3x.
      const error = CloudyChart(
        semanticLabel: 'Requests served',
        xLabels: [],
        yAxis: chartAxis,
        error: (
          title: 'This range is missing data',
          body: 'Pick a range that ends before today, or reload to try again.',
        ),
      );
      const empty = CloudyChart(
        semanticLabel: 'Requests served',
        xLabels: [],
        yAxis: chartAxis,
        // An empty panel with an icon, a lede and an action: taller than the
        // narrow plot at 1.3x.
        emptyState: CloudyEmptyState(
          key: ValueKey('tall'),
          icon: CloudyIcons.folder,
          title: 'No requests yet',
          lede: 'Requests show here once the first deploy serves traffic.',
          action: CloudyButton(label: 'Deploy now', onPressed: null),
        ),
      );
      const data = CloudyChart(
        semanticLabel: 'Requests served',
        xLabels: chartDays,
        yAxis: chartAxis,
        series: chartLines,
      );

      Future<void> pumpIn(
        WidgetTester tester,
        Widget chart, {
        Widget Function(Widget card) host = _loose,
        double scale = 1.3,
        double width = 360,
      }) => tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
          home: MediaQuery(
            data: MediaQueryData(
              size: const Size(800, 600),
              textScaler: TextScaler.linear(scale),
            ),
            child: host(
              SizedBox(
                width: width,
                child: CloudyCard(key: const ValueKey('card'), child: chart),
              ),
            ),
          ),
        ),
      );

      Rect rectOf(WidgetTester tester, String key) =>
          tester.getRect(find.byKey(ValueKey(key)));

      void expectHeld(WidgetTester tester, Rect content) {
        final plot = tester.getRect(_plot);
        final card = rectOf(tester, 'card');
        // The axis lines are the plot's left and bottom 1px borders.
        expect(content.left, greaterThanOrEqualTo(plot.left + 1));
        expect(content.right, lessThanOrEqualTo(plot.right));
        expect(content.top, greaterThanOrEqualTo(plot.top));
        expect(content.bottom, lessThanOrEqualTo(plot.bottom - 1));
        // Grown to the content, never to the parent's spare height.
        expect(plot.height, closeTo(content.height + 1, 0.01));
        expect(card.contains(content.topLeft), isTrue);
        expect(card.contains(content.bottomRight), isTrue);
        // A callout squeezed shorter than its text paints the text past its
        // own box: the text's own rect holds too.
        final text = find.byKey(const ValueKey('cloudyCalloutBodyText'));
        if (text.evaluate().isNotEmpty) {
          expect(
            tester.getRect(text).bottom,
            lessThanOrEqualTo(content.bottom),
          );
        }
        expect(tester.takeException(), isNull);
      }

      testWidgets('error at 1.3x in a narrow card: the callout stays inside '
          'the axis and the card', (tester) async {
        await pumpIn(tester, error);
        expectHeld(tester, rectOf(tester, 'cloudyCalloutBody'));
      });

      testWidgets('empty: a tall empty state stays inside the axis and the '
          'card', (tester) async {
        await pumpIn(tester, empty);
        final content = rectOf(tester, 'tall');
        expectHeld(tester, content);
        // Its last row, the action, lands inside its own box.
        expect(
          tester.getRect(find.text('Deploy now')).bottom,
          lessThanOrEqualTo(content.bottom),
        );
      });

      testWidgets('under IntrinsicHeight the error callout stays inside', (
        tester,
      ) async {
        // A dashboard row of equal-height cards.
        await pumpIn(
          tester,
          error,
          host: (card) => Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 360,
              child: SingleChildScrollView(
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [Expanded(child: card)],
                  ),
                ),
              ),
            ),
          ),
        );
        expectHeld(tester, rectOf(tester, 'cloudyCalloutBody'));
      });

      testWidgets('a bounded parent leaves an error plot at the data '
          "plot's height when the callout fits", (tester) async {
        Future<double> plotIn(Widget chart) async {
          // 560 wide: the short callout keeps one row inside the aspect plot.
          await pumpIn(
            tester,
            chart,
            scale: 1,
            width: 560,
            host: (card) => Align(
              alignment: Alignment.topLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 500),
                child: card,
              ),
            ),
          );
          return tester.getSize(_plot).height;
        }

        final dataH = await plotIn(data);
        final errorH = await plotIn(
          const CloudyChart(
            semanticLabel: 'Requests served',
            xLabels: [],
            yAxis: chartAxis,
            error: (title: 'Missing', body: 'Reload.'),
          ),
        );
        final emptyH = await plotIn(
          const CloudyChart(
            semanticLabel: 'Requests served',
            xLabels: [],
            yAxis: chartAxis,
            emptyMessage: 'no requests in this range',
          ),
        );
        expect(errorH, dataH);
        expect(emptyH, dataH);
      });

      CloudyChart withTitle(CloudyChart c) => CloudyChart(
        semanticLabel: c.semanticLabel,
        xLabels: c.xLabels,
        yAxis: c.yAxis,
        series: c.series,
        error: c.error,
        emptyState: c.emptyState,
        xTitle: 'Day of the week',
      );

      testWidgets('the x title sits under a grown plot where the data shell '
          'puts it', (tester) async {
        double titleGap(WidgetTester tester) =>
            tester.getTopLeft(find.text('Day of the week')).dy -
            tester.getRect(_plot).bottom;
        await pumpIn(tester, withTitle(data));
        final want = titleGap(tester);
        // The x tick row and the 4px gutter under the plot.
        expect(want, greaterThan(CloudySpace.s1));
        for (final chart in [error, empty]) {
          await pumpIn(tester, withTitle(chart));
          expect(titleGap(tester), want, reason: '${chart.error}');
          expect(
            tester.getSize(find.text('Day of the week')).width,
            tester.getSize(_plot).width,
            reason: 'the title centres on the plot width',
          );
        }
      });

      testWidgets('dry layout answers the grown height', (tester) async {
        for (final chart in [error, empty, withTitle(error)]) {
          await pumpIn(tester, chart);
          final shell = tester.renderObject<RenderBox>(
            find.byKey(const ValueKey('cloudyChartShell')),
          );
          expect(
            shell.getDryLayout(BoxConstraints(maxWidth: shell.size.width)),
            shell.size,
            reason: '${chart.error}',
          );
        }
      });

      for (final baseline in TextBaseline.values) {
        for (final xTitle in [null, 'Day of the week']) {
          testWidgets(
            'an ${baseline.name} baseline row keeps the chart in place across '
            'data, loading, error and empty${xTitle == null ? '' : ', with an '
                      'x title'}',
            (tester) async {
              Future<double> topIn(CloudyChart chart) async {
                await pumpIn(
                  tester,
                  chart,
                  scale: 1,
                  width: 560,
                  host: (card) => Align(
                    alignment: Alignment.topLeft,
                    child: SizedBox(
                      width: 700,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: baseline,
                        children: [
                          const Text('Requests'),
                          Expanded(child: card),
                        ],
                      ),
                    ),
                  ),
                );
                // The chart answers its dry baseline as it lays out.
                final box = tester.renderObject<RenderBox>(
                  find.byType(CloudyChart),
                );
                // The row placed both on their laid-out baselines; the dry
                // ones must land on the same line.
                final label = tester.renderObject<RenderBox>(
                  find.text('Requests'),
                );
                final top = tester.getTopLeft(find.byType(CloudyChart)).dy;
                expect(
                  top +
                      box.getDryBaseline(
                        BoxConstraints(maxWidth: box.size.width),
                        baseline,
                      )!,
                  closeTo(
                    tester.getTopLeft(find.text('Requests')).dy +
                        label.getDryBaseline(const BoxConstraints(), baseline)!,
                    0.01,
                  ),
                  reason: 'dry baseline, ${chart.loading ?? chart.error}',
                );
                return top;
              }

              CloudyChart chart({
                List<CloudyChartSeries> series = const [],
                List<String> xLabels = const [],
                String? loading,
                ({String title, String body})? error,
                String? emptyMessage,
              }) => CloudyChart(
                semanticLabel: 'Requests served',
                xLabels: xLabels,
                yAxis: chartAxis,
                series: series,
                loading: loading,
                error: error,
                emptyMessage: emptyMessage,
                xTitle: xTitle,
              );

              final dataTop = await topIn(
                chart(series: chartLines, xLabels: chartDays),
              );
              // The label sits on the top y tick's baseline, below the top.
              expect(dataTop, isNot(0));
              for (final other in [
                chart(loading: 'Loading requests'),
                chart(error: (title: 'Missing', body: 'Reload.')),
                chart(emptyMessage: 'no requests in this range'),
              ]) {
                expect(
                  await topIn(other),
                  dataTop,
                  reason: '${other.loading ?? other.error ?? 'empty'}',
                );
              }
            },
          );
        }
      }

      testWidgets('the error callout is only as wide as it needs in a wide '
          'plot', (tester) async {
        await pumpIn(
          tester,
          const CloudyChart(
            semanticLabel: 'Requests served',
            xLabels: [],
            yAxis: chartAxis,
            error: (title: 'Missing', body: 'Reload.'),
          ),
          scale: 1,
          width: 760,
        );
        final callout = tester.getSize(
          find.byKey(const ValueKey('cloudyCalloutBody')),
        );
        // Its row fills any width it is offered, so the cap is what keeps it
        // narrower than the plot inside the axis line.
        expect(callout.width, lessThan(tester.getSize(_plot).width - 1 - 100));
      });

      testWidgets('an empty-state action holding a LayoutBuilder lays out', (
        tester,
      ) async {
        await pumpIn(
          tester,
          CloudyChart(
            semanticLabel: 'Requests served',
            xLabels: const [],
            yAxis: chartAxis,
            emptyState: CloudyEmptyState(
              title: 'No requests yet',
              action: LayoutBuilder(
                builder: (_, box) => const SizedBox(
                  key: ValueKey('action'),
                  width: 80,
                  height: 30,
                ),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        expect(find.byKey(const ValueKey('action')), findsOneWidget);
      });
    });

    testWidgets('the error callout is no alert and no live region', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(
          const CloudyChart(
            semanticLabel: 'Requests served',
            xLabels: chartDays,
            yAxis: chartAxis,
            series: chartLines,
            error: (title: 'This range is missing data', body: 'Reload.'),
          ),
        ),
      );
      final node = tester.getSemantics(
        find.byKey(const ValueKey('cloudyCalloutBody')),
      );
      for (SemanticsNode? n = node; n != null; n = n.parent) {
        expect(n.getSemanticsData().role, isNot(SemanticsRole.alert));
        expect(n.flagsCollection.isLiveRegion, isFalse);
      }
      handle.dispose();
    });
  });

  group('the entrance waits for the viewport', () {
    Widget list(Widget chart, {ScrollController? controller, double gap = 0}) =>
        MaterialApp(
          theme: _cubicTheme,
          home: ListView(
            controller: controller,
            children: [
              // 600px of test viewport: a 700px gap seats the chart below the
              // fold, inside the list's 250px cache so it is built
              SizedBox(height: gap),
              Center(child: SizedBox(width: 560, child: chart)),
              const SizedBox(height: 1200),
            ],
          ),
        );

    testWidgets('below the fold it rests until scrolled in, then plays once', (
      tester,
    ) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        list(chartLineSample(), controller: controller, gap: 700),
      );
      // a start in the first frame's post-frame check would tick from the next
      await tester.pump();
      await tester.pump(_far * 2);
      expect(_painters(tester).first.scale, 0);
      expect(_entranceOpacity(tester), 0);
      controller.jumpTo(300);
      // the frame that lays the scroll out checks the view and starts it;
      // the next is the entrance's first tick
      await tester.pump();
      await tester.pump();
      await tester.pump(_far ~/ 2);
      expect(
        _painters(tester).first.scale,
        closeTo(_easeOut.transform(0.5), 1e-9),
      );
      await tester.pump(_far);
      expect(_painters(tester).first.scale, 1);
      // out of view and back: no replay
      controller.jumpTo(0);
      await tester.pump();
      controller.jumpTo(300);
      await tester.pump();
      await tester.pump();
      expect(_painters(tester).first.scale, 1);
    });

    testWidgets('a layout that moves it into view starts it unscrolled', (
      tester,
    ) async {
      final gap = ValueNotifier<double>(700);
      addTearDown(gap.dispose);
      await tester.pumpWidget(
        ValueListenableBuilder<double>(
          valueListenable: gap,
          builder: (context, value, _) => list(chartLineSample(), gap: value),
        ),
      );
      // a start in the first frame's post-frame check would tick from the next
      await tester.pump();
      await tester.pump(_far * 2);
      expect(_painters(tester).first.scale, 0);
      gap.value = 0;
      await tester.pump();
      await tester.pump();
      await tester.pump(_far ~/ 2);
      expect(
        _painters(tester).first.scale,
        closeTo(_easeOut.transform(0.5), 1e-9),
      );
    });

    testWidgets('the bottom 10% of the view does not count (rootMargin -10%)', (
      tester,
    ) async {
      // ui.js observes with rootMargin '0px 0px -10% 0px': of the 600px test
      // viewport only the top 540 counts. A 560px gap seats the chart's top
      // inside the bottom band, where it rests.
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        list(chartLineSample(), controller: controller, gap: 560),
      );
      await tester.pump();
      await tester.pump(_far * 2);
      expect(_painters(tester).first.scale, 0);
      // 30px up: its top at 530, above the band, so it plays
      controller.jumpTo(30);
      await tester.pump();
      await tester.pump();
      await tester.pump(_far ~/ 2);
      expect(
        _painters(tester).first.scale,
        closeTo(_easeOut.transform(0.5), 1e-9),
      );
    });

    testWidgets('a recreated scroll position still starts it on scroll', (
      tester,
    ) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      final physics = ValueNotifier<ScrollPhysics>(
        const ClampingScrollPhysics(),
      );
      addTearDown(physics.dispose);
      // one instance across the physics swap, so the chart does not rebuild
      // with the list and only its scroll-view dependency can tell it
      final chart = Center(
        child: SizedBox(width: 560, child: chartLineSample()),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: _cubicTheme,
          home: ValueListenableBuilder<ScrollPhysics>(
            valueListenable: physics,
            builder: (context, value, _) => ListView(
              controller: controller,
              physics: value,
              children: [
                const SizedBox(height: 700),
                chart,
                const SizedBox(height: 1200),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(_far * 2);
      expect(_painters(tester).first.scale, 0);
      // a physics of another type makes the Scrollable build a new position
      physics.value = const BouncingScrollPhysics();
      await tester.pump();
      controller.jumpTo(300);
      await tester.pump();
      await tester.pump();
      await tester.pump(_far ~/ 2);
      expect(
        _painters(tester).first.scale,
        closeTo(_easeOut.transform(0.5), 1e-9),
      );
    });

    testWidgets('an inner scroll view below the outer fold holds it', (
      tester,
    ) async {
      final outer = ScrollController();
      addTearDown(outer.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: _cubicTheme,
          home: ListView(
            controller: outer,
            children: [
              const SizedBox(height: 700),
              SizedBox(
                height: 300,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    SizedBox(
                      width: 560,
                      child: chartLineSample(legend: CloudyChartLegend.none),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 1200),
            ],
          ),
        ),
      );
      await tester.pump();
      await tester.pump(_far * 2);
      // inside the horizontal list's box, but that box is below the fold
      expect(_painters(tester).first.scale, 0);
      // top at 560: inside the outer view's uncounted bottom tenth (540 to
      // 600); the inner list's own bottom does not take the margin
      outer.jumpTo(140);
      await tester.pump();
      await tester.pump();
      await tester.pump(_far);
      expect(_painters(tester).first.scale, 0);
      // the outer list brings it up: top at 400, inside the counted 540
      outer.jumpTo(300);
      await tester.pump();
      await tester.pump();
      await tester.pump(_far ~/ 2);
      expect(
        _painters(tester).first.scale,
        closeTo(_easeOut.transform(0.5), 1e-9),
      );
    });

    // Under a tenth of the 600px test view: its top can never cross the line
    // at 540 while it sits at the bottom edge.
    CloudyChart short() => CloudyChart(
      semanticLabel: 'Requests served',
      xLabels: chartDays,
      yAxis: chartAxis.copyWithoutTitle,
      series: chartLines,
      aspectRatio: 16,
    );
    final shortChart = find.byType(CloudyChart);

    void expectUnderTheLine(WidgetTester tester) {
      expect(tester.getSize(shortChart).height, lessThan(60));
      expect(tester.getTopLeft(shortChart).dy, greaterThan(540));
      expect(tester.getTopLeft(shortChart).dy, lessThan(600));
    }

    // ui.js counts a scroller within 1px of its end as at the end
    // (`scrollTop >= max - 1`)
    for (final (shortBy, plays) in [(0.0, true), (1.0, true), (2.0, false)]) {
      testWidgets('a short chart last in a list, ${shortBy}px short of the '
          'end: ${plays ? 'plays' : 'waits'}', (tester) async {
        final controller = ScrollController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          MaterialApp(
            theme: _cubicTheme,
            home: ListView(
              controller: controller,
              children: [
                // below the fold, inside the list's 250px cache so it is built
                const SizedBox(height: 700),
                Center(child: SizedBox(width: 560, child: short())),
              ],
            ),
          ),
        );
        await tester.pump();
        await tester.pump(_far * 2);
        expect(_painters(tester).first.scale, 0);
        controller.jumpTo(controller.position.maxScrollExtent - shortBy);
        await tester.pump();
        expectUnderTheLine(tester);
        await tester.pump();
        await tester.pump(_far ~/ 2);
        expect(
          _painters(tester).first.scale,
          plays ? closeTo(_easeOut.transform(0.5), 1e-9) : 0,
        );
      });
    }

    for (final (name, home) in <(String, Widget Function(Widget))>[
      (
        'a screen that cannot scroll',
        (chart) => Stack(
          children: [Positioned(left: 0, width: 560, bottom: 0, child: chart)],
        ),
      ),
      (
        'a horizontal list off its end (only a vertical scroller can lift it)',
        (chart) => Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 60,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: SizedBox(width: 560, child: chart),
                  ),
                  const SizedBox(width: 1200),
                ],
              ),
            ),
          ],
        ),
      ),
      (
        'a reversed list at its end (its first child at the bottom)',
        (chart) => ListView(
          reverse: true,
          children: [
            Center(child: SizedBox(width: 560, child: chart)),
            const SizedBox(height: 1200),
          ],
        ),
      ),
    ]) {
      testWidgets('under the line on $name: it plays on first view', (
        tester,
      ) async {
        await tester.pumpWidget(
          MaterialApp(theme: _cubicTheme, home: home(short())),
        );
        expectUnderTheLine(tester);
        await tester.pump();
        await tester.pump(_far ~/ 2);
        expect(
          _painters(tester).first.scale,
          closeTo(_easeOut.transform(0.5), 1e-9),
        );
      });
    }

    testWidgets('under the line in a vertical list short of its end, a '
        'horizontal list at its end does not lift the wait', (tester) async {
      final inner = ScrollController();
      addTearDown(inner.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: _cubicTheme,
          home: ListView(
            children: [
              const SizedBox(height: 545),
              SizedBox(
                height: 60,
                child: ListView(
                  controller: inner,
                  scrollDirection: Axis.horizontal,
                  children: [
                    const SizedBox(width: 400),
                    Align(
                      alignment: Alignment.topCenter,
                      child: SizedBox(width: 560, child: short()),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 1200),
            ],
          ),
        ),
      );
      inner.jumpTo(inner.position.maxScrollExtent);
      await tester.pump();
      expectUnderTheLine(tester);
      await tester.pump();
      await tester.pump(_far * 2);
      expect(_painters(tester).first.scale, 0);
    });

    testWidgets('one already in view plays on first data', (tester) async {
      await tester.pumpWidget(list(chartLineSample()));
      await tester.pump();
      await tester.pump(_far ~/ 2);
      expect(
        _painters(tester).first.scale,
        closeTo(_easeOut.transform(0.5), 1e-9),
      );
    });

    // An outer vertical list whose physics a parent swaps without rebuilding
    // the chart, around a 300px inner list holding it: a bare MaterialApp,
    // no Scaffold.
    Widget nested(
      Widget inner,
      ValueNotifier<ScrollPhysics> physics,
      ScrollController outer,
    ) => MaterialApp(
      theme: _cubicTheme,
      home: ValueListenableBuilder<ScrollPhysics>(
        valueListenable: physics,
        builder: (context, value, _) => ListView(
          controller: outer,
          physics: value,
          children: [
            const SizedBox(height: 700),
            inner,
            const SizedBox(height: 1200),
          ],
        ),
      ),
    );

    Widget inner(Axis axis) => SizedBox(
      height: 300,
      child: ListView(
        scrollDirection: axis,
        children: [
          Center(
            child: SizedBox(
              width: 560,
              child: chartLineSample(legend: CloudyChartLegend.none),
            ),
          ),
        ],
      ),
    );

    for (final axis in Axis.values) {
      testWidgets('${axis.name} in vertical, outer physics swapped, scrolled '
          'in: it plays', (tester) async {
        final outer = ScrollController();
        addTearDown(outer.dispose);
        final physics = ValueNotifier<ScrollPhysics>(
          const ClampingScrollPhysics(),
        );
        addTearDown(physics.dispose);
        await tester.pumpWidget(nested(inner(axis), physics, outer));
        await tester.pump();
        await tester.pump(_far * 2);
        expect(_painters(tester).first.scale, 0);
        // a physics of another type makes the outer Scrollable build a new
        // position; the chart is one instance, so it does not rebuild
        physics.value = const BouncingScrollPhysics();
        await tester.pump();
        // its top at 400, inside the counted 540
        outer.jumpTo(300);
        await tester.pump();
        await tester.pump();
        await tester.pump(_far ~/ 2);
        expect(
          _painters(tester).first.scale,
          closeTo(_easeOut.transform(0.5), 1e-9),
        );
      });
    }

    testWidgets('the probe checks only while armed and painted, and disarms '
        'at the play', (tester) async {
      final outer = ScrollController();
      addTearDown(outer.dispose);
      final physics = ValueNotifier<ScrollPhysics>(
        const ClampingScrollPhysics(),
      );
      addTearDown(physics.dispose);
      debugChartEntranceProbeChecks = 0;
      await tester.pumpWidget(nested(inner(Axis.vertical), physics, outer));
      await tester.pump();
      await tester.pump(_far * 2);
      physics.value = const BouncingScrollPhysics();
      await tester.pump();
      // below the outer list's paint extent the chart is laid out, never
      // composited, so the probe has not run
      expect(debugChartEntranceProbeChecks, 0);
      outer.jumpTo(300);
      // the one frame that composites it on screen: one check, then the play
      await tester.pump();
      expect(debugChartEntranceProbeChecks, 1);
      await tester.pump();
      await tester.pump(_far);
      expect(_painters(tester).first.scale, 1);
      // disarmed: scrolling it out and back composites it with no check
      for (final offset in [0.0, 300.0, 150.0]) {
        outer.jumpTo(offset);
        await tester.pump();
      }
      expect(debugChartEntranceProbeChecks, 1);
    });

    for (final (name, wrap)
        in <(String, Widget Function(Widget, {required bool hidden}))>[
          (
            'offstage',
            (child, {required hidden}) =>
                Offstage(offstage: hidden, child: child),
          ),
          (
            'ticker-muted',
            (child, {required hidden}) =>
                TickerMode(enabled: !hidden, child: child),
          ),
        ]) {
      testWidgets('$name it waits, and plays once shown', (tester) async {
        final hidden = ValueNotifier<bool>(true);
        addTearDown(hidden.dispose);
        await tester.pumpWidget(
          _app(
            ValueListenableBuilder<bool>(
              valueListenable: hidden,
              builder: (context, value, child) => wrap(child!, hidden: value),
              child: chartLineSample(),
            ),
            platform: TargetPlatform.macOS,
          ),
        );
        await tester.pump();
        await tester.pump(_far * 2);
        expect(_painters(tester).first.scale, 0);
        hidden.value = false;
        await tester.pump();
        await tester.pump();
        await tester.pump(_far ~/ 2);
        expect(
          _painters(tester).first.scale,
          closeTo(_easeOut.transform(0.5), 1e-9),
        );
      });
    }

    testWidgets('in view but loading, it waits for the data', (tester) async {
      Widget chart({required bool loading}) => CloudyChart(
        semanticLabel: 'Requests served',
        xLabels: chartDays,
        yAxis: chartAxis,
        series: chartLines,
        loading: loading ? 'Loading requests' : null,
      );
      await tester.pumpWidget(list(chart(loading: true)));
      await tester.pump(_far * 2);
      await tester.pumpWidget(list(chart(loading: false)));
      expect(_painters(tester).first.scale, 0);
      // the frame that composites it on screen starts the entrance after it;
      // the next is the entrance's first tick
      await tester.pump();
      await tester.pump(_far ~/ 2);
      expect(
        _painters(tester).first.scale,
        closeTo(_easeOut.transform(0.5), 1e-9),
      );
    });
  });

  group('the boundary', () {
    String? messageOf(Object? error) =>
        error is ArgumentError ? error.message as String? : '$error';

    testWidgets('a non-finite sample fails naming the series and index', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const CloudyChart(
            semanticLabel: 'bad',
            xLabels: ['a', 'b', 'c', 'd'],
            yAxis: chartAxis,
            series: [
              CloudyChartSeries(name: 'requests', values: [1, 2, 3, 4]),
              CloudyChartSeries(name: 'errors', values: [1, 2, 3, double.nan]),
            ],
          ),
        ),
      );
      expect(
        messageOf(tester.takeException()),
        "CloudyChart: series 'errors' value 3 is NaN; "
        'pass a finite number for every sample',
      );
    });

    testWidgets('a non-finite axis bound fails naming the bound', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const CloudyChart(
            semanticLabel: 'bad',
            xLabels: ['a'],
            yAxis: CloudyChartAxis(min: 0, max: double.infinity),
            series: [
              CloudyChartSeries(name: 'requests', values: [1]),
            ],
          ),
        ),
      );
      expect(
        messageOf(tester.takeException()),
        'CloudyChart: yAxis.max is Infinity; pass finite axis bounds',
      );
    });

    testWidgets('a series of the wrong length fails naming both lengths', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const CloudyChart(
            semanticLabel: 'bad',
            xLabels: chartDays,
            yAxis: chartAxis,
            series: [
              CloudyChartSeries(name: 'errors', values: [1, 2, 3, 4, 5, 6]),
            ],
          ),
        ),
      );
      expect(
        messageOf(tester.takeException()),
        "CloudyChart: series 'errors' has 6 values for 7 x labels; "
        'pass one value per x label',
      );
    });

    testWidgets('a name in an error reads quoted, its own quote escaped', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const CloudyChart(
            semanticLabel: 'bad',
            xLabels: ['a'],
            yAxis: chartAxis,
            series: [
              CloudyChartSeries(name: "it's", values: [1, 2]),
            ],
          ),
        ),
      );
      expect(
        messageOf(tester.takeException()),
        r"CloudyChart: series 'it\'s' has 2 values for 1 x labels; "
        'pass one value per x label',
      );
    });

    testWidgets('a fifth series fails naming the count and the cap', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          CloudyChart(
            semanticLabel: 'bad',
            xLabels: const ['a'],
            yAxis: chartAxis,
            series: [
              for (var i = 0; i < 5; i++)
                CloudyChartSeries(name: 's$i', values: const [1]),
            ],
          ),
        ),
      );
      expect(
        messageOf(tester.takeException()),
        'CloudyChart: 5 series, past the cap of 4; '
        'a fifth series is a legend problem, so drop or merge one',
      );
    });

    testWidgets('two series of one name fail: names key the legend', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const CloudyChart(
            semanticLabel: 'bad',
            xLabels: ['a'],
            yAxis: chartAxis,
            series: [
              CloudyChartSeries(name: 'errors', values: [1]),
              CloudyChartSeries(name: 'errors', values: [2]),
            ],
          ),
        ),
      );
      expect(
        messageOf(tester.takeException()),
        "CloudyChart: two series are named 'errors'; "
        'series names key the legend, so make them unique',
      );
    });
  });

  group('readout and legend', () {
    testWidgets('a long series name wraps inside the 240px plate', (
      tester,
    ) async {
      const long = 'eu-central-1 primary cluster, p95 latency ms';
      await tester.pumpWidget(
        _app(
          const CloudyChart(
            semanticLabel: 'latency',
            xLabels: chartDays,
            yAxis: chartAxis,
            series: [
              CloudyChartSeries(name: long, values: [1, 2, 3, 4, 5, 6, 7]),
            ],
          ),
          platform: TargetPlatform.macOS,
        ),
      );
      await tester.pump(_far);
      await _hover(tester, 0.5);
      await tester.pump(const Duration(milliseconds: 180));
      expect(tester.takeException(), isNull);
      final plate = tester.getRect(
        find.byKey(const ValueKey('cloudyChartPlate')),
      );
      expect(plate.width, lessThanOrEqualTo(240));
      // the name took more than one line
      expect(tester.getSize(find.text(long)).height, greaterThan(12 * 1.4 + 1));
    });

    testWidgets('the off state follows the series name, not its position', (
      tester,
    ) async {
      const three = [
        CloudyChartSeries(name: 'a', values: [1, 2]),
        CloudyChartSeries(name: 'b', values: [2, 3]),
        CloudyChartSeries(name: 'c', values: [3, 4]),
      ];
      Widget chart(List<CloudyChartSeries> series) => CloudyChart(
        semanticLabel: 'three',
        xLabels: const ['x', 'y'],
        yAxis: chartAxis,
        series: series,
        legend: CloudyChartLegend.toggle,
      );
      await tester.pumpWidget(_app(chart(three)));
      await tester.pump(_far);
      await tester.tap(find.text('b'));
      await tester.pump(_far);
      expect(_layerOpacities(tester), [1, 0, 1]);
      // 'a' leaves: 'b' stays off, 'c' stays on
      await tester.pumpWidget(_app(chart(three.sublist(1))));
      await tester.pump(_far);
      expect(_layerOpacities(tester), [0, 1]);
      // 'b' leaves and comes back: a name that left drops its off state
      await tester.pumpWidget(_app(chart(three.sublist(2))));
      await tester.pumpWidget(_app(chart(three.sublist(1))));
      await tester.pump(_far);
      expect(_layerOpacities(tester), [1, 1]);
    });

    testWidgets('with every series off the reading is the x value alone', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(chartLineSample(), platform: TargetPlatform.macOS),
      );
      await tester.pump(_far);
      await tester.tap(find.text('requests'));
      await tester.tap(find.text('errors'));
      await tester.pump(_far);
      await _hover(tester, 0.5);
      expect(_live(tester), 'Mar 06');
    });
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('${platform.name}: a legend toggle takes a tap in its touch '
        'ring under the router', (tester) async {
      final legend = find.byKey(const ValueKey('cloudyChartLegend.requests'));
      // One per fresh chart: the series starts on and a landed tap turns it
      // off.
      int off() =>
          tester.getSemantics(legend).flagsCollection.isToggled ==
              Tristate.isTrue
          ? 0
          : 1;
      Widget sample() => SizedBox(width: 480, child: chartLineSample());
      await tester.pumpWidget(_app(sample(), platform: TargetPlatform.macOS));
      final desktop = tester.getSize(legend);
      await expectTouchRing(
        tester,
        platform: platform,
        build: sample,
        box: legend,
        size: desktop,
        count: off,
      );
    });
  }

  testWidgets('the focused plot shows the card through it, bg only on the 1px '
      'rim', (tester) async {
    await tester.pumpWidget(
      _app(
        cloudyProbeGround(
          ground: cloudyMocha.surface1,
          child: chartLineSample(),
        ),
        platform: TargetPlatform.macOS,
      ),
    );
    await tester.pump(_far);
    cloudyProbeFocus(tester, _plot);
    await tester.pump();
    final plot = tester.getRect(_plot);
    final [inside, rim] = await cloudyProbePixels(tester, [
      // Past the 1px axis, between the top grid line and the series.
      Offset(plot.left + 3.5, plot.top + 3.5),
      Offset(plot.center.dx, plot.top - 0.5),
    ]);
    expect(inside, cloudyArgb(cloudyMocha.surface1));
    expect(rim, cloudyArgb(cloudyMocha.bg));
  });

  testWidgets('a focused legend toggle keeps the bg keyline on its 1px rim', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        cloudyProbeGround(
          ground: cloudyMocha.surface1,
          child: chartLineSample(),
        ),
        platform: TargetPlatform.macOS,
      ),
    );
    await tester.pump(_far);
    final legend = find.byKey(const ValueKey('cloudyChartLegend.errors'));
    // `.legend-toggle` sets no box-shadow of its own (only its off swatch
    // does), so the base `:focus-visible` keyline holds.
    cloudyProbeFocus(
      tester,
      find.descendant(of: legend, matching: find.text('errors')),
    );
    await tester.pump();
    final box = tester.getRect(legend);
    final [rim] = await cloudyProbePixels(tester, [
      Offset(box.center.dx, box.top - 0.5),
    ]);
    expect(rim, cloudyArgb(cloudyMocha.bg));
  });
}

/// The entrance opacity over the first series' marks.
double _entranceOpacity(WidgetTester tester) => tester
    .widget<Opacity>(
      find
          .ancestor(
            of: find.byWidgetPredicate(
              (w) => w is CustomPaint && w.painter is CloudyChartSeriesPainter,
              skipOffstage: false,
            ),
            matching: find.byType(Opacity, skipOffstage: false),
          )
          .first,
    )
    .opacity;

/// Each series layer's legend opacity, in series order.
List<double> _layerOpacities(WidgetTester tester) => [
  for (final paint
      in find
          .byWidgetPredicate(
            (w) => w is CustomPaint && w.painter is CloudyChartSeriesPainter,
          )
          .evaluate())
    tester
        .widget<AnimatedOpacity>(
          find
              .ancestor(
                of: find.byWidget(paint.widget),
                matching: find.byType(AnimatedOpacityPreserved),
              )
              .first,
        )
        .opacity,
];
