// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// A page a finger takes hold of on its way back: it comes loose from the
// screen, gets a little smaller, takes corners and gives after the hand, less
// the further that goes. It never follows the finger home: that is a movement
// of its own, which starts from this place when the finger lets go.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/foundations.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// How far a finger has taken a page off its place. It runs after the finger on
/// a stiff spring, so a finger the system reports unevenly moves it evenly, and
/// goes on at the speed it has once the finger is gone. Internal.
class CloudyHeld extends ChangeNotifier {
  /// Nothing is held.
  CloudyHeld(TickerProvider vsync)
    : _loose = _Follower(vsync),
      _aside = _Follower(vsync) {
    _loose.clock.addListener(notifyListeners);
    _aside.clock.addListener(notifyListeners);
  }

  // How loose it is, 0 to 1 and a little past it after a flick; how far up or
  // down it gives, -1 to 1.
  final _Follower _loose;
  final _Follower _aside;

  // Which way it gives: 1 to the right.
  double _side = 1;

  /// What a page loses of its size when it is as loose as it gets.
  static const double _smaller = 0.1;

  // Where a finger that went this share of the screen up or down has the page
  // half way to where it gives no more.
  static const double _half = 0.16;

  // How long a page goes on by itself after a finger, in seconds.
  static const double _after = 0.06;

  /// How loose it is now.
  double get loose => _loose.clock.value;

  /// Whether it lies in its place.
  bool get rests => !_loose.clock.isAnimating && loose == 0;

  /// Follows a finger that came from [side] (1: the left edge), has gone
  /// [along] of the screen's width and [down] of its height.
  void follow({
    required double side,
    required double along,
    required double down,
  }) {
    if (loose == 0) _side = side;
    final left = 1 - along.clamp(0.0, 1.0);
    _loose.follow(1 - left * left * left);
    _aside.follow(down / (down.abs() + _half));
  }

  /// Goes on a little and stays there, for the way home that begins now.
  void letGo() {
    for (final part in [_loose, _aside]) {
      final clock = part.clock;
      part.go((clock.value + clock.velocity * _after).clamp(-1.2, 1.2));
    }
  }

  /// Goes back to its place.
  void goBack() {
    _loose.go(0);
    _aside.go(0);
  }

  /// Lies in its place in this frame.
  void put() {
    _loose.clock.value = 0;
    _aside.clock.value = 0;
  }

  /// How far its edges stand off the screen's sides, of a screen [size].
  double gap(Size size) => size.width * _smaller / 2 * loose;

  /// How it lies on a screen of [size] with [share] of its way home still
  /// before it; null in its place.
  Matrix4? lies(Size size, double share) {
    final by = loose * share;
    if (by.abs() < 1e-5) return null;
    // It gives as far as leaves it an edge on the far side.
    double room(double length) =>
        math.max(0, length * _smaller / 2 - CloudySpace.edge);
    final center = size.center(Offset.zero);
    final scale = 1 - _smaller * by;
    return Matrix4.identity()
      ..translateByDouble(
        center.dx * (1 - scale) + _side * room(size.width) * by,
        center.dy * (1 - scale) + _aside.clock.value * room(size.height) * by,
        0,
        1,
      )
      ..scaleByDouble(scale, scale, 1, 1);
  }

  @override
  void dispose() {
    _loose.clock.dispose();
    _aside.clock.dispose();
    super.dispose();
  }
}

/// A number that runs after a finger. The finger moves in every frame, so the
/// run is one for as long as it lasts and only its goal changes: one begun anew
/// with each frame would never leave.
class _Follower {
  _Follower(TickerProvider vsync)
    : clock = AnimationController.unbounded(vsync: vsync);

  final AnimationController clock;
  _Following? _run;

  void follow(double to) {
    final run = _run;
    if (run != null && clock.isAnimating) {
      run.goal = to;
    } else if (clock.value != to) {
      clock.animateWith(_run = _Following(clock.value, clock.velocity, to));
    }
  }

  void go(double to) {
    _run = null;
    final speed = clock.velocity;
    if (clock.value == to && speed == 0) return clock.stop();
    clock.animateWith(
      CloudySpringRun(CloudyMotion.page, clock.value, to, speed),
    );
  }
}

/// [CloudyMotion.fingerDown] toward a goal that moves, from frame to frame.
class _Following extends Simulation {
  _Following(this._at, this._speed, this.goal);

  double goal;
  double _at;
  double _speed;
  double _time = 0;

  void _run(double time) {
    if (time <= _time) return;
    final spring = SpringSimulation(CloudyMotion.fingerDown, _at, goal, _speed);
    _at = spring.x(time - _time);
    _speed = spring.dx(time - _time);
    _time = time;
  }

  @override
  double x(double time) {
    _run(time);
    return _at;
  }

  @override
  double dx(double time) {
    _run(time);
    return _speed;
  }

  @override
  bool isDone(double time) =>
      time > 0 && (_at - goal).abs() < 1e-4 && _speed.abs() < 1e-2;
}

/// Draws [child] as a finger holds it. Internal.
class CloudyHeldBox extends SingleChildRenderObjectWidget {
  /// Lays [child] where [lies] says, looked up while painting, anew whenever
  /// [moves] tells.
  const CloudyHeldBox({
    required this.moves,
    required this.lies,
    required super.child,
    super.key,
  });

  /// Tells of every frame of a move.
  final Listenable moves;

  /// How the child lies; null in its place.
  final Matrix4? Function() lies;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderHeld(moves, lies);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderHeld).take(moves, lies);
}

class _RenderHeld extends RenderProxyBox {
  _RenderHeld(this._moves, this._lies);

  Listenable _moves;
  Matrix4? Function() _lies;

  void take(Listenable moves, Matrix4? Function() lies) {
    _lies = lies;
    if (identical(moves, _moves)) return;
    if (attached) _moves.removeListener(markNeedsPaint);
    _moves = moves;
    if (attached) _moves.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _moves.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _moves.removeListener(markNeedsPaint);
    super.detach();
  }

  final LayerHandle<TransformLayer> _layer = LayerHandle<TransformLayer>();

  @override
  void dispose() {
    _layer.layer = null;
    super.dispose();
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (_lies() case final lies?) transform.multiply(lies);
  }

  // What lies beside the held page still reaches the child, which knows what a
  // tap there is.
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      size.contains(position) &&
      result.addWithPaintTransform(
        transform: _lies(),
        position: position,
        hitTest: (result, at) => child!.hitTest(result, position: at),
      );

  @override
  void paint(PaintingContext context, Offset offset) {
    final lies = _lies();
    if (lies == null) {
      _layer.layer = null;
      return super.paint(context, offset);
    }
    _layer.layer = context.pushTransform(
      needsCompositing,
      offset,
      lies,
      super.paint,
      oldLayer: _layer.layer,
    );
  }
}
