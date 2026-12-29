// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// How a block shows that it goes on past its side, a table, code and a log
// alike: a side with more behind it is cut off square, words and all, as a row
// is where it is cut from its neighbour, and nothing is laid over the words. A
// side that ends there is round. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:ui' show BoxHeightStyle;

import 'package:cloudy_xui/src/foundations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The space a step gives its details before offering the whole in a sheet.
class CloudyPreview extends InheritedWidget {
  /// Shows the end of a failure and the start of anything else.
  const CloudyPreview({required this.fromEnd, required super.child, super.key});

  /// Whether to show the last rows.
  final bool fromEnd;

  // About eight rows under a heading.
  static const double _room = 208;

  /// A little more fits without a button.
  static const double limit = _room + 44;

  /// A fallback for an app's own box, without any extra space at its edge.
  static Widget details({required bool fromEnd, required Widget child}) =>
      CloudyPreview(
        fromEnd: fromEnd,
        child: _Lines(fromEnd: fromEnd, inset: 0, child: child),
      );

  /// Null outside a preview.
  static CloudyPreview? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CloudyPreview>();

  @override
  bool updateShouldNotify(CloudyPreview oldWidget) =>
      fromEnd != oldWidget.fromEnd;

  /// Keeps the block's own ground and padding outside the window.
  Widget lines(Widget child, {double inset = CloudySpace.inset}) =>
      _Lines(fromEnd: fromEnd, inset: inset, child: child);

  /// Builds from the end that will be in sight. One more group covers a
  /// short last group, or the hidden half of a pair of folding rows.
  List<Widget> groups(List<Widget> children, double height) {
    if (height <= 0) return children;
    final count = (limit / height).ceil() + 1;
    if (count >= children.length) return children;
    return fromEnd
        ? children.sublist(children.length - count)
        : children.sublist(0, count);
  }

  /// A block can end itself inside an app's own details.
  static bool shortened(RenderObject box) {
    if (box is _RenderLines && box.shortened) return true;
    var found = false;
    box.visitChildren((child) => found = found || shortened(child));
    return found;
  }

  /// The nearest edge crossed by no row, including rows in another column.
  static double between(RenderBox box, double y, {required bool up}) {
    var edge = y;
    void look(RenderObject at, double top) {
      if (at is RenderParagraph && at.hasSize) {
        if (edge <= top || edge >= top + at.textSize.height) return;
        // A position below a paragraph at x = 0 can be the start of its
        // last row. Select through the last character instead.
        final text = at.text.toPlainText(includeSemanticsLabels: false);
        for (final line in at.getBoxesForSelection(
          TextSelection(baseOffset: 0, extentOffset: text.length),
          boxHeightStyle: BoxHeightStyle.max,
        )) {
          // The line height rounds to whole pixels but the selection can
          // overlap the previous line by a fraction of a pixel.
          final start = top + line.top.round();
          final end = top + line.bottom.round();
          if (start < edge && end > edge) edge = up ? start : end;
        }
      }
      at.visitChildren((child) {
        final data = child.parentData;
        look(child, data is BoxParentData ? top + data.offset.dy : top);
      });
    }

    // A staggered neighbour can cross the new edge. Each move passes at
    // least one row, in the same direction.
    double before;
    do {
      before = edge;
      look(box, 0);
    } while (edge != before);
    return edge;
  }
}

class _Lines extends SingleChildRenderObjectWidget {
  const _Lines({
    required this.fromEnd,
    required this.inset,
    required super.child,
  });

  final bool fromEnd;
  final double inset;

  @override
  _RenderLines createRenderObject(BuildContext context) => _RenderLines(this);

  @override
  void updateRenderObject(BuildContext context, _RenderLines renderObject) =>
      renderObject.take(this);
}

class _RenderLines extends RenderShiftedBox {
  _RenderLines(this._lines) : super(null);

  _Lines _lines;
  bool shortened = false;

  void take(_Lines lines) {
    if (_lines.fromEnd != lines.fromEnd || _lines.inset != lines.inset) {
      markNeedsLayout();
    }
    _lines = lines;
  }

  @override
  void performLayout() {
    final all = child!..layout(constraints, parentUsesSize: true);
    final data = all.parentData! as BoxParentData;
    final height = all.size.height;
    const room = CloudyPreview._room;
    shortened = height > CloudyPreview.limit;
    if (!shortened) {
      data.offset = Offset.zero;
      size = all.size;
      return;
    }
    final _Lines(:inset, :fromEnd) = _lines;
    final edge = CloudyPreview.between(
      all,
      fromEnd ? height - room : room,
      up: !fromEnd,
    ).clamp(0.0, height);
    final shown = fromEnd ? height - edge : edge;
    size = constraints.constrain(Size(all.size.width, shown + inset));
    data.offset = Offset(0, fromEnd ? inset - edge : 0);
  }

  Rect get _window => Rect.fromLTWH(
    0,
    _lines.fromEnd ? _lines.inset : 0,
    size.width,
    size.height - _lines.inset,
  );

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!shortened) return super.paint(context, offset);
    if (_lines.inset == 0) {
      context.pushClipRRect(
        needsCompositing,
        offset,
        _window,
        CloudyRadii.allNested.toRRect(_window),
        super.paint,
      );
    } else {
      context.pushClipRect(needsCompositing, offset, _window, super.paint);
    }
  }

  @override
  Rect? describeApproximatePaintClip(RenderObject child) =>
      shortened ? _window : null;

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      (!shortened || _window.contains(position)) &&
      super.hitTestChildren(result, position: position);
}

/// How much of a block is out of sight behind each of its sides.
typedef CloudyCut = ({double left, double top, double right, double bottom});

/// Nothing is.
const CloudyCut cloudyUncut = (left: 0, top: 0, right: 0, bottom: 0);

/// The outline of a block of [size] with round [corners], of which [cut] is out
/// of sight. The corners come back with the last bit of the way.
RRect cloudyCutOutline(BorderRadius corners, Size size, CloudyCut cut) {
  // How far a cut goes before the corners have all come back, in px.
  const double reach = 24;
  Radius round(Radius corner, double more) =>
      corner * (1 - (more / reach).clamp(0.0, 1.0));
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
