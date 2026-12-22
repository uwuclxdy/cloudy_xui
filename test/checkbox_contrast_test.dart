// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Contrast pins: the checkbox label is text (4.5:1 on page and card), and the
// mark is the web's non-text mark on the accent fill, held to the 3:1 graphics
// floor (it measures 8.22 dark / 6.53 light, from the onAccent token on the
// accent token); a disabled checked box's text4 mark on its accentQuiet fill
// clears the same floor on the grounds pinned below.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/checkbox.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  for (final (name, p) in [('mocha', cloudyMocha), ('latte', cloudyLatte)]) {
    test('$name label clears 4.5:1 on page and card', () {
      for (final (groundName, ground) in [
        ('page', p.bg),
        ('card', p.surface1),
      ]) {
        expect(
          contrast(p.text2, ground),
          greaterThanOrEqualTo(4.5),
          reason: '$name rest label on $groundName',
        );
        expect(
          contrast(p.text, ground),
          greaterThanOrEqualTo(4.5),
          reason: '$name hover label on $groundName',
        );
      }
    });

    // A disabled label is held to the 3:1 floor for a control that cannot act.
    // WCAG on the hexes Chrome paints (page / card).
    test('$name disabled label clears 3:1 on page and card', () {
      final want = name == 'mocha' ? (6.88, 5.96) : (5.97, 6.69);
      expect(contrast(p.textDisabled, p.bg), closeTo(want.$1, 0.02));
      expect(contrast(p.textDisabled, p.surface1), closeTo(want.$2, 0.02));
      expect(contrast(p.textDisabled, p.bg), greaterThanOrEqualTo(3));
      expect(contrast(p.textDisabled, p.surface1), greaterThanOrEqualTo(3));
    });

    test('$name mark clears 3:1 on the accent fill', () {
      final colors = cloudyCheckboxColors(p, filled: true, disabled: false);
      expect(
        contrast(colors.mark, colors.fill),
        greaterThanOrEqualTo(3.0),
        reason: '$name mark on fill',
      );
    });

    // A disabled checked box's text4 mark on its accentQuiet fill, held to the
    // 3:1 floor for a control that cannot act. The fill is opaque, so one ratio
    // holds on every ground. The pinned ratios are WCAG 2 on the hexes Chrome
    // paints, outside this code.
    test('$name disabled mark clears 3:1 on the quiet fill', () {
      final colors = cloudyCheckboxColors(p, filled: true, disabled: true);
      final ratio = name == 'mocha' ? 5.876 : 7.496;
      for (final (groundName, ground) in [
        ('card', p.surface1),
        ('page', p.bg),
        ('well', p.well),
        ('surface2', p.surface2),
      ]) {
        final fill = Color.alphaBlend(colors.fill, ground);
        final measured = contrast(colors.mark, fill);
        expect(measured, closeTo(ratio, 0.01), reason: '$name on $groundName');
        expect(
          measured,
          greaterThanOrEqualTo(3.0),
          reason: '$name on $groundName',
        );
      }
    });
  }
}
