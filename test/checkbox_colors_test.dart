// Colour pins for the checkbox/radio: box fill and border for unchecked vs
// checked/indeterminate, and the onAccent mark, both brightnesses. The expected
// values are written from the palette field and the css rule (`.checkbox-label
// input`, the merged `:checked`/`:indeterminate` fill), never by calling the
// code under test.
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
        final actual = cloudyCheckboxColors(p, filled: filled);
        if (filled) {
          expect(actual.fill, p.accent, reason: 'fill');
          expect(actual.border, p.accent, reason: 'border');
        } else {
          expect(actual.fill, p.well, reason: 'fill');
          expect(actual.border, p.line, reason: 'border');
        }
        expect(actual.mark, p.onAccent, reason: 'mark');
      });
    }
  }
}
