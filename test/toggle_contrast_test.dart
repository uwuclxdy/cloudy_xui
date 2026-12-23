// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Contrast pins: the row's label (14px base), the slider's readout and the
// field label (both 12px sm) are the text2 reading (4.5:1), and the disabled
// knob is the web's non-text mark the css comment holds to 3:1 on both tracks
// (components.css "---- Toggle ----"): text4 on surface2 and on the
// accentQuiet on-track, 4.00 and 3.47 dark / 4.65 and 4.75 light there. The
// on-track composite is accentQuiet over the ground it sits on; the enabled
// knob (text) is not held to a floor, it reads by position (the web's design).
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
    test('$name row label clears 4.5:1 on page and card', () {
      for (final (groundName, ground) in [
        ('page', p.bg),
        ('card', p.surface1),
      ]) {
        final ratio = contrast(p.text2, ground);
        expect(
          ratio,
          greaterThanOrEqualTo(4.5),
          reason: '$name label on $groundName',
        );
      }
    });

    test('$name disabled knob clears 3:1 on both tracks, page and card', () {
      final off = p.surface2;
      for (final (groundName, ground) in [
        ('page', p.bg),
        ('card', p.surface1),
      ]) {
        final on = Color.alphaBlend(p.accentQuiet, ground);
        final offRatio = contrast(p.text4, off);
        final onRatio = contrast(p.text4, on);
        expect(
          offRatio,
          greaterThanOrEqualTo(3.0),
          reason: '$name off track on $groundName',
        );
        expect(
          onRatio,
          greaterThanOrEqualTo(3.0),
          reason: '$name on track on $groundName',
        );
      }
    });

    // The web comment measures the disabled knob 4.00 off / 3.47 on dark and
    // 4.65 / 4.75 light. The pins below are the same ratios recomputed from
    // the package's 8-bit sRGB token colours — a hair lower (4.01 / 3.44 dark,
    // 4.64 / 4.70 light) because the generator quantises the web's float oklch
    // to 8-bit channels.
    test('$name disabled knob matches the web numbers', () {
      final dark = name == 'mocha';
      final offRatio = contrast(p.text4, p.surface2);
      final onRatio = contrast(
        p.text4,
        Color.alphaBlend(p.accentQuiet, p.surface1),
      );
      expect(offRatio, closeTo(dark ? 4.01 : 4.64, 0.02), reason: 'off track');
      expect(onRatio, closeTo(dark ? 3.44 : 4.70, 0.02), reason: 'on track');
    });
  }
}
