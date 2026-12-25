// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The one movement: a number that travels on the package's springs. A move
// that is turned round goes on from where it stands at the speed it has, and
// something under a finger stands at the finger until the finger lets go.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/foundations.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// A number that moves the way everything in the package moves.
///
/// [go] sends it somewhere on a spring, from where it stands and at the speed
/// it has, so a change of mind half way never jumps. [hold] puts it under a
/// finger: it stands there in the same frame and no spring runs; the finger
/// lets go through [go], handing over its speed.
///
/// ```dart
/// late final _knob = CloudyGlide(vsync: this, value: 0.8);
/// // onHorizontalDragUpdate:
/// _knob.hold(_knob.value + details.primaryDelta! / width);
/// // onHorizontalDragEnd:
/// _knob.go(context, stop, speed: details.primaryVelocity! / width);
/// ```
///
/// Whoever makes one disposes it.
class CloudyGlide implements ValueListenable<double> {
  /// A number standing at [value], ticking on [vsync].
  CloudyGlide({
    required TickerProvider vsync,
    double value = 0,
    this.spring = CloudyMotion.travel,
  }) : _goal = value,
       _clock = AnimationController.unbounded(value: value, vsync: vsync);

  final AnimationController _clock;
  late CloudySpringRun _run;
  double _goal;

  /// The spring [go] runs unless the call names another.
  final SpringDescription spring;

  /// Where it stands now. It can pass its goal when a finger lets go fast, or
  /// on [CloudyMotion.fingerUp].
  @override
  double get value => _clock.value;

  /// How fast it moves now, per second; 0 at rest and under a finger.
  double get speed => _clock.velocity;

  /// Where it is heading, or where it stands when nothing runs it.
  double get goal => _goal;

  /// Whether a spring runs it now.
  bool get moving => _clock.isAnimating;

  /// Stands at [at] in this frame: a finger holds it.
  void hold(double at) {
    _goal = at;
    _clock.value = at;
  }

  /// Travels [to] a place on a spring, from where it stands now. [speed] is
  /// the finger's, per second, when one lets go; left out, the speed it has.
  ///
  /// Under reduced motion it stands there at once. A number that moves
  /// nothing on the screen (a tone, an opacity) passes [moves] false and keeps
  /// its run.
  void go(
    BuildContext context,
    double to, {
    double? speed,
    SpringDescription? spring,
    bool moves = true,
  }) {
    if (moves && cloudyReduceMotion(context)) return hold(to);
    final from = value;
    final starting = speed ?? this.speed;
    _goal = to;
    if (from == to && starting == 0) {
      _clock.stop();
      return;
    }
    _clock.animateWith(
      _run = CloudySpringRun(
        spring ?? this.spring,
        from,
        to,
        starting,
        goesOn: starting != 0 || moving && _run._seen,
      ),
    );
  }

  @override
  void addListener(VoidCallback listener) => _clock.addListener(listener);

  @override
  void removeListener(VoidCallback listener) => _clock.removeListener(listener);

  /// Frees its ticker.
  void dispose() => _clock.dispose();
}

/// When a glide between 0 and 1 counts as arrived: within a thousandth, moving
/// under a fiftieth a second. Internal.
const Tolerance cloudyGlideTolerance = Tolerance(velocity: 0.02);

/// A spring from one number to another, leaving at a speed. Internal: every
/// move of the package runs on one.
///
/// Flutter starts the clock of a move begun between two frames in the next
/// one, so a number that was already moving, turned round by a tap or let go by
/// a finger, would stand still for that frame, and one that is sent somewhere
/// else before every frame would never set out. This one counts the time since
/// the last frame in.
class CloudySpringRun extends Simulation {
  /// Runs [spring] from [from] at [speed] a second toward [to]. [goesOn] says
  /// that it takes over from a run that has had a frame, which one with a speed
  /// does.
  CloudySpringRun(
    SpringDescription spring,
    double from,
    double to,
    double speed, {
    bool? goesOn,
  }) : _run = SpringSimulation(
         spring,
         from,
         to,
         speed,
         snapToEnd: true,
         tolerance: cloudyGlideTolerance,
       ),
       _seen = goesOn ?? speed != 0,
       _late = (goesOn ?? speed != 0) && _betweenFrames ? null : 0;

  // Two frames of a 60 Hz screen: after a longer gap a move that went on would
  // leap.
  static const double _most = 2 / 60;

  static bool get _betweenFrames =>
      switch (SchedulerBinding.instance.schedulerPhase) {
        SchedulerPhase.idle || SchedulerPhase.postFrameCallbacks => true,
        _ => false,
      };

  final SpringSimulation _run;
  final Duration _since = SchedulerBinding.instance.currentSystemFrameTimeStamp;

  // Whether it, or the run it took over from, has had a frame.
  bool _seen;

  // How far ahead of its clock it is, in seconds; null before its first frame.
  double? _late;

  double _at(double time) {
    if (!_betweenFrames) {
      _seen = true;
      if (_late == null) {
        final gap =
            SchedulerBinding.instance.currentSystemFrameTimeStamp - _since;
        _late = (gap.inMicroseconds / 1e6 / timeDilation).clamp(0.0, _most);
      }
    }
    return time + (_late ?? 0);
  }

  @override
  double x(double time) => _run.x(_at(time));

  @override
  double dx(double time) => _run.dx(_at(time));

  @override
  bool isDone(double time) => _run.isDone(_at(time));
}

/// Builds from a number that glides after [to]: the shape for a state that
/// changes by itself or on a tap (a switch, a fold, a tone). A part a finger
/// drags holds a [CloudyGlide] instead.
class CloudyGlideBuilder extends StatefulWidget {
  /// Builds [builder] on the glide after [to].
  const CloudyGlideBuilder({
    required this.to,
    required this.builder,
    super.key,
    this.spring = CloudyMotion.travel,
    this.moves = true,
    this.child,
  });

  /// Where the number heads; the first build stands there.
  final double to;

  /// The spring it runs.
  final SpringDescription spring;

  /// Whether the number moves something on the screen. False for a tone or an
  /// opacity, which keeps its run under reduced motion.
  final bool moves;

  /// Builds from the number; `child` is [child], built once.
  final ValueWidgetBuilder<double> builder;

  /// The part of the subtree the number does not change.
  final Widget? child;

  @override
  State<CloudyGlideBuilder> createState() => _CloudyGlideBuilderState();
}

class _CloudyGlideBuilderState extends State<CloudyGlideBuilder>
    with SingleTickerProviderStateMixin {
  late final CloudyGlide _glide = CloudyGlide(vsync: this, value: widget.to);

  @override
  void didUpdateWidget(CloudyGlideBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.to == widget.to) return;
    _glide.go(context, widget.to, spring: widget.spring, moves: widget.moves);
  }

  @override
  void dispose() {
    _glide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<double>(
    valueListenable: _glide,
    builder: widget.builder,
    child: widget.child,
  );
}

/// Runs [change], which builds, now, or after the frame when a glide that had
/// no way to go ended within a build. Internal.
void cloudyOutOfBuild(VoidCallback change) {
  final scheduler = SchedulerBinding.instance;
  if (scheduler.schedulerPhase != SchedulerPhase.persistentCallbacks) {
    return change();
  }
  scheduler.addPostFrameCallback((_) => change());
}
