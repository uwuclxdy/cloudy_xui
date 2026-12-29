// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// The oracle below converts the web's oklch itself, never through the
// package's conversion or mixes: a dynamic accent tier mixes on the channels
// its oklch declares (before the 8-bit round and the gamut clip), as every
// const token already does.

typedef _Rgb = (double, double, double);

_Rgb _linearOf(double l, double a, double b) {
  final lp = l + 0.3963377774 * a + 0.2158037573 * b;
  final mp = l - 0.1055613458 * a - 0.0638541728 * b;
  final sp = l - 0.0894841775 * a - 1.2914855480 * b;
  final lm = lp * lp * lp;
  final mm = mp * mp * mp;
  final sm = sp * sp * sp;
  return (
    4.0767416621 * lm - 3.3077115913 * mm + 0.2309699292 * sm,
    -1.2684380046 * lm + 2.6097574011 * mm - 0.3413193965 * sm,
    -0.0041960863 * lm - 0.7034186147 * mm + 1.7076147010 * sm,
  );
}

// The sRGB transfer, extended past 0..1 by its odd mirror (CSS Color 4).
double _encode(double lin) {
  final x = lin.abs();
  final e = x <= 0.0031308 ? 12.92 * x : 1.055 * math.pow(x, 1 / 2.4) - 0.055;
  return lin < 0 ? -e : e;
}

(double, double, double) _oklab(double l, double c, double h) {
  final rad = h * math.pi / 180;
  return (l, c * math.cos(rad), c * math.sin(rad));
}

// oklch -> declared sRGB channels: unrounded, unclipped.
_Rgb _declared(double l, double c, double h) {
  final (ll, a, b) = _oklab(l, c, h);
  final (r, g, bb) = _linearOf(ll, a, b);
  return (_encode(r), _encode(g), _encode(bb));
}

int _level(double lin) => (_encode(lin.clamp(0.0, 1.0)) * 255).round();

// oklab -> the 8-bit colour Chrome paints: clipped per channel, rounded.
Color _paintOklab(double l, double a, double b) {
  final (r, g, bb) = _linearOf(l, a, b);
  return Color.fromARGB(255, _level(r), _level(g), _level(bb));
}

Color _paint(double l, double c, double h) {
  final (ll, a, b) = _oklab(l, c, h);
  return _paintOklab(ll, a, b);
}

// color-mix(in srgb, x share, y) for opaque colours, clipped once.
_Rgb _srgbMix(_Rgb x, double share, _Rgb y) {
  double ch(double cx, double cy) =>
      (cx * share + cy * (1 - share)).clamp(0.0, 1.0);
  return (ch(x.$1, y.$1), ch(x.$2, y.$2), ch(x.$3, y.$3));
}

// color-mix(in oklch, x share, y) of two (l, c, h) under half a turn apart,
// painted.
Color _oklchMix(
  (double, double, double) x,
  (double, double, double) y,
  double share,
) {
  double ch(double cx, double cy) => cy + (cx - cy) * share;
  return _paint(ch(x.$1, y.$1), ch(x.$2, y.$2), ch(x.$3, y.$3));
}

void _expectChannels(Color actual, _Rgb expected, String reason) {
  expect(actual.a, 1.0, reason: '$reason: alpha');
  expect(actual.r, closeTo(expected.$1, 1e-4), reason: '$reason: red');
  expect(actual.g, closeTo(expected.$2, 1e-4), reason: '$reason: green');
  expect(actual.b, closeTo(expected.$3, 1e-4), reason: '$reason: blue');
}

/// One theme's web oklch for the tokens the accent mixes against
/// (`tokens.css`: `--text`, `--well`, `--surface-1`).
typedef _Ground = ({
  (double, double, double) text,
  (double, double, double) well,
  (double, double, double) surface1,
});

const _Ground _darkGround = (
  text: (0.952, 0.016, 268.0),
  well: (0.215, 0.030, 268.0),
  surface1: (0.300, 0.036, 268.0),
);

const _Ground _lightGround = (
  text: (0.163, 0.026, 268.0),
  well: (0.925, 0.013, 268.0),
  surface1: (0.995, 0.004, 268.0),
);

void main() {
  for (final (name, brightness, tone, ground, quiet, line, hues) in [
    (
      'dark',
      Brightness.dark,
      cloudyAccentDark,
      _darkGround,
      0.16,
      0.38,
      [240.0, 238.2, 140.0],
    ),
    (
      'light',
      Brightness.light,
      cloudyAccentLight,
      _lightGround,
      0.12,
      0.34,
      [257.0, 255.2, 140.0],
    ),
  ]) {
    final dark = brightness == Brightness.dark;
    for (final hue in hues) {
      test('$name hue $hue: every accent mix reads the declared channels', () {
        final p = buildCloudyTheme(
          brightness: brightness,
          hue: hue,
        ).extension<CloudyTokens>()!.palette;

        // Preconditions: the tier sits at the web's own lightness at this
        // hue (no contrast step), and the grounds are the web tokens above.
        expect(p.accent, _paint(tone.accentL, tone.accentC, hue));
        expect(p.text, _paint(ground.text.$1, ground.text.$2, ground.text.$3));
        expect(p.well, _paint(ground.well.$1, ground.well.$2, ground.well.$3));
        final s = ground.surface1;
        expect(p.surface1, _paint(s.$1, s.$2, s.$3));
        expect(p.glassQuietShare, quiet);
        expect(p.glassLineShare, line);

        final accent = _declared(tone.accentL, tone.accentC, hue);
        final text = _declared(ground.text.$1, ground.text.$2, ground.text.$3);
        final well = _declared(ground.well.$1, ground.well.$2, ground.well.$3);
        final surface1 = _declared(s.$1, s.$2, s.$3);

        // The tag text on an accent tag, and the light primary label.
        _expectChannels(
          CloudyMix.tagText(p.accent, p),
          _srgbMix(accent, dark ? 0.8 : 0.7, text),
          'tagText',
        );
        if (!dark) {
          _expectChannels(
            CloudyMix.accentLabel(p),
            _srgbMix(accent, 0.7, text),
            'accentLabel',
          );
        }
        _expectChannels(
          CloudyMix.rowSelected(p),
          dark
              ? _srgbMix(accent, 0.14, well)
              : _srgbMix(accent, 0.12, surface1),
          'rowSelected',
        );
        _expectChannels(
          CloudyMix.glassLine(p, p.surface1),
          _srgbMix(accent, line, surface1),
          'glassLine',
        );
        _expectChannels(
          CloudyMix.tint(p.accent, 0.27, p.surface1, p),
          _srgbMix(accent, 0.27, surface1),
          'tint on an opaque ground',
        );
        if (!dark) {
          _expectChannels(
            CloudyMix.tint(p.accent, 0.5, p.text, p),
            _srgbMix(accent, 0.5, text),
            'light button label',
          );
        }
        final mixed = _oklchMix((tone.accentL, tone.accentC, hue), s, quiet);
        expect(CloudyMix.glassQuiet(p, p.surface1), mixed, reason: 'quiet');
        expect(p.accentQuiet, mixed, reason: 'accentQuiet');
      });
    }
  }

  // The oracle's control: the const sapphire palettes already mix on the
  // web's declared channels (the web's accent sits at hue 238 dark, 255
  // light).
  for (final (name, p, tone, ground, dark, hue) in [
    ('dark', cloudyMocha, cloudyAccentDark, _darkGround, true, 238.0),
    ('light', cloudyLatte, cloudyAccentLight, _lightGround, false, 255.0),
  ]) {
    test('$name sapphire: the oracle matches the const palette mixes', () {
      final accent = _declared(tone.accentL, tone.accentC, hue);
      final t = ground.text;
      final s = ground.surface1;
      _expectChannels(
        CloudyMix.tagText(p.accent, p),
        _srgbMix(accent, dark ? 0.8 : 0.7, _declared(t.$1, t.$2, t.$3)),
        'tagText',
      );
      _expectChannels(
        CloudyMix.glassLine(p, p.surface1),
        _srgbMix(accent, p.glassLineShare, _declared(s.$1, s.$2, s.$3)),
        'glassLine',
      );
      final mixed = _oklchMix(
        (tone.accentL, tone.accentC, hue),
        s,
        p.glassQuietShare,
      );
      expect(CloudyMix.glassQuiet(p, p.surface1), mixed, reason: 'quiet');
      expect(p.accentQuiet, mixed, reason: 'accentQuiet');
    });
  }

  // Where the dynamic accent's hex equals sapphire's (hues near the web's
  // 255), a mix keyed by the painted hex snaps onto sapphire's declared
  // channels; a 0.1 degree step must move no mix by more than 2 levels.
  test('light: no accent mix snaps across the hues near sapphire', () {
    const tone = cloudyAccentLight;
    Color? lastLabel;
    Color? lastRow;
    for (var tenths = 2540; tenths <= 2560; tenths++) {
      final hue = tenths / 10;
      final p = buildCloudyTheme(
        brightness: Brightness.light,
        hue: hue,
      ).extension<CloudyTokens>()!.palette;
      expect(
        p.accent,
        _paint(tone.accentL, tone.accentC, hue),
        reason: 'hue $hue steps its lightness',
      );
      final label = CloudyMix.accentLabel(p);
      final row = CloudyMix.rowSelected(p);
      for (final (what, last, now) in [
        ('accentLabel', lastLabel, label),
        ('rowSelected', lastRow, row),
      ]) {
        if (last == null) continue;
        for (final (channel, a, b) in [
          ('red', last.r, now.r),
          ('green', last.g, now.g),
          ('blue', last.b, now.b),
        ]) {
          expect(
            (a - b).abs() * 255,
            lessThanOrEqualTo(2),
            reason: '$what $channel from hue ${hue - 0.1} to $hue',
          );
        }
      }
      lastLabel = label;
      lastRow = row;
    }
  });
}
