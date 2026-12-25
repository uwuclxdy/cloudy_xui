// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyStatCard: nothing in it or round it jumps when its figure arrives, and
// the sparkline paints a line, its area and its end.
import 'dart:ui' as ui;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _points = [Offset(0.1, 0.5), Offset(0.5, 0.5), Offset(0.9, 0.3)];

Widget _app(String? value, {double scale = 1}) => MaterialApp(
  theme: buildCloudyTheme(),
  home: MediaQuery(
    data: MediaQueryData(textScaler: TextScaler.linear(scale)),
    child: Center(
      child: SizedBox(
        width: 180,
        child: CloudyStatCard(
          label: 'Deployments',
          value: value,
          delta: '12% more',
          deltaTone: CloudyDeltaTone.up,
          sparkline: _points,
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('a figure that arrives stands where its placeholder stood, and '
      'the card keeps its size', (tester) async {
    for (final scale in [1.0, 1.3, 2.0]) {
      await tester.pumpWidget(_app(null, scale: scale));
      final card = tester.getRect(find.byType(CloudyStatCard));
      final bar = tester.getRect(find.byType(CloudySkeleton).first);
      await tester.pumpWidget(_app('1,284', scale: scale));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 48));
        expect(tester.getRect(find.byType(CloudyStatCard)), card);
      }
      final figure = tester.getRect(find.text('1,284'));
      expect((figure.top, figure.height), (bar.top, bar.height));
      await tester.pumpWidget(const SizedBox());
    }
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
      // The tint under it goes out toward the floor: 0.24 at the top of the box
      // and 0.04 at its foot, by hand 0.13 at 15.5 of its 28 and 0.04 at 27.5.
      expect(at(30, 15).a, closeTo(0.13, 0.02));
      expect(at(30, 27).a, closeTo(0.04, 0.01));
      // The line: opaque along its horizontal run.
      expect(at(30, 14).a, greaterThan(0.78));
    },
  );
}
