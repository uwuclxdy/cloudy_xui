// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// What the parts round a typing box draw with: a rim that fills round a
// button, two glyphs the icon set lacks, one place whose drawing changes, and
// a fade that may hold anything. Every one repaints and none builds or lays
// out while it moves. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/control_paint.dart';
import 'package:cloudy_xui/src/foundations.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Draws the share [done] of the edge of [box] in [line], from the middle of
/// its top toward the reader's end, over the whole edge in [track].
void cloudyPaintRim(
  Canvas canvas,
  RRect box, {
  required double done,
  required Color line,
  required Color track,
  required TextDirection direction,
}) {
  final edge = box.deflate(_rim / 2);
  final paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = _rim
    ..strokeCap = StrokeCap.round
    ..color = track;
  canvas.drawRRect(edge, paint);
  final share = done.clamp(0.0, 1.0);
  if (share == 0) return;
  paint.color = line;
  if (share == 1) {
    canvas.drawRRect(edge, paint);
    return;
  }
  // One round from the middle of the top; mirrored for a right-to-left reader.
  final top = Offset(edge.center.dx, edge.top);
  final radius = math.min(edge.tlRadiusX, edge.height / 2);
  final round = Path()
    ..moveTo(top.dx, top.dy)
    ..lineTo(edge.right - radius, edge.top)
    ..arcToPoint(
      Offset(edge.right, edge.top + radius),
      radius: Radius.circular(radius),
    )
    ..lineTo(edge.right, edge.bottom - radius)
    ..arcToPoint(
      Offset(edge.right - radius, edge.bottom),
      radius: Radius.circular(radius),
    )
    ..lineTo(edge.left + radius, edge.bottom)
    ..arcToPoint(
      Offset(edge.left, edge.bottom - radius),
      radius: Radius.circular(radius),
    )
    ..lineTo(edge.left, edge.top + radius)
    ..arcToPoint(
      Offset(edge.left + radius, edge.top),
      radius: Radius.circular(radius),
    )
    ..close();
  final metric = round.computeMetrics().first;
  canvas.save();
  if (direction == TextDirection.rtl) {
    canvas
      ..translate(2 * edge.center.dx, 0)
      ..scale(-1, 1);
  }
  canvas
    ..drawPath(metric.extractPath(0, metric.length * share), paint)
    ..restore();
}

const double _rim = 2;

/// A rim round [child] that fills to [share]; none while [share] is null.
class CloudyRim extends StatefulWidget {
  /// The rim round [child].
  const CloudyRim({
    required this.share,
    required this.line,
    required this.track,
    required this.corners,
    required this.child,
    super.key,
    this.whole = false,
  });

  /// How much of it is filled, 0 to 1; null for no rim.
  final double? share;

  /// Whether what it counted is all there: a rim that goes then fills up as it
  /// goes, instead of going as it stood.
  final bool whole;

  /// The filled part.
  final Color line;

  /// The rest of the edge.
  final Color track;

  /// The corners it follows.
  final BorderRadius corners;

  /// What it goes round.
  final Widget child;

  @override
  State<CloudyRim> createState() => _CloudyRimState();
}

class _CloudyRimState extends State<CloudyRim> {
  // The last share, while the rim fades.
  late double _share = widget.share ?? 0;

  @override
  Widget build(BuildContext context) {
    final share = widget.share;
    if (share != null) _share = share;
    if (share == null && widget.whole) _share = 1;
    return CloudyFollow(
      to: _share,
      builder: (context, done) => CloudyFollow(
        to: share == null ? 0 : 1,
        moves: false,
        builder: (context, seen) => CustomPaint(
          foregroundPainter: _RimPainter(
            done: done,
            seen: seen,
            line: widget.line,
            track: widget.track,
            corners: widget.corners,
            direction: Directionality.of(context),
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

class _RimPainter extends CustomPainter {
  _RimPainter({
    required this.done,
    required this.seen,
    required this.line,
    required this.track,
    required this.corners,
    required this.direction,
  }) : super(repaint: Listenable.merge([done, seen]));

  final ValueListenable<double> done;
  final ValueListenable<double> seen;
  final Color line;
  final Color track;
  final BorderRadius corners;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    final share = seen.value.clamp(0.0, 1.0);
    if (share == 0) return;
    cloudyPaintRim(
      canvas,
      corners.toRRect(Offset.zero & size),
      done: done.value,
      line: line.withValues(alpha: line.a * share),
      track: track.withValues(alpha: track.a * share),
      direction: direction,
    );
  }

  @override
  bool? hitTest(Offset position) => false;

  @override
  bool shouldRepaint(_RimPainter oldDelegate) =>
      oldDelegate.done != done ||
      oldDelegate.seen != seen ||
      oldDelegate.line != line ||
      oldDelegate.track != track ||
      oldDelegate.corners != corners ||
      oldDelegate.direction != direction;
}

/// The drawings a place of these parts can show: the set's icons and two it
/// lacks.
enum CloudyDrawing {
  /// Load it.
  load,

  /// Hold it.
  pause,

  /// Try again.
  again,

  /// It is there.
  done,

  /// Take it away.
  discard,

  /// It cannot be used.
  wrong,
}

/// One place whose drawing changes: one fades into the next where it stands.
class CloudyDrawingPlace extends StatefulWidget {
  /// Shows [drawing].
  const CloudyDrawingPlace(
    this.drawing, {
    required this.color,
    super.key,
    this.size = 18,
  });

  /// What it shows; null for nothing.
  final CloudyDrawing? drawing;

  /// The ink.
  final Color color;

  /// Its edge.
  final double size;

  @override
  State<CloudyDrawingPlace> createState() => _CloudyDrawingPlaceState();
}

class _CloudyDrawingPlaceState extends State<CloudyDrawingPlace>
    with SingleTickerProviderStateMixin {
  late final CloudyGlide _turn = CloudyGlide(vsync: this, value: 1);
  CloudyDrawing? _before;

  @override
  void didUpdateWidget(CloudyDrawingPlace oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.drawing == widget.drawing) return;
    final back = _turn.moving && widget.drawing == _before;
    _before = oldWidget.drawing;
    _turn
      ..hold(back ? 1 - _turn.value.clamp(0.0, 1.0) : 0)
      ..go(context, 1, moves: false);
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(widget.size),
    painter: _DrawingPainter(
      turn: _turn,
      from: _before,
      to: widget.drawing,
      color: widget.color,
      still: cloudyReduceMotion(context),
    ),
  );
}

class _DrawingPainter extends CustomPainter {
  _DrawingPainter({
    required this.turn,
    required this.from,
    required this.to,
    required this.color,
    required this.still,
  }) : super(repaint: turn);

  final ValueListenable<double> turn;
  final CloudyDrawing? from;
  final CloudyDrawing? to;
  final Color color;
  final bool still;

  @override
  void paint(Canvas canvas, Size size) {
    final t = turn.value.clamp(0.0, 1.0);
    // Of two, one is gone before the other comes.
    _draw(canvas, size, from, to == null ? 1 - t : math.max(0, 1 - 2 * t));
    _draw(canvas, size, to, from == null ? t : math.max(0, 2 * t - 1));
  }

  // The one that leaves shrinks a little, and the next one grows in its place.
  void _draw(Canvas canvas, Size size, CloudyDrawing? drawing, double share) {
    if (drawing == null || share == 0) return;
    final scale = size.width / 16 * (still ? 1 : 0.7 + 0.3 * share);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = cloudyIconStrokeWidth(size.width)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color.withValues(alpha: color.a * share);
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..scale(scale)
      ..translate(-8, -8);
    for (final path in _paths(drawing)) {
      canvas.drawPath(path, paint);
    }
    canvas.restore();
  }

  static List<Path> _paths(CloudyDrawing drawing) => switch (drawing) {
    CloudyDrawing.load => cloudyIconPaths(CloudyIcons.download),
    CloudyDrawing.again => cloudyIconPaths(CloudyIcons.refresh),
    CloudyDrawing.done => cloudyIconPaths(CloudyIcons.check),
    CloudyDrawing.discard => cloudyIconPaths(CloudyIcons.trash),
    CloudyDrawing.wrong => cloudyIconPaths(CloudyIcons.warning),
    CloudyDrawing.pause => [
      Path()
        ..moveTo(6, 4)
        ..lineTo(6, 12)
        ..moveTo(10, 4)
        ..lineTo(10, 12),
    ],
  };

  @override
  bool shouldRepaint(_DrawingPainter oldDelegate) =>
      oldDelegate.turn != turn ||
      oldDelegate.from != from ||
      oldDelegate.to != to ||
      oldDelegate.color != color ||
      oldDelegate.still != still;
}

/// [child] at the opacity [glide] stands at, or with [leaving] at one less it.
/// Gone, it takes no finger and says nothing to a screen reader. Unlike the
/// controls' own fade it may hold anything: a picture, a field, a list.
class CloudyFadeBy extends SingleChildRenderObjectWidget {
  /// Shows [child] by [glide].
  const CloudyFadeBy({
    required this.glide,
    required super.child,
    super.key,
    this.leaving = false,
    this.least = 0,
    this.over = (0, 1),
  });

  /// The share, 0 to 1.
  final CloudyGlide glide;

  /// Whether [child] is gone at 1 instead of at 0.
  final bool leaving;

  /// How much of it is left where it is gone. More than none, and it still
  /// takes a finger.
  final double least;

  /// The part of the way it fades over: what goes over the first of it and
  /// what comes over the rest never lie over each other.
  final (double, double) over;

  @override
  RenderCloudyFadeBy createRenderObject(BuildContext context) =>
      RenderCloudyFadeBy(glide, leaving: leaving, least: least, over: over);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudyFadeBy renderObject,
  ) => renderObject
    ..leaving = leaving
    ..least = least
    ..over = over
    ..look();
}

/// The box behind [CloudyFadeBy].
class RenderCloudyFadeBy extends RenderProxyBox {
  /// Constructs the box.
  RenderCloudyFadeBy(
    this._glide, {
    required this._leaving,
    required this._least,
    required this._over,
  });

  final CloudyGlide _glide;

  /// See [CloudyFadeBy.leaving].
  bool get leaving => _leaving;
  bool _leaving;
  set leaving(bool value) {
    if (value == _leaving) return;
    _leaving = value;
    markNeedsPaint();
  }

  /// See [CloudyFadeBy.least].
  double get least => _least;
  double _least;
  set least(double value) {
    if (value == _least) return;
    _least = value;
    markNeedsPaint();
  }

  /// See [CloudyFadeBy.over].
  (double, double) get over => _over;
  (double, double) _over;
  set over((double, double) value) {
    if (value == _over) return;
    _over = value;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _glide.addListener(look);
    look();
  }

  @override
  void detach() {
    _glide.removeListener(look);
    super.detach();
  }

  // Whether a screen reader finds what is in it. It turns only together with
  // the mark that has the tree read again.
  late bool _spoken = _there;

  /// Takes what the glide says now.
  void look() {
    markNeedsPaint();
    if (_spoken == _there) return;
    _spoken = _there;
    markNeedsSemanticsUpdate();
  }

  double get _share {
    final (from, to) = _over;
    final at = ((_glide.value - from) / (to - from)).clamp(0.0, 1.0);
    return _least + (1 - _least) * (_leaving ? 1 - at : at);
  }

  bool get _there =>
      _least > 0 || (_leaving ? 1 - _glide.goal : _glide.goal) > 0;

  @override
  void paint(PaintingContext context, Offset offset) {
    final alpha = (_share * 255).round();
    if (alpha == 0) return;
    if (alpha == 255) return super.paint(context, offset);
    context.pushOpacity(offset, alpha, super.paint);
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      _there && super.hitTest(result, position: position);

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (_spoken) super.visitChildrenForSemantics(visitor);
  }
}

/// The width of the words in a typing box [box] wide: all of it, with even
/// margins. The message they become is narrower and breaks its lines anew on
/// its way.
double cloudyWordsWidth(double box) =>
    math.max(0, box - 2 * (CloudySpace.inset + 1));
