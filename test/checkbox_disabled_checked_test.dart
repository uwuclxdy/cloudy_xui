// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A disabled checked or indeterminate box goes quiet, components.css
// `:is(.checkbox-label, .radio-label) input:...:disabled:checked` and
// `.checkbox-label input[type="checkbox"]:disabled:indeterminate`: the fill and
// border step to --accent-quiet and the mark (`::after`) to --text-4, so the
// check stays and reads as unable to act. An unchecked disabled box keeps the
// well and line colours, painted at half opacity (the unchecked test pins
// that); an enabled checked box keeps the accent and onAccent. The expected
// colours are the palette's fields, never the code under test.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final Finder _box = find.byKey(const ValueKey('cloudyCheckboxBox'));

Future<CloudyPalette> _pump(
  WidgetTester tester, {
  required Brightness brightness,
  required bool? value,
  required bool enabled,
  CloudyCheckboxVariant variant = CloudyCheckboxVariant.checkbox,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme(brightness: brightness)
          .copyWith(platform: TargetPlatform.macOS),
      home: Center(
        child: CloudyCheckbox(
          value: value,
          onChanged: enabled ? (_) {} : null,
          variant: variant,
          label: 'Auto-deploy',
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return CloudyTokens.of(tester.element(find.byType(CloudyCheckbox))).palette;
}

BoxDecoration _boxDecoration(WidgetTester tester) =>
    tester
            .widget<DecoratedBox>(
              find
                  .descendant(of: _box, matching: find.byType(DecoratedBox))
                  .first,
            )
            .decoration
        as BoxDecoration;

/// The mark's paint: the check's and the bar's `ColoredBox`, or the radio
/// dot's circle.
Color _mark(WidgetTester tester, CloudyCheckboxVariant variant) {
  if (variant == CloudyCheckboxVariant.radio) {
    final dots = tester
        .widgetList<DecoratedBox>(
          find.descendant(of: _box, matching: find.byType(DecoratedBox)),
        )
        .map((d) => d.decoration as BoxDecoration)
        .where((d) => d.shape == BoxShape.circle && d.border == null);
    return dots.single.color!;
  }
  return tester
      .widget<ColoredBox>(
        find.descendant(of: _box, matching: find.byType(ColoredBox)).last,
      )
      .color;
}

void main() {
  for (final brightness in Brightness.values) {
    for (final (name, value, variant) in [
      ('checked checkbox', true, CloudyCheckboxVariant.checkbox),
      ('indeterminate checkbox', null, CloudyCheckboxVariant.checkbox),
      ('checked radio', true, CloudyCheckboxVariant.radio),
    ]) {
      testWidgets('a disabled $name goes quiet, ${brightness.name}', (
        tester,
      ) async {
        final p = await _pump(
          tester,
          brightness: brightness,
          value: value,
          enabled: false,
          variant: variant,
        );
        final d = _boxDecoration(tester);
        expect(d.color, p.accentQuiet, reason: 'fill');
        expect((d.border! as Border).top.color, p.accentQuiet, reason: 'line');
        expect(_mark(tester, variant), p.text4, reason: 'mark');
      });

      testWidgets('an enabled $name keeps the accent, ${brightness.name}', (
        tester,
      ) async {
        final p = await _pump(
          tester,
          brightness: brightness,
          value: value,
          enabled: true,
          variant: variant,
        );
        final d = _boxDecoration(tester);
        expect(d.color, p.accent, reason: 'fill');
        expect((d.border! as Border).top.color, p.accent, reason: 'line');
        expect(_mark(tester, variant), p.onAccent, reason: 'mark');
      });
    }

    testWidgets('a disabled unchecked box keeps the well and line, '
        '${brightness.name}', (tester) async {
      final p = await _pump(
        tester,
        brightness: brightness,
        value: false,
        enabled: false,
      );
      final d = _boxDecoration(tester);
      expect(d.color, p.well, reason: 'fill');
      expect((d.border! as Border).top.color, p.line, reason: 'line');
    });
  }
}
