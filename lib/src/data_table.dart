// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// CloudyDataTable: rows and columns on one block, cut apart as the rows of any
// block are. Its names stay with it: those of the columns while the page
// scrolls through the rows, those of the rows while the table scrolls sideways.
//
// A row that changes its place goes there, one that comes or leaves fades, and
// the table's height goes with them: all of it on one spring, painted, so a
// press, a pick, a sort and a fade build nothing and lay out no row. A row that
// leaves stays in the table, without room, until it is out of sight.
//
// table_cells.dart draws what is in a cell, table_rows.dart where each stands,
// table_frame.dart the box round them; table_says.dart speaks, and
// table_reach.dart follows the keyboard.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/callout.dart';
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/keeper.dart';
import 'package:cloudy_xui/src/list_end.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/skeleton.dart';
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/table_cells.dart';
import 'package:cloudy_xui/src/table_frame.dart';
import 'package:cloudy_xui/src/table_reach.dart';
import 'package:cloudy_xui/src/table_rows.dart';
import 'package:cloudy_xui/src/table_says.dart';
import 'package:cloudy_xui/src/table_values.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:cloudy_xui/src/words_joined.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

export 'package:cloudy_xui/src/table_values.dart';

/// Things that are compared line by line: services and their numbers, files
/// and their sizes. For names and their values take a `CloudyInfoTable`; for a
/// list of things to open take a `CloudyBlock`.
///
/// ```dart
/// CloudyDataTable(
///   columns: const [
///     CloudyTableColumn(label: 'Service', sortKey: 'name'),
///     CloudyTableColumn(label: 'P99', numeric: true, sortKey: 'p99'),
///   ],
///   rows: [
///     for (final s in visible)
///       CloudyTableRow(key: s.name, cells: [Text(s.name), Text(s.p99)]),
///   ],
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
/// Sorting turns on with [onSortChanged] and a column's `sortKey`: a press on
/// the column's name sorts by it, and an arrow beside the name says so.
/// Selection turns on with [onSelectionChanged]. Select-all reads, adds and
/// removes the keys of this page's selectable rows
/// ([CloudyTableRow.selectable]) alone: on when every one of them is in
/// [selected], mixed when some are. Every other key in [selected], a
/// non-selectable row's included, stays as the app set it.
///
/// A table wider than its place scrolls sideways, and the side with more behind
/// it is cut off square instead of ending round. The first column names the
/// row: it stays in sight then, as long as it leaves the others half of the
/// place. In a page that scrolls the names of the columns stay in sight too,
/// for as long as rows are.
///
/// Rows are known by their [CloudyTableRow.key]: one that a sort or a filter
/// gives another place goes there, one that is new comes up in its place.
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

  /// Reports the sort a press on a column's name asks for; null leaves every
  /// name plain.
  final ValueChanged<CloudyTableSort>? onSortChanged;

  /// The selected row keys.
  final Set<Object> selected;

  /// Reports the next selection; non-null adds the selection column.
  final ValueChanged<Set<Object>>? onSelectionChanged;

  /// The select-all box's accessible name.
  final String selectAllLabel;

  /// Seated under the header when [rows] is empty and neither [failure] nor
  /// [loading] stands: a `CloudyEmptyState`. It takes the table's width and no
  /// scroll, and lays out at its own height, so an `Expanded` here throws.
  final Widget? empty;

  /// Whether placeholder rows stand in for [rows] and [empty]. The select
  /// column keeps its width, empty, and the rows fade in over the
  /// placeholders once they are there.
  final bool loading;

  /// How many placeholder rows a first [loading] draws, 5 by default; never
  /// negative. A table that loads again keeps the rows it showed instead.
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
  /// It takes the table's width and no scroll, so it stays in view at any
  /// offset while the header scrolls above it.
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

  /// A value whose change lets the rows that are new come one after the other
  /// instead of together: `(sort, pageIndex)`. Rows that were there keep their
  /// place or go to a new one whatever it says. Change it in the build that
  /// shows the fresh rows or raises [loading]: a change while [failure] or
  /// [loading] stands counts once the rows show. Compared with `==`, so a list
  /// inside the value compares by identity. Under reduced motion they come
  /// together.
  final Object? rowsIn;

  bool get _picks => onSelectionChanged != null;

  /// Whether something else stands in place of [rows].
  bool get _hides => failure != null || loading;

  List<CloudyTableRow> get _shown => _hides ? const [] : rows;

  /// The keys select-all reads and changes.
  Iterable<Object> get _pickable =>
      _shown.where((row) => row.selectable).map((row) => row.key);

  /// What the box over all rows says: all of them, none, or null for some.
  bool? get _pickedAll {
    final keys = _pickable.toList();
    final picked = keys.where(selected.contains).length;
    if (picked == 0) return false;
    return picked == keys.length ? true : null;
  }

  /// What stands in the body, by what each row is known by.
  Map<Object, _Standing> _body([int? waits]) {
    if (failure != null) return const {};
    final count = waits ?? loadingRows;
    return {
      if (loading)
        for (var i = 0; i < count; i++) _waits(i): _Standing(null, i, of: count)
      else
        for (final (i, row) in rows.indexed)
          row.key: _Standing(row, i, of: rows.length),
    };
  }

  @override
  State<CloudyDataTable> createState() => _CloudyDataTableState();
}

/// A row and its place among the others; no row is one that is waited for.
class _Standing {
  const _Standing(this.row, this.index, {required int of})
    : last = index == of - 1;

  final CloudyTableRow? row;
  final int index;
  final bool last;

  Object get key => row?.key ?? _waits(index);
}

/// What the row that is waited for at [index] is known by.
(String, int) _waits(int index) => ('cloudyTableLoading', index);

/// What the header is known by, among the keys of the app.
const String _headKey = 'cloudyTableHead';

/// The column of the boxes, before the first of the app's.
const int _boxes = -1;

class _CloudyDataTableState extends State<CloudyDataTable>
    with TickerProviderStateMixin {
  // Page storage keeps its place when the table comes back.
  final ScrollController _scroll = ScrollController();
  late final CloudyTableReach _reach;
  late final CloudyKeeper _keeper = CloudyKeeper(() => context);
  late final CloudyTableStage _stage;

  AxisDirection _way = AxisDirection.right;

  /// Whether the words of this failure were asked for. The failure fades after
  /// it is gone, and what stands in its place next is another one.
  final CloudyTableAsks _asks = CloudyTableAsks();

  /// How each row on show stands, by its key.
  final Map<Object, CloudyRowTone> _tones = {};

  /// How wide each column was, by its place and its name: another set of
  /// columns starts anew.
  Map<(int, String), CloudyHeldWidths> _widths = {};

  /// The rows on their way out, and whether the column of the boxes is.
  List<_Standing> _leaving = const [];
  bool _boxesLeave = false;

  /// Whether a new [CloudyDataTable.rowsIn] still waits for rows to show, and
  /// whether those of this build come one after the other.
  bool _owed = false;
  bool _inTurn = false;

  List<double>? _held;
  late Map<Object, _Standing> _stood;

  bool get _boxed => widget._picks || _boxesLeave;
  bool get _leaves => _leaving.isNotEmpty || _boxesLeave;

  @override
  void initState() {
    super.initState();
    _stage = CloudyTableStage(this);
    _stage.clock.addListener(_arrived);
    _keeper.watch();
    _reach = CloudyTableReach(_scroll);
    _keepWidths();
    _stood = widget._body();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Another text size or direction puts everything in its place at once;
    // reading the size here is what brings its change here.
    MediaQuery.maybeTextScalerOf(context);
    _stage.fresh = false;
    final way = textDirectionToAxisDirection(Directionality.of(context));
    if (way != _way && _scroll.hasClients) _startOver(_scroll.position);
    _way = way;
  }

  // A table that turns round begins at its new start. That happens in a build,
  // where a notification would reach an app that sets its state on one, so the
  // place moves without one; what still runs on the old way ends once the frame
  // is done.
  void _startOver(ScrollPosition position) {
    position.correctPixels(0);
    final kept = position.context.storageContext;
    PageStorage.maybeOf(kept)?.writeState(kept, position.pixels);
    if (!position.isScrollingNotifier.value) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients) _scroll.jumpTo(0);
    });
  }

  @override
  void didUpdateWidget(CloudyDataTable oldWidget) {
    super.didUpdateWidget(oldWidget);
    _keepWidths();
    if (!widget.loading) {
      _held = null;
    } else if (!oldWidget.loading) {
      final stood = _stage.heights;
      _held =
          oldWidget.failure == null &&
              oldWidget.rows.isNotEmpty &&
              stood.length >= oldWidget.rows.length
          ? stood.sublist(0, oldWidget.rows.length)
          : null;
    }
    final told =
        widget.rowsIn != null && (_owed || widget.rowsIn != oldWidget.rowsIn);
    _owed = told || (oldWidget._hides && !widget._hides);
    _inTurn = _owed && !widget._hides;
    if (_inTurn) _owed = false;
    _stage
      ..fresh = true
      ..travels = !cloudyReduceMotion(context);
    _boxesLeave = !widget._picks && (_boxesLeave || oldWidget._picks);
    if (widget.failure == null) _asks.answered();
    final live = widget._body(_held?.length);
    _leaving = [
      // Rows of more or fewer cells have no place in this table any more.
      if (oldWidget.columns.length == widget.columns.length)
        for (final row in [..._leaving, ..._stood.values])
          if (!live.containsKey(row.key)) row,
    ];
    _stood = live;
    _headTones();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _stage.fresh = false;
      if (!_leaves) return;
      _reach.drop();
      _letGo();
    });
  }

  @override
  void dispose() {
    _reach.dispose();
    _scroll.dispose();
    _keeper.rest();
    _stage.dispose();
    for (final tone in _tones.values) {
      tone.dispose();
    }
    super.dispose();
  }

  void _keepWidths() {
    final kept = _widths;
    _widths = {
      for (final (c, column) in widget.columns.indexed)
        (c, column.label): kept[(c, column.label)] ?? CloudyHeldWidths(),
    };
  }

  // The rows that leave go once nothing moves any more.
  void _arrived() {
    if (_stage.clock.running || !_leaves) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _letGo());
  }

  void _letGo() {
    if (!mounted || _stage.clock.running || !_leaves) return;
    setState(() {
      _leaving = const [];
      _boxesLeave = false;
      _headTones();
    });
  }

  bool _picked(Object key) => widget._picks && widget.selected.contains(key);

  CloudyRowTone _toneOf(Object key) =>
      _tones[key] ??= CloudyRowTone(this, picked: _picked(key));

  // Sends every row on show to how it stands now, and lets go of those out of
  // sight.
  void _headTones() {
    final live = {for (final row in widget._shown) row.key};
    for (final MapEntry(:key, value: tone) in _tones.entries) {
      if (live.contains(key)) tone.pick(context, picked: _picked(key));
    }
    live.addAll(_leaving.map((row) => row.key));
    final gone = _tones.keys.where((key) => !live.contains(key)).toList();
    if (gone.isEmpty) return;
    final tones = [for (final key in gone) _tones.remove(key)!];
    // Their rows let go of them in this frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final tone in tones) {
        tone.dispose();
      }
    });
  }

  void _pick(Object key) {
    final next = {...widget.selected};
    if (!next.remove(key)) next.add(key);
    widget.onSelectionChanged!(next);
  }

  void _pickAll() {
    final CloudyDataTable(:selected, _pickable: keys, _pickedAll: all) = widget;
    widget.onSelectionChanged!(
      all ?? false
          ? selected.difference(keys.toSet())
          : selected.union(keys.toSet()),
    );
  }

  @override
  Widget build(BuildContext context) =>
      CloudyOpaqueGround(child: Builder(builder: _build));

  // On the opaque ground every tint mixes with it.
  Widget _build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final nested =
        CloudyGround.maybeOf(context) != null || CloudyCardGround.of(context);
    final corners = nested ? CloudyRadii.allNested : CloudyRadii.allBlock;
    final CloudyDataTable(:failure, :empty, :loading) = widget;
    final seat = failure ?? (_stood.isEmpty && !loading ? empty : null);
    return Stack(
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(
          child: CloudyTableLoads(
            loading: loading && failure == null,
            label: widget.loadingLabel,
          ),
        ),
        CloudyTableSeat(
          stage: _stage,
          keeper: _keeper,
          borderRadius: corners,
          seat: _buildSeat(p, seat, nested: nested),
          // The window has the table's corners, which would stay behind.
          wrap: CloudyListEnds(
            key: const ValueKey('cloudyTableWrap'),
            ends: CloudyEnds.none,
            child: Scrollable(
              controller: _scroll,
              axisDirection: _way,
              viewportBuilder: (context, position) => CloudyTableViewport(
                stage: _stage,
                offset: position,
                axisDirection: _way,
                corners: corners,
                child: CloudyGround(
                  tone: CloudyTone.plain,
                  nested: nested,
                  child: CloudyReadingOrder(
                    child: CloudyJoinedWords.table(
                      child: _buildRows(
                        p,
                        nested: nested,
                        seated: seat != null,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // What stands in place of the rows, or says that there are none: under the
  // header and no part of what scrolls sideways.
  Widget _buildSeat(CloudyPalette p, Widget? seat, {required bool nested}) {
    final failure = widget.failure;
    return CloudySwap(
      state: switch (seat) {
        null => null,
        _ when failure != null => 'failure',
        _ => 'empty',
      },
      child: seat == null
          ? const SizedBox.shrink()
          : ColoredBox(
              color: CloudyToneFills.of(
                CloudyTone.plain,
                p,
                nested: nested,
              ).rest,
              child: CloudyGround(
                tone: CloudyTone.plain,
                nested: nested,
                child: KeyedSubtree(
                  key: ValueKey(
                    failure == null ? 'cloudyTableEmpty' : 'cloudyTableFailure',
                  ),
                  child: CloudyOpaqueGround(
                    // A callout fills the place from edge to edge; one that
                    // something else holds keeps its own corners.
                    kind: seat is CloudyCallout
                        ? CloudyGroundKind.cell
                        : CloudyGroundKind.card,
                    child: failure == null
                        ? seat
                        : CloudyTableFails(
                            asks: _asks,
                            failure: failure,
                            label: widget.failureLabel,
                          ),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildRows(
    CloudyPalette p, {
    required bool nested,
    required bool seated,
  }) {
    final body = _stood.values.toList();
    final size = CloudyType.note.fontSize!;
    final grown = MediaQuery.textScalerOf(context).scale(size) / size;
    // The names of the columns are the first line of the block, no bar over it.
    final head = CloudyRowGround(
      palette: p,
      nested: nested,
      cut: seated || body.isNotEmpty,
    );
    return CloudyTableRows(
      stage: _stage,
      above: Scrollable.maybeOf(context, axis: Axis.vertical)?.position,
      columnIds: [
        if (_boxed) _boxes,
        for (var c = 0; c < widget.columns.length; c++) c,
      ],
      fromEnd: [
        if (_boxed) false,
        for (final column in widget.columns) column.numeric,
      ],
      widths: [
        if (_boxed) null,
        for (final (c, column) in widget.columns.indexed)
          _widths[(c, column.label)],
      ],
      name: _boxed ? 1 : 0,
      holds: widget.columns.length > 1,
      delays: [
        0,
        for (final row in body)
          if (_inTurn) _turn * math.min(row.index, _lastTurn) else 0,
        for (final _ in _leaving) 0,
      ],
      columnWidths: {
        if (_boxed) 0: const IntrinsicColumnWidth(),
        for (final (c, column) in widget.columns.indexed)
          c + (_boxed ? 1 : 0): CloudyContentColumnWidth(
            _widths[(c, column.label)]!,
            hold: widget._hides,
            readable: column.minWidth * grown + 2 * CloudyCellBox.beside,
          ),
      },
      children: [
        CloudyTableLine(ground: head, children: _headCells(head)),
        for (final row in body) _line(p, row, nested: nested),
        for (final row in _leaving) _line(p, row, nested: nested, leaves: true),
      ],
    );
  }

  // A row comes this many seconds after the one over it, up to the sixth.
  static const double _turn = 0.04;
  static const int _lastTurn = 5;

  // A cell is known by its row and its column, never by what the header says,
  // so what is in it keeps its state when either moves.
  static Widget _cell(
    Object row,
    int column, {
    required int at,
    required Widget child,
    bool leaves = false,
    bool speaks = true,
  }) {
    final words = CloudyJoinedWords.cell(
      row: at,
      column: column,
      leaves: leaves,
      child: child,
    );
    return CloudyTableCell(
      key: ValueKey((row, column)),
      leaving: leaves,
      child: speaks ? Semantics(role: SemanticsRole.cell, child: words) : words,
    );
  }

  // The header stands over the first of the rows.
  static const int _headAt = -1;

  static CloudyCellSide _side(CloudyTableColumn column) =>
      column.numeric ? CloudyCellSide.right : CloudyCellSide.start;

  List<Widget> _headCells(CloudyRowGround ground) {
    final cut = ground.cut;
    Widget cell(int column, Widget child) => _cell(
      _headKey,
      column,
      at: _headAt,
      leaves: column == _boxes && _boxesLeave,
      child: child,
    );
    final sorts = widget.onSortChanged;
    return [
      if (_boxed)
        cell(
          _boxes,
          CloudyCellPick(
            value: widget._pickedAll,
            label: widget.selectAllLabel,
            onToggle: widget._picks && widget._pickable.isNotEmpty
                ? _pickAll
                : null,
            holdsFocus: true,
            around: (box) => CloudyCellBox(
              key: const ValueKey((_headKey, _boxes)),
              side: CloudyCellSide.middle,
              cut: cut,
              pressed: true,
              child: box,
            ),
          ),
        ),
      for (final (c, column) in widget.columns.indexed)
        cell(c, switch (column.sortKey) {
          final key? when sorts != null => Padding(
            key: ValueKey((_headKey, c)),
            padding: EdgeInsets.only(bottom: cut ? CloudySpace.cut : 0),
            child: CloudyCellSorter(
              column.label,
              arrow: ValueKey(('cloudyTableSortIcon', c)),
              numeric: column.numeric,
              sort: widget.sort.directionOf(key),
              onPressed: () => sorts(widget.sort.next(key)),
            ),
          ),
          _ => CloudyCellHead(
            column.label,
            key: ValueKey((_headKey, c)),
            numeric: column.numeric,
            cut: cut,
          ),
        }),
    ];
  }

  CloudyTableLine _line(
    CloudyPalette p,
    _Standing standing, {
    required bool nested,
    bool leaves = false,
  }) {
    final _Standing(:key, :row, :last) = standing;
    final tone = row == null ? null : _toneOf(key);
    return CloudyTableLine(
      key: ValueKey(('cloudyTableRow', key)),
      ground: CloudyRowGround(
        palette: p,
        nested: nested,
        cut: !last,
        tone: tone,
      ),
      children: row == null
          ? _waitingCells(
              _waits(standing.index),
              standing.index,
              cut: !last,
              leaves: leaves,
            )
          : _cells(
              row,
              tone!,
              at: standing.index,
              cut: !last,
              leaves: leaves,
              nested: nested,
            ),
    );
  }

  List<Widget> _cells(
    CloudyTableRow row,
    CloudyRowTone tone, {
    required int at,
    required bool cut,
    required bool leaves,
    required bool nested,
  }) {
    final key = row.key;
    final pick = widget._picks && row.selectable && !leaves
        ? () => _pick(key)
        : null;
    Widget body(int column, CloudyCellSide side, Widget child) =>
        CloudyCellBody(
          box: ValueKey(('cloudyTableCell', key, column)),
          names: column == 0,
          side: side,
          cut: cut,
          pressed: widget._picks,
          tone: tone,
          onTap: pick,
          child: child,
        );
    return [
      if (_boxed)
        _cell(
          key,
          _boxes,
          at: at,
          leaves: leaves || _boxesLeave,
          child: CloudyCellPick(
            value: tone.picked,
            label: row.selectLabel ?? 'Select row',
            onToggle: pick,
            focusable: row.selectable,
            around: (box) => body(
              _boxes,
              CloudyCellSide.middle,
              // The box answers a finger in the tone its whole row does.
              CloudyGround(
                tone: tone.picked ? CloudyTone.chosen : CloudyTone.plain,
                nested: nested,
                child: box,
              ),
            ),
          ),
        ),
      for (final (c, column) in widget.columns.indexed)
        _cell(
          key,
          c,
          at: at,
          leaves: leaves,
          child: body(c, _side(column), row.cells[c]),
        ),
    ];
  }

  // Bars where the rows will be, as high as they will be at least and, like
  // words, not all as wide.
  static const List<double> _bars = [0.9, 0.6, 0.75];

  List<Widget> _waitingCells(
    (String, int) key,
    int row, {
    required bool cut,
    required bool leaves,
  }) => [
    for (var c = _boxed ? _boxes : 0; c < widget.columns.length; c++)
      _cell(
        key,
        c,
        at: row,
        leaves: leaves || (c == _boxes && _boxesLeave),
        speaks: false,
        child: CloudyCellBox(
          key: ValueKey(('cloudyTableCell', key, c)),
          side: c == _boxes ? CloudyCellSide.middle : _side(widget.columns[c]),
          cut: cut,
          pressed: widget._picks,
          // One that still leaves may be further down than any row held now.
          room: _held?.elementAtOrNull(row),
          child: c == _boxes
              ? const SizedBox.shrink()
              : FractionallySizedBox(
                  widthFactor: _bars[(row + c) % _bars.length],
                  child: const CloudySkeleton.line(),
                ),
        ),
      ),
  ];
}
