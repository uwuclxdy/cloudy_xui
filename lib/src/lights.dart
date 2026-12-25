// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// Which of several places that stand still is lit: a bar of a chart, a box of a
// code. The light goes out in one while it comes up in the next, and never runs
// over those between them. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/foundations.dart';
import 'package:cloudy_xui/src/springs.dart';
import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/physics.dart';

/// The light on places known by their number.
class CloudyLights {
  /// No place is lit; changes run on `clock`.
  CloudyLights(CloudySpringClock clock) : _over = CloudySpring(clock, 1);

  final CloudySpring _over;
  Set<int> _lit = const {};
  Map<int, double> _dimming = const {};

  /// How much of the light [place] has now, from 0 to 1.
  double operator [](int place) {
    final way = _over.value.clamp(0.0, 1.0);
    return (_dimming[place] ?? 0) * (1 - way) +
        (_lit.contains(place) ? way : 0);
  }

  /// Lights [places] at once.
  void hold(Set<int> places) {
    _lit = places;
    _dimming = const {};
    _over.hold(1);
  }

  /// Goes over to [places], from whatever light each of them has.
  void go(Set<int> places, {SpringDescription spring = CloudyMotion.travel}) {
    if (setEquals(places, _lit)) return;
    _dimming = {
      for (final place in {..._dimming.keys, ..._lit})
        if (this[place] case final light when light > 0) place: light,
    };
    _lit = places;
    _over
      ..hold(0)
      ..go(1, spring: spring);
  }
}
