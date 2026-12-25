// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// What stays of a bar when its parts change glides to its new place. The
// layout is the final one from the first frame; only the paint catches up.
// Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Where something stands while what is beside it comes or goes. It glides;
/// under reduced motion it stands in its new place once what went has faded
/// and before what comes shows, so the two never lie over each other there
/// either.
class _Place {
  _Place(TickerProvider vsync) : _run = CloudyGlide(vsync: vsync);

  final CloudyGlide _run;
  bool _steps = false;
  double _from = 0;
  double _to = 0;

  double get value => !_steps
      ? _run.value
      : _run.value < 0.5
      ? _from
      : _to;

  double get goal => _steps ? _to : _run.goal;

  void hold(double at) {
    _steps = false;
    _run.hold(at);
  }

  /// Goes [to] a place from where it stands, or from [by] beside that.
  void go(BuildContext context, double to, {double by = 0}) {
    final from = value + by;
    if (cloudyMaybeReduceMotion(context)) {
      _from = from;
      _to = to;
      _steps = true;
      _run
        ..hold(0)
        ..go(context, 1, moves: false);
      return;
    }
    final speed = _steps ? 0.0 : _run.speed;
    _steps = false;
    _run
      ..hold(from)
      ..go(context, to, speed: speed);
  }

  void addListener(VoidCallback listener) => _run.addListener(listener);
  void removeListener(VoidCallback listener) => _run.removeListener(listener);
  void dispose() => _run.dispose();
}

/// A row that keeps its parts at its end, each found by its key.
class CloudyGlideRow extends StatefulWidget {
  /// Lays out [children], start to end; every one has a key of its own.
  const CloudyGlideRow({required this.children, super.key});

  /// The parts.
  final List<Widget> children;

  @override
  State<CloudyGlideRow> createState() => _CloudyGlideRowState();
}

class _Cell {
  _Cell(this.key, this.child, TickerProvider vsync, {required bool there})
    : shown = CloudyGlide(vsync: vsync, value: there ? 1 : 0),
      place = _Place(vsync);

  final Key key;
  Widget child;
  final CloudyGlide shown;

  /// How far its far edge stands from the row's end.
  final _Place place;
  bool placed = false;
  bool leaving = false;
  final FocusNode focus = FocusNode(
    debugLabel: 'CloudyGlideRow part',
    canRequestFocus: false,
    skipTraversal: true,
  );

  void dispose() {
    shown.dispose();
    place.dispose();
    focus.dispose();
  }
}

class _CloudyGlideRowState extends State<CloudyGlideRow>
    with TickerProviderStateMixin {
  late final List<_Cell> _cells = [
    for (final child in widget.children)
      _Cell(child.key!, child, this, there: true),
  ];

  @override
  void didUpdateWidget(CloudyGlideRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = {for (final cell in _cells) cell.key: cell};
    final next = <_Cell>[];
    for (final child in widget.children) {
      final cell = old.remove(child.key);
      if (cell == null) {
        final come = _Cell(child.key!, child, this, there: false);
        next.add(come);
        come.shown.go(context, 1, moves: false);
      } else {
        cell.child = child;
        next.add(cell);
        if (cell.leaving) {
          cell.leaving = false;
          cell.shown.go(context, 1, moves: false);
        }
      }
    }
    var lostFocusAt = -1;
    for (final cell in old.values) {
      // It keeps its place among the ones that stay.
      final at = _cells.indexOf(cell);
      final before = _cells
          .take(at)
          .toList()
          .reversed
          .firstWhere(next.contains, orElse: () => cell);
      final slot = identical(before, cell) ? 0 : next.indexOf(before) + 1;
      next.insert(slot, cell);
      if (cell.leaving) continue;
      if (cell.focus.hasFocus) lostFocusAt = slot;
      cell.leaving = true;
      cell.shown
        ..go(context, 0, moves: false)
        ..addListener(() => _gone(cell));
    }
    _cells
      ..clear()
      ..addAll(next);
    if (lostFocusAt >= 0) _handFocusOn(lostFocusAt);
  }

  void _gone(_Cell cell) {
    if (!cell.leaving || cell.shown.moving || cell.shown.value > 0.001) return;
    if (!mounted || !_cells.contains(cell)) return;
    setState(() => _cells.remove(cell));
    WidgetsBinding.instance.addPostFrameCallback((_) => cell.dispose());
  }

  // The keyboard goes on from what took the place of the part it was on.
  void _handFocusOn(int at) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final after = _cells.skip(at).where((cell) => !cell.leaving);
      final before = _cells.take(at).where((cell) => !cell.leaving);
      final heir = after.firstOrNull ?? before.lastOrNull;
      heir?.focus.descendants
          .where((node) => node.canRequestFocus)
          .firstOrNull
          ?.requestFocus();
    });
  }

  @override
  void dispose() {
    for (final cell in _cells) {
      cell.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _GlideRow(
    cells: [..._cells],
    context: context,
    textDirection: Directionality.of(context),
    children: [
      for (final cell in _cells)
        IgnorePointer(
          key: cell.key,
          ignoring: cell.leaving,
          child: ExcludeSemantics(
            excluding: cell.leaving,
            child: ExcludeFocus(
              excluding: cell.leaving,
              child: Focus.withExternalFocusNode(
                focusNode: cell.focus,
                child: FadeTransition(
                  opacity: _Strength(cell.shown),
                  child: cell.child,
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

/// A part's glide as its strength.
class _Strength extends Animation<double> {
  _Strength(this.glide);

  final CloudyGlide glide;

  @override
  double get value => cloudyApart(glide.value);

  @override
  AnimationStatus get status =>
      glide.moving ? AnimationStatus.forward : AnimationStatus.completed;

  @override
  void addListener(VoidCallback listener) => glide.addListener(listener);

  @override
  void removeListener(VoidCallback listener) => glide.removeListener(listener);

  @override
  void addStatusListener(AnimationStatusListener listener) {}

  @override
  void removeStatusListener(AnimationStatusListener listener) {}
}

class _RowData extends ContainerBoxParentData<RenderBox> {
  _Cell? cell;
}

class _GlideRow extends MultiChildRenderObjectWidget {
  const _GlideRow({
    required this.cells,
    required this.context,
    required this.textDirection,
    required super.children,
  });

  final List<_Cell> cells;
  final BuildContext context;
  final TextDirection textDirection;

  @override
  _RenderGlideRow createRenderObject(BuildContext context) =>
      _RenderGlideRow(this.context)..take(cells, textDirection);

  @override
  void updateRenderObject(BuildContext context, _RenderGlideRow renderObject) =>
      renderObject.take(cells, textDirection);
}

class _RenderGlideRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _RowData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _RowData> {
  _RenderGlideRow(this._context);

  final BuildContext _context;

  List<_Cell> _cells = const [];
  void take(List<_Cell> value, TextDirection direction) {
    if (attached) _hear(_cells, on: false);
    _cells = value;
    if (attached) _hear(_cells, on: true);
    _textDirection = direction;
    markNeedsLayout();
  }

  TextDirection _textDirection = TextDirection.ltr;

  void _hear(List<_Cell> cells, {required bool on}) {
    for (final cell in cells) {
      on
          ? cell.place.addListener(markNeedsPaint)
          : cell.place.removeListener(markNeedsPaint);
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _hear(_cells, on: true);
  }

  @override
  void detach() {
    _hear(_cells, on: false);
    super.detach();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _RowData) child.parentData = _RowData();
  }

  Iterable<(RenderBox, _Cell)> get _pairs sync* {
    var child = firstChild;
    var i = 0;
    while (child != null) {
      yield (child, _cells[i++]);
      child = childAfter(child);
    }
  }

  double _sum(double Function(RenderBox child) of) {
    var sum = 0.0;
    for (final (child, cell) in _pairs) {
      if (!cell.leaving) sum += of(child);
    }
    return sum;
  }

  double _tallest(double Function(RenderBox child) of) {
    var most = 0.0;
    for (final (child, cell) in _pairs) {
      if (!cell.leaving) most = math.max(most, of(child));
    }
    return most;
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      _sum((child) => child.getMinIntrinsicWidth(height));

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _sum((child) => child.getMaxIntrinsicWidth(height));

  @override
  double computeMinIntrinsicHeight(double width) =>
      _tallest((child) => child.getMinIntrinsicHeight(double.infinity));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _tallest((child) => child.getMaxIntrinsicHeight(double.infinity));

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final inner = BoxConstraints(maxHeight: constraints.maxHeight);
    return constraints.constrain(
      Size(
        _sum((child) => child.getDryLayout(inner).width),
        _tallest((child) => child.getDryLayout(inner).height),
      ),
    );
  }

  @override
  void performLayout() {
    final inner = BoxConstraints(maxHeight: constraints.maxHeight);
    var width = 0.0;
    var height = 0.0;
    for (final (child, cell) in _pairs) {
      child.layout(inner, parentUsesSize: true);
      if (cell.leaving) continue;
      width += child.size.width;
      height = math.max(height, child.size.height);
    }
    size = constraints.constrain(Size(width, height));
    var after = width;
    for (final (child, cell) in _pairs) {
      if (cell.leaving) continue;
      final place = after;
      after -= child.size.width;
      if (!cell.placed) {
        cell.placed = true;
        cell.place.hold(place);
      } else if (cell.place.goal != place) {
        cell.place.go(_context, place);
      }
    }
  }

  Offset _at(RenderBox child, _Cell cell) {
    final far = cell.place.value;
    return Offset(
      _textDirection == TextDirection.ltr
          ? size.width - far
          : far - child.size.width,
      (size.height - child.size.height) / 2,
    );
  }

  _Cell _cellOf(RenderBox child) =>
      _pairs.firstWhere((pair) => identical(pair.$1, child)).$2;

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final at = _at(child, _cellOf(child));
    transform.translateByDouble(at.dx, at.dy, 0, 1);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final (child, cell) in _pairs) {
      context.paintChild(child, offset + _at(child, cell));
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final (child, cell) in _pairs) {
      if (cell.leaving) continue;
      final hit = result.addWithPaintOffset(
        offset: _at(child, cell),
        position: position,
        hitTest: (result, at) => child.hitTest(result, position: at),
      );
      if (hit) return true;
    }
    return false;
  }
}

/// What parts of a bar come and go in: one that comes shows once its place is
/// free, and one that goes is gone by the time its place is taken. Two never
/// lie over each other.
double cloudyApart(double way) => ((way - 0.5) / 0.5).clamp(0.0, 1.0);

/// The box the [CloudySettle]s under it stand in: their places are counted
/// from it, and where it changes its own size they stand at once.
class CloudySettleIn extends SingleChildRenderObjectWidget {
  /// Counts the places in [child].
  const CloudySettleIn({required super.child, super.key});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSettleIn();
}

class _RenderSettleIn extends RenderProxyBox {
  /// How often it was given another size.
  int turn = 0;

  @override
  void performLayout() {
    final had = hasSize ? size : null;
    super.performLayout();
    if (size != had) turn++;
  }
}

/// Glides [child] to where it stands now from where it stood, when what is
/// beside it comes or goes. Its layout is the final one at once.
class CloudySettle extends StatefulWidget {
  /// Glides [child].
  const CloudySettle({
    required this.child,
    super.key,
    this.anchor = AlignmentDirectional.centerStart,
  });

  /// What moves.
  final Widget child;

  /// The spot of it whose place counts: one that stays where it is when the
  /// child changes its own size.
  final AlignmentGeometry anchor;

  @override
  State<CloudySettle> createState() => _CloudySettleState();
}

class _CloudySettleState extends State<CloudySettle>
    with TickerProviderStateMixin {
  // How far it still is from its place.
  late final _Place _x = _Place(this);
  late final _Place _y = _Place(this);

  @override
  void dispose() {
    _x.dispose();
    _y.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _SettleBox(
    x: _x,
    y: _y,
    context: context,
    anchor: widget.anchor.resolve(Directionality.of(context)),
    child: widget.child,
  );
}

class _SettleBox extends SingleChildRenderObjectWidget {
  const _SettleBox({
    required this.x,
    required this.y,
    required this.context,
    required this.anchor,
    required super.child,
  });

  final _Place x;
  final _Place y;
  final BuildContext context;
  final Alignment anchor;

  @override
  _RenderSettle createRenderObject(BuildContext context) =>
      _RenderSettle(x, y, this.context).._anchor = anchor;

  @override
  void updateRenderObject(BuildContext context, _RenderSettle renderObject) =>
      renderObject._anchor = anchor;
}

class _RenderSettle extends RenderProxyBox {
  _RenderSettle(this._x, this._y, this._context);

  final _Place _x;
  final _Place _y;
  final BuildContext _context;

  Alignment _anchor = Alignment.centerLeft;
  Offset? _place;
  int? _turn;
  bool _placing = false;

  void _moved() {
    if (!_placing) markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _x.addListener(_moved);
    _y.addListener(_moved);
  }

  @override
  void detach() {
    _x.removeListener(_moved);
    _y.removeListener(_moved);
    super.detach();
  }

  Offset get _off => Offset(_x.value, _y.value);

  // Its place is known once everything round it is laid out: as it is painted.
  void _settle() {
    var at = parent;
    while (at != null && at is! _RenderSettleIn) {
      at = at.parent;
    }
    if (at is! _RenderSettleIn) return;
    final place = MatrixUtils.transformPoint(
      getTransformTo(at),
      _anchor.alongSize(size),
    );
    final had = _place;
    final sameBox = _turn == at.turn;
    _place = place;
    _turn = at.turn;
    if (had == null || had == place) return;
    _placing = true;
    for (final (way, by) in [
      (_x, had.dx - place.dx),
      (_y, had.dy - place.dy),
    ]) {
      if (!sameBox) {
        way.hold(0);
      } else if (by != 0) {
        way.go(_context, 0, by: by);
      }
    }
    _placing = false;
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.translateByDouble(_off.dx, _off.dy, 0, 1);

  @override
  void paint(PaintingContext context, Offset offset) {
    _settle();
    super.paint(context, offset + _off);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintOffset(
        offset: _off,
        position: position,
        hitTest: (result, at) => super.hitTestChildren(result, position: at),
      );
}

/// A ground of [color] round [child] that glides to its new size, held where
/// [alignment] says; what does not fit it yet is not seen.
class CloudyRoomGround extends StatefulWidget {
  /// Lays the ground under [child].
  const CloudyRoomGround({
    required this.color,
    required this.radius,
    required this.child,
    super.key,
    this.alignment = Alignment.center,
  });

  /// The ground's colour.
  final Color color;

  /// Its corners.
  final BorderRadius radius;

  /// The spot of the box that stands still.
  final Alignment alignment;

  /// What lies on it.
  final Widget child;

  @override
  State<CloudyRoomGround> createState() => _CloudyRoomGroundState();
}

class _CloudyRoomGroundState extends State<CloudyRoomGround>
    with TickerProviderStateMixin {
  // How much larger it still is than its box.
  late final _Place _wide = _Place(this);
  late final _Place _high = _Place(this);

  @override
  void dispose() {
    _wide.dispose();
    _high.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _RoomGroundBox(
    wide: _wide,
    high: _high,
    context: context,
    color: widget.color,
    radius: widget.radius,
    alignment: widget.alignment,
    child: widget.child,
  );
}

class _RoomGroundBox extends SingleChildRenderObjectWidget {
  const _RoomGroundBox({
    required this.wide,
    required this.high,
    required this.context,
    required this.color,
    required this.radius,
    required this.alignment,
    required super.child,
  });

  final _Place wide;
  final _Place high;
  final BuildContext context;
  final Color color;
  final BorderRadius radius;
  final Alignment alignment;

  @override
  _RenderRoomGround createRenderObject(BuildContext context) =>
      _RenderRoomGround(wide, high, this.context)..take(this);

  @override
  void updateRenderObject(BuildContext context, _RenderRoomGround object) =>
      object.take(this);
}

class _RenderRoomGround extends RenderProxyBox {
  _RenderRoomGround(this._wide, this._high, this._context);

  final _Place _wide;
  final _Place _high;
  final BuildContext _context;
  Color _color = const Color(0x00000000);
  BorderRadius _radius = BorderRadius.zero;
  Alignment _alignment = Alignment.center;

  void take(_RoomGroundBox box) {
    _color = box.color;
    _radius = box.radius;
    _alignment = box.alignment;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _wide.addListener(markNeedsPaint);
    _high.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _wide.removeListener(markNeedsPaint);
    _high.removeListener(markNeedsPaint);
    super.detach();
  }

  Size? _had;

  @override
  void performLayout() {
    super.performLayout();
    final had = _had;
    _had = size;
    if (had == null || had == size) return;
    for (final (way, by) in [
      (_wide, had.width - size.width),
      (_high, had.height - size.height),
    ]) {
      if (by != 0) way.go(_context, 0, by: by);
    }
  }

  final LayerHandle<ClipRRectLayer> _clip = LayerHandle<ClipRRectLayer>();

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final now = Size(
      math.max(0, size.width + _wide.value),
      math.max(0, size.height + _high.value),
    );
    final room = _radius.toRRect(
      _alignment.alongOffset(size - now as Offset) & now,
    );
    context.canvas.drawRRect(room.shift(offset), Paint()..color = _color);
    if (now == size) {
      _clip.layer = null;
      super.paint(context, offset);
      return;
    }
    _clip.layer = context.pushClipRRect(
      needsCompositing,
      offset,
      room.outerRect,
      room,
      super.paint,
      oldLayer: _clip.layer,
    );
  }
}
