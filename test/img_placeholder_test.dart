// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyImagePlaceholder pins: the ratio (16 / 9 by default, any ratio
// given), the r2 well crossed by the shared stripes (text-4 at 18 percent),
// and the centred label chip (mono 11px weight 400 on a 1.0 line in text-3,
// on surface-1, r1 corners, 12 / 8 padding), read out as typed.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/img_placeholder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget child, {Brightness brightness = Brightness.dark}) =>
    MaterialApp(
      theme: buildCloudyTheme(brightness: brightness),
      home: Center(child: SizedBox(width: 320, child: child)),
    );

const ValueKey<String> _body = ValueKey('cloudyImagePlaceholderBody');
const ValueKey<String> _chip = ValueKey('cloudyImagePlaceholderLabel');

void main() {
  testWidgets('the default ratio is 16 / 9', (tester) async {
    await tester.pumpWidget(
      _app(const CloudyImagePlaceholder(label: 'hero.jpg 1600x900')),
    );
    expect(tester.getSize(find.byKey(_body)), const Size(320, 180));
  });

  testWidgets('a given ratio sets the height', (tester) async {
    await tester.pumpWidget(
      _app(
        const CloudyImagePlaceholder(label: 'logo 120x32', aspectRatio: 5 / 2),
      ),
    );
    expect(tester.getSize(find.byKey(_body)), const Size(320, 128));
  });

  testWidgets('the ground clips to r2', (tester) async {
    await tester.pumpWidget(
      _app(const CloudyImagePlaceholder(label: 'hero.jpg 1600x900')),
    );
    final clip = tester.widget<ClipRRect>(find.byKey(_body));
    expect(clip.borderRadius, BorderRadius.circular(CloudyRadii.r2));
  });

  for (final (brightness, p) in [
    (Brightness.dark, cloudyMocha),
    (Brightness.light, cloudyLatte),
  ]) {
    testWidgets('${brightness.name} ground is the well under text-4 stripes', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const CloudyImagePlaceholder(label: 'hero.jpg 1600x900'),
          brightness: brightness,
        ),
      );
      final paint = tester.widget<CustomPaint>(
        find.descendant(
          of: find.byKey(_body),
          matching: find.byType(CustomPaint),
        ),
      );
      final stripes = paint.painter! as CloudyStripes;
      expect(stripes.ground, p.well);
      expect(stripes.stripe, p.text4.withValues(alpha: 0.18));
    });

    testWidgets('${brightness.name} label chip is text-3 on surface-1', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const CloudyImagePlaceholder(label: 'hero.jpg 1600x900'),
          brightness: brightness,
        ),
      );
      final chip = tester.widget<DecoratedBox>(find.byKey(_chip));
      final deco = chip.decoration as BoxDecoration;
      expect(deco.color, p.surface1);
      expect(deco.borderRadius, BorderRadius.circular(CloudyRadii.r1));
      final text = tester.widget<Text>(find.text('hero.jpg 1600x900'));
      expect(text.style!.color, p.text3);
    });
  }

  testWidgets('the label is mono 11px weight 400 on a 1.0 line, as typed', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(const CloudyImagePlaceholder(label: 'hero.jpg 1600x900')),
    );
    final style = tester.widget<Text>(find.text('hero.jpg 1600x900')).style!;
    expect(style.fontFamily, 'packages/cloudy_xui/JetBrainsMono');
    expect(style.fontSize, 11);
    expect(style.fontWeight, FontWeight.w400);
    expect(style.height, 1);
    expect(style.letterSpacing, isNull);
  });

  testWidgets('the chip pads 12 across and 8 down, centred in the ground', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(const CloudyImagePlaceholder(label: 'hero.jpg 1600x900')),
    );
    final chip = tester.getRect(find.byKey(_chip));
    final text = tester.getRect(find.text('hero.jpg 1600x900'));
    expect(text.left - chip.left, 12);
    expect(chip.right - text.right, 12);
    expect(text.top - chip.top, 8);
    expect(chip.bottom - text.bottom, 8);
    expect(chip.center, tester.getRect(find.byKey(_body)).center);
  });

  testWidgets('a screen reader hears the label', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(const CloudyImagePlaceholder(label: 'hero.jpg 1600x900')),
    );
    expect(find.bySemanticsLabel('hero.jpg 1600x900'), findsOneWidget);
    handle.dispose();
  });
}
