// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Colour pins for the checkbox/radio: box fill and border for unchecked vs
// checked/indeterminate, the onAccent mark, and the quiet disabled costume
// (accentQuiet fill and border, text4 mark), both brightnesses. The expected
// values are written from the palette field and the css rule (`.checkbox-label
// input`, the merged `:checked`/`:indeterminate` fill and its `:disabled`
// form), never by calling the code under test.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/checkbox.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final (name, p) in [('mocha', cloudyMocha), ('latte', cloudyLatte)]) {
    for (final (state, filled) in [
      ('unchecked', false),
      ('checked', true),
      ('indeterminate', true),
    ]) {
      test('$name $state', () {
        final actual = cloudyCheckboxColors(p, filled: filled, disabled: false);
        if (filled) {
          expect(actual.fill, p.accent, reason: 'fill');
          expect(actual.border, p.accent, reason: 'border');
        } else {
          expect(actual.fill, p.well, reason: 'fill');
          expect(actual.border, p.line, reason: 'border');
        }
        expect(actual.mark, p.onAccent, reason: 'mark');
      });

      // A disabled checked or indeterminate box goes quiet (the web's
      // `:disabled:checked` / `:disabled:indeterminate` rule: fill and border
      // --accent-quiet, `::after` --text-4); an unchecked one keeps its rest
      // costume.
      test('$name $state disabled', () {
        final actual = cloudyCheckboxColors(p, filled: filled, disabled: true);
        if (filled) {
          expect(actual.fill, p.accentQuiet, reason: 'fill');
          expect(actual.border, p.accentQuiet, reason: 'border');
          expect(actual.mark, p.text4, reason: 'mark');
        } else {
          expect(actual.fill, p.well, reason: 'fill');
          expect(actual.border, p.line, reason: 'border');
          expect(actual.mark, p.onAccent, reason: 'mark');
        }
      });
    }
  }
}
