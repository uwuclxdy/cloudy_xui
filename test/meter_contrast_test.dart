// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Contrast pins for the meter, per theme and per surface. Text levels hold
// 4.5:1 on the page and the card; the fill and the limit tick are graphics
// held to 3:1, the fill over its --well track and the tick over the surface.
// The disabled lines are the system's one disabled colour, exempt from 4.5.
//
// Expected ratios are the web kit's `tools/contrast.mjs "<fg>" "<bg>"` over
// the palette's painted hexes (tokens_test.dart pins them).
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
          accentTrack: 8.31,
          warnTrack: 10.76,
          dangerTrack: 10.81,
          text: (13.74, 11.90),
          text2: (11.00, 9.52),
          text3: (10.06, 8.70),
          text4: (9.06, 7.84),
          warning: (9.71, 8.40),
          danger: (9.76, 8.44),
        )
      : (
          accentTrack: 5.28,
          warnTrack: 7.84,
          dangerTrack: 7.61,
          text: (16.99, 19.05),
          text2: (9.35, 10.49),
          text3: (8.79, 9.86),
          text4: (8.01, 8.97),
          warning: (8.59, 9.63),
          danger: (8.34, 9.35),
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
      // The web's shares (components.css "---- Meter ----") and Chrome's paint
      // of each `color-mix(in srgb, <state> <share>, var(--well))` and of one
      // point less (light accent mixes its out-of-gamut red, -26.5 of 255,
      // before the clip).
      for (final (variant, state, share, web, webUnder) in [
        (
          CloudyMeterVariant.normal,
          p.accent,
          dark ? 0.50 : 0.67,
          dark ? 0xFF3E6A8B : 0xFF3988CF,
          dark ? 0xFF3D6889 : 0xFF3B89CF,
        ),
        (
          CloudyMeterVariant.warn,
          p.warning,
          dark ? 0.44 : 0.60,
          dark ? 0xFF706649 : 0xFF948058,
          dark ? 0xFF6E6448 : 0xFF96825B,
        ),
        (
          CloudyMeterVariant.over,
          p.danger,
          dark ? 0.43 : 0.51,
          dark ? 0xFF7C5E68 : 0xFFB86C85,
          dark ? 0xFF7A5C67 : 0xFFB96F87,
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

  test('the disabled lines measure 5.96 dark and 6.69 light on the card', () {
    expect(
      contrast(cloudyMocha.textDisabled, cloudyMocha.surface1),
      closeTo(5.96, 0.006),
    );
    expect(
      contrast(cloudyLatte.textDisabled, cloudyLatte.surface1),
      closeTo(6.69, 0.006),
    );
  });
}
