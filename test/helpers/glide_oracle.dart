// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The independent oracle for the glides: the closed-form response of a mass-1
// spring, damped under, at or over its critical point, released anywhere at any
// speed. The stiffness and damping are typed here, never read from the package.
import 'dart:math' as math;

/// A spring by its stiffness and damping, at mass 1.
typedef Spring = ({double stiffness, double damping});

/// Whatever travels.
const Spring travelSpring = (stiffness: 420, damping: 41);

/// A page.
const Spring pageSpring = (stiffness: 340, damping: 36.9);

/// A sheet somebody sends to a stop: 460, and 1.10 of critical damping.
const Spring landingSpring = (stiffness: 460, damping: 47.18);

/// A pressed part going down.
const Spring downSpring = (stiffness: 2200, damping: 94);

/// A pressed part coming up.
const Spring upSpring = (stiffness: 700, damping: 32);

/// Where a part released at [from] moving at [speed] a second toward [to] on
/// [spring] stands [elapsed] in, and how fast it moves:
/// `x'' + c x' + k (x - to) = 0`, by its characteristic roots.
({double at, double speed}) glideFrom(
  Spring spring,
  double from,
  double to,
  double speed,
  Duration elapsed,
) {
  final t = elapsed.inMicroseconds / 1e6;
  final half = spring.damping / 2;
  final off = from - to;
  final under = spring.stiffness - half * half;
  if (under > 0) {
    final w = math.sqrt(under);
    final b = (speed + half * off) / w;
    final e = math.exp(-half * t);
    final x = e * (off * math.cos(w * t) + b * math.sin(w * t));
    final dx =
        -half * x + e * w * (b * math.cos(w * t) - off * math.sin(w * t));
    return (at: to + x, speed: dx);
  }
  final w = math.sqrt(-under);
  final fast = -half - w;
  final slow = -half + w;
  final b = (speed - fast * off) / (slow - fast);
  final a = off - b;
  final ea = a * math.exp(fast * t);
  final eb = b * math.exp(slow * t);
  return (at: to + ea + eb, speed: fast * ea + slow * eb);
}
