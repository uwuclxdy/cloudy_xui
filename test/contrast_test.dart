// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Contrast pins: every text tier and accentText on every surface it sits on,
// both brightnesses, the glass re-floor on its composited worst cases, plus
// the dynamic-colour accent tiers over a fixed set of seed hues.
//
// Expected ratios are the web kit's `tools/contrast.mjs "<fg>" "<bg>"` output
// against the pinned hexes in tokens_test.dart; the test's own WCAG ratio
// (Color.computeLuminance) must reproduce them.
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/glass.dart' show cloudyGlassPalette;
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

/// Independent sRGB -> oklch hue (degrees), so the seed hues below are the
/// colour's own oklch hue, not a re-use of the generator's forward path.
double _oklchHue(Color c) {
  final argb = c.toARGB32();
  double lin(int v) {
    final x = v / 255;
    return x <= 0.04045
        ? x / 12.92
        : math.pow((x + 0.055) / 1.055, 2.4).toDouble();
  }

  final r = lin((argb >> 16) & 0xFF);
  final g = lin((argb >> 8) & 0xFF);
  final b = lin(argb & 0xFF);
  final l = 0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b;
  final m = 0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b;
  final s = 0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b;
  final lp = math.pow(l, 1 / 3).toDouble();
  final mp = math.pow(m, 1 / 3).toDouble();
  final sp = math.pow(s, 1 / 3).toDouble();
  final a = 1.9779984951 * lp - 2.428592205 * mp + 0.4505937099 * sp;
  final bb = 0.0259040371 * lp + 0.7827717662 * mp - 0.808675766 * sp;
  return math.atan2(bb, a) * 180 / math.pi;
}

const _expected = <String, double>{
  // dark (mocha)
  'mocha_text_bg': 13.74,
  'mocha_text_surface1': 11.90,
  'mocha_text_surface2': 10.00,
  'mocha_text_surface3': 8.18,
  'mocha_text_well': 15.24,
  'mocha_text_skyPeak': 8.32,
  'mocha_text_skyMid': 13.40,
  'mocha_text_bandAccent': 13.13,
  'mocha_text2_bg': 11.00,
  'mocha_text2_surface1': 9.52,
  'mocha_text2_surface2': 8.00,
  'mocha_text2_surface3': 6.54,
  'mocha_text2_well': 12.19,
  'mocha_text2_skyPeak': 6.66,
  'mocha_text2_skyMid': 10.73,
  'mocha_text2_bandAccent': 10.51,
  'mocha_text3_bg': 10.06,
  'mocha_text3_surface1': 8.70,
  'mocha_text3_surface2': 7.31,
  'mocha_text3_surface3': 5.98,
  'mocha_text3_well': 11.15,
  'mocha_text3_skyPeak': 6.09,
  'mocha_text3_skyMid': 9.81,
  'mocha_text3_bandAccent': 9.61,
  'mocha_text4_bg': 9.06,
  'mocha_text4_surface1': 7.84,
  'mocha_text4_surface2': 6.59,
  'mocha_text4_surface3': 5.39,
  'mocha_text4_well': 10.04,
  'mocha_text4_skyPeak': 5.48,
  'mocha_text4_skyMid': 8.84,
  'mocha_text4_bandAccent': 8.66,
  'mocha_accentText_bg': 10.10,
  'mocha_accentText_surface1': 8.75,
  'mocha_accentText_surface2': 7.35,
  'mocha_accentText_surface3': 6.01,
  'mocha_accentText_well': 11.20,
  'mocha_accentText_skyPeak': 6.12,
  'mocha_accentText_skyMid': 9.85,
  'mocha_accentText_bandAccent': 9.66,
  // light (latte)
  'latte_text_bg': 16.99,
  'latte_text_surface1': 19.05,
  'latte_text_surface2': 15.98,
  'latte_text_surface3': 14.65,
  'latte_text_well': 15.51,
  'latte_text_skyPeak': 9.77,
  'latte_text_skyMid': 12.93,
  'latte_text_bandAccent': 15.74,
  'latte_text2_bg': 9.35,
  'latte_text2_surface1': 10.49,
  'latte_text2_surface2': 8.80,
  'latte_text2_surface3': 8.07,
  'latte_text2_well': 8.54,
  'latte_text2_skyPeak': 5.38,
  'latte_text2_skyMid': 7.12,
  'latte_text2_bandAccent': 8.66,
  'latte_text3_bg': 8.79,
  'latte_text3_surface1': 9.86,
  'latte_text3_surface2': 8.27,
  'latte_text3_surface3': 7.58,
  'latte_text3_well': 8.02,
  'latte_text3_skyPeak': 5.05,
  'latte_text3_skyMid': 6.69,
  'latte_text3_bandAccent': 8.14,
  'latte_text4_bg': 8.01,
  'latte_text4_surface1': 8.97,
  'latte_text4_surface2': 7.53,
  'latte_text4_surface3': 6.90,
  'latte_text4_well': 7.31,
  'latte_text4_skyPeak': 4.60,
  'latte_text4_skyMid': 6.09,
  'latte_text4_bandAccent': 7.41,
  'latte_accentText_bg': 8.14,
  'latte_accentText_surface1': 9.13,
  'latte_accentText_surface2': 7.66,
  'latte_accentText_surface3': 7.02,
  'latte_accentText_well': 7.43,
  'latte_accentText_skyPeak': 4.68,
  'latte_accentText_skyMid': 6.20,
  'latte_accentText_bandAccent': 7.54,
};

void main() {
  for (final (name, palette) in [
    ('mocha', cloudyMocha),
    ('latte', cloudyLatte),
  ]) {
    final tiers = <(String, Color)>[
      ('text', palette.text),
      ('text2', palette.text2),
      ('text3', palette.text3),
      ('text4', palette.text4),
      ('accentText', palette.accentText),
    ];
    final surfaces = <(String, Color)>[
      ('bg', palette.bg),
      ('surface1', palette.surface1),
      ('surface2', palette.surface2),
      ('surface3', palette.surface3),
      ('well', palette.well),
      ('skyPeak', palette.skyPeak),
      ('skyMid', palette.skyMid),
      ('bandAccent', palette.bandAccent),
    ];
    for (final (tier, fg) in tiers) {
      for (final (surface, bg) in surfaces) {
        final expected = _expected['${name}_${tier}_$surface']!;
        test('$name $tier on $surface', () {
          expect(contrast(fg, bg), closeTo(expected, 0.01));
        });
      }
    }
  }

  test('dynamic colour accent tiers clear 4.5 over fixed seed hues', () {
    const seeds = [
      Color(0xFFE91E63),
      Color(0xFF00BCD4), // cyan and green: the light ladder steps for both
      Color(0xFF4CAF50),
      Color(0xFFFF9800),
      Color(0xFF9C27B0),
      Color(0xFF2196F3),
      Color(0xFF795548),
    ];
    for (final seed in seeds) {
      for (final brightness in Brightness.values) {
        final theme = buildCloudyTheme(
          brightness: brightness,
          hue: _oklchHue(seed),
        );
        final p = theme.extension<CloudyTokens>()!.palette;
        final seedHex = (seed.toARGB32() & 0xFFFFFF)
            .toRadixString(16)
            .padLeft(6, '0');
        final reason = 'seed $seedHex ${brightness.name}';
        // The fill tiers: their on-colour clears 4.5:1 on each.
        for (final (tier, fill) in [
          ('accent', p.accent),
          ('accentHover', p.accentHover),
          ('accentPress', p.accentPress),
        ]) {
          expect(
            contrast(p.onAccent, fill),
            greaterThanOrEqualTo(4.5),
            reason: '$reason $tier',
          );
        }
        // accentText clears 4.5:1 on every surface it sits on (the pressed
        // surface3 is a fill state, not a text ground).
        for (final (surface, bg) in [
          ('bg', p.bg),
          ('surface1', p.surface1),
          ('surface2', p.surface2),
          ('well', p.well),
          ('skyPeak', p.skyPeak),
          ('skyMid', p.skyMid),
          ('bandAccent', p.bandAccent),
        ]) {
          expect(
            contrast(p.accentText, bg),
            greaterThanOrEqualTo(4.5),
            reason: '$reason accentText on $surface',
          );
        }
        _expectAccentLabelClears(theme, reason);
      }
    }
  });

  // 3:1 is what WCAG 1.4.11 asks of a mark. On a card with a hard shadow the
  // ring's outer edge lies on that shadow, the cel.
  test('the focus ring holds 3:1 on every ground, at every hue', () {
    for (final brightness in Brightness.values) {
      for (final hue in [null, for (var h = 0.0; h < 360; h++) h]) {
        final p = buildCloudyTheme(
          brightness: brightness,
          hue: hue,
        ).extension<CloudyTokens>()!.palette;
        final glass = cloudyGlassPalette(p, p.surface1);
        for (final (ground, ring, color) in [
          ('bg', p.focusRing, p.bg),
          ('surface1', p.focusRing, p.surface1),
          ('surface2', p.focusRing, p.surface2),
          ('surface3', p.focusRing, p.surface3),
          ('well', p.focusRing, p.well),
          ('cel', p.focusRing, p.cel),
          for (final tint in [p.glassTint, p.glassBarTint])
            for (final under in const [Color(0xFFFFFFFF), Color(0xFF000000)])
              (
                'glass',
                glass.focusRing,
                Color(Color.alphaBlend(tint, under).toARGB32()),
              ),
        ]) {
          expect(
            contrast(ring, color),
            greaterThanOrEqualTo(3),
            reason: '${brightness.name} hue $hue on $ground $color',
          );
        }
      }
    }
  });

  // The glass re-floor on the web's worst cases: the bar and panel tint
  // composited over pure white and pure black (glass.md: every text pair
  // clears 4.5:1, the disabled label and the accent as a graphic 3:1, the
  // worse plate deciding). Expected ratios, (dim, danger, disabled, accent
  // text, accent): WCAG off plates composited by hand from the painted hex at
  // its 8-bit alpha, cross-checked to two places with
  // `node tools/contrast.mjs "<fg>" "<plate>"`.
  for (final (name, palette, plates) in [
    (
      'mocha',
      cloudyMocha,
      [
        ('bar', 'white', 0xFF4D5059, (5.43, 5.42, 3.63, 5.39, 3.81)),
        ('bar', 'black', 0xFF060912, (13.42, 13.40, 8.96, 13.31, 9.42)),
        ('panel', 'white', 0xFF565B6A, (4.57, 4.56, 3.05, 4.53, 3.21)),
        ('panel', 'black', 0xFF1E2332, (10.56, 10.54, 7.05, 10.47, 7.41)),
      ],
    ),
    (
      'latte',
      cloudyLatte,
      [
        ('bar', 'white', 0xFFFEFDF9, (9.86, 9.35, 6.69, 9.13, 6.49)),
        ('bar', 'black', 0xFFD0CFCB, (6.43, 6.10, 4.37, 5.96, 4.23)),
        ('panel', 'white', 0xFFFDFDFF, (9.87, 9.37, 6.70, 9.14, 6.50)),
        ('panel', 'black', 0xFFC5C5C7, (5.82, 5.52, 3.95, 5.39, 3.83)),
      ],
    ),
  ]) {
    for (final (
          surface,
          backdrop,
          plateHex,
          (dim, danger, disabled, accentText, accent),
        )
        in plates) {
      test('$name glass $surface over $backdrop re-floors to the floor', () {
        final tint = surface == 'bar'
            ? palette.glassBarTint
            : palette.glassTint;
        final under = backdrop == 'white'
            ? const Color(0xFFFFFFFF)
            : const Color(0xFF000000);
        // The painted 8-bit pixel, as a screen shows it.
        final plate = Color(Color.alphaBlend(tint, under).toARGB32());
        expect(plate.toARGB32(), plateHex);
        expect(contrast(palette.glassDim, plate), closeTo(dim, 0.005));
        expect(contrast(palette.glassDanger, plate), closeTo(danger, 0.005));
        expect(
          contrast(palette.glassDisabled, plate),
          closeTo(disabled, 0.005),
        );
        expect(
          contrast(palette.glassAccentText, plate),
          closeTo(accentText, 0.005),
        );
        expect(contrast(palette.glassAccent, plate), closeTo(accent, 0.005));
        expect(contrast(palette.glassDim, plate), greaterThanOrEqualTo(4.5));
        expect(contrast(palette.glassDisabled, plate), greaterThanOrEqualTo(3));
        expect(contrast(palette.glassDanger, plate), greaterThanOrEqualTo(4.5));
        expect(
          contrast(palette.glassAccentText, plate),
          greaterThanOrEqualTo(4.5),
        );
        expect(contrast(palette.glassAccent, plate), greaterThanOrEqualTo(3));
      });
    }
  }

  test('the accent label clears 4.5 on its quiet fill at every hue', () {
    for (var hue = 0.0; hue < 360; hue += 15) {
      for (final brightness in Brightness.values) {
        _expectAccentLabelClears(
          buildCloudyTheme(brightness: brightness, hue: hue),
          'hue $hue ${brightness.name}',
        );
      }
    }
  });
}

/// The accent label (onPrimaryContainer: the tab badge, the avatar, the
/// accent tag, the current page) on its quiet fill (primaryContainer)
/// composited over the page and over a card.
void _expectAccentLabelClears(ThemeData theme, String reason) {
  final p = theme.extension<CloudyTokens>()!.palette;
  final scheme = theme.colorScheme;
  for (final (ground, color) in [('page', p.bg), ('card', p.surface1)]) {
    expect(
      contrast(
        scheme.onPrimaryContainer,
        Color.alphaBlend(scheme.primaryContainer, color),
      ),
      greaterThanOrEqualTo(4.5),
      reason: '$reason accent label on the quiet fill over the $ground',
    );
  }
}
