// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A part whose place, size, turn or opacity follows a glide: it is painted
// anew on every frame of it, never built and never laid out. Beside it a
// ground that changes its colour.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/moving.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// How a part stands at one moment: its opacity, its scale and its turn, in
/// whole turns, both about its centre.
typedef CloudyStand = ({double opacity, double scale, double turn});

/// Stands [child] as [at] says for a number that glides after [to]. Under
/// reduced motion only the opacity runs; scale and turn stand at their end at
/// once. Internal.
class CloudyPosed extends StatefulWidget {
  /// Constructs the posed part.
  const CloudyPosed({
    required this.to,
    required this.at,
    required this.child,
    super.key,
    this.from,
  });

  /// Where the number heads; the first build stands there.
  final double to;

  /// Where the first build begins its way to [to]; null stands there.
  final double? from;

  /// The stand for each value of the number, a static function.
  final CloudyStand Function(double value) at;

  /// What stands.
  final Widget child;

  @override
  State<CloudyPosed> createState() => _CloudyPosedState();
}

class _CloudyPosedState extends State<CloudyPosed>
    with SingleTickerProviderStateMixin {
  late final CloudyGlide _glide;

  @override
  void initState() {
    super.initState();
    _glide = CloudyGlide(vsync: this, value: widget.from ?? widget.to);
    if (widget.from != null) _glide.go(context, widget.to, moves: false);
  }

  @override
  void didUpdateWidget(CloudyPosed oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.to == widget.to) return;
    _glide.go(context, widget.to, moves: false);
  }

  @override
  void dispose() {
    _glide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Pose(
    value: _glide,
    end: cloudyReduceMotion(context) ? widget.to : null,
    at: widget.at,
    child: widget.child,
  );
}

class _Pose extends SingleChildRenderObjectWidget {
  const _Pose({
    required this.value,
    required this.end,
    required this.at,
    required super.child,
  });

  final ValueListenable<double> value;
  final double? end;
  final CloudyStand Function(double value) at;

  @override
  _RenderPose createRenderObject(BuildContext context) =>
      _RenderPose(value, end, at);

  @override
  void updateRenderObject(BuildContext context, _RenderPose renderObject) =>
      renderObject.take(end, at);
}

class _RenderPose extends RenderProxyBox {
  _RenderPose(this._value, this._end, this._at);

  final ValueListenable<double> _value;
  double? _end;
  CloudyStand Function(double value) _at;

  void take(double? end, CloudyStand Function(double value) at) {
    if (end == _end && at == _at) return;
    _end = end;
    _at = at;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _value.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _value.removeListener(markNeedsPaint);
    super.detach();
  }

  CloudyStand get _stand {
    final now = _at(_value.value);
    final end = _end;
    if (end == null) return now;
    final still = _at(end);
    return (opacity: now.opacity, scale: still.scale, turn: still.turn);
  }

  Matrix4? _matrix(CloudyStand stand) {
    if (stand.scale == 1 && stand.turn == 0) return null;
    final centre = size.center(Offset.zero);
    return Matrix4.translationValues(centre.dx, centre.dy, 0)
      ..rotateZ(stand.turn * 2 * math.pi)
      ..scaleByDouble(stand.scale, stand.scale, 1, 1)
      ..translateByDouble(-centre.dx, -centre.dy, 0, 1);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final matrix = _matrix(_stand);
    if (matrix != null) transform.multiply(matrix);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final stand = _stand;
    cloudyPaintFaded(context, offset, this, stand.opacity, (context, offset) {
      final matrix = _matrix(stand);
      if (matrix == null) return super.paint(context, offset);
      context.pushTransform(needsCompositing, offset, matrix, super.paint);
    });
  }
}

/// Lays [child] on a ground of [colour] with round [corners]; another colour
/// is gone over into. Internal.
class CloudyTintedGround extends SingleChildRenderObjectWidget {
  /// Lays [child] on [colour].
  const CloudyTintedGround({
    required this.vsync,
    required this.colour,
    required this.corners,
    required super.child,
    super.key,
    this.box,
  });

  /// Whose clock the colour runs on.
  final TickerProvider vsync;

  /// The ground's colour.
  final Color colour;

  /// Its corners.
  final BorderRadius corners;

  /// Where the ground lies now, for one that sinks under a finger; null is
  /// the whole of this.
  final Rect? Function()? box;

  @override
  RenderProxyBox createRenderObject(BuildContext context) =>
      _RenderTintedGround(vsync)..take(context, this);

  @override
  void updateRenderObject(BuildContext context, RenderProxyBox renderObject) =>
      (renderObject as _RenderTintedGround).take(context, this);
}

class _RenderTintedGround extends RenderProxyBox {
  _RenderTintedGround(this._vsync);

  final TickerProvider _vsync;
  late final CloudyTintRun _run = CloudyTintRun(_vsync, markNeedsPaint);
  late CloudyTintedGround _ground;

  void take(BuildContext context, CloudyTintedGround ground) {
    _ground = ground;
    _run.take(context, ground.colour);
    markNeedsPaint();
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final box = _ground.box?.call() ?? Offset.zero & size;
    context.canvas.drawRRect(
      _ground.corners.toRRect(box.shift(offset)),
      Paint()..color = _run.now,
    );
    super.paint(context, offset);
  }
}

/// The photo [image], as large as its place. One that is still read comes up
/// over what stands there once it is there; a broken one shows nothing.
/// Internal.
Widget cloudyPhoto(ImageProvider image) => Image(
  image: image,
  fit: BoxFit.cover,
  errorBuilder: (_, _, _) => const SizedBox.shrink(),
  frameBuilder: (_, photo, frame, wasSynchronouslyLoaded) =>
      wasSynchronouslyLoaded
      ? photo
      : CloudyPosed(to: frame == null ? 0 : 1, at: _fades, child: photo),
);

/// [child], which was not there a frame ago, on its way in. Internal.
Widget cloudyComing({required Widget child, Key? key}) =>
    CloudyPosed(key: key, from: 0, to: 1, at: _fades, child: child);

CloudyStand _fades(double t) => (opacity: t, scale: 1, turn: 0);
