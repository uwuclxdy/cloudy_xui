// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Contrast pins for the ring, per theme. The arc is a graphic held to 3:1 over
// its --well track; the reading and the label are text held to 4.5:1 on the
// page and the card. The reduced-motion trough (`--ring-hold-dim`) is where
// the pulsing arc lands on the 3:1 floor over the track: 0.50 dark and 0.84
// light in components.css, measured 3.03 and 3.02 there.
//
// Expected ratios are the web kit's `tools/contrast.mjs "<fg>" "<bg>"` over
// the palette's painted hexes (tokens_test.dart pins them).
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/meter.dart' show cloudyQuietShare;
import 'package:cloudy_xui/src/ring.dart' show cloudyRingColors;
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

void main() {
  for (final (name, p, dark) in [
    ('mocha', cloudyMocha, true),
    ('latte', cloudyLatte, false),
  ]) {
    test('$name label (text-3) measures and clears 4.5:1 on page and card', () {
      expect(contrast(p.text3, p.bg), closeTo(dark ? 6.34 : 5.26, 0.006));
      expect(contrast(p.text3, p.surface1), closeTo(dark ? 5.47 : 5.89, 0.006));
      expect(contrast(p.text3, p.surface1), greaterThanOrEqualTo(4.5));
    });

    test('$name every state: arc 3:1 on the track, reading 4.5:1 on page '
        'and card', () {
      for (final variant in CloudyRingVariant.values) {
        final c = cloudyRingColors(p, variant: variant);
        expect(
          contrast(c.fill, p.well),
          greaterThanOrEqualTo(3),
          reason: '$name ${variant.name} arc',
        );
        for (final ground in [p.bg, p.surface1]) {
          expect(
            contrast(c.value, ground),
            greaterThanOrEqualTo(4.5),
            reason: '$name ${variant.name} reading',
          );
        }
      }
    });

    test(
      '$name reduced-motion trough sits on the 3:1 floor over the track',
      () {
        // An opacity over the painted arc, so the clipped light accent: 0.84,
        // where the meter's color-mix of the declared accent lands on 0.83.
        final trough = cloudyQuietShare(
          p.well,
          (share) =>
              Color.alphaBlend(p.accent.withValues(alpha: share), p.well),
        );
        expect(trough, dark ? 0.50 : 0.84);
        final at = Color.alphaBlend(p.accent.withValues(alpha: trough), p.well);
        expect(contrast(_painted(at), p.well), greaterThanOrEqualTo(3));
        final under = Color.alphaBlend(
          p.accent.withValues(alpha: trough - 0.01),
          p.well,
        );
        expect(contrast(_painted(under), p.well), lessThan(3));
      },
    );
  }
}
