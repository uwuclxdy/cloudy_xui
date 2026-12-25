// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// How a block shows that it goes on past its side, a table, code and a log
// alike: a side with more behind it is cut off square, words and all, as a row
// is where it is cut from its neighbour, and nothing is laid over the words. A
// side that ends there is round. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/foundations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// How much of a block is out of sight behind each of its sides.
typedef CloudyCut = ({double left, double top, double right, double bottom});

/// Nothing is.
const CloudyCut cloudyUncut = (left: 0, top: 0, right: 0, bottom: 0);

/// The outline of a block of [size] with round [corners], of which [cut] is out
/// of sight. The corners come back with the last bit of the way.
RRect cloudyCutOutline(BorderRadius corners, Size size, CloudyCut cut) {
  Radius round(Radius corner, double more) =>
      corner * (1 - (more / CloudySpace.s6).clamp(0.0, 1.0));
  final (:left, :top, :right, :bottom) = cut;
  // One of the two that meet in a corner is 0: a block goes on along one axis.
  return RRect.fromRectAndCorners(
    Offset.zero & size,
    topLeft: round(corners.topLeft, left + top),
    topRight: round(corners.topRight, right + top),
    bottomLeft: round(corners.bottomLeft, left + bottom),
    bottomRight: round(corners.bottomRight, right + bottom),
  );
}

/// The ground of a block of [colour] in which something scrolls along [axis].
/// It ends where the block does and cuts [child].
class CloudyCutGround extends StatefulWidget {
  /// Lays [child] on [colour].
  const CloudyCutGround({
    required this.axis,
    required this.colour,
    required this.corners,
    required this.startStays,
    required this.child,
    super.key,
  });

  /// The axis it goes on along.
  final Axis axis;

  /// The ground's colour.
  final Color colour;

  /// The corners where nothing is out of sight.
  final BorderRadius corners;

  /// Whether what stands at the left, or on top, never goes, as the numbers of
  /// lines and a strip, so that nothing is missing there.
  final bool startStays;

  /// What lies on it.
  final Widget child;

  @override
  State<CloudyCutGround> createState() => _CloudyCutGroundState();
}

class _CloudyCutGroundState extends State<CloudyCutGround> {
  final ValueNotifier<CloudyCut> _cut = ValueNotifier(cloudyUncut);

  @override
  void dispose() {
    _cut.dispose();
    super.dispose();
  }

  bool _read(ScrollMetrics metrics) {
    if (metrics.axis != widget.axis) return false;
    final before = widget.startStays ? 0.0 : metrics.extentBefore;
    final after = metrics.extentAfter;
    _cut.value = switch (widget.axis) {
      Axis.horizontal => (left: before, top: 0, right: after, bottom: 0),
      Axis.vertical => (left: 0, top: before, right: 0, bottom: after),
    };
    return false;
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollMetricsNotification>(
        onNotification: (note) => _read(note.metrics),
        child: NotificationListener<ScrollUpdateNotification>(
          onNotification: (note) => _read(note.metrics),
          child: _Ground(
            cut: _cut,
            colour: widget.colour,
            corners: widget.corners,
            child: widget.child,
          ),
        ),
      );
}

class _Ground extends SingleChildRenderObjectWidget {
  const _Ground({
    required this.cut,
    required this.colour,
    required this.corners,
    required super.child,
  });

  final ValueListenable<CloudyCut> cut;
  final Color colour;
  final BorderRadius corners;

  @override
  _RenderGround createRenderObject(BuildContext context) => _RenderGround(this);

  @override
  void updateRenderObject(BuildContext context, _RenderGround renderObject) =>
      renderObject.take(this);
}

class _RenderGround extends RenderProxyBox {
  _RenderGround(this._ground);

  _Ground _ground;

  void take(_Ground ground) {
    if (attached) {
      _ground.cut.removeListener(markNeedsPaint);
      ground.cut.addListener(markNeedsPaint);
    }
    _ground = ground;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _ground.cut.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _ground.cut.removeListener(markNeedsPaint);
    super.detach();
  }

  final LayerHandle<ClipRRectLayer> _clip = LayerHandle<ClipRRectLayer>();

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final outline = cloudyCutOutline(_ground.corners, size, _ground.cut.value);
    context.canvas.drawRRect(
      outline.shift(offset),
      Paint()..color = _ground.colour,
    );
    _clip.layer = context.pushClipRRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      outline,
      super.paint,
      oldLayer: _clip.layer,
    );
  }
}
