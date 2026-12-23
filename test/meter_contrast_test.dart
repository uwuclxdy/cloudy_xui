// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Contrast pins for the meter, per theme and per surface. Text levels hold
// 4.5:1 on the page and the card; the fill and the limit tick are graphics
// held to 3:1, the fill over its --well track and the tick over the surface.
// The disabled lines are the system's one disabled colour, exempt from 4.5.
//
// Expected ratios are the web kit's `tools/contrast.mjs "<fg>" "<bg>"` over
// the palette's painted hexes (tokens_test.dart pins them); they sit within
// 0.05 of the components.css "---- Meter ----" comments, which measure the
// oklch declarations.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/meter.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

/// The 8-bit colour a composite paints as.
Color _painted(Color c) => Color(c.toARGB32());

/// One measured pair: what, foreground, ground, contrast.mjs ratio, floor.
typedef _Pair = (String, Color, Color, double, double);

List<_Pair> _pairs(CloudyPalette p, {required bool dark}) {
  final m = dark
      ? (
          accentTrack: 8.29,
          warnTrack: 10.73,
          dangerTrack: 6.63,
          text: (11.66, 10.07),
          text2: (8.41, 7.26),
          text3: (6.34, 5.47),
          text4: (5.47, 4.73),
          warning: (9.68, 8.36),
          danger: (5.99, 5.17),
        )
      : (
          accentTrack: 3.75,
          warnTrack: 4.78,
          dangerTrack: 4.89,
          text: (12.01, 13.46),
          text2: (7.48, 8.38),
          text3: (5.26, 5.89),
          text4: (4.94, 5.54),
          warning: (5.24, 5.87),
          danger: (5.36, 6.00),
        );
  return [
    ('fill accent on track', p.accent, p.well, m.accentTrack, 3),
    ('fill warn on track', p.warning, p.well, m.warnTrack, 3),
    ('fill over on track', p.danger, p.well, m.dangerTrack, 3),
    ('reading on page', p.text, p.bg, m.text.$1, 4.5),
    ('reading on card', p.text, p.surface1, m.text.$2, 4.5),
    ('label on page', p.text2, p.bg, m.text2.$1, 4.5),
    ('label on card', p.text2, p.surface1, m.text2.$2, 4.5),
    ('tick on page', p.text3, p.bg, m.text3.$1, 3),
    ('tick on card', p.text3, p.surface1, m.text3.$2, 3),
    ('hint and unknown on page', p.text4, p.bg, m.text4.$1, 4.5),
    ('hint and unknown on card', p.text4, p.surface1, m.text4.$2, 4.5),
    ('warn reading on page', p.warning, p.bg, m.warning.$1, 4.5),
    ('warn reading on card', p.warning, p.surface1, m.warning.$2, 4.5),
    ('over reading on page', p.danger, p.bg, m.danger.$1, 4.5),
    ('over reading on card', p.danger, p.surface1, m.danger.$2, 4.5),
  ];
}

void main() {
  for (final (name, p, brightness) in [
    ('mocha', cloudyMocha, Brightness.dark),
    ('latte', cloudyLatte, Brightness.light),
  ]) {
    final dark = brightness == Brightness.dark;

    test('$name live pairs reproduce the measured ratios and clear their '
        'floor', () {
      for (final (what, fg, ground, measured, floor) in _pairs(p, dark: dark)) {
        final ratio = contrast(fg, ground);
        expect(ratio, closeTo(measured, 0.006), reason: '$name $what');
        expect(ratio, greaterThanOrEqualTo(floor), reason: '$name $what');
      }
    });

    test('$name every state the widget resolves sits on a pinned pair', () {
      for (final variant in CloudyMeterVariant.values) {
        final c = cloudyMeterColors(p, variant: variant, enabled: true);
        for (final ground in [p.bg, p.surface1]) {
          expect(
            contrast(c.value, ground),
            greaterThanOrEqualTo(4.5),
            reason: '$name ${variant.name} reading',
          );
          expect(
            contrast(c.label, ground),
            greaterThanOrEqualTo(4.5),
            reason: '$name ${variant.name} label',
          );
        }
        expect(
          contrast(c.fill, p.well),
          greaterThanOrEqualTo(3),
          reason: '$name ${variant.name} fill',
        );
      }
    });

    test('$name disabled fills take the web share and clear 3:1 painted, '
        'one point less does not', () {
      // The web's shares (components.css "---- Meter ----") and Chrome 155's
      // paint of each `color-mix(in srgb, <state> <share>, var(--well))` and
      // of one point less (screenshot pixels; light accent mixes its
      // out-of-gamut red, -39.6 of 255, before the clip).
      for (final (variant, state, share, web, webUnder) in [
        (
          CloudyMeterVariant.normal,
          p.accent,
          dark ? 0.50 : 0.83,
          dark ? 0xFF406A89 : 0xFF068DC1,
          dark ? 0xFF3F6887 : 0xFF098EC2,
        ),
        (
          CloudyMeterVariant.warn,
          p.warning,
          dark ? 0.44 : 0.74,
          dark ? 0xFF726646 : 0xFF9A811F,
          dark ? 0xFF706445 : 0xFF9B8222,
        ),
        (
          CloudyMeterVariant.over,
          p.danger,
          dark ? 0.58 : 0.66,
          dark ? 0xFF94535D : 0xFFCA637D,
          dark ? 0xFF92525C : 0xFFCB657F,
        ),
      ]) {
        Color mix(double share) => CloudyMix.tint(state, share, p.well, p);
        expect(
          cloudyQuietShare(p.well, mix),
          share,
          reason: '$name ${variant.name} share',
        );
        final c = cloudyMeterColors(p, variant: variant, enabled: false);
        expect(_painted(c.fill), Color(web), reason: '$name ${variant.name}');
        expect(
          contrast(_painted(c.fill), p.well),
          greaterThanOrEqualTo(3),
          reason: '$name disabled ${variant.name}',
        );
        final under = mix(share - 0.01);
        expect(_painted(under), Color(webUnder), reason: '$name under');
        expect(
          contrast(_painted(under), p.well),
          lessThan(3),
          reason: '$name disabled ${variant.name} at one point less',
        );
        expect(c.label, p.textDisabled);
        expect(c.value, p.textDisabled);
      }
    });
  }

  test('the disabled lines measure 3.90 dark and 4.22 light on the card', () {
    expect(
      contrast(cloudyMocha.textDisabled, cloudyMocha.surface1),
      closeTo(3.90, 0.006),
    );
    expect(
      contrast(cloudyLatte.textDisabled, cloudyLatte.surface1),
      closeTo(4.22, 0.006),
    );
  });
}
