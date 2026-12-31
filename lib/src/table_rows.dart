// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The rows of a data table and where each stands. A row that changes its place
// goes there, one that is new comes up in its place, one that is gone fades
// where it stood, and the first column stays in sight while the rest scrolls
// sideways. All of it is painted: the table is laid out once, at its end.
// Internal: data_table.dart builds with it.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;
import 'dart:ui' show ClipOp;

import 'package:cloudy_xui/src/springs.dart';
import 'package:cloudy_xui/src/table_frame.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// One cell, the outermost box of it. A [leaving] one takes no room, no touch
/// and no word of a reader: it only paints, at the size it had, until its row
/// is out of sight.
class CloudyTableCell extends SingleChildRenderObjectWidget {
  /// Constructs a cell.
  const CloudyTableCell({
    required super.child,
    super.key,
    this.leaving = false,
  });

  /// Whether its row is gone from the table's rows.
  final bool leaving;

  @override
  RenderCloudyTableCell createRenderObject(BuildContext context) =>
      RenderCloudyTableCell(leaving: leaving);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudyTableCell renderObject,
  ) => renderObject.leaving = leaving;
}

class _CellTag extends SemanticsTag {
  _CellTag(this.cell) : super('cloudyTableCell');

  final RenderCloudyTableCell cell;
}

/// The box of a [CloudyTableCell].
class RenderCloudyTableCell extends RenderProxyBox {
  /// Constructs the box.
  RenderCloudyTableCell({required this._leaving});

  late final _CellTag _tag = _CellTag(this);
  BoxConstraints? _kept;

  /// The height it had before it left.
  double get kept => _kept?.maxHeight ?? 0;

  /// The size it was laid out with, which the table may ask for before it is
  /// done itself.
  Size room = Size.zero;

  bool _leaving;

  /// See [CloudyTableCell.leaving].
  bool get leaving => _leaving;
  set leaving(bool value) {
    if (value == _leaving) return;
    _leaving = value;
    markNeedsLayout();
    markNeedsSemanticsUpdate();
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      _leaving ? 0 : super.computeMinIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _leaving ? 0 : super.computeMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) =>
      _leaving ? 0 : super.computeMinIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _leaving ? 0 : super.computeMaxIntrinsicHeight(width);

  @override
  Size computeDryLayout(BoxConstraints constraints) => _leaving
      ? constraints.constrain(Size(constraints.minWidth, 0))
      : super.computeDryLayout(constraints);

  @override
  void performLayout() {
    if (_leaving) {
      child?.layout(_kept ?? constraints);
      size = constraints.constrain(Size(constraints.minWidth, 0));
    } else {
      _kept = constraints;
      super.performLayout();
    }
    room = size;
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config.addTagForChildren(_tag);
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (!_leaving) super.visitChildrenForSemantics(visitor);
  }
}

/// One row and the ground it lies on.
class CloudyTableLine extends TableRow {
  /// Constructs a row of [CloudyTableCell]s.
  const CloudyTableLine({
    required this.ground,
    required super.children,
    super.key,
  });

  /// What it lies on.
  final CloudyRowGround ground;
}

/// The table: [CloudyTableLine]s, the first of them the header.
class CloudyTableRows extends Table {
  /// Constructs the rows. [columnIds] and [delays] hold one entry per column
  /// and per row.
  CloudyTableRows({
    required this.stage,
    required this.columnIds,
    required this.fromEnd,
    required this.widths,
    required this.delays,
    required this.name,
    required this.holds,
    required this.above,
    required List<CloudyTableLine> super.children,
    required super.columnWidths,
    super.key,
  }) : grounds = [for (final line in children) line.ground],
       super(
         defaultVerticalAlignment: TableCellVerticalAlignment.intrinsicHeight,
       );

  /// What each row lies on.
  final List<CloudyRowGround> grounds;

  /// What the rows share with the box they scroll in.
  final CloudyTableStage stage;

  /// What each column is, so that it is known again when another comes before
  /// it.
  final List<int> columnIds;

  /// Whether a column's content keeps to its right edge.
  final List<bool> fromEnd;

  /// How wide each column's content is; null for one without words.
  final List<CloudyHeldWidths?> widths;

  /// How long a row that is new waits before it comes, in seconds.
  final List<double> delays;

  /// The column that names a row.
  final int name;

  /// Whether that column stays in sight.
  final bool holds;

  /// What scrolls the page up and down; the header stays in sight in it for as
  /// long as rows are.
  final ScrollPosition? above;

  @override
  RenderCloudyTableRows createRenderObject(BuildContext context) =>
      RenderCloudyTableRows(
        stage: stage,
        columns: columnIds.length,
        rows: children.length,
        columnWidths: columnWidths,
        textDirection: Directionality.of(context),
      )..take(this);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderCloudyTableRows renderObject,
  ) {
    super.updateRenderObject(context, renderObject);
    renderObject.take(this);
  }
}

/// Where one row stands.
class _Place {
  _Place(CloudySpringClock clock, double top, double height, {double shown = 1})
    : top = CloudySpring(clock, top, tolerance: CloudySpring.pixels),
      height = CloudySpring(clock, height, tolerance: CloudySpring.pixels),
      shown = CloudySpring(clock, shown);

  /// Its ground's top and height.
  final CloudySpring top;
  final CloudySpring height;

  /// How far its content is shown.
  final CloudySpring shown;

  bool leaving = false;

  /// What it lies over: a row on its way up passes over one on its way down,
  /// both over one that comes, and that over one that leaves.
  int level = 2;

  double get bottom => top.value + height.value;

  /// How far its content stands off its place, so that it stays in the middle
  /// of a ground on its way to another height.
  double get lift => (height.value - height.goal) / 2;
}

/// The box of [CloudyTableRows].
class RenderCloudyTableRows extends RenderTable {
  /// Constructs the box.
  RenderCloudyTableRows({
    required this._stage,
    required super.columns,
    required super.rows,
    required super.columnWidths,
    required super.textDirection,
  }) : super(
         defaultVerticalAlignment: TableCellVerticalAlignment.intrinsicHeight,
       ) {
    _stage.rows = this;
  }

  final CloudyTableStage _stage;

  List<CloudyRowGround> _grounds = const [];
  List<int> _columnIds = const [];
  List<bool> _fromEnd = const [];
  List<double> _delays = const [];
  int _name = 0;
  bool _holds = false;

  /// By the row's name, which stays the row's own wherever it goes.
  Map<RenderCloudyTableCell, _Place> _places = {};
  List<RenderCloudyTableCell> _rows = const [];

  /// By column; the edge its content keeps to, and how far it is shown.
  Map<int, ({CloudySpring edge, CloudySpring shown})> _columns = {};

  /// The body's rows, the lowest first.
  List<int> _order = const [];
  bool _composites = false;

  /// Takes what [widget] says beside its children.
  void take(CloudyTableRows widget) {
    _listen(_grounds, on: false);
    _grounds = widget.grounds;
    _listen(_grounds, on: true);
    _columnIds = widget.columnIds;
    _fromEnd = widget.fromEnd;
    _widths = widget.widths;
    _delays = widget.delays;
    _name = widget.name;
    _holds = widget.holds;
    if (attached) _above?.removeListener(_pageScrolled);
    _above = widget.above;
    if (attached) _above?.addListener(_pageScrolled);
    markNeedsPaint();
  }

  // What of a column's words has to be in sight, and what out of it, for them
  // to be seen as cut; half of a word shorter than that.
  static const double _seen = 6;
  static const double _hidden = 16;

  /// A table whose edge falls between two columns looks as if it ended there.
  /// Lets the columns before [edge] be a little wider, so that the last of
  /// them is cut inside its words; how much wider all of them are together.
  /// Until [uncut].
  double cutWordsAt(double edge) {
    const beside = CloudySpace.inset;
    final rtl = textDirection == TextDirection.rtl;
    var start = 0.0;
    var whole = -1;
    var more = 0.0;
    for (final (c, width) in _widths.indexed) {
      final wide = width?.min ?? CloudyControls.hit;
      final words = math.min(wide, width?.max ?? 0) - 2 * beside;
      final from = _fromEnd[c] && !rtl
          ? start + wide - beside - words
          : start + beside;
      if (words > 0) {
        if (from + math.min(_seen, words / 2) > edge) break;
        whole = c;
        more = edge + math.min(_hidden, words / 2) - from - words;
        if (more <= 0) return 0;
      }
      start += wide;
    }
    if (whole < 0) return 0;
    final each = more / _widths.take(whole + 1).nonNulls.length;
    for (final width in _widths.take(whole + 1).nonNulls) {
      width.more = each;
    }
    return more;
  }

  /// Ends what [cutWordsAt] began, once the table is laid out.
  void uncut() {
    for (final width in _widths.nonNulls) {
      width.more = 0;
    }
  }

  List<CloudyHeldWidths?> _widths = const [];

  void _listen(List<CloudyRowGround> grounds, {required bool on}) {
    if (!attached) return;
    for (final CloudyRowGround(:tone) in grounds) {
      if (on) {
        tone?.addListener(markNeedsPaint);
      } else {
        tone?.removeListener(markNeedsPaint);
      }
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _stage.clock.addListener(_moved);
    _above?.addListener(_pageScrolled);
    _listen(_grounds, on: true);
  }

  @override
  void detach() {
    _listen(_grounds, on: false);
    _stage.clock.removeListener(_moved);
    _above?.removeListener(_pageScrolled);
    super.detach();
  }

  @override
  void markNeedsLayout() {
    super.markNeedsLayout();
    _stage.frame?.markNeedsLayout();
  }

  void _moved() {
    markNeedsPaint();
    _composite();
    if (!_stage.clock.running) markNeedsSemanticsUpdate();
  }

  void _composite() {
    final needs = alwaysNeedsCompositing;
    if (needs == _composites) return;
    _composites = needs;
    markNeedsCompositingBitsUpdate();
  }

  // Only on the way, where a row can be half shown.
  @override
  bool get alwaysNeedsCompositing => _stage.clock.running;

  RenderCloudyTableCell? _cell(int row, int column) =>
      _cells[row * columns + column];

  List<RenderCloudyTableCell?> _cells = const [];

  Offset _laidOut(RenderBox cell) =>
      (cell.parentData! as TableCellParentData).offset;

  @override
  void performLayout() {
    super.performLayout();
    _cells = List.filled(rows * columns, null);
    visitChildren((child) {
      final TableCellParentData(:x, :y) =
          child.parentData! as TableCellParentData;
      _cells[y! * columns + x!] = child as RenderCloudyTableCell;
    });
    final moves = _stage.fresh && _places.isNotEmpty;
    _placeColumns(moves: moves);
    _placeRows(moves: moves);
    _composite();
  }

  void _placeColumns({required bool moves}) {
    final clock = _stage.clock;
    final now = <int, ({CloudySpring edge, CloudySpring shown})>{};
    final rtl = textDirection == TextDirection.rtl;
    for (final (c, id) in _columnIds.indexed) {
      final cell = _cell(0, c);
      if (cell == null) continue;
      final left = _laidOut(cell).dx;
      // What its content keeps to: the right edge in a line read from the
      // right, whatever the column is. The place is kept from the table's
      // start side: read from the right the table is held by its right edge,
      // so its own width changing leaves it where it stood.
      final keepsRight = _fromEnd[c] || rtl;
      final edge = keepsRight ? left + cell.room.width : left;
      final at = rtl ? size.width - edge : edge;
      final old = _columns[id];
      final fresh = old == null && moves;
      final place = now[id] =
          old ??
          (
            edge: CloudySpring(clock, at, tolerance: CloudySpring.pixels),
            shown: CloudySpring(clock, fresh ? 0 : 1),
          );
      // The header never leaves, so a cell of it that does is a column's.
      if (cell.leaving) {
        _send(place.shown, 0, moves: moves);
        continue;
      }
      _send(place.shown, 1, moves: moves);
      _send(place.edge, at, moves: moves && _stage.travels);
    }
    _columns = now;
  }

  void _placeRows({required bool moves}) {
    final clock = _stage.clock;
    final now = <RenderCloudyTableCell, _Place>{};
    final heads = <RenderCloudyTableCell>[];
    for (var r = 0; r < rows; r++) {
      final head = _cell(r, _name)!;
      heads.add(head);
      final top = _laidOut(head).dy;
      final height = head.room.height - _cutUnder(r);
      final old = _places[head];
      final travels = moves && _stage.travels;
      final comes = old == null && moves;
      final place = now[head] =
          (old ?? _Place(clock, top, height, shown: comes ? 0 : 1))
            ..leaving = head.leaving;
      if (head.leaving) {
        // It fades where it stands.
        _send(place.shown, 0, moves: moves);
        place.level = 0;
        continue;
      }
      final going = top - place.top.value;
      _send(place.top, top, moves: travels);
      _send(place.height, height, moves: travels);
      final shown = place.shown;
      if (moves) {
        shown.go(1, after: comes && _stage.travels ? _delays[r] : 0);
      } else {
        _send(shown, 1, moves: false);
      }
      place.level = switch (going) {
        _ when shown.value < 1 => 1,
        > 0.5 => 2,
        < -0.5 => 4,
        _ => 3,
      };
    }
    for (final MapEntry(:key, :value) in _places.entries) {
      if (now.containsKey(key)) continue;
      value.top.hold(value.top.goal);
      value.height.hold(value.height.goal);
      value.shown.hold(0);
    }
    _places = now;
    _rows = heads;
    _stage.heights = [for (final head in heads.skip(1)) head.room.height];
    _order = [for (var r = 1; r < rows; r++) r]
      ..sort((a, b) {
        final level = _places[heads[a]]!.level - _places[heads[b]]!.level;
        return level == 0 ? a - b : level;
      });
  }

  void _send(CloudySpring spring, double to, {required bool moves}) {
    if (moves) {
      spring.go(to);
    } else if (spring.goal != to) {
      spring.hold(to);
    }
  }

  double _cutUnder(int row) => _grounds[row].cut ? CloudySpace.cut : 0;

  // Where the column that stays in sight stands now; null while it lies where
  // it was laid out. It stays only where it leaves half of the place to the
  // others.
  double? get _heldLeft {
    final port = _stage.port;
    if (!_holds || port == null || rows == 0) return null;
    final cell = _cell(0, _name)!;
    final (left, width) = port.sight;
    if (size.width <= width || cell.room.width > width / 2) return null;
    final at = _laidOut(cell).dx;
    return switch (textDirection) {
      TextDirection.ltr => left > at ? left : null,
      TextDirection.rtl =>
        left + width - cell.room.width < at
            ? left + width - cell.room.width
            : null,
    };
  }

  /// How much of the place the column that stays covers.
  double get heldWidth {
    final port = _stage.port;
    if (!_holds || port == null || rows == 0) return 0;
    final width = _cell(0, _name)!.room.width;
    final room = port.size.width;
    return size.width <= room || width > room / 2 ? 0 : width;
  }

  /// Whether [target] lies in a cell of that column.
  bool isHeld(RenderObject target) {
    for (RenderObject? at = target; at != null; at = at.parent) {
      if (at case RenderCloudyTableCell(:final TableCellParentData parentData)
          when identical(at.parent, this)) {
        return _holds && parentData.x == _name;
      }
    }
    return false;
  }

  double _leftOf(RenderCloudyTableCell cell, int column) {
    if (column == _name) {
      if (_heldLeft case final left?) return left;
    }
    final at = _laidOut(cell).dx;
    final edge = _columns[_columnIds[column]]?.edge;
    if (edge == null || !edge.moving) return at;
    final rtl = textDirection == TextDirection.rtl;
    final x = rtl ? size.width - edge.value : edge.value;
    return x - (_fromEnd[column] || rtl ? cell.room.width : 0);
  }

  /// How far the row of [cell] is shown now.
  @visibleForTesting
  double shownOf(RenderCloudyTableCell cell) =>
      _places[_rows[(cell.parentData! as TableCellParentData).y!]]!.shown.value;

  // Where [cell] is painted.
  Offset _painted(RenderCloudyTableCell cell) {
    final TableCellParentData(:x, :y) = cell.parentData! as TableCellParentData;
    if (y! >= _rows.length) return _laidOut(cell);
    final place = _places[_rows[y]]!;
    // One whose column alone leaves keeps the height its row had.
    final lift = cell.leaving && !place.leaving
        ? (place.height.value + _cutUnder(y) - cell.kept) / 2
        : place.lift;
    return Offset(
      _leftOf(cell, x!),
      place.top.value + lift + (y == 0 ? _stuck : 0),
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final Offset(:dx, :dy) = _painted(child as RenderCloudyTableCell);
    transform.translateByDouble(dx, dy, 0, 1);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    if (rows == 0) return false;
    for (final r in [0, ..._order.reversed]) {
      final tile = _tileOf(r);
      if (position.dy < tile.top || position.dy >= tile.bottom + _cutUnder(r)) {
        continue;
      }
      // A row covers those under it, so the first one there is the one. One
      // that leaves lies under all of them and has no size to be hit.
      return _hit(result, r, _name, position) ||
          [
            for (var c = 0; c < columns; c++)
              if (c != _name) c,
          ].any((c) => _hit(result, r, c, position));
    }
    return false;
  }

  bool _hit(BoxHitTestResult result, int row, int column, Offset position) {
    final cell = _cell(row, column);
    if (cell == null) return false;
    return result.addWithPaintOffset(
      offset: _painted(cell),
      position: position,
      hitTest: (result, at) => cell.hitTest(result, position: at),
    );
  }

  final LayerHandle<ClipRectLayer> _body = LayerHandle<ClipRectLayer>();

  @override
  void dispose() {
    _body.layer = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (rows == 0) return;
    _stuck = _stickNow();
    if (_stage.clock.running) {
      // Rows pass over each other, and between them the page shows: they are
      // cut out of one layer, which holds nothing else.
      final top = _tileOf(0).bottom + _cutUnder(0);
      final bottom = math.max(size.height, _stage.port?.size.height ?? 0);
      if (bottom > top) {
        _body.layer = context.pushClipRect(
          needsCompositing,
          offset,
          Rect.fromLTRB(0, top, size.width, bottom),
          (context, offset) {
            context.canvas.drawRect(
              Rect.fromLTRB(0, top, size.width, bottom).shift(offset),
              Paint()..color = _grounds[0].rest,
            );
            for (final r in _order) {
              _paintRow(context, offset, r, cuts: true);
            }
          },
          clipBehavior: Clip.antiAliasWithSaveLayer,
          oldLayer: _body.layer,
        );
      }
      _paintRow(context, offset, 0);
      return;
    }
    _body.layer = null;
    if (_stuck == 0) {
      _paintStill(context, offset, [
        for (var r = 0; r < rows; r++)
          if (!_places[_rows[r]]!.leaving) r,
      ]);
      return;
    }
    // While the header goes along, every step of the scroll paints anew, and
    // only what is in sight.
    final from = _tileOf(0).bottom + _cutUnder(0);
    final to = _stuck + _inSight;
    context.pushClipRect(
      needsCompositing,
      offset,
      Rect.fromLTRB(0, from, size.width, math.max(from, size.height)),
      (context, _) => _paintStill(context, offset, [
        for (var r = 1; r < rows; r++)
          if (!_places[_rows[r]]!.leaving)
            if (_tileOf(r) case Rect(:final top, :final bottom)
                when bottom > from && top < to)
              r,
      ]),
    );
    _paintStill(context, offset, const [0]);
  }

  void _paintStill(PaintingContext context, Offset offset, List<int> still) {
    final seam = _seam;
    for (final r in still) {
      _paintGround(context.canvas, offset, _tileOf(r), _grounds[r].rest, seam);
      _paintLoose(context.canvas, offset, r, seam);
    }
    _past(context, offset, seam, (context) {
      for (final r in still) {
        _paintCells(context, offset, r);
      }
    });
    for (final r in still) {
      _paintCell(context, offset, r, _name);
    }
  }

  // Where the ground of a row is painted.
  Rect _tileOf(int row) {
    final place = _places[_rows[row]]!;
    return Rect.fromLTWH(
      0,
      place.top.value + (row == 0 ? _stuck : 0),
      size.width,
      place.height.value,
    );
  }

  ScrollPosition? _above;

  // How far the header stands off its place, to stay in sight while the page
  // scrolls through the rows.
  double _stuck = 0;

  // How much of the table lay over the edge of what scrolls it when it was last
  // painted, where the scroll stood then, and how much of a page is in sight.
  double _over = 0;
  double _scrolled = 0;
  double _inSight = 0;

  double _stickNow() {
    final above = _above;
    final port = _stage.port;
    if (above == null || port == null || !above.hasPixels) return 0;
    final RenderObject? window = RenderAbstractViewport.maybeOf(port.parent);
    if (window is! RenderBox) return 0;
    _scrolled = above.pixels;
    _inSight = window.size.height;
    _over = -MatrixUtils.transformPoint(
      port.getTransformTo(window),
      Offset.zero,
    ).dy;
    final head = _places[_rows[0]]!;
    // It leaves with the last row.
    final last = size.height - _places[_rows.last]!.height.value;
    return _over.clamp(0, math.max(0, last - head.bottom - _cutUnder(0)));
  }

  // The page scrolls, most often without painting the table anew: only a header
  // that goes along, or is about to, asks for it.
  void _pageScrolled() {
    if (!hasSize || rows == 0) return;
    final above = _above!;
    final by = above.pixels - _scrolled;
    final over =
        _over + (axisDirectionIsReversed(above.axisDirection) ? -by : by);
    if (_stuck > 0 || (over > -_soon && over < size.height)) markNeedsPaint();
  }

  // What stands over the table may have grown since it was last painted.
  static const double _soon = 64;

  // The rows' cut, upright: it opens behind the column that stays as the
  // others go under it, and they end there. Null while that column lies where
  // it was laid out.
  Rect? get _seam {
    final left = _heldLeft;
    if (left == null) return null;
    final cell = _cell(0, _name)!;
    final under = (left - _laidOut(cell).dx).abs();
    final wide = math.min(under, CloudySpace.cut);
    return Rect.fromLTWH(
      textDirection == TextDirection.ltr ? left + cell.room.width : left - wide,
      0,
      wide,
      double.infinity,
    );
  }

  void _paintGround(
    Canvas canvas,
    Offset offset,
    Rect tile,
    Color color,
    Rect? seam, [
    BlendMode blend = BlendMode.srcOver,
  ]) {
    final paint = Paint()
      ..color = color
      ..blendMode = blend;
    if (seam == null) {
      canvas.drawRect(tile.shift(offset), paint);
      return;
    }
    Rect part(double from, double to) =>
        Rect.fromLTRB(from, tile.top, to, tile.bottom).shift(offset);
    canvas
      ..drawRect(part(tile.left, seam.left), paint)
      ..drawRect(part(seam.right, tile.right), paint);
  }

  // What a pick, a finger or a mouse lays on the ground of [row].
  void _paintLoose(
    Canvas canvas,
    Offset offset,
    int row,
    Rect? seam, {
    double solid = 1,
  }) {
    final ground = _grounds[row];
    final now = ground.now;
    if (now == ground.rest) return;
    final box = _tileOf(row);
    if (box.height < 2 * CloudySpace.loose) return;
    final tile = ground.tileIn(box).shift(offset);
    final paint = Paint()..color = now.withValues(alpha: now.a * solid);
    if (seam == null) {
      canvas.drawRRect(tile, paint);
      return;
    }
    canvas
      ..save()
      ..clipRect(
        Rect.fromLTRB(seam.left, box.top, seam.right, box.bottom).shift(offset),
        clipOp: ClipOp.difference,
      )
      ..drawRRect(tile, paint)
      ..restore();
  }

  // Paints what goes under the column that stays, as far as [seam].
  void _past(
    PaintingContext context,
    Offset offset,
    Rect? seam,
    void Function(PaintingContext context) paint,
  ) {
    if (seam == null) return paint(context);
    final high = math.max(size.height, _stage.port?.size.height ?? 0);
    context.pushClipRect(
      needsCompositing,
      offset,
      textDirection == TextDirection.ltr
          ? Rect.fromLTRB(seam.right, 0, size.width, high)
          : Rect.fromLTRB(0, 0, seam.left, high),
      (context, _) => paint(context),
    );
  }

  void _paintRow(
    PaintingContext context,
    Offset offset,
    int row, {
    bool cuts = false,
  }) {
    final place = _places[_rows[row]]!;
    final shown = place.shown.value.clamp(0.0, 1.0);
    final solid = place.leaving ? 1.0 : shown;
    final ground = _grounds[row].rest;
    final tile = _tileOf(row);
    final seam = _seam;
    if (solid > 0) {
      if (cuts) {
        context.canvas.drawRect(
          Rect.fromLTRB(
            tile.left,
            tile.top - CloudySpace.cut,
            tile.right,
            tile.bottom + CloudySpace.cut,
          ).shift(offset),
          Paint()
            ..blendMode = BlendMode.dstOut
            ..color = const Color(0xFF000000).withValues(alpha: solid),
        );
      }
      _paintGround(
        context.canvas,
        offset,
        tile,
        ground.withValues(alpha: ground.a * solid),
        seam,
        // What a half shown row cut out it fills again.
        solid < 1 ? BlendMode.plus : BlendMode.srcOver,
      );
      _paintLoose(context.canvas, offset, row, seam, solid: solid);
    }
    void cells(PaintingContext context) {
      _past(
        context,
        offset,
        seam,
        (context) => _paintCells(context, offset, row),
      );
      _paintCell(context, offset, row, _name);
    }

    void inTile(PaintingContext context, Offset _) {
      if (!place.height.moving) return cells(context);
      context.pushClipRect(
        needsCompositing,
        offset,
        tile,
        (context, _) => cells(context),
      );
    }

    final alpha = (shown * 255).round();
    if (alpha == 0) return;
    if (alpha == 255) {
      inTile(context, offset);
    } else {
      context.pushOpacity(Offset.zero, alpha, inTile);
    }
  }

  // All cells of a row but the one that names it.
  void _paintCells(PaintingContext context, Offset offset, int row) {
    for (var c = 0; c < columns; c++) {
      if (c != _name) _paintCell(context, offset, row, c);
    }
  }

  void _paintCell(PaintingContext context, Offset offset, int row, int column) {
    final cell = _cell(row, column);
    if (cell == null) return;
    final at = offset + _painted(cell);
    final shown = _columns[_columnIds[column]]?.shown.value ?? 1;
    if (shown >= 1) {
      context.paintChild(cell, at);
    } else if (shown > 0) {
      context.pushOpacity(
        at,
        (shown * 255).round(),
        (context, at) => context.paintChild(cell, at),
      );
    }
  }

  final Map<RenderCloudyTableCell, SemanticsNode> _rowNodes = {};

  @override
  void clearSemantics() {
    super.clearSemantics();
    _rowNodes.clear();
  }

  // Rows in the order they stand in, whatever order they once had, and a cell
  // that stays in sight where it is seen. A row on its way reads at its end.
  @override
  void assembleSemanticsNode(
    SemanticsNode node,
    SemanticsConfiguration config,
    Iterable<SemanticsNode> children,
  ) {
    final cells = List.generate(rows, (_) => <SemanticsNode>[]);
    for (final child in children) {
      final cell = child.tags?.whereType<_CellTag>().firstOrNull?.cell;
      if (cell == null) continue;
      final TableCellParentData(:x, :y) =
          cell.parentData! as TableCellParentData;
      child
        ..transform = Matrix4.translationValues(
          x == _name ? _leftOf(cell, x!) : _laidOut(cell).dx,
          0,
          0,
        )
        ..indexInParent = x;
      cells[y!].add(child);
    }
    final live = {for (final head in _rows) head};
    _rowNodes.removeWhere((head, _) => !live.contains(head));
    final nodes = <SemanticsNode>[];
    for (final (r, row) in cells.indexed) {
      if (row.isEmpty) continue;
      final head = _rows[r];
      final box =
          Offset(0, _laidOut(head).dy) & Size(size.width, head.room.height);
      final current = _rowNodes[head] ??= SemanticsNode();
      nodes.add(
        current
          ..updateWith(
            config: SemanticsConfiguration()
              ..indexInParent = r
              ..role = SemanticsRole.row,
            childrenInInversePaintOrder: row,
          )
          ..transform = Matrix4.translationValues(0, box.top, 0)
          ..rect = Offset.zero & box.size,
      );
    }
    node.updateWith(config: config, childrenInInversePaintOrder: nodes);
  }
}
