// CloudyDiffMark pins: the 22 percent add/remove tint, the 2px radius, the
// 0/1 padding, and the mono code text (colour inherited, never tinted).
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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
}
