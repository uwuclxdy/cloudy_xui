// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyIcon(tone:) paints the six palette colours of the palette it stands
// in: dark and light, over glass and a tinted ground. Without a tone it keeps
// the ambient IconTheme colour.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/glass.dart' show cloudyGlassPalette;
import 'package:cloudy_xui/src/theme.dart'
    show buildCloudyTheme, cloudyThemeWithPalette;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Color _painted(WidgetTester tester) {
  final strokes = <Paint>[];
  expect(
    tester.renderObject(
      find.descendant(
        of: find.byType(CloudyIcon),
        matching: find.byType(CustomPaint),
      ),
    ),
    paints..everything((method, args) {
      if (method == #drawPath) strokes.add(args[1] as Paint);
      return true;
    }),
  );
  return strokes.single.color;
}

Widget _app(Widget child, {Brightness brightness = Brightness.dark}) =>
    MaterialApp(
      theme: buildCloudyTheme(brightness: brightness),
      home: Center(child: child),
    );

const Map<CloudyIconTone, Color Function(CloudyPalette)> _colours = {
  CloudyIconTone.strong: _text2,
  CloudyIconTone.quiet: _text3,
  CloudyIconTone.faint: _text4,
  CloudyIconTone.accent: _accent,
  CloudyIconTone.warning: _warning,
  CloudyIconTone.danger: _dangerText,
};

Color _text2(CloudyPalette p) => p.text2;
Color _text3(CloudyPalette p) => p.text3;
Color _text4(CloudyPalette p) => p.text4;
Color _accent(CloudyPalette p) => p.accent;
Color _warning(CloudyPalette p) => p.warning;
Color _dangerText(CloudyPalette p) => p.dangerText;

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('a tone paints its palette colour in ${brightness.name}', (
      tester,
    ) async {
      final p = brightness == Brightness.dark ? cloudyMocha : cloudyLatte;
      for (final MapEntry(key: tone, value: pick) in _colours.entries) {
        await tester.pumpWidget(
          _app(
            CloudyIcon(
              CloudyIcons.check,
              size: CloudyIconSize.text,
              tone: tone,
            ),
            brightness: brightness,
          ),
        );
        expect(
          _painted(tester).toARGB32(),
          pick(p).toARGB32(),
          reason: tone.name,
        );
      }
    });
  }

  testWidgets('a tone outranks the ambient IconTheme colour, and no tone '
      'keeps it byte-equal', (tester) async {
    const ambient = Color(0xFF3A6EA5);
    await tester.pumpWidget(
      _app(
        const IconTheme(
          data: IconThemeData(color: ambient, size: 16),
          child: CloudyIcon(CloudyIcons.check, tone: CloudyIconTone.quiet),
        ),
      ),
    );
    expect(
      _painted(tester).toARGB32(),
      cloudyMocha.text3.toARGB32(),
      reason: 'the tone replaces the ambient colour',
    );
    await tester.pumpWidget(
      _app(
        const IconTheme(
          data: IconThemeData(color: ambient, size: 16),
          child: CloudyIcon(CloudyIcons.check),
        ),
      ),
    );
    expect(
      _painted(tester).toARGB32(),
      ambient.toARGB32(),
      reason: 'none given keeps what it stood in',
    );
  });

  testWidgets('a tone takes the palette of the glass it stands on', (
    tester,
  ) async {
    final glass = cloudyGlassPalette(cloudyMocha, const Color(0xFF203040));
    final tinted = glass.copyWith(tintGround: const Color(0xFF203040));
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: Builder(
          builder: (c) {
            context = c;
            return Theme(
              data: cloudyThemeWithPalette(Theme.of(c), tinted),
              child: const Center(
                child: CloudyIcon(
                  CloudyIcons.check,
                  size: CloudyIconSize.text,
                  tone: CloudyIconTone.accent,
                ),
              ),
            );
          },
        ),
      ),
    );
    expect(context.mounted, isTrue);
    expect(
      _painted(tester).toARGB32(),
      glass.accent.toARGB32(),
      reason: 'the glass accent, not the root palette accent',
    );
    for (final MapEntry(key: tone, value: pick) in _colours.entries) {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(),
          home: Builder(
            builder: (c) => Theme(
              data: cloudyThemeWithPalette(Theme.of(c), tinted),
              child: Center(
                child: CloudyIcon(
                  CloudyIcons.check,
                  size: CloudyIconSize.text,
                  tone: tone,
                ),
              ),
            ),
          ),
        ),
      );
      expect(
        _painted(tester).toARGB32(),
        pick(glass).toARGB32(),
        reason: 'over glass and tint: ${tone.name}',
      );
    }
  });
}
