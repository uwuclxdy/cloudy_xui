// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Oklab, the space CSS Color 4 interpolates in between two non-legacy
// colours (every web kit token is declared in oklch): a transition's colour
// (§12) and a `color-mix(in oklab, ...)`. The generated tokens convert through
// the same functions. Matrices: Björn Ottosson's Oklab, as CSS Color 4 §17
// restates them. Internal.
import 'dart:math' as math;

import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart' show clampDouble;
import 'package:flutter/painting.dart';

/// Oklab -> linear-light sRGB, unclipped.
(double, double, double) cloudyOklabToLinear(double l, double a, double bb) {
  final lp = l + 0.3963377774 * a + 0.2158037573 * bb;
  final mp = l - 0.1055613458 * a - 0.0638541728 * bb;
  final sp = l - 0.0894841775 * a - 1.2914855480 * bb;
  final lm = lp * lp * lp;
  final mm = mp * mp * mp;
  final sm = sp * sp * sp;
  return (
    4.0767416621 * lm - 3.3077115913 * mm + 0.2309699292 * sm,
    -1.2684380046 * lm + 2.6097574011 * mm - 0.3413193965 * sm,
    -0.0041960863 * lm - 0.7034186147 * mm + 1.7076147010 * sm,
  );
}

/// [color]'s sRGB channels -> Oklab. A channel may sit outside 0..1 (a
/// declared out-of-gamut token), so every root keeps its sign.
(double, double, double) cloudyColorToOklab(Color color) {
  final r = _linearize(color.r);
  final g = _linearize(color.g);
  final b = _linearize(color.b);
  final l = 0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b;
  final m = 0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b;
  final s = 0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b;
  final lp = _cbrt(l);
  final mp = _cbrt(m);
  final sp = _cbrt(s);
  return (
    0.2104542553 * lp + 0.793617785 * mp - 0.0040720468 * sp,
    1.9779984951 * lp - 2.428592205 * mp + 0.4505937099 * sp,
    0.0259040371 * lp + 0.7827717662 * mp - 0.808675766 * sp,
  );
}

/// The sRGB transfer function, extended past 0..1 by its odd mirror as CSS
/// Color 4 does for a declared out-of-gamut channel.
double cloudySrgbEncode(double lin) {
  final v = lin.abs();
  final e = v <= 0.0031308 ? 12.92 * v : 1.055 * math.pow(v, 1 / 2.4) - 0.055;
  return lin < 0 ? -e : e;
}

/// The sRGB transfer function inverted, extended past 0..1 by its odd
/// mirror as CSS Color 4 does for a declared out-of-gamut channel.
double _linearize(double v) {
  final a = v.abs();
  final l = a <= 0.04045
      ? a / 12.92
      : math.pow((a + 0.055) / 1.055, 2.4).toDouble();
  return v < 0 ? -l : l;
}

double _cbrt(double x) =>
    x < 0 ? -math.pow(-x, 1 / 3).toDouble() : math.pow(x, 1 / 3).toDouble();

/// The colour at eased progress [t] of a CSS transition (or the share [t] of
/// a `color-mix(in oklab, ...)`) from [a] to [b], as Chrome paints it: in
/// Oklab, premultiplied by alpha, each colour on its channels in [declared]
/// when its 8-bit sRGB is a declared token's, every sRGB channel clipped at
/// the end. At [t] 0 and 1 it is [a] and [b] themselves.
Color cloudyOklabLerp(
  Color a,
  Color b,
  double t,
  Map<int, CloudyChannels> declared,
) {
  if (t == 0 || a == b) return a;
  if (t == 1) return b;
  final alpha = clampDouble(a.a + (b.a - a.a) * t, 0, 1);
  if (alpha == 0) return const Color(0x00000000);
  final (al, aa, ab) = cloudyColorToOklab(cloudyDeclaredIn(a, declared));
  final (bl, ba, bb) = cloudyColorToOklab(cloudyDeclaredIn(b, declared));
  double mix(double x, double y) => (x * a.a * (1 - t) + y * b.a * t) / alpha;
  final (r, g, bl2) = cloudyOklabToLinear(
    mix(al, bl),
    mix(aa, ba),
    mix(ab, bb),
  );
  double paint(double lin) => clampDouble(cloudySrgbEncode(lin), 0, 1);
  return Color.from(
    alpha: alpha,
    red: paint(r),
    green: paint(g),
    blue: paint(bl2),
  );
}

/// [c] on its declared channels when its sRGB is exactly a declared token's
/// 8-bit colour, at its own alpha or any other (a token's `transparent` end
/// keeps its hue), else [c]. A declared channel can sit outside 0..1: a mix
/// or a transition reads it unclipped and clips only the result it paints.
Color cloudyDeclaredIn(Color c, Map<int, CloudyChannels> declared) {
  final opaque = c.withValues(alpha: 1);
  final argb = opaque.toARGB32();
  final d = declared[c.toARGB32()] ?? declared[argb];
  if (d == null || opaque != Color(argb)) return c;
  return Color.from(alpha: c.a, red: d.r, green: d.g, blue: d.b);
}
