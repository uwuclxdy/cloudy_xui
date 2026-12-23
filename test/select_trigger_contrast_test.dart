// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Contrast pins: the trigger's value clears 4.5:1 on the shut well and the
// open surface1, the caret is a 3:1 graphic, and the disabled value rides the
// 3:1 floor for a control that cannot act.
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
    test('$name value clears 4.5:1 on the shut well', () {
      expect(contrast(p.text, p.well), greaterThanOrEqualTo(4.5));
    });
    test('$name value clears 4.5:1 on the open surface1', () {
      expect(contrast(p.text, p.surface1), greaterThanOrEqualTo(4.5));
    });
    test('$name caret clears 3:1 on the well and surface1', () {
      expect(contrast(p.text4, p.well), greaterThanOrEqualTo(3.0));
      expect(contrast(p.text4, p.surface1), greaterThanOrEqualTo(3.0));
    });
    test('$name disabled value clears 3:1 on the well', () {
      expect(contrast(p.textDisabled, p.well), greaterThanOrEqualTo(3.0));
    });
  }
}
