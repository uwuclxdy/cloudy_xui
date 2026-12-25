// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A number on the package's springs whose clock is somebody else's: a render
// object that moves many things at once ticks once and asks each of them where
// it stands. A number with a widget of its own is a CloudyGlide.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/foundations.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:flutter/physics.dart';

/// One moving number, told the time by its owner. Internal.
class CloudyRun {
  /// A number standing at [value].
  CloudyRun(this.value, {this.spring = CloudyMotion.travel});

  /// The spring it moves on.
  final SpringDescription spring;

  /// Where it stands.
  double value;

  /// How fast it moves, per second.
  double speed = 0;

  SpringSimulation? _way;
  double _since = 0;
  double _goal = 0;

  /// Whether it is on its way.
  bool get moving => _way != null;

  /// Where it is heading, or where it stands.
  double get goal => moving ? _goal : value;

  /// Sends it [to] a place at [now], in seconds, from where it stands and at
  /// the speed it has. [grain] is what counts as arrived: a pixel's tenth, or
  /// a share's thousandth. [spring] is this way's own, when it has one.
  void go(
    double to,
    double now, {
    double grain = 0.001,
    SpringDescription? spring,
  }) {
    if (value == to && speed == 0) {
      _way = null;
      return;
    }
    _goal = to;
    _since = now;
    _way = SpringSimulation(
      spring ?? this.spring,
      value,
      to,
      speed,
      tolerance: Tolerance(
        distance: grain,
        velocity: grain * cloudyGlideTolerance.velocity * 1000,
      ),
    );
  }

  /// Moves it to its place at [now]; false once it has arrived.
  bool tick(double now) {
    final way = _way;
    if (way == null) return false;
    final t = now - _since;
    if (way.isDone(t)) {
      stand(_goal);
      return false;
    }
    value = way.x(t);
    speed = way.dx(t);
    return true;
  }

  /// Takes the place and the speed of [other], to be sent on from there.
  void take(CloudyRun other) {
    value = other.value;
    speed = other.speed;
    _way = null;
  }

  /// Stands at [at], and nothing runs it.
  void stand(double at) {
    value = at;
    speed = 0;
    _way = null;
  }

  /// Stops it where it stands.
  void stop() => stand(value);
}
