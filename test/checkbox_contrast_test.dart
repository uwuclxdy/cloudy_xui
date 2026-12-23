// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Contrast pins: the checkbox label is text (4.5:1 on page and card), and the
// mark is the web's non-text mark on the accent fill, held to the 3:1 graphics
// floor (it measures 8.19 dark / 4.63 light, from the onAccent token on the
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

    // A disabled label is held to the 3:1 floor for a control that cannot act;
    // the web's comment beside `.checkbox-label:has(input:disabled)` measures
    // 4.50 / 3.89 dark and 3.76 / 4.23 light (page / card) off the oklch tokens.
    test('$name disabled label clears 3:1 on page and card', () {
      final want = name == 'mocha' ? (4.50, 3.89) : (3.76, 4.23);
      expect(contrast(p.textDisabled, p.bg), closeTo(want.$1, 0.02));
      expect(contrast(p.textDisabled, p.surface1), closeTo(want.$2, 0.02));
    });

    test('$name mark clears 3:1 on the accent fill', () {
      final colors = cloudyCheckboxColors(p, filled: true, disabled: false);
      expect(
        contrast(colors.mark, colors.fill),
        greaterThanOrEqualTo(3.0),
        reason: '$name mark on fill',
      );
    });

    // A disabled checked box's text4 mark on its translucent accentQuiet fill,
    // composited over surface1, bg and well (the grounds a package surface puts
    // it on), held to the 3:1 floor for a control that cannot act; on surface2
    // the dark mark reads 2.975:1, as the web's own rule does. The pinned
    // ratios are WCAG 2 computed off the palette's hex values (alpha 0x29
    // dark, 0x1F light), outside this code.
    test('$name disabled mark clears 3:1 on the quiet fill', () {
      final colors = cloudyCheckboxColors(p, filled: true, disabled: true);
      final want = name == 'mocha'
          ? (card: 3.446, page: 3.975, well: 4.456)
          : (card: 4.709, page: 4.234, well: 3.890);
      for (final (groundName, ground, ratio) in [
        ('card', p.surface1, want.card),
        ('page', p.bg, want.page),
        ('well', p.well, want.well),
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
