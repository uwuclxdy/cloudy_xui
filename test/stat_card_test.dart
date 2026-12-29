// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyStatCard: nothing in it or round it jumps when its figure arrives, and
// its line never lies in the figure's way.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _points = [Offset(0.1, 0.5), Offset(0.5, 0.5), Offset(0.9, 0.3)];

Widget _app(
  String? value, {
  double scale = 1,
  TextDirection direction = TextDirection.ltr,
}) => MaterialApp(
  theme: buildCloudyTheme(),
  home: MediaQuery(
    data: MediaQueryData(textScaler: TextScaler.linear(scale)),
    child: Directionality(
      textDirection: direction,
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

  testWidgets('the line stands beside the figure, and not at all where the '
      'figure leaves it no room', (tester) async {
    for (final direction in TextDirection.values) {
      for (final (value, scale, shown) in [
        ('1,284', 1.0, true),
        ('1,284,000', 1.0, false),
        ('1,284,000', 2.0, false),
      ]) {
        final reason = '$value at $scale, ${direction.name}';
        await tester.pumpWidget(
          _app(value, scale: scale, direction: direction),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: reason);
        final figure = tester.getRect(find.text(value));
        final line = tester.getRect(
          find.descendant(
            of: find.byType(CloudyStatCard),
            matching: find.byWidgetPredicate(
              (w) =>
                  w is CustomPaint &&
                  '${w.painter.runtimeType}' == '_SparklineRun',
            ),
          ),
        );
        expect(line.isEmpty, !shown, reason: reason);
        if (shown) expect(line.overlaps(figure), isFalse, reason: reason);
      }
    }
  });
}
