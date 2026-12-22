// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Contrast pins: every tag's text on its own fill, the fill composited over
// the page and over a card, both brightnesses. Expected ratios are the WCAG
// ratio of the colours Chrome paints for the web kit's recipes, so the package
// pair has to land where the web pair does, and every one clears 4.5:1.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

/// (page, card) ratios of the web's painted pairs.
const _webDark = <CloudyTagVariant, (double, double)>{
  CloudyTagVariant.standard: (7.31, 7.31),
  CloudyTagVariant.accent: (6.55, 6.55),
  CloudyTagVariant.success: (7.69, 6.65),
  CloudyTagVariant.warning: (7.49, 6.48),
  CloudyTagVariant.danger: (7.63, 6.60),
  CloudyTagVariant.info: (6.40, 5.54),
};
const _webLight = <CloudyTagVariant, (double, double)>{
  CloudyTagVariant.standard: (8.27, 8.27),
  CloudyTagVariant.accent: (7.97, 7.97),
  CloudyTagVariant.success: (8.63, 9.61),
  CloudyTagVariant.warning: (8.83, 9.83),
  CloudyTagVariant.danger: (8.71, 9.72),
  CloudyTagVariant.info: (6.89, 7.66),
};

Future<(Color, Color)> _pair(
  WidgetTester tester,
  Brightness brightness,
  CloudyTagVariant variant,
) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme(brightness: brightness),
      home: Center(child: CloudyTag('x', variant: variant)),
    ),
  );
  final text = tester.widget<Text>(find.text('x')).style!.color!;
  final box =
      tester
              .widget<Container>(find.byKey(const ValueKey('cloudyTagBody')))
              .decoration!
          as BoxDecoration;
  return (text, box.color!);
}

void main() {
  for (final (brightness, p, web) in [
    (Brightness.dark, cloudyMocha, _webDark),
    (Brightness.light, cloudyLatte, _webLight),
  ]) {
    for (final variant in CloudyTagVariant.values) {
      testWidgets('${brightness.name} ${variant.name} text on its fill', (
        tester,
      ) async {
        final (text, fill) = await _pair(tester, brightness, variant);
        final (onPage, onCard) = web[variant]!;
        for (final (name, ground, want) in [
          ('page', p.bg, onPage),
          ('card', p.surface1, onCard),
        ]) {
          final ratio = contrast(text, Color.alphaBlend(fill, ground));
          expect(ratio, closeTo(want, 0.06), reason: '$name ratio');
          expect(ratio, greaterThanOrEqualTo(4.5), reason: '$name floor');
        }
      });
    }
  }
}
