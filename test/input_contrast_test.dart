// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Contrast pins: the input's value and placeholder clear the 4.5:1 text floor
// on the well, the disabled value rides the 3:1 graphics floor for a control
// that cannot act, and the leading icon is a 3:1 graphic (the web reads
// --text-placeholder 4.99:1 dark / 4.52:1 light, --text-disabled 4.99 / 3.44
// on --well, --text-4 as the icon).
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
    test('$name value clears 4.5:1 on the well', () {
      expect(contrast(p.text, p.well), greaterThanOrEqualTo(4.5));
    });
    test('$name placeholder clears 4.5:1 on the well', () {
      expect(contrast(p.textPlaceholder, p.well), greaterThanOrEqualTo(4.5));
    });
    test('$name disabled value clears 3:1 on the well', () {
      expect(contrast(p.textDisabled, p.well), greaterThanOrEqualTo(3.0));
    });
    test('$name leading icon clears 3:1 on the well', () {
      expect(contrast(p.text4, p.well), greaterThanOrEqualTo(3.0));
    });
  }
}
