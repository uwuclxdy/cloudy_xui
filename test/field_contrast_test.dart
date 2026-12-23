// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Contrast pins: the field label, hint and error each clear the 4.5:1 text
// floor on the page and card grounds, both brightnesses (the web reads
// --text-3 6.35:1, --text-4 5.47:1, --danger 5.98:1 on --bg; re-measured on
// --surface-1).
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
    for (final (slot, colour) in [
      ('label', p.text3),
      ('hint', p.text4),
      ('error', p.danger),
    ]) {
      for (final (groundName, ground) in [
        ('page', p.bg),
        ('card', p.surface1),
      ]) {
        test('$name $slot clears 4.5:1 on $groundName', () {
          expect(
            contrast(colour, ground),
            greaterThanOrEqualTo(4.5),
            reason: '$name $slot on $groundName',
          );
        });
      }
    }
  }
}
