// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// An Oklab oracle written apart from the package's own conversion: CSS Color
// 4 interpolates a transition between two non-legacy colours (every web kit
// token is declared in oklch) in Oklab with premultiplied alpha, from the
// declared channels before the gamut clip, and Chrome clips each sRGB
// channel at paint. Matrices: Björn Ottosson, "A perceptual color space for
// image processing" (2020), as CSS Color 4 §17 restates them.
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

double _linear(double c) {
  final a = c.abs();
  final v = a <= 0.04045 ? a / 12.92 : math.pow((a + 0.055) / 1.055, 2.4);
  return c < 0 ? -v.toDouble() : v.toDouble();
}

double _encode(double c) {
  final a = c.abs();
  final v = a <= 0.0031308 ? a * 12.92 : 1.055 * math.pow(a, 1 / 2.4) - 0.055;
  return c < 0 ? -v : v;
}

double _cbrt(double x) =>
    x < 0 ? -math.pow(-x, 1 / 3).toDouble() : math.pow(x, 1 / 3).toDouble();

(double, double, double) _toOklab(double r, double g, double b) {
  final lr = _linear(r);
  final lg = _linear(g);
  final lb = _linear(b);
  final l = _cbrt(0.4122214708 * lr + 0.5363325363 * lg + 0.0514459929 * lb);
  final m = _cbrt(0.2119034982 * lr + 0.6806995451 * lg + 0.1073969566 * lb);
  final s = _cbrt(0.0883024619 * lr + 0.2817188376 * lg + 0.6299787005 * lb);
  return (
    0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
    1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
    0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s,
  );
}

(double, double, double) _fromOklab(double ll, double a, double b) {
  final l = math.pow(ll + 0.3963377774 * a + 0.2158037573 * b, 3).toDouble();
  final m = math.pow(ll - 0.1055613458 * a - 0.0638541728 * b, 3).toDouble();
  final s = math.pow(ll - 0.0894841775 * a - 1.2914855480 * b, 3).toDouble();
  return (
    _encode(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s),
    _encode(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s),
    _encode(-0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s),
  );
}

/// The sRGB channels a colour is declared with: the palette's unclipped
/// declared channels when [c] is one of its tokens (with no palette named,
/// either theme's), else its painted ones.
(double, double, double) _channels(Color c, CloudyPalette? p) {
  final key = c.withValues(alpha: 1).toARGB32();
  final declared = p == null
      ? cloudyMocha.declared[key] ?? cloudyLatte.declared[key]
      : p.declared[key];
  return declared == null
      ? (c.r, c.g, c.b)
      : (declared.r, declared.g, declared.b);
}

/// Chrome's colour at progress [t] (already eased) of a transition from [a]
/// to [b].
Color oklabLerp(Color a, Color b, double t, {CloudyPalette? palette}) {
  final (ar, ag, ab) = _channels(a, palette);
  final (br, bg, bb) = _channels(b, palette);
  final (al, aa, abb) = _toOklab(ar, ag, ab);
  final (bl, ba, bbb) = _toOklab(br, bg, bb);
  final alpha = a.a + (b.a - a.a) * t;
  if (alpha == 0) return const Color(0x00000000);
  // premultiplied: a fully transparent end contributes no hue
  double mix(double x, double y) => (x * a.a + (y * b.a - x * a.a) * t) / alpha;
  final (r, g, bl2) = _fromOklab(mix(al, bl), mix(aa, ba), mix(abb, bbb));
  return Color.from(
    alpha: alpha,
    red: r.clamp(0, 1),
    green: g.clamp(0, 1),
    blue: bl2.clamp(0, 1),
  );
}

/// [actual] within one 8-bit level of [want] per channel, alpha included.
void expectWithinLevel(Color actual, Color want, {String? reason}) {
  for (final (got, exp, name) in [
    (actual.r, want.r, 'r'),
    (actual.g, want.g, 'g'),
    (actual.b, want.b, 'b'),
    (actual.a, want.a, 'a'),
  ]) {
    expect(
      got,
      closeTo(exp, 1 / 255),
      reason: '${reason ?? ''} channel $name: $actual vs $want',
    );
  }
}
