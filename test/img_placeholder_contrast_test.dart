// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Contrast pins: the placeholder label is text on its own chip, so text-3
// clears 4.5:1 on surface-1 whatever ground the placeholder sits on; and the
// stripe, composited on the well, steps further from the well than the well
// steps from the page, so it reads as texture in both themes.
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
    test('$name label clears 4.5:1 on its chip', () {
      expect(contrast(p.text3, p.surface1), greaterThanOrEqualTo(4.5));
    });

    test('$name stripe outsteps the well band against the page', () {
      final stripe = Color.alphaBlend(p.text4.withValues(alpha: 0.18), p.well);
      expect(contrast(stripe, p.well), greaterThan(contrast(p.well, p.bg)));
    });
  }
}
