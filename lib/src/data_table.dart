// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyDataTable: the data table (components.css "---- Table ----" and the
// "Table patterns" block, ui.js `initTables`, components.md §Tables and
// §Table patterns). A `.table-wrap` (surface1, r2, the card line) that
// scrolls its table inside itself; header caps on the well (surface2 in
// light); body cells text2, numeric columns mono tabular in text; row hover
// surface2; no zebra. Sort is a `.th-sort` per sortable column with the
// fixed 14px `.th-sort-icon`; selection is a `.cell-select` column of
// CloudyCheckbox, the `.row-selected` tint and its 2px accent edge, and the
// row as one target. The app owns sort, selection and the load state; the
// table runs the web's cycle and its select-all state machine and reports the
// next value.
// The wrap wears the scroll-edge fade inside its card line, past ui.js's
// selector (scroll_fade.dart says why).
//
// The body reads failure, then loading, then the rows, then empty: `failure`
// seats under the header, held to the wrap outside its scroll and its fade so
// a scrolled table never leaves it out of view; it and `empty` are the web's
// borderless full-width `tr.table-empty td`, a cell ground whose direct
// callout drops its line and its corners (a callout a wrapper holds stays
// inset and keeps its corners, on the wrap's card ground); `loading` draws
// solid `.skeleton` rows that are never rows of the page. `.rows-in` is one
// clock on the state, each row reading its share; the delays stop at the sixth
// row, the "capped at six" of components.md.
//
// Heights: a row is its tallest cell, each cell 10px above and below its
// content: the 11px caps line, the 14px sort glyph, the 16px select box, a
// coarse control's 44 floor. The web lays a 1px line between rows under
// border-collapse and counts half of it in the row on either side (a header
// 31.5 plain, 34.5 with a sortable column, 36.5 with the select column, 64.5
// coarse, measured in Chrome 157). Here each line belongs to the row above
// it: a header reads 32 / 35 / 37 / 65, a text body row 40, the last row 39.
import 'dart:math' as math;

import 'package:cloudy_xui/src/callout.dart';
import 'package:cloudy_xui/src/checkbox.dart';
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/scroll_fade.dart';
import 'package:cloudy_xui/src/skeleton.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart' show clampDouble, mapEquals;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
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

/// One row: its identity (the web's `data-name`), one widget per column, the
/// accessible name of its selection box, and whether that box can act.
@immutable
class CloudyTableRow {
  /// Constructs a [CloudyTableRow].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyTableRow({
    required this.key,
    required this.cells,
    this.selectLabel,
    this.selectable = true,
  });

  /// The row's identity in [CloudyDataTable.selected].
  final Object key;

  /// One widget per column; text inherits the column's cell style.
  final List<Widget> cells;

  /// The selection box's accessible name (`Select api-gateway`).
  final String? selectLabel;

  /// Whether the row's selection box can act, true by default (the web's
  /// row box without `disabled`). A false row paints the disabled box, quiet
  /// when its key is in [CloudyDataTable.selected], takes no tap on the box or
  /// the row and no key, is no Tab stop, and reads disabled with its checked
  /// state to a screen reader. Select-all neither counts it nor changes it, so
  /// its key stays in [CloudyDataTable.selected] exactly as the app put it.
  final bool selectable;
}

/// One widget for the data table.
///
/// ```dart
/// CloudyDataTable(
///   columns: const [
///     CloudyTableColumn(label: 'Service', sortKey: 'name'),
///     CloudyTableColumn(label: 'P99', numeric: true, sortKey: 'p99'),
///   ],
///   rows: [for (final s in visible) CloudyTableRow(key: s.name, cells: ...)],
///   sort: sort,
///   onSortChanged: (next) => setState(() => sort = next),
///   selected: selected,
///   onSelectionChanged: (next) => setState(() => selected = next),
///   empty: const CloudyEmptyState(title: 'No services match'),
///   loading: fetching,
///   failure: fetchFailed
///       ? const CloudyCallout(
///           variant: CloudyCalloutVariant.danger,
///           body: "Couldn't load services",
///         )
///       : null,
///   rowsIn: (sort, pageIndex),
/// )
/// ```
///
/// Sorting turns on with [onSortChanged] and a column's `sortKey`; selection
/// with [onSelectionChanged]. Select-all reads, adds and removes the keys of
/// this page's selectable rows ([CloudyTableRow.selectable]) alone: on when
/// every one of them is in [selected], mixed when some are. Every other key
/// in [selected], a non-selectable row's included, stays as the app set it.
///
/// The body shows [failure], else the [loading] rows, else [rows], else
/// [empty]. While [failure] or [loading] stands, [rows] are out of the table,
/// and [selected] stays as the app holds it. With no selectable row on show
/// (an empty page, every row non-selectable, or [failure] or [loading]
/// standing) select-all is unavailable: it reads off and disabled, takes no
/// tap and no key, and stays a keyboard stop, so focus resting on it stays
/// there while the rows change under it.
///
/// The table announces its load states to a screen reader itself, once per
/// change: [loading] posts a status named [loadingLabel] over the whole
/// table, read ahead of its header, and [failure] posts as an alert speaking
/// a `CloudyCallout` failure's own non-blank title and body (a strip's body
/// and its detail), else [failureLabel]. Pass the failure as a danger
/// `CloudyCallout`, as above;
/// any other widget, or a callout with neither text, passes [failureLabel],
/// and one without it reports an error in a debug build.
/// Under the alert a `pageNotice` callout, and a labelled `CloudySpinner`
/// built in the frame the failure arrives, keep their text but post nothing
/// of their own; a spinner built or relabelled a frame or more later posts
/// its own label.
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
    this.loading = false,
    this.loadingRows = 5,
    this.loadingLabel = 'Loading',
    this.failure,
    this.failureLabel,
    this.rowsIn,
  }) : assert(loadingRows >= 0, 'CloudyDataTable: loadingRows is a row count');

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

  /// Seated under the header when [rows] is empty and neither [failure] nor
  /// [loading] stands: a `CloudyEmptyState`. A non-flex widget: it lays out
  /// at its own height, so an `Expanded` here throws.
  final Widget? empty;

  /// Whether skeleton rows stand in for [rows] and [empty]. The select column
  /// keeps its width, empty.
  final bool loading;

  /// How many skeleton rows [loading] draws, 5 by default; never negative.
  final int loadingRows;

  /// The status a screen reader announces while [loading] stands, trimmed; a
  /// blank one announces nothing and reports an error in a debug build.
  /// Never drawn.
  final String loadingLabel;

  /// Seated under the header in place of the rows, over [loading] and [empty]:
  /// a danger `CloudyCallout`, which the table announces as an alert.
  /// A labelled `CloudySpinner` in it built in the frame the failure arrives
  /// (the first after none) posts nothing of its own; one the app adds or
  /// relabels a frame or more later, as with a new failure replacing this
  /// one, posts its own label after the alert.
  /// It takes the wrap's width and no scroll, so it stays in view at any
  /// offset while the header scrolls above it, and the scroll-edge fade never
  /// reaches its edges.
  final Widget? failure;

  /// What the alert speaks for a [failure] that is not a `CloudyCallout`, or
  /// a `CloudyCallout` whose title and body are both blank or absent; such a
  /// failure needs it, since the table cannot read text another widget keeps
  /// to its own semantics node, and one without it (null or blank) reports
  /// an error in a debug build. The alert speaks it trimmed. A reader walking
  /// the table still meets a non-callout failure's own text after the label:
  /// the table cannot hide another widget's text without hiding its controls.
  ///
  /// A `CloudyCallout` failure with a non-blank title or body ignores it,
  /// blank or not: the alert always speaks the callout's non-blank title and
  /// body, then its detail after a body, each trimmed, a newline between
  /// them, once, and the callout keeps that text out of the walk. A strip
  /// has no title, so a strip with a blank body needs the label.
  final String? failureLabel;

  /// A value whose change fades the rows in, 40ms apart: `(sort, pageIndex)`,
  /// never what a keystroke moves, which the table cannot tell from a sort.
  /// Change it in the build that shows the fresh rows or raises [loading]: a
  /// change while the old rows stand spends the play on them. Compared with
  /// `==`, so a list inside the value compares by identity, and one built in
  /// `build` replays on every rebuild. The first build plays nothing, reduced
  /// motion drops it, and a change while [failure] or [loading] stands plays
  /// once the rows show.
  final Object? rowsIn;

  @override
  State<CloudyDataTable> createState() => _CloudyDataTableState();
}

class _CloudyDataTableState extends State<CloudyDataTable>
    with SingleTickerProviderStateMixin {
  // `.rows-in` delays rows 2 to 6; a later row holds the sixth's delay.
  static const int _lastDelayedRow = 5;
  static final Duration _rowsInSpan =
      CloudyMotion.near + CloudyMotion.stagger * _lastDelayedRow;

  late final AnimationController _rowsInClock = AnimationController(
    vsync: this,
    duration: _rowsInSpan,
    value: 1,
    animationBehavior: AnimationBehavior.preserve,
  );

  /// A [CloudyDataTable.rowsIn] change the rows have not shown yet.
  bool _rowsInOwed = false;

  /// Carries the header's state, a sort button's or select-all's focus among
  /// it, across [CloudyDataTable.empty]'s arrival, which moves the table under
  /// a `Column`.
  final GlobalKey _tableKey = GlobalKey();

  /// By column index and label, and rebuilt on every update, so a column set
  /// swapped in starts clean and one swapped out leaves nothing behind.
  late Map<(int, String), _HeldWidths> _heldWidths = _liveWidths(const {});

  Map<(int, String), _HeldWidths> _liveWidths(
    Map<(int, String), _HeldWidths> held,
  ) => {
    for (final (c, column) in widget.columns.indexed)
      (c, column.label): held[(c, column.label)] ?? _HeldWidths(),
  };

  Object? _hoveredRow;

  /// The wrap's scroll. Page storage keeps its offset across a remount.
  final ScrollController _scroll = ScrollController();

  /// The wrap's scroll direction, from the ambient text direction.
  AxisDirection _axisDirection = AxisDirection.right;

  /// Whether the last input was a key rather than a pointer, so a focus
  /// change it causes is the keyboard's.
  bool _keyboardLast = false;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_revealFocus);
    HardwareKeyboard.instance.addHandler(_onKey);
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
  }

  bool _onKey(KeyEvent event) {
    if (event is! KeyUpEvent) _keyboardLast = true;
    return false;
  }

  void _onPointer(PointerEvent event) {
    if (event is PointerDownEvent) _keyboardLast = false;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final axisDirection = textDirectionToAxisDirection(
      Directionality.of(context),
    );
    // Chrome restarts a `.table-wrap` whose direction flips at its new start
    // edge; the old offset would count from the other one. The flip lands in
    // a build, where a scroll notification would reach an app listener that
    // sets state, so the position moves without one; the axis change re-sends
    // the metrics the fade reads once the frame is laid out, and page storage
    // takes the start for a remount. A fling, drag or animation still running
    // would go on writing its own pixels, so it stops once the frame is done,
    // where its scroll-end notification is safe.
    if (axisDirection != _axisDirection && _scroll.hasClients) {
      final position = _scroll.position..correctPixels(0);
      final storage = position.context.storageContext;
      PageStorage.maybeOf(storage)?.writeState(storage, position.pixels);
      if (position.isScrollingNotifier.value) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _scroll.hasClients) _scroll.jumpTo(0);
        });
      }
    }
    _axisDirection = axisDirection;
  }

  /// Chrome scrolls a focused element into view. The SDK's traversal reveal
  /// reads Tab's "keep visible at the end" as a physical side and flips it
  /// for a leftward scroll, so under RTL a forward Tab toward the scroll's
  /// end, or a backward one toward its start, never scrolls. Once focus the
  /// keyboard moved lands inside this table's scroller, a control the wrap
  /// still cuts scrolls in by the nearer edge, whichever way the axis runs; a
  /// scroller inside a cell is left to the SDK's own reveal. Focus a pointer
  /// gave, a click included, moves nothing.
  void _revealFocus() {
    final manager = FocusManager.instance;
    if (!_keyboardLast ||
        manager.highlightMode != FocusHighlightMode.traditional) {
      return;
    }
    final context = manager.primaryFocus?.context;
    final target = context?.findRenderObject();
    if (context == null ||
        target is! RenderBox ||
        !target.attached ||
        !target.hasSize) {
      return;
    }
    var scrollable = Scrollable.maybeOf(context, axis: Axis.horizontal);
    while (scrollable != null &&
        !_scroll.positions.contains(scrollable.position)) {
      scrollable = Scrollable.maybeOf(
        scrollable.context,
        axis: Axis.horizontal,
      );
    }
    if (scrollable == null) return;
    final position = scrollable.position;
    var viewport = RenderAbstractViewport.maybeOf(target);
    while (viewport != null &&
        !(viewport is _RenderTableViewport &&
            identical(viewport.offset, position))) {
      viewport = RenderAbstractViewport.maybeOf(
        (viewport as RenderObject).parent,
      );
    }
    if (viewport == null || !position.hasContentDimensions) return;
    final atStart = viewport.getOffsetToReveal(target, 0).offset;
    final atEnd = viewport.getOffsetToReveal(target, 1).offset;
    // A control wider than the wrap shows its leading edge.
    final to = clampDouble(
      atEnd > atStart ? atStart : clampDouble(position.pixels, atEnd, atStart),
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (to != position.pixels) position.jumpTo(to);
  }

  /// The row keys of the build before this one.
  Set<Object> _builtKeys = const {};

  _Grounds _nextGrounds(CloudyPalette p, List<CloudyTableRow> rows) {
    final keys = {for (final row in rows) row.key};
    final next = _Grounds(
      {for (final row in rows) row.key: ?_groundOf(p, row.key)},
      rest: _rest(p),
      fresh: keys.difference(_builtKeys),
    );
    _builtKeys = keys;
    return next;
  }

  @override
  void didUpdateWidget(CloudyDataTable oldWidget) {
    super.didUpdateWidget(oldWidget);
    _heldWidths = _liveWidths(_heldWidths);
    _rowsInOwed =
        widget.rowsIn != null &&
        (_rowsInOwed || widget.rowsIn != oldWidget.rowsIn);
    if (_rowsHidden) {
      // A row's region unmounts without reporting the exit.
      _hoveredRow = null;
      _rowsInClock.value = 1;
      return;
    }
    if (!_rowsInOwed) return;
    _rowsInOwed = false;
    if (cloudyReduceMotion(context)) {
      _rowsInClock.value = 1;
    } else {
      _rowsInClock.forward(from: 0);
    }
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_revealFocus);
    HardwareKeyboard.instance.removeHandler(_onKey);
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
    _scroll.dispose();
    _rowsInClock.dispose();
    super.dispose();
  }

  /// How far row [index] has faded in, `.rows-in`'s `panel-in-fade`.
  double _rowShare(int index) {
    final span = _rowsInSpan.inMicroseconds;
    final delay = (CloudyMotion.stagger * math.min(index, _lastDelayedRow))
        .inMicroseconds;
    return Interval(
      delay / span,
      (delay + CloudyMotion.near.inMicroseconds) / span,
      curve: CloudyMotion.easeOut,
    ).transform(_rowsInClock.value);
  }

  bool get _rowsHidden => widget.failure != null || widget.loading;

  List<CloudyTableRow> get _shownRows => _rowsHidden ? const [] : widget.rows;

  bool get _selectable => widget.onSelectionChanged != null;

  bool _sortable(CloudyTableColumn column) =>
      widget.onSortChanged != null && column.sortKey != null;

  // The web's coarse-pointer block, read off the theme's platform as the
  // button does.
  bool _coarse(BuildContext context) {
    final platform = Theme.of(context).platform;
    return platform == TargetPlatform.iOS || platform == TargetPlatform.android;
  }

  /// The keys of the page's selectable rows, the ones select-all reads and
  /// drives (ui.js `live()`); empty while the rows are hidden.
  Iterable<Object> get _liveKeys =>
      _shownRows.where((r) => r.selectable).map((r) => r.key);

  /// The select-all box: on when every selectable row of the page is
  /// selected, mixed when some are, off when none (ui.js `syncAll`).
  bool? get _allValue {
    final keys = _liveKeys.toList();
    final n = keys.where(widget.selected.contains).length;
    if (keys.isNotEmpty && n == keys.length) return true;
    return n > 0 ? null : false;
  }

  void _toggleAll() {
    final keys = _liveKeys.toSet();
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
    final rows = _shownRows;
    // Each row's ground runs its own transition, as each web `tr` runs its
    // own `background` transition.
    final table = TweenAnimationBuilderPreserved<_Grounds>(
      key: _tableKey,
      tween: _GroundsTween(end: _nextGrounds(p, rows)),
      duration: CloudyMotion.tint,
      curve: CloudyMotion.standard,
      builder: (context, grounds, _) => AnimatedBuilder(
        animation: _rowsInClock,
        builder: (context, _) => CloudyReadingOrder(
          child: Table(
            defaultVerticalAlignment:
                TableCellVerticalAlignment.intrinsicHeight,
            columnWidths: {
              if (_selectable) 0: const IntrinsicColumnWidth(),
              for (var c = 0; c < widget.columns.length; c++)
                c + (_selectable ? 1 : 0): _ContentColumnWidth(
                  _heldWidths[(c, widget.columns[c].label)]!,
                  hold: _rowsHidden,
                  headWraps: headWraps,
                ),
            },
            children: [
              _headRow(p, dark: dark, coarse: coarse, headWraps: headWraps),
              for (var r = 0; r < rows.length; r++)
                _bodyRow(
                  p,
                  rows[r],
                  ground: grounds.colors[rows[r].key] ?? rest,
                  last: r == rows.length - 1,
                  coarse: coarse,
                  share: _rowShare(r),
                ),
              if (widget.failure == null && widget.loading)
                for (var r = 0; r < widget.loadingRows; r++)
                  _loadingRow(
                    p,
                    r,
                    last: r == widget.loadingRows - 1,
                    coarse: coarse,
                  ),
            ],
          ),
        ),
      ),
    );

    final failure = widget.failure;
    assert(() {
      if (failure == null) _failureRefused = false;
      return true;
    }(), 'clears the failure label check in debug builds only');
    final empty = widget.empty;
    final content = !_rowsHidden && rows.isEmpty && empty != null
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              table,
              KeyedSubtree(
                key: const ValueKey('cloudyTableEmpty'),
                child: CloudyOpaqueGround(kind: _seatKind(empty), child: empty),
              ),
            ],
          )
        : table;

    // The scroll-edge fade masks the whole wrap, its surface included, so the
    // edge with more behind it fades to what lies under the table. The seat
    // takes no scroll, so it sits outside the mask.
    final wrap = _WrapSeat(
      borderRadius: CloudyRadii.allR2,
      seat: failure == null
          ? null
          : KeyedSubtree(
              key: const ValueKey('cloudyTableFailure'),
              child: CloudyOpaqueGround(
                kind: _seatKind(failure),
                child: _failureSeat(failure),
              ),
            ),
      wrap: CloudyScrollFade(
        axis: Axis.horizontal,
        // The card line's arcs lie in the wrap's corners: the fade stays
        // inside the radius, so the line keeps its corners as it keeps its
        // straight edges.
        borderRadius: CloudyRadii.allR2,
        child: Container(
          key: const ValueKey('cloudyTableWrap'),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: p.surface1,
            borderRadius: CloudyRadii.allR2,
            // `box-shadow: 0 0 0 1px var(--card-line)`: no elevation, no lit
            // edge.
            boxShadow: [p.cardLine],
          ),
          // `.table-wrap { overflow-x: auto }`: a too-wide table scrolls in
          // its own box, never the page, from its start edge, the right under
          // RTL.
          child: Scrollable(
            controller: _scroll,
            axisDirection: _axisDirection,
            viewportBuilder: (context, position) => _TableViewport(
              offset: position,
              axisDirection: _axisDirection,
              child: content,
            ),
          ),
        ),
      ),
    );
    // The loading status spans the wrap outside its scroll, so no horizontal
    // offset takes it out of the tree and no row count leaves it without a
    // rect. It paints under the wrap: Android's semantics hit test walks the
    // nodes painted last first and falls back to one under them only when
    // none above is focusable, so a touch on a header control or a plain
    // header's label stays theirs, and a touch on the skeleton rows or on
    // header space beside a sort control, before it or past it, reads the
    // status, which names the whole table while it loads.
    final loadingLabel = widget.loadingLabel.trim();
    final loadingShown = failure == null && widget.loading;
    assert(() {
      if (!loadingShown || loadingLabel.isNotEmpty) {
        _loadingRefused = false;
      } else if (!_loadingRefused) {
        // Reported once until resolved, and reported rather than thrown, as
        // the failure label is.
        _loadingRefused = true;
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: FlutterError.fromParts([
              ErrorSummary('CloudyDataTable: loadingLabel is blank.'),
              ErrorDescription(
                'The table announces its loading state as a status that '
                'loadingLabel names; a blank one names nothing, so the table '
                'seats no status while it loads.',
              ),
              ErrorHint(
                'Pass loadingLabel, the text the loading status speaks, or '
                "leave it out for the default 'Loading'.",
              ),
            ]),
            stack: StackTrace.current,
            library: 'cloudy_xui',
          ),
        );
      }
      return true;
    }(), 'checks the loading label in debug builds only');
    return Stack(
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(
          child: loadingShown && loadingLabel.isNotEmpty
              ? _LoadAnnouncement(
                  role: SemanticsRole.status,
                  label: loadingLabel,
                  child: const SizedBox.expand(
                    key: ValueKey('cloudyTableLoadStatus'),
                  ),
                )
              : const SizedBox.shrink(),
        ),
        wrap,
      ],
    );
  }

  /// Whether the blank loading label now shown was reported, so it reports
  /// once until a label replaces it or loading stops.
  bool _loadingRefused = false;

  /// Whether the unlabelled failure now seated was reported, so it reports
  /// once until a label or a callout replaces it.
  bool _failureRefused = false;

  /// The failure under the table's alert, its one announcement. The alert
  /// speaks a set text, never what the failure's nodes merge into it: text
  /// under a node of its own (a tappable card, a `Semantics` container) never
  /// reaches the region above it. The failure keeps a node of its own beside
  /// the label, and a callout keeps its text out, so a reader walking the
  /// table meets the callout's text once.
  Widget _failureSeat(Widget failure) {
    final callout = failure is CloudyCallout ? failure : null;
    // What the callout reads as its text: its title (never a strip's), its
    // body and the detail after it, each trimmed and dropped when blank; a
    // callout with none counts as text-less, as any other widget does.
    final own = callout?.spokenLines.join('\n') ?? '';
    // A blank label is a missing one, as a blank callout is text-less.
    final label = widget.failureLabel?.trim();
    final spoken = own.isNotEmpty
        ? own
        : (label == null || label.isEmpty ? null : label);
    assert(() {
      if (spoken != null) {
        _failureRefused = false;
      } else if (!_failureRefused) {
        // Reported once until resolved, and reported rather than thrown, as
        // the one-control check in hit_area.dart does.
        _failureRefused = true;
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: FlutterError.fromParts([
              ErrorSummary(
                'CloudyDataTable: this failure has no failureLabel.',
              ),
              if (callout == null) ...[
                ErrorDescription(
                  "The table reads its failure alert's text only from a "
                  'CloudyCallout failure; this failure is a '
                  '${failure.runtimeType}.',
                ),
                ErrorHint(
                  'Pass failureLabel, the text the failure alert speaks, or '
                  'pass the failure as a CloudyCallout.',
                ),
              ] else if (callout.strip) ...[
                // A strip refuses a title, so its body is all it can say.
                ErrorDescription(
                  "The table reads a strip failure's alert text from its "
                  'body, then its detail; this strip has a blank body.',
                ),
                ErrorHint(
                  'Pass failureLabel, the text the failure alert speaks, or '
                  'give the strip a body.',
                ),
              ] else ...[
                ErrorDescription(
                  "The table reads its failure alert's text only from a "
                  "CloudyCallout failure's title and body; this CloudyCallout "
                  'has neither.',
                ),
                ErrorHint(
                  'Pass failureLabel, the text the failure alert speaks, or '
                  'give the callout a title or a body.',
                ),
              ],
            ]),
            stack: StackTrace.current,
            library: 'cloudy_xui',
          ),
        );
      }
      return true;
    }(), 'checks the failure label in debug builds only');
    return _LoadAnnouncement(
      role: SemanticsRole.alert,
      label: spoken,
      // A node of its own only once there is a label to keep clear, and the
      // same widget either way, so a label arriving or leaving keeps the
      // failure's state. With no label, the failure's merged text is the most
      // the alert can speak.
      child: Semantics(
        container: spoken != null,
        child: CloudyAnnouncementOwner(
          speaks: failure is CloudyCallout ? failure : null,
          child: failure,
        ),
      ),
    );
  }

  /// A row seat's ground: a bare callout fills the cell edge to edge, as the
  /// web's borderless `tr.table-empty td` does, while content a wrapper holds
  /// sits inside the wrap's card line and keeps its own corner.
  CloudyGroundKind _seatKind(Widget seat) =>
      seat is CloudyCallout ? CloudyGroundKind.cell : CloudyGroundKind.card;

  /// The rest ground: the wrap's own surface at alpha 0, so a tint fades in
  /// without passing through black.
  Color _rest(CloudyPalette p) => p.surface1.withValues(alpha: 0);

  /// A row's tint: selection outranks hover; null at rest.
  Color? _groundOf(CloudyPalette p, Object key) {
    if (_selectable && widget.selected.contains(key)) {
      return CloudyMix.rowSelected(p);
    }
    return _hoveredRow == key ? p.surface2 : null;
  }

  /// A row's decoration. Grounds paint once per row, never per cell: cells
  /// meet at fractional x, where per-cell fills leave antialiased seams. The
  /// line under the row takes no layout, so its cells reserve the pixel.
  /// Both fade by [share], or a fading row's tint and rule would stand at
  /// full strength under cells at none.
  BoxDecoration _rowDecoration(
    CloudyPalette p,
    Color ground, {
    required bool line,
    double share = 1,
  }) => BoxDecoration(
    color: ground.withValues(alpha: ground.a * share),
    border: line
        ? Border(
            bottom: BorderSide(
              color: p.lineSoft.withValues(alpha: p.lineSoft.a * share),
            ),
          )
        : null,
  );

  // Each header and body cell is a `TableCell`, a node of the cell role: for
  // a cell's node of any other role `RenderTable` builds a cell node of its
  // own and reads the content node's left edge as cell-relative whenever it
  // lies under the cell's width, so a cell's node moved right by its column's
  // left edge wherever that edge sits nearer the table's start than the
  // column is wide (any column after the 40px select column). Skeleton cells
  // hold no node and take none.
  TableRow _headRow(
    CloudyPalette p, {
    required bool dark,
    required bool coarse,
    required bool headWraps,
  }) {
    final dead = _liveKeys.isEmpty;
    return TableRow(
      decoration: _rowDecoration(p, dark ? p.well : p.surface2, line: true),
      children: [
        if (_selectable)
          TableCell(
            child: _SelectTarget(
              value: _allValue,
              label: widget.selectAllLabel,
              onToggle: dead ? null : _toggleAll,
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
                  onToggle: dead ? null : _toggleAll,
                  holdsFocus: true,
                ),
              ),
            ),
          ),
        for (var c = 0; c < widget.columns.length; c++)
          TableCell(
            child: _CellBox(
              cellKey: ValueKey(('cloudyTableHead', c)),
              line: true,
              numeric: widget.columns[c].numeric,
              inset: CloudySpace.s4,
              center: false,
              child: _headContent(p, c, coarse: coarse, headWraps: headWraps),
            ),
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
      return _HeadLabel(
        label: column.label,
        color: p.text3,
        wraps: headWraps,
        numeric: column.numeric,
      );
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
    required double share,
  }) {
    final selectable = _selectable;
    final selected = selectable && widget.selected.contains(row.key);
    final toggle = selectable && row.selectable
        ? () => _toggleRow(row.key)
        : null;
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
      onTap: toggle,
      share: share,
      child: child,
    );
    return TableRow(
      key: ValueKey(('cloudyTableRow', row.key)),
      decoration: _rowDecoration(p, ground, line: !last, share: share),
      children: [
        if (selectable)
          TableCell(
            child: _SelectTarget(
              value: selected,
              label: row.selectLabel ?? 'Select row',
              onToggle: toggle,
              focusable: row.selectable,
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
          ),
        for (var c = 0; c < widget.columns.length; c++)
          TableCell(
            child: cell(c, row.cells[c], numeric: widget.columns[c].numeric),
          ),
      ],
    );
  }

  TableRow _loadingRow(
    CloudyPalette p,
    int row, {
    required bool last,
    required bool coarse,
  }) {
    return TableRow(
      decoration: _rowDecoration(p, _rest(p), line: !last),
      children: [
        if (_selectable)
          _CellBox(
            cellKey: ValueKey((
              'cloudyTableCell',
              ('cloudyTableLoading', row),
              -1,
            )),
            line: !last,
            numeric: false,
            inset: CloudySpace.s3,
            center: true,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: coarse ? CloudyControls.minTarget : 0,
              ),
            ),
          ),
        for (var c = 0; c < widget.columns.length; c++)
          _LoadingCell(row: row, column: c, p: p, line: !last),
      ],
    );
  }
}

/// Every tinted row's ground by row key, the live rest ground, and the keys
/// fresh to the table. Equal by tints and rest, blind to [fresh].
@immutable
class _Grounds {
  /// Constructs the ground map.
  // ignore: unnecessary_type_name_in_constructor
  const _Grounds(this.colors, {required this.rest, required this.fresh});

  final Map<Object, Color> colors;
  final Color rest;

  /// Keys with no row in the build before: they land on their target with no
  /// transition, tinted or at rest.
  final Set<Object> fresh;

  @override
  bool operator ==(Object other) =>
      other is _Grounds &&
      other.rest == rest &&
      mapEquals(other.colors, colors);

  @override
  int get hashCode => Object.hash(
    rest,
    Object.hashAllUnordered(
      colors.entries.map((e) => Object.hash(e.key, e.value)),
    ),
  );
}

/// The grounds as one transition per row ([_RowGrounds]).
class _GroundsTween extends CssTween<_Grounds> {
  /// Constructs the tween.
  // ignore: unnecessary_type_name_in_constructor
  _GroundsTween({required super.end});

  @override
  CssProperty<_Grounds> property(CssClock clock, _Grounds value) =>
      _RowGrounds(clock, value);
}

/// Each row's ground its own transition, as each web `tr` runs its own
/// `background` transition: a hover moving on never restarts a row still
/// fading. A row new to the tints starts at the rest ground and one leaving
/// them ends there; a fresh key lands on its target; a row resting on the
/// rest ground holds no transition.
class _RowGrounds implements CssProperty<_Grounds> {
  /// Rests at [value].
  // ignore: unnecessary_type_name_in_constructor
  _RowGrounds(this._clock, _Grounds value) : _rest = value.rest {
    for (final e in value.colors.entries) {
      _rows[e.key] = _clock.color(e.value);
    }
  }

  final CssClock _clock;
  final Map<Object, CssTransition<Color?>> _rows = {};
  Color _rest;

  @override
  _Grounds get value => _Grounds(
    {for (final e in _rows.entries) e.key: e.value.value!},
    rest: _rest,
    fresh: const {},
  );

  @override
  void retarget(_Grounds target, Duration duration, Curve curve) {
    final before = _rest;
    _drop(before);
    _rest = target.rest;
    for (final key in {..._rows.keys, ...target.colors.keys}) {
      final goal = target.colors[key] ?? _rest;
      final row = _rows[key];
      if (target.fresh.contains(key)) {
        if (row != null) {
          row.land(goal);
        } else if (goal != _rest) {
          _rows[key] = _clock.color(goal);
        }
        continue;
      }
      (row ?? (_rows[key] = _clock.color(before))).retarget(
        goal,
        duration,
        curve,
      );
    }
    _drop(_rest);
  }

  /// Drops every row resting on [rest].
  void _drop(Color rest) => _rows.removeWhere((_, row) {
    final done = !row.running && row.target == rest;
    if (done) _clock.remove(row);
    return done;
  });
}

/// A column's widths the last time the table laid out its rows.
class _HeldWidths {
  double min = 0;
  double max = 0;
}

/// A content column: at least its longest word, at most its widest line, and
/// it takes the table's spare width in proportion to that widest line, the
/// way an auto-layout table hands out its excess. A nowrap header (unless
/// [headWraps]) has no word break, so the column is at least its header's
/// whole line, a sort glyph included. While [hold] is on the rows are out of
/// the table and their widths stand in, so the columns stay where the rows
/// put them.
class _ContentColumnWidth extends TableColumnWidth {
  /// Constructs the column width.
  // ignore: unnecessary_type_name_in_constructor
  const _ContentColumnWidth(
    this.held, {
    required this.hold,
    required this.headWraps,
  });

  final _HeldWidths held;
  final bool hold;
  final bool headWraps;

  @override
  double minIntrinsicWidth(Iterable<RenderBox> cells, double containerWidth) {
    // The header is the table's first row, so the column's first cell.
    final width = cells.indexed.fold<double>(
      0,
      (w, e) => math.max(
        w,
        e.$1 == 0 && !headWraps
            ? e.$2.getMaxIntrinsicWidth(double.infinity)
            : e.$2.getMinIntrinsicWidth(double.infinity),
      ),
    );
    return hold ? math.max(width, held.min) : held.min = width;
  }

  @override
  double maxIntrinsicWidth(Iterable<RenderBox> cells, double containerWidth) {
    final width = cells.fold<double>(
      0,
      (w, c) => math.max(w, c.getMaxIntrinsicWidth(double.infinity)),
    );
    return hold ? math.max(width, held.max) : held.max = width;
  }

  @override
  double? flex(Iterable<RenderBox> cells) {
    final widest = maxIntrinsicWidth(cells, double.infinity);
    return widest > 0 ? widest : null;
  }
}

/// The `.table-wrap` scrollport: lays the table out at the wrap's width, or
/// at the table's own minimum width when that is wider, and scrolls the
/// overflow horizontally inside the wrap, from the table's start edge along
/// [axisDirection]. It reads its own constraints, so it answers intrinsic
/// queries (a `LayoutBuilder` here cannot).
class _TableViewport extends SingleChildRenderObjectWidget {
  /// Constructs the viewport.
  // ignore: unnecessary_type_name_in_constructor
  const _TableViewport({
    required this.offset,
    required this.axisDirection,
    required Widget super.child,
  });

  final ViewportOffset offset;

  /// [AxisDirection.right] scrolls from the left edge, [AxisDirection.left]
  /// from the right.
  final AxisDirection axisDirection;

  @override
  SingleChildRenderObjectElement createElement() => _TableViewportElement(this);

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderTableViewport(offset, axisDirection);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderTableViewport renderObject,
  ) {
    renderObject
      ..offset = offset
      ..axisDirection = axisDirection;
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
  _RenderTableViewport(this._offset, this._axisDirection);

  ViewportOffset _offset;
  AxisDirection _axisDirection;

  /// The horizontal scroll position.
  ViewportOffset get offset => _offset;

  set offset(ViewportOffset value) {
    if (value == _offset) return;
    if (attached) _offset.removeListener(markNeedsPaint);
    _offset = value;
    if (attached) _offset.addListener(markNeedsPaint);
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
    _offset.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _offset.removeListener(markNeedsPaint);
    super.detach();
  }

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
    final floor = child.getMinIntrinsicWidth(double.infinity);
    final width = constraints.hasBoundedWidth
        ? math.max(constraints.maxWidth, floor)
        : child.getMaxIntrinsicWidth(double.infinity);
    // No height bound: a parent too short clips at the wrap.
    child.layout(BoxConstraints.tightFor(width: width), parentUsesSize: true);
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
    if (_overflows) {
      _clip.layer = context.pushClipRect(
        needsCompositing,
        offset,
        Offset.zero & size,
        (context, offset) => context.paintChild(child, offset + _paintOffset),
        oldLayer: _clip.layer,
      );
    } else {
      context.paintChild(child, offset + _paintOffset);
    }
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
    final child = this.child;
    if (target is! RenderBox || child == null) {
      return RevealedOffset(offset: _offset.pixels, rect: rect);
    }
    final bounds = MatrixUtils.transformRect(
      target.getTransformTo(child),
      rect,
    );
    // The leading edge alignment 0 meets is the scroll's start edge.
    final leading = axisDirectionIsReversed(_axisDirection)
        ? child.size.width - bounds.right
        : bounds.left;
    final scroll = leading - (size.width - bounds.width) * alignment;
    return RevealedOffset(
      offset: scroll,
      rect: bounds.shift(Offset(_contentX(scroll), 0)),
    );
  }
}

/// The wrap with the seat under its table: the failure at the wrap's width,
/// inside the wrap's rounded box, taking no scroll. The seat paints after the
/// wrap, outside its scroll-edge fade, so no fade window reaches the seat's
/// edges: nothing lies behind them. The wrap lays out at the table's height,
/// then at the table's plus the seat's, so its surface spans both. It reads
/// its own constraints, so it answers intrinsic queries.
class _WrapSeat extends MultiChildRenderObjectWidget {
  /// Constructs the wrap and its seat.
  // ignore: unnecessary_type_name_in_constructor
  _WrapSeat({
    required Widget wrap,
    required Widget? seat,
    required this.borderRadius,
  }) : super(children: [wrap, ?seat]);

  /// The wrap's corners, which clip the seat as the wrap clips the table.
  final BorderRadius borderRadius;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderWrapSeat(borderRadius);

  @override
  void updateRenderObject(BuildContext context, _RenderWrapSeat renderObject) {
    renderObject.borderRadius = borderRadius;
  }
}

class _WrapSeatParentData extends ContainerBoxParentData<RenderBox>;

class _RenderWrapSeat extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _WrapSeatParentData> {
  /// Constructs the render box.
  // ignore: unnecessary_type_name_in_constructor
  _RenderWrapSeat(this._borderRadius);

  BorderRadius _borderRadius;

  BorderRadius get borderRadius => _borderRadius;
  set borderRadius(BorderRadius value) {
    if (value == _borderRadius) return;
    _borderRadius = value;
    markNeedsPaint();
  }

  RenderBox get _wrap => firstChild!;

  RenderBox? get _seat => childCount > 1 ? lastChild : null;

  Offset _offsetOf(RenderBox child) =>
      (child.parentData! as _WrapSeatParentData).offset;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _WrapSeatParentData) {
      child.parentData = _WrapSeatParentData();
    }
  }

  @override
  double computeMinIntrinsicWidth(double height) => math.max(
    _wrap.getMinIntrinsicWidth(height),
    _seat?.getMinIntrinsicWidth(height) ?? 0,
  );

  @override
  double computeMaxIntrinsicWidth(double height) => math.max(
    _wrap.getMaxIntrinsicWidth(height),
    _seat?.getMaxIntrinsicWidth(height) ?? 0,
  );

  @override
  double computeMinIntrinsicHeight(double width) =>
      _wrap.getMinIntrinsicHeight(width) +
      (_seat?.getMinIntrinsicHeight(width) ?? 0);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _wrap.getMaxIntrinsicHeight(width) +
      (_seat?.getMaxIntrinsicHeight(width) ?? 0);

  @override
  void performLayout() {
    final wrap = _wrap;
    final seat = _seat;
    if (seat == null) {
      wrap.layout(constraints, parentUsesSize: true);
      size = wrap.size;
      return;
    }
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
    (seat.parentData! as _WrapSeatParentData).offset = Offset(0, tableHeight);
    size = constraints.constrain(
      Size(wrap.size.width, tableHeight + seat.size.height),
    );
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
    if (seat == null) {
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
        seat != null &&
        _clipPath().contains(position) &&
        result.addWithPaintOffset(
          offset: _offsetOf(seat),
          position: position,
          hitTest: (result, transformed) =>
              seat.hitTest(result, position: transformed),
        );
    // The wrap is hit under a seat hit too: the web's failure row sits inside
    // the scroller, so a drag starting on the seat still scrolls the table,
    // while the seat's own controls, hit first, keep their taps and cursor.
    // The table never reaches under the seat.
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
      // `.num-col { text-align: right }` is physical: a numeric cell keeps
      // the right edge under right-to-left text too.
      alignment: center
          ? Alignment.center
          : numeric
          ? Alignment.centerRight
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
    required this.numeric,
  });

  final String label;
  final Color color;
  final bool wraps;
  final bool numeric;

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
        // `th.num-col { text-align: right }`, physical in either direction:
        // a wrapped label's lines all end at the right.
        textAlign: numeric ? TextAlign.right : null,
        style: _capsStyle(context, color),
      ),
    );
  }
}

/// A sortable header: `.th-sort`, the label and the fixed glyph box 6px
/// apart (the glyph first on a numeric column, as `th.num-col .th-sort
/// { flex-direction: row-reverse }` lays it: left of the label under
/// left-to-right text, on the right edge under right-to-left). On a fine
/// pointer the button carries no floor: at the default text scale the 14px
/// glyph box is its height (a scaled label can outgrow it), so
/// the row reads 34.5 on the web (35 here), or the select box's 36.5 (37)
/// beside the select column. On a coarse one it carries the 44px floor, at
/// least 44 wide too.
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
            final label = TweenAnimationBuilderPreserved<Color?>(
              tween: ColorTween(end: hovered ? p.text : p.text3),
              duration: CloudyMotion.tint,
              curve: CloudyMotion.standard,
              builder: (context, color, _) => _HeadLabel(
                label: widget.label,
                color: color!,
                wraps: widget.wraps,
                numeric: widget.numeric,
              ),
            );
            final children = [
              // `.th-sort` is an inline flex whose label shrinks and wraps
              // under the 720px rule while the glyph keeps its box.
              if (widget.wraps) Flexible(child: label) else label,
              const SizedBox(width: 6),
              _SortIcon(
                column: widget.column,
                direction: widget.direction,
                color: glyph,
              ),
            ];
            final floor = widget.coarse ? CloudyControls.minTarget : 0.0;
            // A numeric header's content packs to the physical right of a
            // button wider than it (the coarse 44px floor) in either
            // direction, as the cell does.
            final rightEdge = Directionality.of(context) == TextDirection.ltr
                ? MainAxisAlignment.end
                : MainAxisAlignment.start;
            return cloudyFocusRing(
              focused: focused,
              accent: p.accent,
              radius: 0,
              keyline: p.bg,
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: floor, minWidth: floor),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: widget.numeric
                      ? rightEdge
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
/// box's label, state and tap, is focusable (a non-selectable row's is not),
/// and reads focused while the box holds keyboard focus; a tap anywhere
/// inside the cell toggles the box. The target owns the box's focus node, so
/// the node and the box agree. An inert target reads disabled and offers no
/// tap and no focus action.
class _SelectTarget extends StatefulWidget {
  /// Constructs the select target.
  // ignore: unnecessary_type_name_in_constructor
  const _SelectTarget({
    required this.value,
    required this.label,
    required this.onToggle,
    required this.builder,
    this.focusable = true,
  });

  final bool? value;
  final String label;

  /// Null leaves the target inert.
  final VoidCallback? onToggle;

  /// Whether the node reads focusable to a screen reader; false for a
  /// non-selectable row. The box decides the keyboard stop, so the two are
  /// set together.
  final bool focusable;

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
    final inert = widget.onToggle == null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: widget.onToggle,
      child: Semantics(
        container: true,
        checked: widget.value ?? false,
        mixed: widget.value == null ? true : null,
        enabled: !inert,
        focusable: widget.focusable,
        // any non-null `focused` marks the node focusable
        focused: widget.focusable ? _focusNode.hasFocus : null,
        label: widget.label,
        onTap: widget.onToggle,
        onFocus: inert ? null : _focusNode.requestFocus,
        child: widget.builder(_focusNode),
      ),
    );
  }
}

/// A `.cell-select` box: the shipped CloudyCheckbox, centred in its cell, out
/// of the semantics tree (its cell's node announces it and mirrors its
/// focus) and taking keyboard focus on the cell's node. A null [onToggle] is
/// the disabled box: no tap, no key, no haptic. It refuses focus and drops
/// what it holds, out of the tab order like the web's disabled row input,
/// unless [holdsFocus], where it stays a keyboard stop like the web's
/// `aria-disabled` select-all.
class _SelectBox extends StatelessWidget {
  /// Constructs the select box.
  // ignore: unnecessary_type_name_in_constructor
  const _SelectBox({
    required this.value,
    required this.coarse,
    required this.focusNode,
    required this.onToggle,
    this.holdsFocus = false,
  });

  final bool? value;
  final bool coarse;
  final FocusNode focusNode;
  final VoidCallback? onToggle;

  /// Whether the disabled box keeps focus; fixed for a box's life, as the
  /// box reads it without a dependency.
  final bool holdsFocus;

  @override
  Widget build(BuildContext context) {
    final toggle = onToggle;
    final box = CloudyCheckbox(
      value: value,
      onChanged: toggle == null ? null : (_) => toggle(),
      focusNode: focusNode,
      // out of the semantics tree; the cell's node carries the name
      semanticLabel: '',
    );
    return ExcludeSemantics(
      child: ConstrainedBox(
        // `.checkbox-label { min-height: var(--ctl-lg) }` under a coarse
        // pointer.
        constraints: BoxConstraints(
          minHeight: coarse ? CloudyControls.minTarget : 0,
        ),
        child: Center(
          widthFactor: 1,
          child: holdsFocus ? CloudyFocusWhileDisabled(child: box) : box,
        ),
      ),
    );
  }
}

TextStyle _bodyStyle(CloudyPalette p) =>
    CloudyType.sm.copyWith(height: 1.55, color: p.text2);

/// A skeleton row's cell: a `.skeleton` block on a text cell's line box, so
/// the row holds a text row's height. The block fills the column and adds
/// nothing to its width.
class _LoadingCell extends StatelessWidget {
  /// Constructs the loading cell.
  // ignore: unnecessary_type_name_in_constructor
  const _LoadingCell({
    required this.row,
    required this.column,
    required this.p,
    required this.line,
  });

  final int row;
  final int column;
  final CloudyPalette p;
  final bool line;

  @override
  Widget build(BuildContext context) {
    return _CellBox(
      cellKey: ValueKey((
        'cloudyTableCell',
        ('cloudyTableLoading', row),
        column,
      )),
      line: line,
      numeric: false,
      inset: CloudySpace.s4,
      center: false,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Text('', style: _bodyStyle(p)),
          const CloudySkeleton(width: double.infinity, height: 14),
        ],
      ),
    );
  }
}

/// A load state's announcement: the role node over a live region, as
/// `CloudyCallout`'s page notice is, since the framework rejects a role and
/// a live region on one node and only the live region announces on iOS and
/// Android.
class _LoadAnnouncement extends StatelessWidget {
  /// Constructs the announcement.
  // ignore: unnecessary_type_name_in_constructor
  const _LoadAnnouncement({
    required this.role,
    required this.child,
    this.label,
  });

  final SemanticsRole role;

  /// The text the region speaks, with whatever [child] merges into it; null
  /// speaks only what [child] merges.
  final String? label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    role: role,
    child: Semantics(
      container: true,
      liveRegion: true,
      label: label,
      child: child,
    ),
  );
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
    required this.share,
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

  /// How far the row has faded in.
  final double share;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final base = _bodyStyle(p);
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
        textAlign: numeric ? TextAlign.right : TextAlign.start,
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
      child: CloudyTableCellFade(
        opacity: share,
        // Mounted whether or not the row takes a tap, so a row whose
        // `selectable` flips keeps its cells' state and focus.
        child: GestureDetector(
          behavior: tap == null
              ? HitTestBehavior.deferToChild
              : HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: tap,
          child: cell,
        ),
      ),
    );
  }
}

/// A cell's share of its row's fade. Internal, read by the table's tests. It
/// stands in for `Opacity`, which holds a layer at every opacity above 0 and
/// so one per cell for a table's life; this one paints straight at full
/// opacity. Its child stays in the semantics tree and takes hits at any
/// opacity: a row waiting out its delay is still in the page.
class CloudyTableCellFade extends SingleChildRenderObjectWidget {
  /// Constructs the cell fade.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyTableCellFade({
    required this.opacity,
    required super.child,
    super.key,
  });

  /// How far the cell has faded in, 0 to 1.
  final double opacity;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderCellFade(opacity);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderCellFade).opacity = opacity;
  }
}

class _RenderCellFade extends RenderProxyBox {
  /// Constructs the render fade.
  // ignore: unnecessary_type_name_in_constructor
  _RenderCellFade(this._opacity);

  double _opacity;

  /// How far the cell has faded in, 0 to 1.
  double get opacity => _opacity;

  set opacity(double value) {
    if (value == _opacity) return;
    final composited = alwaysNeedsCompositing;
    _opacity = value;
    if (composited != alwaysNeedsCompositing) markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  int get _alpha => Color.getAlphaFromOpacity(_opacity);

  // Only in flight, and declared then: an ancestor's clip takes its layer
  // form only for a child that says so, or this layer would slip out of it.
  @override
  bool get alwaysNeedsCompositing =>
      child != null && _alpha > 0 && _alpha < 255;

  @override
  bool paintsChild(RenderBox child) => _alpha > 0;

  @override
  void paint(PaintingContext context, Offset offset) {
    final alpha = _alpha;
    if (child == null || alpha == 0) {
      layer = null;
    } else if (alpha == 255) {
      layer = null;
      super.paint(context, offset);
    } else {
      layer = context.pushOpacity(
        offset,
        alpha,
        super.paint,
        oldLayer: layer as OpacityLayer?,
      );
    }
  }
}
