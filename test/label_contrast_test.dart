// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Contrast pins: each label tone is text, so it clears 4.5:1 on every ground
// an eyebrow sits on (the page and the card), in both themes.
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
    test('$name label tones clear 4.5:1 on page and card', () {
      for (final (toneName, ink) in [
        ('standard', p.text3),
        ('eyebrow', p.text4),
      ]) {
        for (final (groundName, ground) in [
          ('page', p.bg),
          ('card', p.surface1),
        ]) {
          expect(
            contrast(ink, ground),
            greaterThanOrEqualTo(4.5),
            reason: '$name $toneName on $groundName',
          );
        }
      }
    });
  }
}
