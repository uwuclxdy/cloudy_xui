// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyDiffMark pins: the 22 percent add/remove tint, the 2px radius, the
// 0/1 padding, the mono code text (colour inherited, never tinted), and the
// painted text clearing 4.5:1 on its tint over every ground it sits on (well,
// bg, surface-1 by the declared colours; surface-2 and surface-3 as painted).
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/contrast.dart';

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(child: child),
);

void main() {
  testWidgets('an add mark tints success at 22 percent', (tester) async {
    await tester.pumpWidget(
      _app(
        const CloudyDiffMark(
          text: '+ timeout = 60s',
          variant: CloudyDiffVariant.add,
        ),
      ),
    );
    final container = tester.widget<Container>(
      find.byKey(const ValueKey('cloudyDiffMarkBody')),
    );
    final deco = container.decoration! as BoxDecoration;
    expect(deco.color, cloudyMocha.success.withValues(alpha: 0.22));
    expect(deco.borderRadius, BorderRadius.circular(2));
    expect(container.padding, const EdgeInsets.symmetric(horizontal: 1));
  });

  testWidgets('a remove mark tints danger at 22 percent', (tester) async {
    await tester.pumpWidget(
      _app(
        const CloudyDiffMark(
          text: '- timeout = 30s',
          variant: CloudyDiffVariant.remove,
        ),
      ),
    );
    final container = tester.widget<Container>(
      find.byKey(const ValueKey('cloudyDiffMarkBody')),
    );
    final deco = container.decoration! as BoxDecoration;
    expect(deco.color, cloudyMocha.danger.withValues(alpha: 0.22));
  });

  testWidgets('the text keeps the mono code face in text', (tester) async {
    await tester.pumpWidget(
      _app(
        const CloudyDiffMark(
          text: '+ timeout = 60s',
          variant: CloudyDiffVariant.add,
        ),
      ),
    );
    final text = tester.widget<Text>(find.text('+ timeout = 60s'));
    expect(text.style!.fontFamily, CloudyType.monoFamily);
    expect(text.style!.fontSize, CloudyType.code.fontSize);
    expect(text.style!.color, cloudyMocha.text);
  });

  test('the mark text clears 4.5:1 on its tint over every ground', () {
    double contrast(Color a, Color b) {
      final la = a.computeLuminance();
      final lb = b.computeLuminance();
      final hi = la > lb ? la : lb;
      final lo = la > lb ? lb : la;
      return (hi + 0.05) / (lo + 0.05);
    }

    for (final p in [cloudyMocha, cloudyLatte]) {
      for (final status in [p.success, p.danger]) {
        for (final ground in [p.well, p.bg, p.surface1]) {
          final tint = Color.alphaBlend(status.withValues(alpha: 0.22), ground);
          expect(
            contrast(p.text, tint),
            greaterThanOrEqualTo(4.5),
            reason:
                'text on ${status.toARGB32()} tint over ${ground.toARGB32()}',
          );
        }
      }
    }
  });

  // A mark inside a hovered table row or a raised panel sits on surface-2 or
  // surface-3: the painted text clears 4.5:1 on the painted tint there too.
  for (final (brightness, p) in [
    (Brightness.dark, cloudyMocha),
    (Brightness.light, cloudyLatte),
  ]) {
    for (final variant in CloudyDiffVariant.values) {
      testWidgets('${brightness.name} ${variant.name}: the painted text clears '
          '4.5:1 on its tint over surface-2 and surface-3', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: buildCloudyTheme(brightness: brightness),
            home: Center(
              child: CloudyDiffMark(text: '+ timeout = 60s', variant: variant),
            ),
          ),
        );
        for (final (name, ground) in [
          ('surface2', p.surface2),
          ('surface3', p.surface3),
        ]) {
          final texts = paintedTexts(
            tester,
            find.byType(CloudyDiffMark),
            ground,
          );
          expect(texts, hasLength(1), reason: name);
          expect(
            texts.single.ratio,
            greaterThanOrEqualTo(4.5),
            reason: 'text on the tint over $name',
          );
        }
      });
    }
  }
}
