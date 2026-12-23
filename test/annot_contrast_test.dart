// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Contrast pins: the annotation label is text, so accent-2 clears 4.5:1 on the
// page and the card in both themes; the rule and the bar share the colour, so
// the same pin carries them over the 3:1 graphics floor.
import 'package:cloudy_xui/cloudy_xui.dart';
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
    test('$name accent-2 clears 4.5:1 as text on page and card', () {
      for (final (groundName, ground) in [
        ('page', p.bg),
        ('card', p.surface1),
      ]) {
        expect(
          contrast(p.accent2, ground),
          greaterThanOrEqualTo(4.5),
          reason: '$name label on $groundName',
        );
      }
    });
  }
}
