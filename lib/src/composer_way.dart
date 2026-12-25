// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The way of a typing box between its slim row and its open form. A keyboard
// starts it and does not lead it, and the two arrive together: a box that is
// done long before the keyboard is seen as a cut, one that still grows on a
// keyboard that stands as a second move.
//
// It sets out from rest and brakes, with no swing past an end, and it can be
// turned round at any point.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// How far the box is on its way open, 0 to 1. Internal.
class CloudyBoxWay extends ChangeNotifier implements ValueListenable<double> {
  /// A way that stands at one of its ends.
  CloudyBoxWay({required TickerProvider vsync, required bool open})
    : _goal = open ? 1 : 0,
      _value = open ? 1 : 0 {
    _ticker = vsync.createTicker(_tick);
  }

  // How hard it is drawn to its goal, by the second: half of the way takes
  // 56 ms and nine tenths 130 on the way open, 47 and 108 on the way back.
  static const double _opens = 30;
  static const double _shuts = 36;

  // What is left of it when it is taken for whole: less than a pixel.
  static const double _near = 0.003;

  /// How far the words are aside, over the row: they set out as the drawings
  /// they stood beside sink below them, and stand when the box does. With
  /// [files] beside them, 0 to 1, they wait until those are above them.
  static double aside(double way, {double files = 0}) {
    final from = 0.35 + 0.2 * files;
    return ((way - from) / (1 - from)).clamp(0.0, 1.0);
  }

  /// How far a pile of files is up in its row, ahead of the box, and how far
  /// its tiles are spread there: not before they are over the words.
  static double rise(double way) => 1 - math.pow(1 - way, 1.5).toDouble();

  /// See [rise].
  static double spread(double way) => ((way - 0.55) / 0.4).clamp(0.0, 1.0);

  /// How strongly the second row shows: firm within a few pictures, while there
  /// is little of it to see yet.
  static double row(double way) => ((way - 0.42) / 0.2).clamp(0.0, 1.0);

  /// How far the tool at [index] of that row has opened, from its drawing to
  /// its end: each a little behind the one before it.
  static double out(double way, int index) {
    final late = math.min(index, 2);
    final from = 0.42 + 0.12 * late;
    final to = 0.9 + 0.04 * late;
    return ((way - from) / (to - from)).clamp(0.0, 1.0);
  }

  late final Ticker _ticker;
  Duration _last = Duration.zero;
  double _goal;
  double _value;
  double _speed = 0;

  @override
  double get value => _value;

  /// Whether it is on its way.
  bool get moving => _ticker.isActive;

  /// Sends it to one of its ends. Under reduced motion it stands there at once,
  /// unless it [moves] nothing on the screen.
  void go(BuildContext context, {required bool open, bool moves = true}) {
    final turns = _goal != (open ? 1 : 0);
    _goal = open ? 1 : 0;
    if (moves && cloudyReduceMotion(context)) return _stand();
    if (!turns || _ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  void _tick(Duration now) {
    final time = (now - _last).inMicroseconds / Duration.microsecondsPerSecond;
    _last = now;
    if (time <= 0) return;
    final pull = _goal == 1 ? _opens : _shuts;
    final left = _value - _goal;
    final drive = _speed + pull * left;
    final fades = math.exp(-pull * time);
    final next = (left + drive * time) * fades;
    _speed = (_speed - pull * drive * time) * fades;
    if (next.abs() < _near && _speed.abs() < 2 * pull * _near) return _stand();
    _value = (_goal + next).clamp(0.0, 1.0);
    notifyListeners();
  }

  void _stand() {
    _ticker.stop();
    _speed = 0;
    if (_value == _goal) return;
    _value = _goal;
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}
