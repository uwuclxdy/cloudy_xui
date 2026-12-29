// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The container and text-style twins run each property, and each part of a
// decoration, as its own CSS transition (CSS Transitions 1 §3): a colour in
// Oklab, a shadow list padded with clear zero-length shadows, and a move kept
// at its whole length when sent back (only a colour, a border or a shadow
// takes the reversing shortening factor).
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/oklab.dart';

const _length = Duration(milliseconds: 120);

// Two colours no token paints, so both sides read their painted channels.
const _from = Color(0xFF102A44);
const _to = Color(0xFFE2B04C);

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
  home: Center(child: child),
);

Widget _box({
  Color fill = _from,
  Color edge = _from,
  List<BoxShadow>? shadows,
  double inset = 0,
}) => AnimatedContainerPreserved(
  // The SDK's default curve, linear, keeps every expected share exact.
  duration: _length,
  padding: EdgeInsets.all(inset),
  decoration: BoxDecoration(
    color: fill,
    border: Border.all(color: edge, width: 2),
    boxShadow: shadows,
  ),
  child: const SizedBox(width: 20, height: 20),
);

BoxDecoration _decoration(WidgetTester tester) =>
    tester.widget<Container>(find.byType(Container)).decoration!
        as BoxDecoration;

double _inset(WidgetTester tester) =>
    (tester
                .widget<Padding>(
                  find.descendant(
                    of: find.byType(Container),
                    matching: find.byType(Padding),
                  ),
                )
                .padding
            as EdgeInsets)
        .left;

void main() {
  testWidgets('a border change mid-fill never restarts the fill', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_box()));
    await tester.pumpWidget(_app(_box(fill: _to)));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pumpWidget(_app(_box(fill: _to, edge: _to)));
    await tester.pump(const Duration(milliseconds: 30));
    final d = _decoration(tester);
    expectWithinLevel(d.color!, oklabLerp(_from, _to, 90 / 120));
    expectWithinLevel(
      (d.border! as Border).top.color,
      oklabLerp(_from, _to, 30 / 120),
    );
  });

  testWidgets('the text style tints its colour in Oklab', (tester) async {
    Widget label(Color color) => _app(
      AnimatedDefaultTextStylePreserved(
        duration: _length,
        style: TextStyle(fontSize: 14, color: color),
        child: const Text('Deploys'),
      ),
    );
    await tester.pumpWidget(label(_from));
    await tester.pumpWidget(label(_to));
    await tester.pump(const Duration(milliseconds: 60));
    final style = tester
        .widget<DefaultTextStyle>(
          find
              .ancestor(
                of: find.text('Deploys'),
                matching: find.byType(DefaultTextStyle),
              )
              .first,
        )
        .style;
    expectWithinLevel(style.color!, oklabLerp(_from, _to, 0.5));
    expect(style.fontSize, 14);
  });

  testWidgets('a shadow joining the list grows from clear and zero', (
    tester,
  ) async {
    const shadow = BoxShadow(color: _to, blurRadius: 12, spreadRadius: 4);
    await tester.pumpWidget(_app(_box()));
    await tester.pumpWidget(_app(_box(shadows: const [shadow])));
    await tester.pump(const Duration(milliseconds: 30));
    final mid = _decoration(tester).boxShadow!.single;
    expect(mid.color.a, closeTo(0.25, 1e-3));
    expectWithinLevel(mid.color.withValues(alpha: 1), _to);
    expect(mid.blurRadius, closeTo(3, 1e-3));
    expect(mid.spreadRadius, closeTo(1, 1e-3));
  });

  testWidgets('a fill sent back 30ms in runs for the shortening factor, a '
      'move for its whole length', (tester) async {
    await tester.pumpWidget(_app(_box()));
    await tester.pumpWidget(_app(_box(fill: _to, inset: 12)));
    await tester.pump(const Duration(milliseconds: 30));
    final turned = _decoration(tester).color!;
    await tester.pumpWidget(_app(_box()));
    // Linear: the factor is the 30/120 already run, so the fill is back
    // 30ms after the reversal.
    await tester.pump(const Duration(milliseconds: 15));
    expectWithinLevel(_decoration(tester).color!, oklabLerp(turned, _from, .5));
    await tester.pump(const Duration(milliseconds: 16));
    expect(_decoration(tester).color, _from);
    // The container adds the 2px border to its padding.
    expect(_inset(tester), greaterThan(2));
    await tester.pumpAndSettle();
    expect(_inset(tester), 2);
  });

  testWidgets('onEnd fires at the shortened end, not the first run end', (
    tester,
  ) async {
    var ends = 0;
    Widget box(Color c) => MaterialApp(
      theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
      home: Center(
        child: AnimatedContainerPreserved(
          duration: const Duration(milliseconds: 120),
          curve: const Cubic(0.2, 0, 0, 1),
          onEnd: () => ends++,
          decoration: BoxDecoration(color: c),
          child: const SizedBox(width: 20, height: 20),
        ),
      ),
    );
    await tester.pumpWidget(box(const Color(0xFF102A44)));
    await tester.pumpWidget(box(const Color(0xFFE2B04C)));
    await tester.pump(const Duration(milliseconds: 20));
    // sent back 20ms in: the run ends 48.76ms later
    await tester.pumpWidget(box(const Color(0xFF102A44)));
    await tester.pump(const Duration(milliseconds: 47));
    expect(ends, 0, reason: 'fired before the 48.76ms end');
    await tester.pump(const Duration(milliseconds: 3));
    expect(ends, 1, reason: 'not fired by the shortened end');
    await tester.pumpAndSettle();
    expect(ends, 1);
  });
}
