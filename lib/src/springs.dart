// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Many numbers on the package's spring and one ticker: the marks of a chart,
// the rows of a table. Each goes on from its own place at its own speed when
// it is sent somewhere else, which one shared share of the way cannot give
// them. For one number take a CloudyGlide. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/foundations.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Ticks the springs that run on it, and tells its listeners once a frame, the
/// frame they come to rest in included.
class CloudySpringClock extends ChangeNotifier {
  /// Ticks on `vsync`.
  CloudySpringClock(TickerProvider vsync) {
    _ticker = vsync.createTicker(_tick);
  }

  late final Ticker _ticker;
  final Set<CloudySpring> _running = {};
  double _now = 0;

  /// Whether any spring on it runs.
  bool get running => _running.isNotEmpty;

  void _run(CloudySpring spring) {
    _running.add(spring);
    if (_ticker.isActive) return;
    // Every spring at rest reads its goal, so the count may start again.
    _now = spring._since = 0;
    _ticker.start();
  }

  void _tick(Duration elapsed) {
    _now = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    _running.removeWhere((spring) => spring._arrived);
    if (_running.isEmpty) _ticker.stop();
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}

/// One number on a [CloudySpringClock].
class CloudySpring {
  /// A number standing at [_goal]. [tolerance] says when it has arrived, in
  /// its own unit.
  CloudySpring(
    this._clock,
    this._goal, {
    this.tolerance = cloudyGlideTolerance,
  });

  /// For a number of pixels: within a tenth of one.
  static const Tolerance pixels = Tolerance(distance: 0.1, velocity: 2);

  final CloudySpringClock _clock;

  /// When it counts as arrived.
  final Tolerance tolerance;

  double _goal;
  double _since = 0;
  SpringSimulation? _way;

  double get _elapsed => (_clock._now - _since).clamp(0.0, double.infinity);

  /// Where it stands now.
  double get value => _way?.x(_elapsed) ?? _goal;

  /// How fast it moves now, per second.
  double get speed => _way?.dx(_elapsed) ?? 0;

  /// Where it is heading, or stands.
  double get goal => _goal;

  /// Whether it runs, or waits to.
  bool get moving => _way != null;

  bool get _arrived {
    if (!_way!.isDone(_elapsed)) return false;
    _way = null;
    return true;
  }

  /// Stands at [at].
  void hold(double at) {
    _goal = at;
    _way = null;
    _clock._running.remove(this);
  }

  /// Travels [to] a place from where it stands at the speed it has, [after] so
  /// many seconds. Sent where it is already heading it just goes on.
  void go(
    double to, {
    double after = 0,
    SpringDescription spring = CloudyMotion.travel,
  }) {
    if (to == _goal) return;
    final (from, speed) = (value, this.speed);
    if (from == to && speed == 0) return hold(to);
    _goal = to;
    _way = SpringSimulation(
      spring,
      from,
      to,
      speed,
      snapToEnd: true,
      tolerance: tolerance,
    );
    _clock._run(this);
    _since = _clock._now + after;
  }
}
