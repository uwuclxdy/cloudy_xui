// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Contrast pins: each button label on its fill, both brightnesses, every
// variant, computed the way contrast_test.dart computes ratios. Enabled states
// clear the 4.5:1 text floor at rest, hover and press, on the page and on a
// card; the disabled label is the web's --text-disabled,
// which rides the 3:1 graphics floor for a control that cannot act (the css
// comment at components.css "---- Disabled ----").
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/button.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

/// The painted fill: a transparent or tinted fill composites over the page.
Color effectiveFill(Color fill, CloudyPalette p) =>
    Color.alphaBlend(fill, p.bg);

const List<({String name, bool hovered, bool pressed})> _states = [
  (name: 'hover', hovered: true, pressed: false),
  (name: 'press', hovered: true, pressed: true),
  (name: 'press untouched by hover', hovered: false, pressed: true),
];

void main() {
  for (final (name, palette) in [
    ('mocha', cloudyMocha),
    ('latte', cloudyLatte),
  ]) {
    final brightness = name == 'mocha' ? Brightness.dark : Brightness.light;
    for (final appearance in CloudyButtonAppearance.values) {
      test('$name ${appearance.name} label clears 4.5:1 on its fill', () {
        final colors = cloudyButtonColors(
          palette,
          appearance,
          brightness: brightness,
          hovered: false,
          pressed: false,
          disabled: false,
        );
        final ratio = contrast(
          colors.label,
          effectiveFill(colors.fill, palette),
        );
        expect(
          ratio,
          greaterThanOrEqualTo(4.5),
          reason: '$name ${appearance.name} rest',
        );
      });

      for (final state in _states) {
        test('$name ${appearance.name} ${state.name} label clears 4.5:1 '
            'on page and card', () {
          final colors = cloudyButtonColors(
            palette,
            appearance,
            brightness: brightness,
            hovered: state.hovered,
            pressed: state.pressed,
            disabled: false,
          );
          for (final (groundName, ground) in [
            ('page', palette.bg),
            ('card', palette.surface1),
          ]) {
            final ratio = contrast(
              colors.label,
              Color.alphaBlend(colors.fill, ground),
            );
            expect(
              ratio,
              greaterThanOrEqualTo(4.5),
              reason: '$name ${appearance.name} ${state.name} on $groundName',
            );
          }
        });
      }

      test('$name ${appearance.name} disabled label clears 3:1', () {
        final colors = cloudyButtonColors(
          palette,
          appearance,
          brightness: brightness,
          hovered: false,
          pressed: false,
          disabled: true,
        );
        final ratio = contrast(
          colors.label,
          effectiveFill(colors.fill, palette),
        );
        expect(
          ratio,
          greaterThanOrEqualTo(3.0),
          reason: '$name ${appearance.name} disabled',
        );
      });
    }
  }
}
