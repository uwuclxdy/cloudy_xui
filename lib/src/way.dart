// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The way of a part between two poses, which fades instead where nothing may
// travel. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:flutter/widgets.dart';

/// The way of one part from a pose to another, poses being whole numbers.
///
/// It glides. Under reduced motion nothing travels: the part fades out where it
/// stands, takes its new pose in one step while nobody sees it, and fades back
/// in. Parts sent off together take that step in the same frame.
class CloudyWay extends ChangeNotifier {
  /// A part standing at [at], ticking on [vsync].
  CloudyWay({required TickerProvider vsync, double at = 0})
    : _goal = at,
      _pose = CloudyGlide(vsync: vsync, value: at),
      _light = CloudyGlide(vsync: vsync, value: 1) {
    _pose.addListener(notifyListeners);
    _light.addListener(_lit);
  }

  final CloudyGlide _pose;
  final CloudyGlide _light;
  double _goal;
  late BuildContext _context;

  // Nothing is seen any more from here down; the rest of the spring is a tail.
  static const double _out = 0.25;

  /// The pose now, between two of them on its way.
  double get at => _pose.value;

  /// The pose it heads for.
  double get goal => _goal;

  /// How much of the part shows; all of it unless it takes a step.
  double get light => ((_light.value - _out) / (1 - _out)).clamp(0.0, 1.0);

  /// Sends it [to] a pose.
  void go(BuildContext context, double to) {
    _goal = to;
    if (cloudyReduceMotion(context)) return _step(context, out: to != at);
    _pose.go(context, to);
    if (_light.goal != 1) _light.go(context, 1, moves: false);
  }

  /// Under reduced motion, fades out and back in with those that take a step,
  /// because the place it stands in is about to jump.
  void blink(BuildContext context) {
    if (cloudyReduceMotion(context)) _step(context, out: true);
  }

  void _step(BuildContext context, {required bool out}) {
    _context = context;
    _light.go(context, out ? 0 : 1, moves: false);
  }

  void _lit() {
    if (_light.goal == 0 && _light.value <= _out) {
      _light.hold(_out);
      if (_pose.value != _goal) _pose.hold(_goal);
      if (_context.mounted) _light.go(_context, 1, moves: false);
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _pose.dispose();
    _light.dispose();
    super.dispose();
  }
}
