// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The M3 Expressive spatial springs Android's moves ride: on Android a
// position, size or scale change entering or changing state follows the
// spring its web duration token maps to (tint and near fast, far and slide
// default, cross slow); its colour and opacity keep the web's cubic and
// duration, exits keep their `out*` cubic, and every other platform keeps the
// web's motion. Internal: the families call [cloudyMove] or read a
// [CloudySpring]'s description, never a SpringDescription of their own.
import 'dart:math' as math;

import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

/// The three M3 Expressive spatial springs. Compose's spring has mass 1 and
/// names its damping as a ratio.
enum CloudySpring {
  /// `SpringFastSpatialDamping` 0.6, `SpringFastSpatialStiffness` 800:
  /// https://raw.githubusercontent.com/androidx/androidx/dda87cab8db9f9b89604757f85b1cec41f73da43/compose/material3/material3/src/commonMain/kotlin/androidx/compose/material3/tokens/ExpressiveMotionTokens.kt
  fast(stiffness: 800, ratio: 0.6),

  /// `SpringDefaultSpatialDamping` 0.8, `SpringDefaultSpatialStiffness` 380:
  /// https://raw.githubusercontent.com/androidx/androidx/dda87cab8db9f9b89604757f85b1cec41f73da43/compose/material3/material3/src/commonMain/kotlin/androidx/compose/material3/tokens/ExpressiveMotionTokens.kt
  standard(stiffness: 380, ratio: 0.8),

  /// `SpringSlowSpatialDamping` 0.8, `SpringSlowSpatialStiffness` 200:
  /// https://raw.githubusercontent.com/androidx/androidx/dda87cab8db9f9b89604757f85b1cec41f73da43/compose/material3/material3/src/commonMain/kotlin/androidx/compose/material3/tokens/ExpressiveMotionTokens.kt
  slow(stiffness: 200, ratio: 0.8);

  /// Constructs a spring.
  // ignore: unnecessary_type_name_in_constructor
  CloudySpring({required this.stiffness, required this.ratio});

  /// The spring's stiffness at mass 1.
  final double stiffness;

  /// The spring's damping ratio.
  final double ratio;

  /// The spring as Flutter's physics reads it.
  SpringDescription get description => SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: stiffness,
    ratio: ratio,
  );

  /// How long a move from rest takes to stay within [cloudySpringTolerance] of
  /// its travel: the under-damped envelope `e^(-ζωt) / sqrt(1 - ζ²)` bounds
  /// the distance left, so the move ends where the envelope crosses it.
  Duration get settle {
    final omega = math.sqrt(stiffness);
    final seconds =
        math.log(1 / (cloudySpringTolerance * math.sqrt(1 - ratio * ratio))) /
        (ratio * omega);
    return Duration(microseconds: (seconds * 1e6).ceil());
  }

  /// The spring from rest at 0 to 1, as a curve over [settle].
  Curve get curve => _curves[index];
}

final List<Curve> _curves = [
  for (final spring in CloudySpring.values) _SpringCurve(spring),
];

/// The share of its travel a spring move may still have left when its clock
/// ends; the last frame lands it.
const double cloudySpringTolerance = 1e-3;

class _SpringCurve extends Curve {
  /// Constructs [spring]'s curve.
  // ignore: unnecessary_type_name_in_constructor
  _SpringCurve(CloudySpring spring)
    : _simulation = SpringSimulation(spring.description, 0, 1, 0),
      _seconds = spring.settle.inMicroseconds / 1e6;

  final SpringSimulation _simulation;
  final double _seconds;

  @override
  double transformInternal(double t) => _simulation.x(t * _seconds);
}

/// A move's clock: how long it runs, the curve its transform rides and the
/// curve its colour and opacity ride.
@immutable
class CloudyMove {
  /// Constructs a [CloudyMove].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyMove(this.duration, this.move, this.fade);

  /// The clock's length: the longer of the spring's settle and the token.
  final Duration duration;

  /// The transform's curve over [duration].
  final Curve move;

  /// The colour and opacity curve over [duration]: the web's cubic over the
  /// web's token, holding at its end for the rest of the clock.
  final Curve fade;
}

/// The move an entrance or a state change of a position, size or scale plays
/// for the web's [token] and [curve] on [platform]. On Android the transform
/// follows the token's spring and the fade keeps [curve] over [token]; on
/// every other platform, under [reduce] (the reduced-motion path is the
/// web's), and for a token outside the spatial ladder, both ride [curve] over
/// [token].
CloudyMove cloudyMove(
  TargetPlatform platform,
  Duration token,
  Curve curve, {
  bool reduce = false,
}) {
  final spring = platform == TargetPlatform.android && !reduce
      ? _springFor(token)
      : null;
  if (spring == null) return CloudyMove(token, curve, curve);
  final settle = spring.settle;
  final total = settle > token ? settle : token;
  return CloudyMove(
    total,
    _share(spring.curve, settle, total),
    _share(curve, token, total),
  );
}

CloudySpring? _springFor(Duration token) {
  if (token == CloudyMotion.tint || token == CloudyMotion.near) {
    return CloudySpring.fast;
  }
  if (token == CloudyMotion.far || token == CloudyMotion.slide) {
    return CloudySpring.standard;
  }
  if (token == CloudyMotion.cross) return CloudySpring.slow;
  return null;
}

Curve _share(Curve curve, Duration length, Duration total) => length == total
    ? curve
    : Interval(0, length.inMicroseconds / total.inMicroseconds, curve: curve);
