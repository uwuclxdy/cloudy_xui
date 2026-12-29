// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The web-transition edges:
//  - a decoration rebuilt with an equal but fresh shadow list keeps its
//    running shadow transition: it neither restarts it nor misses the
//    reversal's shortening (the card, the input halo, the nav glow build
//    their lists fresh each build)
//  - a shadow changing hue mixes in Oklab (the input halo going invalid)
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _tint = Duration(milliseconds: 120);

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
  home: Scaffold(body: Center(child: child)),
);

void main() {
  group('an equal fresh shadow list', () {
    Widget box(Color fill, Color shadow) => _app(
      AnimatedContainerPreserved(
        duration: _tint,
        decoration: BoxDecoration(
          color: fill,
          boxShadow: [BoxShadow(color: shadow, spreadRadius: 4)],
        ),
        child: const SizedBox(width: 20, height: 20),
      ),
    );
    const a = Color(0xFF102A44);
    const b = Color(0xFFE2B04C);

    testWidgets('never restarts the running shadow', (tester) async {
      await tester.pumpWidget(box(a, a));
      await tester.pumpWidget(box(a, b));
      await tester.pump(const Duration(milliseconds: 60));
      // the fill changes; the shadow list is rebuilt equal to its target
      await tester.pumpWidget(box(b, b));
      await tester.pump(const Duration(milliseconds: 61));
      final d =
          tester.widget<Container>(find.byType(Container).first).decoration!
              as BoxDecoration;
      expect(d.boxShadow!.single.color, b, reason: 'shadow restarted at 60ms');
    });
  });
}
