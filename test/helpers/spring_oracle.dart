// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The independent oracle for the Android spring pins: the closed-form
// under-damped response of a mass-1 spring released from rest at 0 toward 1,
// `x(t) = 1 - e^(-ζωt) (cos(ω_d t) + (ζω/ω_d) sin(ω_d t))`, `ω = sqrt(k)`,
// `ω_d = ω sqrt(1 - ζ²)`. The stiffness and damping ratio are M3 Expressive's
// spatial tokens (androidx `ExpressiveMotionTokens.kt` at dda87cab8db9), typed
// here, never read from the package.
import 'dart:math' as math;

import 'package:flutter/animation.dart' show Cubic;

/// The web's `--ease-out`, written from tokens.css: the curve a fade keeps.
const Cubic webEaseOut = Cubic(0.16, 1, 0.3, 1);

/// The web's `--ease`, written from tokens.css: the exits' curve.
const Cubic webStandard = Cubic(0.2, 0, 0, 1);

/// One M3 Expressive spatial spring: stiffness at mass 1, damping ratio.
typedef M3Spring = ({double stiffness, double ratio});

/// `SpringFastSpatialStiffness` 800, `SpringFastSpatialDamping` 0.6.
const M3Spring m3Fast = (stiffness: 800, ratio: 0.6);

/// `SpringDefaultSpatialStiffness` 380, `SpringDefaultSpatialDamping` 0.8.
const M3Spring m3Default = (stiffness: 380, ratio: 0.8);

/// `SpringSlowSpatialStiffness` 200, `SpringSlowSpatialDamping` 0.8.
const M3Spring m3Slow = (stiffness: 200, ratio: 0.8);

/// The share of its travel [spring] has covered [elapsed] after release.
double springAt(M3Spring spring, Duration elapsed) {
  final t = elapsed.inMicroseconds / 1e6;
  final w = math.sqrt(spring.stiffness);
  final z = spring.ratio;
  final wd = w * math.sqrt(1 - z * z);
  final decay = math.exp(-z * w * t);
  return 1 - decay * (math.cos(wd * t) + (z * w / wd) * math.sin(wd * t));
}

/// Where a move from [from] to [to] on [spring] stands [elapsed] in.
double springLerp(M3Spring spring, double from, double to, Duration elapsed) =>
    from + (to - from) * springAt(spring, elapsed);

/// Where a move released at [from] moving at [velocity] (units per second)
/// toward [to] on [spring] stands [elapsed] in:
/// `x(t) = to + e^(-ζωt) (c1 cos(ω_d t) + c2 sin(ω_d t))`, `c1 = from - to`,
/// `c2 = (velocity + ζω c1) / ω_d`.
double springFrom(
  M3Spring spring,
  double from,
  double to,
  double velocity,
  Duration elapsed,
) {
  final t = elapsed.inMicroseconds / 1e6;
  final w = math.sqrt(spring.stiffness);
  final z = spring.ratio;
  final wd = w * math.sqrt(1 - z * z);
  final c1 = from - to;
  final c2 = (velocity + z * w * c1) / wd;
  return to +
      math.exp(-z * w * t) * (c1 * math.cos(wd * t) + c2 * math.sin(wd * t));
}
