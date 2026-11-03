// CloudyDataTable: the data table (components.css "---- Table ----" and the
// "Table patterns" block, ui.js `initTables`, components.md §Tables and
// §Table patterns). A `.table-wrap` (surface1, r2, elev1) that scrolls its
// table inside itself; header caps on the well (surface2 in light); body
// cells text2, numeric columns mono tabular in text; row hover surface2; no
// zebra. Sort is a `.th-sort` per sortable column with the fixed 14px
// `.th-sort-icon`; selection is a `.cell-select` column of CloudyCheckbox,
// the `.row-selected` tint and its 2px accent edge, and the row as one
// target. The app owns sort and selection (her ruling, option A); the table
// runs the web's cycle and its select-all state machine and reports the next
// value. The wrap wears the scroll-edge fade.
//
// Heights: the web lays a 1px line between rows under border-collapse and
// counts half of it in the row on either side (a sortable header 36.5, a
// plain one 31.5, a body row 40, measured on the reference sheet). Here each
// line belongs to the row above it: a header reads 37 / 32, a body row 40,
// the last row 39.
import 'dart:math' as math;

import 'package:cloudy_xui/src/checkbox.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/scroll_fade.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// The three `aria-sort` values a header reads.
enum CloudySortDirection {
  /// `none`: unsorted, the rest glyph shows.
  none,

  /// `ascending`: the chevron points up.
  ascending,

  /// `descending`: the chevron turns over.
  descending,
}

/// Which column sorts and which way: the web's `{key, dir}`. Immutable; the
/// app holds it and hands it back to the table.
@immutable
class CloudyTableSort {
  /// Constructs a [CloudyTableSort].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyTableSort({this.key, this.direction = CloudySortDirection.none});

  /// No column sorts.
  static const CloudyTableSort none = CloudyTableSort();

  /// The sorted column's [CloudyTableColumn.sortKey]; null when none sorts.
  final Object? key;

  /// The direction [key] sorts in.
  final CloudySortDirection direction;

  /// The sort after a header tap on [column], ui.js's cycle: the same column
  /// steps none, ascending, descending, none; another column starts at
  /// ascending, and every other column reads none.
  CloudyTableSort next(Object column) {
    if (column != key) {
      return CloudyTableSort(
        key: column,
        direction: CloudySortDirection.ascending,
      );
    }
    return CloudyTableSort(
      key: column,
      direction: switch (direction) {
        CloudySortDirection.none => CloudySortDirection.ascending,
        CloudySortDirection.ascending => CloudySortDirection.descending,
        CloudySortDirection.descending => CloudySortDirection.none,
      },
    );
  }

  /// The direction [column]'s header reads: [direction] for the sorted
  /// column, none for every other.
  CloudySortDirection directionOf(Object column) =>
      column == key ? direction : CloudySortDirection.none;

  @override
  bool operator ==(Object other) =>
      other is CloudyTableSort &&
      other.key == key &&
      other.direction == direction;

  @override
  int get hashCode => Object.hash(key, direction);

  @override
  String toString() => 'CloudyTableSort($key, ${direction.name})';
}

/// One column: its header label, whether it is numeric (`.num-col`: the
/// header and cells right-aligned, cells mono tabular in `text`), and the key
/// that makes it sortable.
@immutable
class CloudyTableColumn {
  /// Constructs a [CloudyTableColumn].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyTableColumn({
    required this.label,
    this.numeric = false,
    this.sortKey,
  });

  /// The header label as authored; painted in the tracked caps.
  final String label;

  /// Whether the column holds numbers.
  final bool numeric;

  /// The key [CloudyTableSort] carries for this column; null keeps the header
  /// plain.
  final Object? sortKey;
}

/// One row: its identity (the web's `data-name`), one widget per column, and
/// the accessible name of its selection box.
@immutable
class CloudyTableRow {
  /// Constructs a [CloudyTableRow].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyTableRow({
    required this.key,
    required this.cells,
    this.selectLabel,
  });

  /// The row's identity in [CloudyDataTable.selected].
  final Object key;

  /// One widget per column; text inherits the column's cell style.
  final List<Widget> cells;

  /// The selection box's accessible name (`Select api-gateway`).
  final String? selectLabel;
}

/// One widget for the data table.
///
/// ```dart
/// CloudyDataTable(
///   columns: const [
///     CloudyTableColumn(label: 'Service', sortKey: 'name'),
///     CloudyTableColumn(label: 'P99', numeric: true, sortKey: 'p99'),
///   ],
///   rows: [for (final s in page) CloudyTableRow(key: s.name, cells: ...)],
///   sort: sort,
///   onSortChanged: (next) => setState(() => sort = next),
///   selected: selected,
///   onSelectionChanged: (next) => setState(() => selected = next),
///   empty: const CloudyEmptyState(title: 'No services match'),
/// )
/// ```
///
/// Sorting turns on with [onSortChanged] and a column's `sortKey`; selection
/// with [onSelectionChanged]. Select-all adds or removes this page's keys and
/// keeps every other key in [selected].
class CloudyDataTable extends StatefulWidget {
  /// Constructs a [CloudyDataTable].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyDataTable({
    required this.columns,
    required this.rows,
    super.key,
    this.sort = CloudyTableSort.none,
    this.onSortChanged,
    this.selected = const {},
    this.onSelectionChanged,
    this.selectAllLabel = 'Select all rows on this page',
    this.empty,
  });

  /// The columns, in order.
  final List<CloudyTableColumn> columns;

  /// The rows of this page, in order; each holds one cell per column.
  final List<CloudyTableRow> rows;

  /// The current sort.
  final CloudyTableSort sort;

  /// Reports the sort a header tap asks for; null keeps every header plain.
  final ValueChanged<CloudyTableSort>? onSortChanged;

  /// The selected row keys.
  final Set<Object> selected;

  /// Reports the next selection; non-null adds the selection column.
  final ValueChanged<Set<Object>>? onSelectionChanged;

  /// The select-all box's accessible name.
  final String selectAllLabel;

  /// Seated under the header when [rows] is empty: a `CloudyEmptyState`.
  final Widget? empty;

  @override
  State<CloudyDataTable> createState() => _CloudyDataTableState();
}

class _CloudyDataTableState extends State<CloudyDataTable> {
  Object? _hoveredRow;

  bool get _selectable => widget.onSelectionChanged != null;

  bool _sortable(CloudyTableColumn column) =>
      widget.onSortChanged != null && column.sortKey != null;

  // The web's coarse-pointer block, read off the theme's platform as the
  // button does.
  bool _coarse(BuildContext context) {
    final platform = Theme.of(context).platform;
    return platform == TargetPlatform.iOS || platform == TargetPlatform.android;
  }

  Iterable<Object> get _pageKeys => widget.rows.map((r) => r.key);

  /// The select-all box: on when every row of the page is selected, mixed
  /// when some are, off when none (ui.js `syncAll`).
  bool? get _allValue {
    final keys = _pageKeys.toList();
    final n = keys.where(widget.selected.contains).length;
    if (keys.isNotEmpty && n == keys.length) return true;
    return n > 0 ? null : false;
  }

  void _toggleAll() {
    final keys = _pageKeys.toSet();
    widget.onSelectionChanged!(
      _allValue ?? false
          ? widget.selected.difference(keys)
          : widget.selected.union(keys),
    );
  }

  void _toggleRow(Object key) {
    final next = {...widget.selected};
    if (!next.remove(key)) next.add(key);
    widget.onSelectionChanged!(next);
  }

  void _setHovered(Object key, {required bool hovered}) {
    if (hovered) {
      if (_hoveredRow != key) setState(() => _hoveredRow = key);
    } else if (_hoveredRow == key) {
      setState(() => _hoveredRow = null);
    }
  }

  @override
  Widget build(BuildContext context) =>
      CloudyOpaqueGround(child: Builder(builder: _buildOnGround));

  // Everything the opaque ground holds mixes its tints onto that ground.
  Widget _buildOnGround(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final coarse = _coarse(context);
    // `@media (max-width: 720px) { .table-wrap thead th { white-space:
    // normal } }`: a nowrap header is what makes a table wider than a phone.
    final headWraps = MediaQuery.sizeOf(context).width <= 720;
    final rest = _rest(p);
    // Every row's ground rides one tween, so a hover or a selection lands
    // over the tint clock as the web's `tr` transition does.
    final table = TweenAnimationBuilderPreserved<_Grounds>(
      tween: _GroundsTween(
        rest: rest,
        end: _Grounds({
          for (final row in widget.rows) row.key: _groundOf(p, row.key),
        }),
      ),
      duration: CloudyMotion.tint,
      curve: CloudyMotion.standard,
      builder: (context, grounds, _) => Table(
        defaultVerticalAlignment: TableCellVerticalAlignment.intrinsicHeight,
        columnWidths: {
          if (_selectable) 0: const IntrinsicColumnWidth(),
          for (var c = 0; c < widget.columns.length; c++)
            c + (_selectable ? 1 : 0): const _ContentColumnWidth(),
        },
        children: [
          _headRow(p, dark: dark, coarse: coarse, headWraps: headWraps),
          for (var r = 0; r < widget.rows.length; r++)
            _bodyRow(
              p,
              widget.rows[r],
              ground: grounds.colors[widget.rows[r].key] ?? rest,
              last: r == widget.rows.length - 1,
              coarse: coarse,
            ),
        ],
      ),
    );

    final empty = widget.empty;
    final content = widget.rows.isEmpty && empty != null
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              table,
              KeyedSubtree(
                key: const ValueKey('cloudyTableEmpty'),
                child: empty,
              ),
            ],
          )
        : table;

    // The scroll-edge fade masks the whole wrap, its surface included, so the
    // edge with more behind it fades to what lies under the table.
    return CloudyScrollFade(
      axis: Axis.horizontal,
      child: Container(
        key: const ValueKey('cloudyTableWrap'),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: p.surface1,
          borderRadius: CloudyRadii.allR2,
          boxShadow: p.elev1,
        ),
        // `.table-wrap { overflow-x: auto }`: a too-wide table scrolls in its
        // own box, never the page.
        child: Scrollable(
          axisDirection: AxisDirection.right,
          viewportBuilder: (context, position) =>
              _TableViewport(offset: position, child: content),
        ),
      ),
    );
  }

  /// The rest ground: the wrap's own surface at alpha 0, so a tint fades in
  /// without passing through black.
  Color _rest(CloudyPalette p) => p.surface1.withValues(alpha: 0);

  /// A row's ground: selection outranks hover, hover outranks rest.
  Color _groundOf(CloudyPalette p, Object key) {
    if (_selectable && widget.selected.contains(key)) {
      return CloudyMix.rowSelected(p);
    }
    return _hoveredRow == key ? p.surface2 : _rest(p);
  }

  /// A row's decoration. Grounds paint once per row, never per cell: cells
  /// meet at fractional x, where per-cell fills leave antialiased seams. The
  /// line under the row takes no layout, so its cells reserve the pixel.
  BoxDecoration _rowDecoration(
    CloudyPalette p,
    Color ground, {
    required bool line,
  }) => BoxDecoration(
    color: ground,
    border: line ? Border(bottom: BorderSide(color: p.lineSoft)) : null,
  );

  TableRow _headRow(
    CloudyPalette p, {
    required bool dark,
    required bool coarse,
    required bool headWraps,
  }) {
    return TableRow(
      decoration: _rowDecoration(p, dark ? p.well : p.surface2, line: true),
      children: [
        if (_selectable)
          _SelectTarget(
            value: _allValue,
            label: widget.selectAllLabel,
            onToggle: _toggleAll,
            builder: (focusNode) => _CellBox(
              cellKey: const ValueKey(('cloudyTableHead', -1)),
              line: true,
              numeric: false,
              inset: CloudySpace.s3,
              center: true,
              child: _SelectBox(
                value: _allValue,
                coarse: coarse,
                focusNode: focusNode,
                onToggle: _toggleAll,
              ),
            ),
          ),
        for (var c = 0; c < widget.columns.length; c++)
          _CellBox(
            cellKey: ValueKey(('cloudyTableHead', c)),
            line: true,
            numeric: widget.columns[c].numeric,
            inset: CloudySpace.s4,
            center: false,
            child: _headContent(p, c, coarse: coarse, headWraps: headWraps),
          ),
      ],
    );
  }

  Widget _headContent(
    CloudyPalette p,
    int c, {
    required bool coarse,
    required bool headWraps,
  }) {
    final column = widget.columns[c];
    if (!_sortable(column)) {
      return _HeadLabel(label: column.label, color: p.text3, wraps: headWraps);
    }
    return _SortButton(
      column: c,
      label: column.label,
      numeric: column.numeric,
      direction: widget.sort.directionOf(column.sortKey!),
      coarse: coarse,
      wraps: headWraps,
      onPressed: () => widget.onSortChanged!(widget.sort.next(column.sortKey!)),
    );
  }

  TableRow _bodyRow(
    CloudyPalette p,
    CloudyTableRow row, {
    required Color ground,
    required bool last,
    required bool coarse,
  }) {
    final selectable = _selectable;
    final selected = selectable && widget.selected.contains(row.key);
    void toggle() => _toggleRow(row.key);
    Widget cell(int column, Widget child, {required bool numeric}) => _BodyCell(
      rowKey: row.key,
      column: column,
      p: p,
      line: !last,
      numeric: numeric,
      inset: column < 0 ? CloudySpace.s3 : CloudySpace.s4,
      // The edge rides the row's first cell: `inset 2px 0 0 var(--accent)`.
      edge: column == (selectable ? -1 : 0),
      selected: selected,
      onHover: (h) => _setHovered(row.key, hovered: h),
      onTap: selectable ? toggle : null,
      child: child,
    );
    return TableRow(
      key: ValueKey(('cloudyTableRow', row.key)),
      decoration: _rowDecoration(p, ground, line: !last),
      children: [
        if (selectable)
          _SelectTarget(
            value: selected,
            label: row.selectLabel ?? 'Select row',
            onToggle: toggle,
            builder: (focusNode) => cell(
              -1,
              _SelectBox(
                value: selected,
                coarse: coarse,
                focusNode: focusNode,
                onToggle: toggle,
              ),
              numeric: false,
            ),
          ),
        for (var c = 0; c < widget.columns.length; c++)
          cell(c, row.cells[c], numeric: widget.columns[c].numeric),
      ],
    );
  }
}

/// Every row's ground by row key; equal by content so a rebuild with the same
/// grounds does not restart the tween.
@immutable
class _Grounds {
  /// Constructs the ground map.
  // ignore: unnecessary_type_name_in_constructor
  const _Grounds(this.colors);

  final Map<Object, Color> colors;

  @override
  bool operator ==(Object other) =>
      other is _Grounds && mapEquals(other.colors, colors);

  @override
  int get hashCode => Object.hashAllUnordered(
    colors.entries.map((e) => Object.hash(e.key, e.value)),
  );
}

/// Lerps each row's ground from where it was; a row new to the table starts
/// at [rest].
class _GroundsTween extends Tween<_Grounds> {
  /// Constructs the tween.
  // ignore: unnecessary_type_name_in_constructor
  _GroundsTween({required this.rest, required super.end});

  final Color rest;

  @override
  _Grounds lerp(double t) => _Grounds({
    for (final MapEntry(:key, :value) in end!.colors.entries)
      key: Color.lerp(begin?.colors[key] ?? rest, value, t)!,
  });
}

/// A content column: at least its longest word, at most its widest line, and
/// it takes the table's spare width in proportion to that widest line, the
/// way an auto-layout table hands out its excess.
class _ContentColumnWidth extends TableColumnWidth {
  /// Constructs the column width.
  // ignore: unnecessary_type_name_in_constructor
  const _ContentColumnWidth();

  @override
  double minIntrinsicWidth(Iterable<RenderBox> cells, double containerWidth) =>
      cells.fold(
        0,
        (w, c) => math.max(w, c.getMinIntrinsicWidth(double.infinity)),
      );

  @override
  double maxIntrinsicWidth(Iterable<RenderBox> cells, double containerWidth) =>
      cells.fold(
        0,
        (w, c) => math.max(w, c.getMaxIntrinsicWidth(double.infinity)),
      );

  @override
  double? flex(Iterable<RenderBox> cells) {
    final widest = maxIntrinsicWidth(cells, double.infinity);
    return widest > 0 ? widest : null;
  }
}

/// The `.table-wrap` scrollport: lays the table out at the wrap's width, or
/// at the table's own minimum width when that is wider, and scrolls the
/// overflow horizontally inside the wrap. It reads its own constraints, so
/// it answers intrinsic queries (a `LayoutBuilder` here cannot).
class _TableViewport extends SingleChildRenderObjectWidget {
  /// Constructs the viewport.
  // ignore: unnecessary_type_name_in_constructor
  const _TableViewport({required this.offset, required super.child});

  final ViewportOffset offset;

  @override
  SingleChildRenderObjectElement createElement() => _TableViewportElement(this);

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderTableViewport(offset);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderTableViewport renderObject,
  ) {
    renderObject.offset = offset;
  }
}

/// Counts as a viewport in a scroll notification's depth, as Flutter's own
/// viewports do, so a scroller inside a cell reaches the wrap's fade as a
/// nested one and never drives it.
class _TableViewportElement extends SingleChildRenderObjectElement
    with NotifiableElementMixin, ViewportElementMixin {
  /// Constructs the element.
  // ignore: unnecessary_type_name_in_constructor
  _TableViewportElement(_TableViewport super.widget);
}

class _RenderTableViewport extends RenderBox
    with RenderObjectWithChildMixin<RenderBox>
    implements RenderAbstractViewport {
  /// Constructs the render viewport.
  // ignore: unnecessary_type_name_in_constructor
  _RenderTableViewport(this._offset);

  ViewportOffset _offset;

  /// The horizontal scroll position.
  ViewportOffset get offset => _offset;

  set offset(ViewportOffset value) {
    if (value == _offset) return;
    if (attached) _offset.removeListener(markNeedsPaint);
    _offset = value;
    if (attached) _offset.addListener(markNeedsPaint);
    markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _offset.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _offset.removeListener(markNeedsPaint);
    super.detach();
  }

  Offset get _paintOffset => Offset(-_offset.pixels, 0);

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
    final floor = child.getMinIntrinsicWidth(double.infinity);
    final width = constraints.hasBoundedWidth
        ? math.max(constraints.maxWidth, floor)
        : child.getMaxIntrinsicWidth(double.infinity);
    child.layout(
      BoxConstraints.tightFor(width: width)
          .copyWith(maxHeight: constraints.maxHeight),
      parentUsesSize: true,
    );
    size = constraints.constrain(child.size);
    _offset
      ..applyViewportDimension(size.width)
      ..applyContentDimensions(0, math.max(0, child.size.width - size.width));
  }

  bool get _overflows => child != null && child!.size.width > size.width;

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    if (!_overflows) {
      context.paintChild(child, offset + _paintOffset);
      return;
    }
    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      (context, offset) => context.paintChild(child, offset + _paintOffset),
      oldLayer: _clip.layer,
    );
  }

  final LayerHandle<ClipRectLayer> _clip = LayerHandle<ClipRectLayer>();

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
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
    if (target is! RenderBox || child == null) {
      return RevealedOffset(offset: _offset.pixels, rect: rect);
    }
    final bounds = MatrixUtils.transformRect(
      target.getTransformTo(child),
      rect,
    );
    final scroll = bounds.left - (size.width - bounds.width) * alignment;
    return RevealedOffset(
      offset: scroll,
      rect: bounds.shift(Offset(-scroll, 0)),
    );
  }
}

/// A cell's box: 10px block padding, the column's inset, and one more pixel
/// at the bottom where the row's line paints (the row's decoration draws it
/// over the cells, taking no layout).
class _CellBox extends StatelessWidget {
  /// Constructs the cell box.
  // ignore: unnecessary_type_name_in_constructor
  const _CellBox({
    required this.cellKey,
    required this.line,
    required this.numeric,
    required this.inset,
    required this.center,
    required this.child,
  });

  final Key cellKey;
  final bool line;
  final bool numeric;
  final double inset;
  final bool center;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: cellKey,
      padding: EdgeInsets.fromLTRB(inset, 10, inset, line ? 11 : 10),
      alignment: center
          ? Alignment.center
          : numeric
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: child,
    );
  }
}

/// The header caps: 500 11px/1 at the one tracking value, uppercased with the
/// authored string as its accessible name.
TextStyle _capsStyle(BuildContext context, Color color) => CloudyType.scaled(
  CloudyType.label.copyWith(height: 1, color: color),
  MediaQuery.textScalerOf(context),
);

class _HeadLabel extends StatelessWidget {
  /// Constructs a plain header label.
  // ignore: unnecessary_type_name_in_constructor
  const _HeadLabel({
    required this.label,
    required this.color,
    required this.wraps,
  });

  final String label;
  final Color color;
  final bool wraps;

  @override
  Widget build(BuildContext context) {
    // `.th-label { top: 0.25px }`: all-caps ink rides high in its line box;
    // the web nudges every header label a quarter pixel down, paint only.
    return Transform.translate(
      offset: const Offset(0, 0.25),
      child: Text(
        label.toUpperCase(),
        semanticsLabel: label,
        softWrap: wraps,
        style: _capsStyle(context, color),
      ),
    );
  }
}

/// A sortable header: `.th-sort`, the label and the fixed glyph box 6px
/// apart (the glyph first on a numeric column, so it sits on the right
/// edge). On a fine pointer the button carries no height floor and the row
/// reads 36.5 on the web; the 16px box is that row's line box. On a coarse
/// one it carries the 44px floor, at least 44 wide too.
class _SortButton extends StatefulWidget {
  /// Constructs the sort button.
  // ignore: unnecessary_type_name_in_constructor
  const _SortButton({
    required this.column,
    required this.label,
    required this.numeric,
    required this.direction,
    required this.coarse,
    required this.wraps,
    required this.onPressed,
  });

  final int column;
  final String label;
  final bool numeric;
  final CloudySortDirection direction;
  final bool coarse;
  final bool wraps;
  final VoidCallback onPressed;

  @override
  State<_SortButton> createState() => _SortButtonState();
}

class _SortButtonState extends State<_SortButton> {
  final FocusNode _focusNode = FocusNode();

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  String get _semanticLabel => switch (widget.direction) {
    CloudySortDirection.none => widget.label,
    CloudySortDirection.ascending => '${widget.label}, sorted ascending',
    CloudySortDirection.descending => '${widget.label}, sorted descending',
  };

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final sorted = widget.direction != CloudySortDirection.none;
    // `.th-sort-icon`: text4 on the dark well (6.06:1), text3 on the light
    // header row (text4 reads 4.46 there); accentText once sorted.
    final glyph = sorted ? p.accentText : (dark ? p.text4 : p.text3);
    return CloudyPress(
      onPressed: widget.onPressed,
      focusNode: _focusNode,
      semanticLabel: _semanticLabel,
      // `.th-sort` is not in the web's press block.
      squash: false,
      builder:
          (context, {required hovered, required pressed, required focused}) {
            final children = [
              TweenAnimationBuilderPreserved<Color?>(
                tween: ColorTween(end: hovered ? p.text : p.text3),
                duration: CloudyMotion.tint,
                curve: CloudyMotion.standard,
                builder: (context, color, _) => _HeadLabel(
                  label: widget.label,
                  color: color!,
                  wraps: widget.wraps,
                ),
              ),
              const SizedBox(width: 6),
              _SortIcon(
                column: widget.column,
                direction: widget.direction,
                color: glyph,
              ),
            ];
            final floor = widget.coarse ? CloudyControls.minTarget : 16.0;
            return cloudyFocusRing(
              focused: focused,
              accent: p.accent,
              radius: 0,
              keyline: p.bg,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: floor,
                  minWidth: widget.coarse ? CloudyControls.minTarget : 0,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: widget.numeric
                      ? MainAxisAlignment.end
                      : MainAxisAlignment.start,
                  children: widget.numeric
                      ? children.reversed.toList()
                      : children,
                ),
              ),
            );
          },
    );
  }
}

/// `.th-sort-icon`: one fixed 14px box holding the rest glyph and the
/// direction chevron in one cell. Both are always laid out; the direction
/// only swaps which one paints and turns the chevron over for descending,
/// so the header never changes width.
class _SortIcon extends StatelessWidget {
  /// Constructs the glyph box.
  // ignore: unnecessary_type_name_in_constructor
  const _SortIcon({
    required this.column,
    required this.direction,
    required this.color,
  });

  final int column;
  final CloudySortDirection direction;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final sorted = direction != CloudySortDirection.none;
    return SizedBox.square(
      key: ValueKey(('cloudyTableSortIcon', column)),
      dimension: 14,
      child: TweenAnimationBuilderPreserved<Color?>(
        tween: ColorTween(end: color),
        duration: CloudyMotion.tint,
        curve: CloudyMotion.standard,
        builder: (context, color, _) => IconTheme(
          data: IconThemeData(color: color, size: 14),
          child: Stack(
            children: [
              Opacity(
                opacity: sorted ? 0 : 1,
                child: const CloudyIcon(CloudyIcons.sort),
              ),
              Opacity(
                opacity: sorted ? 1 : 0,
                child: RotatedBox(
                  quarterTurns: direction == CloudySortDirection.descending
                      ? 2
                      : 0,
                  child: const CloudyIcon(CloudyIcons.chevronUp),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The `.cell-select` cell as one accessible target: the web's row carries
/// the tap floor, so the cell does here (44 wide and at least 44 tall on a
/// coarse pointer). Its one semantics node covers the cell, announces the
/// box's label, state and tap, is focusable, and reads focused while the box
/// holds keyboard focus; a tap anywhere inside the cell toggles the box. The
/// target owns the box's focus node, so the node and the box agree.
class _SelectTarget extends StatefulWidget {
  /// Constructs the select target.
  // ignore: unnecessary_type_name_in_constructor
  const _SelectTarget({
    required this.value,
    required this.label,
    required this.onToggle,
    required this.builder,
  });

  final bool? value;
  final String label;
  final VoidCallback onToggle;

  /// Builds the cell around the box that takes [FocusNode].
  final Widget Function(FocusNode focusNode) builder;

  @override
  State<_SelectTarget> createState() => _SelectTargetState();
}

class _SelectTargetState extends State<_SelectTarget> {
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_handleFocusChange);
  }

  @override
  void dispose() {
    _focusNode
      ..removeListener(_handleFocusChange)
      ..dispose();
    super.dispose();
  }

  void _handleFocusChange() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: widget.onToggle,
      child: Semantics(
        container: true,
        checked: widget.value ?? false,
        mixed: widget.value == null ? true : null,
        enabled: true,
        focusable: true,
        focused: _focusNode.hasFocus,
        label: widget.label,
        onTap: widget.onToggle,
        onFocus: _focusNode.requestFocus,
        child: widget.builder(_focusNode),
      ),
    );
  }
}

/// A `.cell-select` box: the shipped CloudyCheckbox, centred in its cell, out
/// of the semantics tree (its cell's node announces it and mirrors its
/// focus) and taking keyboard focus on the cell's node.
class _SelectBox extends StatelessWidget {
  /// Constructs the select box.
  // ignore: unnecessary_type_name_in_constructor
  const _SelectBox({
    required this.value,
    required this.coarse,
    required this.focusNode,
    required this.onToggle,
  });

  final bool? value;
  final bool coarse;
  final FocusNode focusNode;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: ConstrainedBox(
        // `.checkbox-label { min-height: var(--ctl-lg) }` under a coarse
        // pointer.
        constraints: BoxConstraints(
          minHeight: coarse ? CloudyControls.minTarget : 0,
        ),
        child: Center(
          widthFactor: 1,
          child: CloudyCheckbox(
            value: value,
            onChanged: (_) => onToggle(),
            focusNode: focusNode,
            // excluded above; the cell's node carries the name
            semanticLabel: '',
          ),
        ),
      ),
    );
  }
}

/// A body cell: the cell box, the column's text style, the row's 2px edge on
/// its first cell, and the row's hover and tap. The ground is the row's.
class _BodyCell extends StatelessWidget {
  /// Constructs the body cell.
  // ignore: unnecessary_type_name_in_constructor
  const _BodyCell({
    required this.rowKey,
    required this.column,
    required this.p,
    required this.line,
    required this.numeric,
    required this.inset,
    required this.edge,
    required this.selected,
    required this.onHover,
    required this.onTap,
    required this.child,
  });

  final Object rowKey;
  final int column;
  final CloudyPalette p;
  final bool line;
  final bool numeric;
  final double inset;

  /// Whether this cell carries the row's 2px accent edge (the row's first).
  final bool edge;

  /// Whether the row is selected: the edge paints, clear otherwise.
  final bool selected;
  final ValueChanged<bool> onHover;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final base = CloudyType.sm.copyWith(height: 1.55, color: p.text2);
    final style = numeric
        ? base.copyWith(
            fontFamily: CloudyType.monoFamily,
            fontFeatures: CloudyType.tnum,
            color: p.text,
          )
        : base;
    Widget cell = _CellBox(
      cellKey: ValueKey(('cloudyTableCell', rowKey, column)),
      line: line,
      numeric: numeric,
      inset: inset,
      center: column < 0,
      child: DefaultTextStyle(
        style: style,
        textAlign: numeric ? TextAlign.end : TextAlign.start,
        child: child,
      ),
    );
    if (edge) {
      cell = Stack(
        children: [
          cell,
          PositionedDirectional(
            start: 0,
            top: 0,
            bottom: 0,
            width: 2,
            child: TweenAnimationBuilderPreserved<Color?>(
              tween: ColorTween(
                end: selected ? p.accent : p.accent.withValues(alpha: 0),
              ),
              duration: CloudyMotion.tint,
              curve: CloudyMotion.standard,
              builder: (context, color, _) => ColoredBox(
                key: ValueKey(('cloudyTableEdge', rowKey)),
                color: color!,
              ),
            ),
          ),
        ],
      );
    }
    final tap = onTap;
    return MouseRegion(
      cursor: tap == null ? MouseCursor.defer : SystemMouseCursors.click,
      onEnter: (_) => onHover(true),
      onExit: (_) => onHover(false),
      child: tap == null
          ? cell
          : GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTap: tap,
              child: cell,
            ),
    );
  }
}
