// Contrast pins: the checkbox label is text (4.5:1 on page and card), and the
// mark is the web's non-text mark on the accent fill, held to the 3:1 graphics
// floor (it measures 8.19 dark / 4.63 light, from the onAccent token on the
// accent token).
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

    test('$name mark clears 3:1 on the accent fill', () {
      final colors = cloudyCheckboxColors(p, filled: true);
      expect(
        contrast(colors.mark, colors.fill),
        greaterThanOrEqualTo(3.0),
        reason: '$name mark on fill',
      );
    });
  }
}
