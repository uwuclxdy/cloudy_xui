// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyStatCard pins: the tile surface (surface1 + drawn line + r2 + s5), the
// label/value/delta treatments, the delta tone colours, and the sparkline
// painter's line + area tint + end dot. Expected values come from the const
// palette/type/radii/space, never re-read off the widget.
import 'dart:ui' as ui;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(child: child),
);

const _points = [Offset(0.1, 0.5), Offset(0.5, 0.5), Offset(0.9, 0.3)];

void main() {
  testWidgets('the tile paints surface1, the drawn line, r2 and s5', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(const CloudyStatCard(label: 'Deployments', value: '1,284')),
    );
    final container = tester.widget<Container>(
      find.byKey(const ValueKey('cloudyStatCardBody')),
    );
    final deco = container.decoration! as BoxDecoration;
    expect(deco.color, cloudyMocha.surface1);
    expect(deco.boxShadow, [cloudyMocha.cardLine]);
    // components.css `.card, .stat-card { border-radius: var(--r-2); }`.
    expect(deco.borderRadius, BorderRadius.circular(20));
    expect(container.padding, const EdgeInsets.all(CloudySpace.s5));
  });

  testWidgets('the label is 11px 500 text3 sans', (tester) async {
    await tester.pumpWidget(
      _app(const CloudyStatCard(label: 'Deployments', value: '1,284')),
    );
    final text = tester.widget<Text>(find.text('Deployments'));
    expect(text.style!.fontSize, CloudyType.xs.fontSize);
    expect(text.style!.fontWeight, CloudyType.w500);
    expect(text.style!.color, cloudyMocha.text3);
    expect(text.style!.fontFamily, CloudyType.sansFamily);
  });

  testWidgets('the value is the mono tabular stat readout in text', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(const CloudyStatCard(label: 'Deployments', value: '1,284')),
    );
    final text = tester.widget<Text>(find.text('1,284'));
    expect(text.style!.fontSize, CloudyType.statValue.fontSize);
    expect(text.style!.letterSpacing, -1.02);
    expect(text.style!.fontFamily, CloudyType.monoFamily);
    expect(text.style!.color, cloudyMocha.text);
  });

  testWidgets('the value steps to the t-6 size under 768px', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      _app(const CloudyStatCard(label: 'Deployments', value: '1,284')),
    );
    final text = tester.widget<Text>(find.text('1,284'));
    expect(text.style!.fontSize, CloudyType.xl.fontSize);
  });

  // The web's `max-width: 768px` is inclusive, and `-0.03em` re-resolves at
  // the smaller size: 26 x -0.03 = -0.78, 34 x -0.03 = -1.02.
  for (final (width, size, tracking) in [
    (768.0, 26.0, -0.78),
    (769.0, 34.0, -1.02),
  ]) {
    testWidgets(
      'at ${width.toInt()}px the value is ${size}px tracked $tracking',
      (tester) async {
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          _app(const CloudyStatCard(label: 'Deployments', value: '1,284')),
        );
        final text = tester.widget<Text>(find.text('1,284'));
        expect(text.style!.fontSize, size);
        expect(text.style!.letterSpacing, closeTo(tracking, 1e-9));
      },
    );
  }

  // At 1.3x the em re-resolves at the rendered size: 26 x 1.3 x -0.03 =
  // -1.014, 34 x 1.3 x -0.03 = -1.326.
  for (final (width, tracking) in [(768.0, -1.014), (769.0, -1.326)]) {
    testWidgets('at ${width.toInt()}px and 1.3x the value tracks $tracking', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(),
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(1.3)),
              child: const Center(
                child: CloudyStatCard(label: 'Deployments', value: '1,284'),
              ),
            ),
          ),
        ),
      );
      final text = tester.widget<Text>(find.text('1,284'));
      expect(text.style!.letterSpacing, closeTo(tracking, 1e-9));
    });
  }

  testWidgets('a neutral delta is text3, up is success, down is danger', (
    tester,
  ) async {
    for (final (tone, expected) in [
      (null, cloudyMocha.text3),
      (CloudyDeltaTone.up, cloudyMocha.success),
      (CloudyDeltaTone.down, cloudyMocha.danger),
    ]) {
      await tester.pumpWidget(
        _app(
          CloudyStatCard(
            label: 'Error rate',
            value: '0.04%',
            delta: 'from 0.06%',
            deltaTone: tone,
          ),
        ),
      );
      final text = tester.widget<Text>(find.text('from 0.06%'));
      expect(text.style!.fontSize, CloudyType.sm.fontSize);
      expect(text.style!.color, expected, reason: 'tone $tone');
    }
  });

  testWidgets('the sparkline is 28px tall with the series-1 colour', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const CloudyStatCard(
          label: 'Error rate',
          value: '0.04%',
          sparkline: _points,
        ),
      ),
    );
    final sparkFinder = find.descendant(
      of: find.byType(CloudyStatCard),
      matching: find.byType(CustomPaint),
    );
    final paint = tester.widget<CustomPaint>(sparkFinder);
    final sparkSize = tester.getSize(sparkFinder);
    expect(sparkSize.height, 28);
    final painter = paint.painter! as CloudySparklinePainter;
    expect(painter.color, cloudyMocha.chartSeries[0]);
    expect(painter.points, _points);
  });

  test('the sparkline painter repaints on a changed colour or points', () {
    const a = CloudySparklinePainter(_points, Color(0xFF000000));
    const b = CloudySparklinePainter(_points, Color(0xFFFFFFFF));
    const c = CloudySparklinePainter([
      Offset.zero,
      Offset(1, 1),
    ], Color(0xFF000000));
    expect(a.shouldRepaint(b), isTrue);
    expect(a.shouldRepaint(c), isTrue);
    expect(
      a.shouldRepaint(const CloudySparklinePainter(_points, Color(0xFF000000))),
      isFalse,
    );
  });

  test(
    'the sparkline painter paints the line, area tint and end dot',
    () async {
      final color = cloudyMocha.chartSeries[0];
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, 100, 28));
      CloudySparklinePainter(_points, color).paint(canvas, const Size(100, 28));
      final image = await recorder.endRecording().toImage(100, 28);
      final data = (await image.toByteData())!;
      Color at(int x, int y) {
        final i = (y * 100 + x) * 4;
        return Color.fromARGB(
          data.getUint8(i + 3),
          data.getUint8(i),
          data.getUint8(i + 1),
          data.getUint8(i + 2),
        );
      }

      // The end mark: a filled 3px circle at (90, 8.4), opaque series colour.
      expect(at(90, 8).toARGB32(), color.toARGB32());
      // The area tint: under the horizontal run (y 14), 16 percent alpha.
      expect(at(30, 27).a, closeTo(0.16, 0.01));
      // The line: opaque along its horizontal run.
      expect(at(30, 14).a, greaterThan(0.78));
    },
  );
}
