// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// What a data table stands in: the widths of its columns, the ground of its
// rows, the box it scrolls in and the seat under it. Internal: data_table.dart
// builds with them.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/cut_side.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/keeper.dart';
import 'package:cloudy_xui/src/oklab.dart';
import 'package:cloudy_xui/src/springs.dart';
import 'package:cloudy_xui/src/table_rows.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:flutter/physics.dart' show SpringSimulation;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// What the parts of one table share while its rows change: the clock their
/// springs run on, and whether what changed may move.
class CloudyTableStage {
  /// A stage whose springs tick on `vsync`.
  CloudyTableStage(TickerProvider vsync) : clock = CloudySpringClock(vsync);

  /// Runs every row, column and height of the table.
  final CloudySpringClock clock;

  /// Whether the table was handed new content in this frame. What a layout
  /// changes then goes to its place; a turned phone, a new text size and a cell
  /// that grows by itself put everything where it belongs at once.
  bool fresh = false;

  /// Whether anything travels; false under reduced motion, where rows still
  /// fade.
  bool travels = true;

  /// The box the rows scroll in.
  RenderCloudyTableViewport? port;

  /// The rows.
  RenderCloudyTableRows? rows;

  /// The box round all of it, which must hear of a new height although it lays
  /// the rest out at a fixed one.
  RenderBox? frame;

  /// How high each body row stood at the last layout, the header left out.
  List<double> heights = const [];

  /// Frees its ticker.
  void dispose() => clock.dispose();
}

/// A column's widths the last time the table laid out its rows.
class CloudyHeldWidths {
  /// Its least width then.
  double min = 0;

  /// The width of its widest line then.
  double max = 0;

  /// What it is wider by than its text asks for, while the table is laid out:
  /// see [RenderCloudyTableRows.cutWordsAt].
  double more = 0;
}

/// A content column: at least as wide as its longest word and, where its text
/// goes on, as [readable], so a long text never stands with a word per line;
/// at most its widest line. It takes the table's spare width in proportion to
/// that widest line. While [hold] is on the rows are out of the table and
/// their widths stand in, so the columns stay where the rows put them.
class CloudyContentColumnWidth extends TableColumnWidth {
  /// Constructs the column width.
  const CloudyContentColumnWidth(
    this.held, {
    required this.hold,
    required this.readable,
  });

  /// Where the widths are kept.
  final CloudyHeldWidths held;

  /// Whether the kept widths stand in.
  final bool hold;

  /// The least width of a column whose text is longer than that.
  final double readable;

  static double _widest(Iterable<RenderBox> cells) => cells.fold(
    0,
    (w, c) => math.max(w, c.getMaxIntrinsicWidth(double.infinity)),
  );

  @override
  double minIntrinsicWidth(Iterable<RenderBox> cells, double containerWidth) {
    final word = cells.fold<double>(
      0,
      (w, c) => math.max(w, c.getMinIntrinsicWidth(double.infinity)),
    );
    final widest = _keepWidest(cells);
    final width = math.max(word, math.min(widest, readable));
    held.min = hold ? math.max(width, held.min) : width;
    return held.min + held.more;
  }

  // Kept with either question: where the table is cut is asked before it is
  // laid out.
  double _keepWidest(Iterable<RenderBox> cells) {
    final width = _widest(cells);
    held.max = hold ? math.max(width, held.max) : width;
    return width;
  }

  @override
  double maxIntrinsicWidth(Iterable<RenderBox> cells, double containerWidth) {
    _keepWidest(cells);
    return held.max + held.more;
  }

  @override
  double? flex(Iterable<RenderBox> cells) {
    final widest = maxIntrinsicWidth(cells, double.infinity);
    return widest > 0 ? widest : null;
  }
}

/// How one row stands: picked, and pressed or under a mouse. It tells whoever
/// paints it while its ground changes, and makes a ticker only then: most rows
/// of a long table never do.
class CloudyRowTone extends ChangeNotifier {
  /// A row that is picked or not.
  CloudyRowTone(this._vsync, {required this._picked});

  final TickerProvider _vsync;
  bool _picked;
  bool _pressed = false;
  bool _hovered = false;
  CloudyGlide? _choice;
  CloudyGlide? _up;

  CloudyGlide get _raised =>
      _up ??= CloudyGlide(vsync: _vsync)..addListener(notifyListeners);

  /// Whether the row is picked.
  bool get picked => _picked;

  /// Picks the row, or lets go of it.
  void pick(BuildContext context, {required bool picked}) {
    if (_picked == picked) return;
    final choice = _choice ??= CloudyGlide(
      vsync: _vsync,
      value: _picked ? 1 : 0,
    )..addListener(notifyListeners);
    _picked = picked;
    choice.go(context, picked ? 1 : 0, moves: false);
  }

  /// A mouse came or went.
  void hover(BuildContext context, {required bool hovered}) {
    _hovered = hovered;
    _raise(context);
  }

  /// A finger came down or left.
  void press(BuildContext context, {required bool pressed}) {
    if (_pressed == pressed) return;
    _pressed = pressed;
    if (!pressed) return _raise(context);
    // Entered a frame in, so the frame the finger lands on shows it.
    final up = _raised;
    final ahead = SpringSimulation(
      CloudyMotion.fingerDown,
      up.value,
      1,
      up.speed,
    );
    up
      ..hold(ahead.x(1 / 60))
      ..go(
        context,
        1,
        speed: ahead.dx(1 / 60),
        spring: CloudyMotion.fingerDown,
        moves: false,
      );
  }

  void _raise(BuildContext context) {
    final to = _pressed || _hovered ? 1.0 : 0.0;
    if ((_up?.goal ?? 0) != to) _raised.go(context, to, moves: false);
  }

  /// The ground now, on a block that is [nested] or not.
  Color ground(CloudyPalette p, {required bool nested}) {
    final plain = CloudyToneFills.of(CloudyTone.plain, p, nested: nested);
    final chosen = CloudyToneFills.of(CloudyTone.chosen, p, nested: nested);
    final chose = (_choice?.value ?? (_picked ? 1 : 0)).clamp(0.0, 1.0);
    return cloudyOklabLerp(
      cloudyOklabLerp(plain.rest, chosen.rest, chose, p.declared),
      cloudyOklabLerp(plain.up, chosen.up, chose, p.declared),
      (_up?.value ?? 0).clamp(0.0, 1.0),
      p.declared,
    );
  }

  @override
  void dispose() {
    _choice?.dispose();
    _up?.dispose();
    super.dispose();
  }
}

/// The ground of one row: the table's own, and on it, while the row is picked,
/// pressed or under a mouse, one that says so, clear of the row's edges.
@immutable
class CloudyRowGround {
  /// A row that shows what its [tone] says.
  const CloudyRowGround({
    required this.palette,
    required this.nested,
    required this.cut,
    this.tone,
  });

  /// The colours.
  final CloudyPalette palette;

  /// Whether the table lies in a block.
  final bool nested;

  /// Whether the cut to another row follows.
  final bool cut;

  /// How the row stands; null for one nobody picks.
  final CloudyRowTone? tone;

  /// What its words lie on now.
  Color get now => tone?.ground(palette, nested: nested) ?? rest;

  /// The table's own ground, under every row.
  Color get rest =>
      CloudyToneFills.of(CloudyTone.plain, palette, nested: nested).rest;

  /// Where [now] lies in a row that stands at [row], as every ground that only
  /// shows under a finger lies in its place.
  RRect tileIn(Rect row) =>
      (nested ? CloudyRadii.allCell : CloudyRadii.allLoose).toRRect(
        row.deflate(CloudySpace.loose),
      );
}

/// The table's scrollport: lays the table out at the wrap's width, or at the
/// table's own least width when that is wider, and scrolls the overflow
/// sideways inside the wrap, from the table's start edge along
/// [axisDirection]. A side with more behind it is cut off square, words and
/// all, and nothing lies over them; a side that ends is round. It reads its
/// own constraints, so it answers intrinsic queries (a `LayoutBuilder` here
/// cannot).
class CloudyTableViewport extends SingleChildRenderObjectWidget {
  /// Constructs the viewport.
  const CloudyTableViewport({
    required this.stage,
    required this.offset,
    required this.axisDirection,
    required this.corners,
    required Widget super.child,
    super.key,
  });

  /// The corners of a table whose sides are all in sight.
  final BorderRadius corners;

  /// What it shares with the rows.
  final CloudyTableStage stage;

  /// The scroll.
  final ViewportOffset offset;

  /// [AxisDirection.right] scrolls from the left edge, [AxisDirection.left]
  /// from the right.
  final AxisDirection axisDirection;

  @override
  SingleChildRenderObjectElement createElement() => _TableViewportElement(this);

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderCloudyTableViewport(stage, offset, axisDirection, corners);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudyTableViewport renderObject,
  ) {
    renderObject
      ..offset = offset
      ..axisDirection = axisDirection
      ..corners = corners;
  }
}

/// Counts as a viewport in a scroll notification's depth, as Flutter's own
/// viewports do, so whoever listens round the table can tell a scroller inside
/// a cell from the table itself.
class _TableViewportElement extends SingleChildRenderObjectElement
    with NotifiableElementMixin, ViewportElementMixin {
  _TableViewportElement(CloudyTableViewport super.widget);
}

/// The scrollport's box.
class RenderCloudyTableViewport extends RenderBox
    with RenderObjectWithChildMixin<RenderBox>
    implements RenderAbstractViewport {
  /// Constructs the render viewport.
  RenderCloudyTableViewport(
    this._stage,
    this._offset,
    this._axisDirection,
    this._corners,
  ) {
    _stage.port = this;
  }

  final CloudyTableStage _stage;

  BorderRadius _corners;

  /// The corners where nothing is out of sight.
  BorderRadius get corners => _corners;

  set corners(BorderRadius value) {
    if (value == _corners) return;
    _corners = value;
    markNeedsPaint();
  }

  ViewportOffset _offset;
  AxisDirection _axisDirection;

  /// The horizontal scroll position.
  ViewportOffset get offset => _offset;

  set offset(ViewportOffset value) {
    if (value == _offset) return;
    if (attached) _offset.removeListener(_scrolled);
    _offset = value;
    if (attached) _offset.addListener(_scrolled);
    markNeedsLayout();
  }

  /// The scroll's direction: offset 0 shows the table's left edge going
  /// right, its right edge going left.
  AxisDirection get axisDirection => _axisDirection;

  set axisDirection(AxisDirection value) {
    if (value == _axisDirection) return;
    _axisDirection = value;
    markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _offset.addListener(_scrolled);
  }

  @override
  void detach() {
    _offset.removeListener(_scrolled);
    super.detach();
  }

  void _scrolled() {
    markNeedsPaint();
    markNeedsSemanticsUpdate();
    _rows.markNeedsSemanticsUpdate();
  }

  RenderCloudyTableRows get _rows => _stage.rows!;

  /// The part of the table in sight: its left edge and its width.
  (double, double) get sight => (-_contentX(_offset.pixels), size.width);

  Offset get _paintOffset => Offset(_contentX(_offset.pixels), 0);

  /// The table's left edge in the viewport at scroll offset [scroll].
  double _contentX(double scroll) => axisDirectionIsReversed(_axisDirection)
      ? size.width - child!.size.width + scroll
      : -scroll;

  @override
  double computeMinIntrinsicWidth(double height) =>
      child?.getMinIntrinsicWidth(height) ?? 0;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      child?.getMaxIntrinsicWidth(height) ?? 0;

  @override
  double computeMinIntrinsicHeight(double width) =>
      child?.getMinIntrinsicHeight(width) ?? 0;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      child?.getMaxIntrinsicHeight(width) ?? 0;

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    final room = constraints.maxWidth;
    final floor = child.getMinIntrinsicWidth(double.infinity);
    final width = switch (room) {
      double.infinity => child.getMaxIntrinsicWidth(double.infinity),
      _ when floor <= room => room,
      _ => floor + _rows.cutWordsAt(room),
    };
    // No height bound: a parent too short clips at the wrap.
    child.layout(BoxConstraints.tightFor(width: width), parentUsesSize: true);
    _rows.uncut();
    size = constraints.constrain(child.size);
    _offset
      ..applyViewportDimension(size.width)
      ..applyContentDimensions(0, math.max(0, child.size.width - size.width));
  }

  bool get _overflows => child != null && child!.size.width > size.width;

  final LayerHandle<ClipRRectLayer> _clip = LayerHandle<ClipRRectLayer>();

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }

  RRect get _outline {
    final hidden = math.max(0, child!.size.width - size.width).toDouble();
    final past = _offset.pixels.clamp(0.0, hidden);
    // The column that names the rows never goes, so nothing is missing there.
    final start = _rows.heldWidth > 0 ? 0.0 : past;
    return cloudyCutOutline(
      _corners,
      size,
      axisDirectionIsReversed(_axisDirection)
          ? (left: hidden - past, top: 0, right: start, bottom: 0)
          : (left: start, top: 0, right: hidden - past, bottom: 0),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    _clip.layer = context.pushClipRRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      _outline,
      (context, offset) => context.paintChild(child, offset + _paintOffset),
      oldLayer: _clip.layer,
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    transform.translateByDouble(_paintOffset.dx, 0, 0, 1);
  }

  @override
  Rect? describeApproximatePaintClip(RenderObject child) =>
      _overflows ? Offset.zero & size : null;

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final child = this.child;
    if (child == null) return false;
    return result.addWithPaintOffset(
      offset: _paintOffset,
      position: position,
      hitTest: (result, transformed) =>
          child.hitTest(result, position: transformed),
    );
  }

  @override
  RevealedOffset getOffsetToReveal(
    RenderObject target,
    double alignment, {
    Rect? rect,
    Axis? axis,
  }) {
    rect ??= target.paintBounds;
    final child = this.child;
    if (target is! RenderBox || child == null) {
      return RevealedOffset(offset: _offset.pixels, rect: rect);
    }
    final bounds = MatrixUtils.transformRect(
      target.getTransformTo(child),
      rect,
    );
    // The leading edge alignment 0 meets is the scroll's start edge, past the
    // column that stays there.
    final leading = axisDirectionIsReversed(_axisDirection)
        ? child.size.width - bounds.right
        : bounds.left;
    final covered = _rows.isHeld(target) ? 0.0 : _rows.heldWidth;
    final scroll =
        leading -
        covered * (1 - alignment) -
        (size.width - bounds.width) * alignment;
    return RevealedOffset(
      offset: scroll,
      rect: bounds.shift(Offset(_contentX(scroll), 0)),
    );
  }
}

/// The wrap with the seat under its table: the failure or the empty state at
/// the wrap's width, inside the wrap's rounded box, taking no scroll. It keeps
/// its round corners whatever the table does: nothing lies behind its sides.
/// The wrap lays out at the table's height, then at the table's plus the
/// seat's, so it spans both; and on the way from one height to another at the
/// height of that frame, in which only the frame round the table is laid out.
/// It reads its own constraints, so it answers intrinsic queries.
class CloudyTableSeat extends MultiChildRenderObjectWidget {
  /// Constructs the wrap and its seat.
  CloudyTableSeat({
    required this.stage,
    required this.keeper,
    required Widget wrap,
    required Widget seat,
    required this.borderRadius,
    super.key,
  }) : super(children: [wrap, seat]);

  /// What it shares with the rows.
  final CloudyTableStage stage;

  /// Keeps the list round the table where the finger holds it.
  final CloudyKeeper keeper;

  /// The wrap's corners, which clip the seat as the wrap clips the table.
  final BorderRadius borderRadius;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderTableSeat(stage, keeper, borderRadius);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderTableSeat).borderRadius = borderRadius;
  }
}

class _TableSeatParentData extends ContainerBoxParentData<RenderBox>;

class _RenderTableSeat extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _TableSeatParentData>
    implements CloudyRests {
  _RenderTableSeat(this._stage, this._keeper, this._borderRadius) {
    _stage.frame = this;
  }

  @override
  double restsAt(double Function(RenderBox child) of) => _height!.goal;

  final CloudyTableStage _stage;
  final CloudyKeeper _keeper;

  /// The height on its way; null before the first layout.
  CloudySpring? _height;
  double? _width;

  BorderRadius _borderRadius;

  BorderRadius get borderRadius => _borderRadius;
  set borderRadius(BorderRadius value) {
    if (value == _borderRadius) return;
    _borderRadius = value;
    markNeedsPaint();
  }

  RenderBox get _wrap => firstChild!;

  RenderBox get _seat => lastChild!;

  Offset _offsetOf(RenderBox child) =>
      (child.parentData! as _TableSeatParentData).offset;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _TableSeatParentData) {
      child.parentData = _TableSeatParentData();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _stage.clock.addListener(_moved);
  }

  @override
  void detach() {
    _stage.clock.removeListener(_moved);
    super.detach();
  }

  void _moved() {
    markNeedsPaint();
    final height = _height;
    if (height == null || !hasSize) return;
    final by = constraints.constrainHeight(height.value) - size.height;
    if (by == 0) return;
    markNeedsLayout();
    _keeper.grow(this, by);
  }

  @override
  double computeMinIntrinsicWidth(double height) => math.max(
    _wrap.getMinIntrinsicWidth(height),
    _seat.getMinIntrinsicWidth(height),
  );

  @override
  double computeMaxIntrinsicWidth(double height) => math.max(
    _wrap.getMaxIntrinsicWidth(height),
    _seat.getMaxIntrinsicWidth(height),
  );

  @override
  double computeMinIntrinsicHeight(double width) =>
      _wrap.getMinIntrinsicHeight(width) + _seat.getMinIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _wrap.getMaxIntrinsicHeight(width) + _seat.getMaxIntrinsicHeight(width);

  @override
  void performLayout() {
    if (constraints.maxWidth != _width) {
      _width = constraints.maxWidth;
      _stage.fresh = false;
    }
    final wrap = _wrap;
    final seat = _seat;
    // No height bound on the seat either: a parent too short clips it at the
    // wrap's corners, and a seat's `Column` under a bound would report the
    // overflow.
    wrap.layout(
      constraints.copyWith(minHeight: 0, maxHeight: double.infinity),
      parentUsesSize: true,
    );
    final tableHeight = wrap.size.height;
    seat.layout(
      BoxConstraints.tightFor(width: wrap.size.width),
      parentUsesSize: true,
    );
    // One that has left fades where it stood.
    if (seat.size.height > 0) {
      (seat.parentData! as _TableSeatParentData).offset = Offset(
        0,
        tableHeight,
      );
    }
    final to = tableHeight + seat.size.height;
    final height = _height ??= CloudySpring(
      _stage.clock,
      to,
      tolerance: CloudySpring.pixels,
    );
    if (_stage.fresh && _stage.travels) {
      height.go(to);
    } else if (height.goal != to) {
      height.hold(to);
    }
    size = constraints.constrain(Size(wrap.size.width, height.value));
    wrap.layout(BoxConstraints.tight(size), parentUsesSize: true);
  }

  Path _clipPath() =>
      Path()..addRRect(_borderRadius.toRRect(Offset.zero & size));

  final LayerHandle<ClipPathLayer> _clip = LayerHandle<ClipPathLayer>();

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    context.paintChild(_wrap, offset + _offsetOf(_wrap));
    final seat = _seat;
    if (seat.size.height == 0 && !_stage.clock.running) {
      _clip.layer = null;
      return;
    }
    _clip.layer = context.pushClipPath(
      needsCompositing,
      offset,
      Offset.zero & size,
      _clipPath(),
      (context, offset) => context.paintChild(seat, offset + _offsetOf(seat)),
      oldLayer: _clip.layer,
    );
  }

  @override
  Rect? describeApproximatePaintClip(RenderObject child) =>
      identical(child, _seat) ? Offset.zero & size : null;

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final seat = _seat;
    final onSeat =
        _clipPath().contains(position) &&
        result.addWithPaintOffset(
          offset: _offsetOf(seat),
          position: position,
          hitTest: (result, transformed) =>
              seat.hitTest(result, position: transformed),
        );
    // The wrap is hit under a seat hit too, so a drag starting on the seat
    // still scrolls the table, while the seat's own controls, hit first, keep
    // their taps and cursor. The table never reaches under the seat.
    final wrap = _wrap;
    final onWrap = result.addWithPaintOffset(
      offset: _offsetOf(wrap),
      position: position,
      hitTest: (result, transformed) =>
          wrap.hitTest(result, position: transformed),
    );
    return onSeat || onWrap;
  }
}
