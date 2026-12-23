// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyInfoTable: the key-value / metadata table (components.css
// "---- Key-value / metadata table ----"), rows divided by a line-soft
// hairline that drops on the last row. Two layouts: the key column (a 140px
// sentence-case key column beside the value, the web's own, grown to the
// widest key plus the web cell's 24px of padding as that nowrap cell grows;
// the value column's floor (42, or a child value's minimum width when larger)
// narrows it down to the widest key plus that padding, never for a text
// value) and the trailing one (each row's content a --space-5 inset in from
// the table's edges while its hairline runs the full width, the key column
// the widest key's own width, values ending the row a --space-6 gap past it).
// In either, every row stacks when a key would be cut, when the value column
// would fall under its floor, or when a text value of two or more words would
// wrap to a line holding one: the key over the value at the full width. A
// hard-break run of one word never counts. A word is a run of non-whitespace
// characters: a run of CJK characters with no space between them is one
// word, so a mixed English and CJK value stacks sooner than its lines need.
// A row holds a mono value, a body-face text value wrapped balanced, or any
// widget (a `CloudyCopyChip`); the key sits on the value's first baseline
// (`.copy-chip-fill`'s baseline rule), the key column layout's mono rows
// keeping their top alignment. Mono values lay out left to right whatever
// the ambient direction, aligned to the ambient direction's side.
import 'dart:math' as math;

import 'package:cloudy_xui/src/balanced_text.dart';
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Where a [CloudyInfoTable] puts its values.
///
/// In either layout, a row stands beside its key only while every key paints
/// whole, the value column keeps its floor, and no text value of two or more
/// words wraps to a line holding one word; otherwise every row stacks, the key
/// over the value at the full width. A hard-break run of one word never counts.
enum CloudyInfoLayout {
  /// The web's table: a 140px key column, grown to the widest key plus the web
  /// cell's 24px of padding, each value starting beside it. The value column's
  /// floor (42, or a child value's minimum width when larger) narrows the
  /// column down to the widest key plus that padding, never past it; a text
  /// value never narrows it. In either layout the rows stack when a key would
  /// be cut, when the value column would fall under its floor, or when a text
  /// value would hold a lone-word line; a hard-break run of one word never
  /// counts.
  keyColumn,

  /// Each row's content inset from the table's edges while its hairline runs
  /// the full width, the key column the widest key's own width, values ending
  /// the row; mirrored under right-to-left text. In either layout the rows
  /// stack when a key would be cut, when the value column would fall under its
  /// floor (42, or the widest child value's minimum width), or when a text
  /// value would hold a lone-word line; a hard-break run of one word never
  /// counts.
  trailing,
}

/// One key-value row of a [CloudyInfoTable]: a [value] in the mono data face,
/// a [text] in the body face, or a [child] widget.
@immutable
class CloudyInfoRow {
  /// A row whose [value] draws in the mono data face, left to right.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyInfoRow({required this.key, required String this.value})
    : text = null,
      child = null;

  /// A row whose [text] draws in the body face, wrapped balanced: a value
  /// running to two lines never leaves one word alone on the last. Beside its
  /// key, a [text] of two or more words never wraps to a line holding one
  /// word: the table stacks its rows instead (a hard-break run of one word
  /// never counts). A word is a run of non-whitespace characters, so a run of
  /// CJK characters with no space between them is one word and a mixed
  /// English and CJK value stacks sooner than its lines need. In either
  /// layout the rows stack when a key would be cut, when the value column
  /// would fall under its floor (42, or the widest child value's minimum
  /// width), or when a text value would hold a lone-word line.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyInfoRow.text({required this.key, required String this.text})
    : value = null,
      child = null;

  /// A row whose value is [child], laid out at its own size. The child's
  /// minimum intrinsic width is part of the value column's floor (42, or a
  /// child value's minimum when larger): the key column gives way to it down
  /// to the widest key plus the web cell's 24px of padding, and past that
  /// every row stacks. In either layout the rows stack when a key would be
  /// cut, when the value column would fall under its floor, or when a text
  /// value would hold a lone-word line; a hard-break run of one word never
  /// counts.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyInfoRow.child({required this.key, required Widget this.child})
    : value = null,
      text = null;

  /// The row's key, sentence case; it never wraps. It paints whole while its
  /// row stands beside it; stacked, a key wider than the table's content
  /// width clips on its one line.
  final String key;

  /// The mono value; null unless built by the default constructor.
  final String? value;

  /// The body-face value; null unless built by [CloudyInfoRow.text].
  final String? text;

  /// The widget value; null unless built by [CloudyInfoRow.child].
  final Widget? child;
}

/// One widget for the key-value / metadata table.
///
/// ```dart
/// CloudyInfoTable(
///   layout: CloudyInfoLayout.trailing,
///   rows: [
///     const CloudyInfoRow(key: 'Name', value: 'phone'),
///     const CloudyInfoRow.text(key: 'Access', text: 'Reads sessions only'),
///     CloudyInfoRow.child(
///       key: 'Computer',
///       child: CloudyCopyChip(value: host, onCopy: copyHost),
///     ),
///   ],
/// )
/// ```
///
/// The rows stand beside their keys while every key paints whole, the value
/// column keeps its floor (42, or the widest child value's minimum width), and
/// no [CloudyInfoRow.text] value of two or more words wraps to a line holding
/// one word, judged on the lines that value paints (a hard-break run of one
/// word never counts); otherwise every row stacks, the key over the value at
/// the full width. A word is a run of non-whitespace characters. A window,
/// text-size or rotation change can flip the table between the two in one
/// frame.
///
/// The mono and text values are drawn by a [Text] subclass over a [RichText]
/// subclass: an app's test finds them with `find.text` (or `find.byKey`);
/// an exact-type `find.byType(Text)` or `find.byType(RichText)` finds none.
class CloudyInfoTable extends StatelessWidget {
  /// Constructs a [CloudyInfoTable].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyInfoTable({
    required this.rows,
    super.key,
    this.layout = CloudyInfoLayout.keyColumn,
  });

  /// The key-value rows, in order.
  final List<CloudyInfoRow> rows;

  /// Where the values sit; [CloudyInfoLayout.keyColumn] by default.
  final CloudyInfoLayout layout;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    // A value lays out whole: the table's own widths decide its line breaks.
    // `Text.build` reads a style's overflow before the `DefaultTextStyle`'s,
    // so the style is rebuilt with its overflow reset, and the fresh
    // `DefaultTextStyle` clears maxLines and softWrap by its own defaults.
    final ambient = DefaultTextStyle.of(context);
    return DefaultTextStyle(
      style: ambient.style.copyWith(overflow: TextOverflow.visible),
      textAlign: ambient.textAlign,
      textWidthBasis: ambient.textWidthBasis,
      textHeightBehavior: ambient.textHeightBehavior,
      overflow: TextOverflow.visible,
      child: CloudyReadingOrder(
        child: switch (layout) {
          CloudyInfoLayout.keyColumn => _keyColumn(p, rtl: rtl),
          CloudyInfoLayout.trailing => _trailing(p, rtl: rtl),
        },
      ),
    );
  }

  Widget _key(CloudyPalette p, CloudyInfoRow row) => Text(
    row.key,
    maxLines: 1,
    softWrap: false,
    overflow: TextOverflow.clip,
    style: CloudyType.xs.copyWith(height: 1.5, color: p.text4),
  );

  // A mono value is a machine string (a host, an address, a path): its
  // characters keep their own left-to-right order under right-to-left text.
  // [row] aligns its lines while the row stands beside its key, [stacked]
  // once the table stacks its rows.
  Widget _mono(
    CloudyPalette p,
    int i,
    String value, {
    required TextAlign row,
    required TextAlign stacked,
  }) => Directionality(
    textDirection: TextDirection.ltr,
    child: _InfoText(
      value,
      key: ValueKey('cloudyInfoValue$i'),
      textAlign: row,
      stackedAlign: stacked,
      style: CloudyType.data.copyWith(height: 1.5, color: p.text),
    ),
  );

  Widget _text(
    CloudyPalette p,
    int i,
    String text, {
    required TextAlign row,
    required TextAlign stacked,
  }) => CloudyBalancedText(
    child: _InfoText(
      text,
      key: ValueKey('cloudyInfoValue$i'),
      textAlign: row,
      stackedAlign: stacked,
      style: CloudyType.base.copyWith(height: 1.5, color: p.text),
    ),
  );

  // The web's 140px key column, grown to the widest key plus the web cell's
  // 24px of padding; the value column's floor (42, or a child value's minimum
  // width) narrows it down to the widest key plus that padding, never for a
  // text value, and the rows stack once a key or a text value has no room
  // left. The rows share the trailing layout's render object, so both layouts
  // take one stacking decision.
  Widget _keyColumn(CloudyPalette p, {required bool rtl}) {
    final monoAlign = rtl ? TextAlign.right : TextAlign.left;
    return _InfoRows(
      key: const ValueKey('cloudyInfoRows'),
      layout: CloudyInfoLayout.keyColumn,
      gap: 0,
      inline: CloudySpace.s3,
      lineColor: p.lineSoft,
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      childRows: [for (final row in rows) row.child != null],
      textRows: [for (final row in rows) row.text != null],
      baselineRows: [for (final row in rows) row.value == null],
      children: [
        for (final (i, row) in rows.indexed) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Semantics(container: true, child: _key(p, row)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Semantics(
              container: true,
              child: switch (row) {
                CloudyInfoRow(:final String value) => _mono(
                  p,
                  i,
                  value,
                  row: monoAlign,
                  stacked: monoAlign,
                ),
                CloudyInfoRow(:final String text) => _text(
                  p,
                  i,
                  text,
                  row: TextAlign.start,
                  stacked: TextAlign.start,
                ),
                _ => row.child,
              },
            ),
          ),
        ],
      ],
    );
  }

  // Every row's key and value are two children of one two-column layout the
  // package owns: each row sits its content `--space-5` in from the table's
  // edges while its hairline runs the full width; the key column is the widest
  // key's own width, the values end the row a `--space-6` gap past it, rows
  // share their first baseline, and right-to-left text mirrors the whole. The
  // package's own render object keeps every node an ordinary child on its
  // drawn box; `RenderTable` reassembles its cells' nodes from row and cell
  // boxes, which puts a node off its drawn box.
  Widget _trailing(CloudyPalette p, {required bool rtl}) {
    // A mono value lays out left to right, so its row's end and its stacked
    // start are physical sides.
    final monoEnd = rtl ? TextAlign.left : TextAlign.right;
    final monoStart = rtl ? TextAlign.right : TextAlign.left;
    return _InfoRows(
      key: const ValueKey('cloudyInfoRows'),
      layout: CloudyInfoLayout.trailing,
      gap: CloudySpace.s6,
      inline: CloudySpace.s5,
      lineColor: p.lineSoft,
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      childRows: [for (final row in rows) row.child != null],
      textRows: [for (final row in rows) row.text != null],
      baselineRows: List<bool>.filled(rows.length, true),
      children: [
        for (final (i, row) in rows.indexed) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Semantics(container: true, child: _key(p, row)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Semantics(
              container: true,
              child: switch (row) {
                CloudyInfoRow(:final String value) => _mono(
                  p,
                  i,
                  value,
                  row: monoEnd,
                  stacked: monoStart,
                ),
                CloudyInfoRow(:final String text) => _text(
                  p,
                  i,
                  text,
                  row: TextAlign.end,
                  stacked: TextAlign.start,
                ),
                _ => row.child,
              },
            ),
          ),
        ],
      ],
    );
  }
}

/// The layout's rows: two children per row, key then value. Each row sits its
/// content [inline] in from the table's edges while its hairline runs the full
/// width; the key column is the layout's own (140 grown to the widest key plus
/// the web cell's 24px of padding in the key column layout, the widest key's
/// width in the trailing one), giving way to the value column's floor (42, or
/// a child value's minimum width) down to the widest key plus that padding;
/// when a key or a text value would have no room beside it, every row stacks,
/// the key over the value at the full content width; the trailing layout ends
/// each value [gap] past the key and aligns every row on its first baseline,
/// the key column layout starts its values and top-aligns the rows its
/// [baselineRows] flags leave off; a hairline [lineColor] runs under every row
/// but the last.
class _InfoRows extends MultiChildRenderObjectWidget {
  /// Constructs the rows.
  // ignore: unnecessary_type_name_in_constructor
  const _InfoRows({
    required this.layout,
    required this.gap,
    required this.inline,
    required this.lineColor,
    required this.textDirection,
    required this.childRows,
    required this.textRows,
    required this.baselineRows,
    required super.children,
    super.key,
  });

  /// The layout whose geometry the rows take.
  final CloudyInfoLayout layout;

  /// The space between the key column and the values.
  final double gap;

  /// The inset each row's content sits in from the table's start and end.
  final double inline;

  /// The hairline colour.
  final Color lineColor;

  /// The ambient direction: the key column sits at the start, the values at
  /// the end.
  final TextDirection textDirection;

  /// One flag per row: its value is a child widget, whose own minimum
  /// intrinsic width floors the value column.
  final List<bool> childRows;

  /// One flag per row: its value is a body-face text, whose lines beside its
  /// key never hold one word alone, a hard-break run of one word aside.
  final List<bool> textRows;

  /// One flag per row: its key and value share the row's first baseline
  /// rather than top-aligning.
  final List<bool> baselineRows;

  @override
  RenderCloudyInfoRows createRenderObject(BuildContext context) =>
      RenderCloudyInfoRows(
        layout,
        gap,
        inline,
        lineColor,
        textDirection,
        childRows,
        baselineRows,
        textRows: textRows,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudyInfoRows renderObject,
  ) {
    renderObject
      ..infoLayout = layout
      ..gap = gap
      ..inline = inline
      ..lineColor = lineColor
      ..textDirection = textDirection
      ..childRows = childRows
      ..textRows = textRows
      ..baselineRows = baselineRows;
  }
}

class _InfoRowParentData extends ContainerBoxParentData<RenderBox>;

/// Lays out one of the info table's layouts: each row inset inline while its
/// hairline runs the table's full width; the key column the layout's own
/// (140 grown to the widest key plus the web cell's 24px of padding in the key
/// column layout, the widest key's width in the trailing one), giving way to
/// the value column's floor (42, or a child value's minimum width) down to the
/// widest key plus that padding, the trailing layout ending each value a gap
/// past it, the key column layout starting its values, and a row sharing its
/// first baseline where its flag says so. When the floor would cut a key, or
/// a text value would wrap to a line holding one word, every row stacks
/// instead: the key on its own line at the row's start, the value below it at
/// the full content width. The laid-out decision lays each text value out at
/// the width the row would give it, then breaks the whole text once more to
/// count the words of a line; a dry pass or a baseline lays the value out dry
/// and answers the same decision. Answers the intrinsic sizes, dry layout,
/// dry baseline and actual baseline an ancestor asks for.
/// Internal.
class RenderCloudyInfoRows extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _InfoRowParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _InfoRowParentData> {
  /// Constructs the layout. [textRows] is a named input with a default so a
  /// caller written before the text rows still builds; an entry missing from
  /// it reads as no text row.
  // ignore: unnecessary_type_name_in_constructor
  RenderCloudyInfoRows(
    this._layout,
    this._gap,
    this._inline,
    this._lineColor,
    this._textDirection,
    this._childRows,
    this._baselineRows, {
    List<bool> textRows = const [],
    // The parameter's name is the caller's: a private initializing formal
    // cannot be passed from outside the library.
    // ignore: prefer_initializing_formals
  }) : _textRows = textRows;

  CloudyInfoLayout _layout;

  /// The layout whose geometry the rows take.
  CloudyInfoLayout get infoLayout => _layout;

  /// Sets the layout.
  set infoLayout(CloudyInfoLayout value) {
    if (value == _layout) return;
    _layout = value;
    markNeedsLayout();
  }

  double _gap;

  /// The space between the key column and the values.
  double get gap => _gap;

  /// Sets the space between the key column and the values.
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  double _inline;

  /// The inset each row's content sits in from the table's start and end.
  double get inline => _inline;

  /// Sets the inline inset.
  set inline(double value) {
    if (value == _inline) return;
    _inline = value;
    markNeedsLayout();
  }

  List<bool> _childRows;

  /// One flag per row: its value is a child widget, which floors the value
  /// column at its own minimum intrinsic width.
  List<bool> get childRows => _childRows;

  /// Sets the child-row flags.
  set childRows(List<bool> value) {
    if (listEquals(value, _childRows)) return;
    _childRows = value;
    markNeedsLayout();
  }

  List<bool> _textRows;

  /// One flag per row: its value is a body-face text, whose lines beside its
  /// key never hold one word alone, a hard-break run of one word aside.
  List<bool> get textRows => _textRows;

  /// Sets the text-row flags.
  set textRows(List<bool> value) {
    if (listEquals(value, _textRows)) return;
    _textRows = value;
    markNeedsLayout();
  }

  List<bool> _baselineRows;

  /// One flag per row: its key and value share the row's first baseline
  /// rather than top-aligning.
  List<bool> get baselineRows => _baselineRows;

  /// Sets the baseline-row flags.
  set baselineRows(List<bool> value) {
    if (listEquals(value, _baselineRows)) return;
    _baselineRows = value;
    markNeedsLayout();
  }

  Color _lineColor;

  /// The hairline colour.
  Color get lineColor => _lineColor;

  /// Sets the hairline colour.
  set lineColor(Color value) {
    if (value == _lineColor) return;
    _lineColor = value;
    markNeedsPaint();
  }

  TextDirection _textDirection;

  /// The ambient direction: the key column sits at the start, the values at
  /// the end.
  TextDirection get textDirection => _textDirection;

  /// Sets the ambient direction.
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  // The y of each hairline in the last layout, the last row's excluded.
  final List<double> _lineYs = <double>[];

  // Each row's height in the last layout.
  final List<double> _rowHeights = <double>[];

  // Whether the last layout stacked the rows.
  bool _stacked = false;

  /// Each row's laid-out height, for the tests that pin the render's row
  /// heights.
  @visibleForTesting
  List<double> get debugRowHeights => List<double>.unmodifiable(_rowHeights);

  /// The hairlines the last layout draws, read off the y of each line, for
  /// the tests that pin them across the table's whole width.
  @visibleForTesting
  List<Rect> get debugHairlines => List<Rect>.unmodifiable([
    for (final y in _lineYs) Rect.fromLTWH(0, y, size.width, 1),
  ]);

  List<(RenderBox, RenderBox)> _pairs() {
    final pairs = <(RenderBox, RenderBox)>[];
    var child = firstChild;
    while (child != null) {
      final key = child;
      final value = childAfter(key);
      assert(value != null, 'the info rows hold a key and a value per row');
      if (value == null) break;
      pairs.add((key, value));
      child = childAfter(value);
    }
    return pairs;
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _InfoRowParentData) {
      child.parentData = _InfoRowParentData();
    }
  }

  // Tells each mono and text value which state the rows take, before they lay
  // out: the state comes from this layout's constraints, so no value can build
  // into it, and its paragraph takes the alignment the state names. A layout
  // callback is where a parent may change its descendants mid-layout.
  void _tellValues(
    List<(RenderBox, RenderBox)> pairs, {
    required bool stacked,
  }) {
    invokeLayoutCallback<BoxConstraints>((_) {
      for (var i = 0; i < pairs.length; i++) {
        if (!_childRows[i]) _valueParagraph(pairs[i].$2)?.stacked = stacked;
      }
    });
  }

  // The paragraph a mono or text value draws in, under its padding and
  // semantics wrappers.
  static _RenderInfoParagraph? _valueParagraph(RenderObject value) {
    _RenderInfoParagraph? paragraph;
    void visit(RenderObject node) {
      if (paragraph != null) return;
      if (node is _RenderInfoParagraph) {
        paragraph = node;
        return;
      }
      node.visitChildren(visit);
    }

    value.visitChildren(visit);
    return paragraph;
  }

  // The web's 140px key column before its widest key or its 24px of padding
  // grows it.
  static const double _keyColumnWidth = 140;

  // The narrowest value column the table keeps beside its keys: narrower, the
  // rows stack.
  static const double _minValueColumn = 42;

  // How far a key's column may fall short of the key's own width and the key
  // still count as whole: sub-pixel, half a logical pixel or less.
  static const double _keySlack = 0.5;

  // The value column's floor: the widest minimum intrinsic width among the
  // child values, and never under [_minValueColumn]. A mono or text value
  // wraps, so it floors nothing; a text value's lines are checked whole
  // instead.
  double _valueFloor(List<(RenderBox, RenderBox)> pairs) {
    assert(
      _childRows.length == pairs.length,
      'the info rows hold one child-row flag per row',
    );
    var floor = _minValueColumn;
    for (var i = 0; i < pairs.length; i++) {
      if (!_childRows[i]) continue;
      floor = math.max(
        floor,
        pairs[i].$2.getMinIntrinsicWidth(double.infinity),
      );
    }
    return floor;
  }

  // The widest key's painted width.
  double _widestKey(List<(RenderBox, RenderBox)> pairs) {
    var widest = 0.0;
    for (final (k, _) in pairs) {
      widest = math.max(k.getMaxIntrinsicWidth(double.infinity), widest);
    }
    return widest;
  }

  // The web's key cell keeps 12px of padding on each side of its key; its
  // nowrap cell is the key plus that 24. The trailing layout keeps its own
  // `s6` gap between the widest key and the values instead.
  double get _keyPadding =>
      _layout == CloudyInfoLayout.keyColumn ? 2 * CloudySpace.s3 : 0.0;

  // The key column's own width: the web's 140, grown to the widest key plus
  // the cell padding in the key column layout, or the widest key's own width
  // in the trailing one.
  double _ownColumn(List<(RenderBox, RenderBox)> pairs) {
    final widest = _widestKey(pairs);
    return _layout == CloudyInfoLayout.keyColumn
        ? math.max(_keyColumnWidth, widest + _keyPadding)
        : widest;
  }

  // The side-by-side key column's width and the values' room at [maxWidth],
  // or null when the value column's floor (42, or a child value's minimum
  // width) leaves the key column less than the widest key plus its padding:
  // every row stacks.
  (double, double)? _rooms(
    List<(RenderBox, RenderBox)> pairs,
    double maxWidth,
  ) {
    final widest = _widestKey(pairs);
    final room = math.max<double>(0, maxWidth - 2 * _inline);
    final keyRoom = room - _gap - _valueFloor(pairs);
    if (keyRoom <= 0 || keyRoom < widest + _keyPadding - _keySlack) {
      return null;
    }
    final key = math.min(_ownColumn(pairs), keyRoom);
    return (key, room - key - _gap);
  }

  // The key column's width, the values' room and whether the rows stack at
  // [maxWidth], for a dry pass or a baseline: the rooms above, then a text
  // value that would hold one word a line beside its key stacks every row.
  // Stacked, the value takes the whole room.
  (double, double, bool) _columns(
    List<(RenderBox, RenderBox)> pairs,
    double maxWidth,
  ) {
    if (!maxWidth.isFinite) {
      return (_ownColumn(pairs), double.infinity, false);
    }
    final room = math.max<double>(0, maxWidth - 2 * _inline);
    final rooms = _rooms(pairs, maxWidth);
    if (rooms == null) return (0, room, true);
    final (key, valueMax) = rooms;
    if (_breaksTextValue(pairs, valueMax)) return (0, room, true);
    return (key, valueMax, false);
  }

  // Whether a text value of two or more words would paint a line holding one
  // word beside its key in a [valueMax] value column, read without laying the
  // row out: the value is laid out dry at its balanced width, and its own
  // paragraph answers for the lines at that width.
  bool _breaksTextValue(List<(RenderBox, RenderBox)> pairs, double valueMax) {
    for (var i = 0; i < pairs.length; i++) {
      if (i >= _textRows.length || !_textRows[i]) continue;
      final value = pairs[i].$2;
      // A value that fits the column lays out on its one line.
      if (value.getMaxIntrinsicWidth(double.infinity) <= valueMax) continue;
      final paragraph = _valueParagraph(value);
      if (paragraph == null) continue;
      final width = value
          .getDryLayout(_valueConstraints(i, valueMax, stacked: false))
          .width;
      if (paragraph.holdsLoneWord(width)) return true;
    }
    return false;
  }

  // The layout's own decision at [maxWidth], for a laid-out table: the rooms
  // above, then each text value laid out beside its key at the width the
  // decision gives it, its own paragraph answering whether a line holds one
  // word. A value that fits its column on one line is not checked; any other
  // is broken over its whole text once more at that width, one line-breaking
  // pass and no per-word or per-unit layout.
  (double, double, bool) _layoutDecision(
    List<(RenderBox, RenderBox)> pairs,
    double maxWidth,
  ) {
    if (!maxWidth.isFinite) {
      return (_ownColumn(pairs), double.infinity, false);
    }
    final room = math.max<double>(0, maxWidth - 2 * _inline);
    final rooms = _rooms(pairs, maxWidth);
    if (rooms == null) return (0, room, true);
    final (key, valueMax) = rooms;
    _tellValues(pairs, stacked: false);
    for (var i = 0; i < pairs.length; i++) {
      if (i >= _textRows.length || !_textRows[i]) continue;
      pairs[i].$2.layout(
        _valueConstraints(i, valueMax, stacked: false),
        parentUsesSize: true,
      );
    }
    for (var i = 0; i < pairs.length; i++) {
      if (i >= _textRows.length || !_textRows[i]) continue;
      final value = pairs[i].$2;
      // A value that fits the column lays out on its one line.
      if (value.getMaxIntrinsicWidth(double.infinity) <= valueMax) continue;
      final paragraph = _valueParagraph(value);
      if (paragraph != null && (paragraph.loneWordAtLastLayout ?? false)) {
        return (0, room, true);
      }
    }
    return (key, valueMax, false);
  }

  // The constraints row [i]'s value lays out under: the key column layout
  // gives a mono value the whole value column, as the web's value cell does;
  // the trailing layout leaves every value at its own width.
  BoxConstraints _valueConstraints(
    int i,
    double valueMax, {
    required bool stacked,
  }) {
    if (!stacked &&
        valueMax.isFinite &&
        _layout == CloudyInfoLayout.keyColumn &&
        !_baselineRows[i]) {
      return BoxConstraints.tightFor(width: valueMax);
    }
    return BoxConstraints(maxWidth: valueMax);
  }

  // The pixel the key column layout keeps for its hairline inside the row, on
  // every row but the last.
  double _border(int i, int count) =>
      _layout == CloudyInfoLayout.keyColumn && i < count - 1 ? 1 : 0;

  // A row's height and its cells' offsets on one alphabetic baseline: the
  // deepest baseline above, the deepest descent below.
  double _alignedHeight(
    Size key,
    Size value,
    double keyBaseline,
    double valueBaseline,
  ) {
    final before = math.max(keyBaseline, valueBaseline);
    final after = math.max(
      key.height - keyBaseline,
      value.height - valueBaseline,
    );
    return before + after;
  }

  @override
  void performLayout() {
    _lineYs.clear();
    _rowHeights.clear();
    final pairs = _pairs();
    if (pairs.isEmpty) {
      size = constraints.constrain(Size.zero);
      return;
    }
    final maxWidth = constraints.maxWidth;
    final (keyWidth, valueMax, stacked) = _layoutDecision(pairs, maxWidth);
    _stacked = stacked;
    _tellValues(pairs, stacked: stacked);
    var widestValue = _valueFloor(pairs);
    for (var i = 0; i < pairs.length; i++) {
      final (key, value) = pairs[i];
      key.layout(
        stacked
            ? BoxConstraints(maxWidth: valueMax)
            : BoxConstraints.tightFor(width: keyWidth),
        parentUsesSize: true,
      );
      value.layout(
        _valueConstraints(i, valueMax, stacked: stacked),
        parentUsesSize: true,
      );
      widestValue = math.max(widestValue, value.size.width);
    }
    final width = maxWidth.isFinite
        ? maxWidth
        : 2 * _inline + keyWidth + _gap + widestValue;
    var rowTop = 0.0;
    for (var i = 0; i < pairs.length; i++) {
      final (key, value) = pairs[i];
      double keyDy = 0;
      double valueDy = 0;
      final double rowHeight;
      if (stacked) {
        // The key on its own line, the value below it at the full content
        // width.
        rowHeight = key.size.height + value.size.height;
        valueDy = key.size.height;
      } else if (!_baselineRows[i]) {
        // A top-aligned row, as the key column layout draws its mono rows.
        rowHeight = math.max(key.size.height, value.size.height);
      } else {
        final keyBaseline = key.getDistanceToBaseline(
          TextBaseline.alphabetic,
          onlyReal: true,
        );
        final valueBaseline = value.getDistanceToBaseline(
          TextBaseline.alphabetic,
          onlyReal: true,
        );
        if (keyBaseline == null || valueBaseline == null) {
          rowHeight = math.max(key.size.height, value.size.height);
        } else {
          rowHeight = _alignedHeight(
            key.size,
            value.size,
            keyBaseline,
            valueBaseline,
          );
          final before = math.max(keyBaseline, valueBaseline);
          keyDy = before - keyBaseline;
          valueDy = before - valueBaseline;
        }
      }
      final ltr = _textDirection == TextDirection.ltr;
      final keyDx = ltr ? _inline : width - _inline - key.size.width;
      final double valueDx;
      if (stacked) {
        valueDx = ltr ? _inline : width - _inline - value.size.width;
      } else if (_layout == CloudyInfoLayout.trailing) {
        valueDx = ltr ? width - _inline - value.size.width : _inline;
      } else {
        valueDx = ltr
            ? _inline + keyWidth
            : width - _inline - keyWidth - value.size.width;
      }
      (key.parentData! as _InfoRowParentData).offset = Offset(
        keyDx,
        rowTop + keyDy,
      );
      (value.parentData! as _InfoRowParentData).offset = Offset(
        valueDx,
        rowTop + valueDy,
      );
      // The key column layout keeps the hairline's pixel in the row it draws
      // it in: the row's box grows by that pixel and the line sits on its
      // last row of pixels.
      final height = rowHeight + _border(i, pairs.length);
      _rowHeights.add(height);
      rowTop += height;
      if (i < pairs.length - 1) _lineYs.add(rowTop - 1);
    }
    size = constraints.constrain(Size(width, rowTop));
  }

  // The laid-out box at [constraints], laid out dry.
  Size _drySize(BoxConstraints constraints) {
    final pairs = _pairs();
    if (pairs.isEmpty) return constraints.constrain(Size.zero);
    final maxWidth = constraints.maxWidth;
    final (keyWidth, valueMax, stacked) = _columns(pairs, maxWidth);
    var widestValue = _valueFloor(pairs);
    var height = 0.0;
    for (var i = 0; i < pairs.length; i++) {
      final (key, value) = pairs[i];
      final keyConstraints = stacked
          ? BoxConstraints(maxWidth: valueMax)
          : BoxConstraints.tightFor(width: keyWidth);
      final valueConstraints = _valueConstraints(i, valueMax, stacked: stacked);
      final keySize = key.getDryLayout(keyConstraints);
      final valueSize = value.getDryLayout(valueConstraints);
      widestValue = math.max(widestValue, valueSize.width);
      final double row;
      if (stacked) {
        row = keySize.height + valueSize.height;
      } else if (!_baselineRows[i]) {
        row = math.max(keySize.height, valueSize.height);
      } else {
        final keyBaseline = key.getDryBaseline(
          keyConstraints,
          TextBaseline.alphabetic,
        );
        final valueBaseline = value.getDryBaseline(
          valueConstraints,
          TextBaseline.alphabetic,
        );
        row = keyBaseline == null || valueBaseline == null
            ? math.max(keySize.height, valueSize.height)
            : _alignedHeight(keySize, valueSize, keyBaseline, valueBaseline);
      }
      height += row + _border(i, pairs.length);
    }
    final width = maxWidth.isFinite
        ? maxWidth
        : 2 * _inline + keyWidth + _gap + widestValue;
    return constraints.constrain(Size(width, height));
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      _drySize(constraints);

  @override
  double computeMinIntrinsicWidth(double height) => _intrinsicWidth(
    height,
    (child, h) => child.getMinIntrinsicWidth(h),
    floored: false,
  );

  // The width an unbounded layout takes, at which the rows stand side by
  // side: the value column never under its floor.
  @override
  double computeMaxIntrinsicWidth(double height) => _intrinsicWidth(
    height,
    (child, h) => child.getMaxIntrinsicWidth(h),
    floored: true,
  );

  // The inline insets, the key column, the gap, and the widest value's
  // [measure], [floored] at the value column's floor.
  double _intrinsicWidth(
    double height,
    double Function(RenderBox child, double height) measure, {
    required bool floored,
  }) {
    final pairs = _pairs();
    if (pairs.isEmpty) return 0;
    final (keyWidth, _, _) = _columns(pairs, double.infinity);
    var value = floored ? _valueFloor(pairs) : 0.0;
    for (final (_, v) in pairs) {
      value = math.max(value, measure(v, height));
    }
    return 2 * _inline + keyWidth + _gap + value;
  }

  @override
  double computeMinIntrinsicHeight(double width) => _drySize(
    width.isFinite
        ? BoxConstraints.tightFor(width: width)
        : const BoxConstraints(),
  ).height;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  // The baseline the table answers its parent: the first row's shared depth
  // where that row takes the key onto its value, the higher of its cells'
  // baselines where the row top-aligns (a horizontal `Flex` answers the
  // smallest offset of its children), the one cell's own where only one
  // answers, and its key's own when the rows stack. Read off the last layout's
  // decision, never off a dry pass.
  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    final pairs = _pairs();
    if (pairs.isEmpty) return null;
    final (key, value) = pairs.first;
    final keyBaseline = key.getDistanceToActualBaseline(baseline);
    if (_stacked) return keyBaseline;
    final valueBaseline = value.getDistanceToActualBaseline(baseline);
    return _rowBaseline(keyBaseline, valueBaseline);
  }

  double? _rowBaseline(double? key, double? value) {
    if (key == null) return value;
    if (value == null) return key;
    return _baselineRows.first ? math.max(key, value) : math.min(key, value);
  }

  @override
  double? computeDryBaseline(
    covariant BoxConstraints constraints,
    TextBaseline baseline,
  ) {
    final pairs = _pairs();
    if (pairs.isEmpty) return null;
    final (key, value) = pairs.first;
    final (keyWidth, valueMax, stacked) = _columns(pairs, constraints.maxWidth);
    final keyBaseline = key.getDryBaseline(
      stacked
          ? BoxConstraints(maxWidth: valueMax)
          : BoxConstraints.tightFor(width: keyWidth),
      baseline,
    );
    if (stacked) return keyBaseline;
    final valueBaseline = value.getDryBaseline(
      _valueConstraints(0, valueMax, stacked: stacked),
      baseline,
    );
    return _rowBaseline(keyBaseline, valueBaseline);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final line = Paint()..color = _lineColor;
    for (final y in _lineYs) {
      context.canvas.drawRect(
        Rect.fromLTWH(offset.dx, offset.dy + y, size.width, 1),
        line,
      );
    }
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final parentData = child.parentData! as _InfoRowParentData;
      context.paintChild(child, offset + parentData.offset);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

/// A mono or text value: a [Text] whose lines take [textAlign] while its row
/// stands beside its key and [stackedAlign] once the table stacks its rows.
/// The table decides that state as it lays out, so the value's own paragraph
/// holds both alignments and the table tells it which state applies.
class _InfoText extends Text {
  /// Constructs the value.
  // ignore: unnecessary_type_name_in_constructor
  const _InfoText(
    super.data, {
    required TextAlign super.textAlign,
    required this.stackedAlign,
    required super.style,
    super.key,
  });

  /// The lines' alignment once the table stacks its rows.
  final TextAlign stackedAlign;

  @override
  Widget build(BuildContext context) {
    final registrar = SelectionContainer.maybeOf(context);
    // `Text` resolves the style, the text scale and the spacing overrides;
    // with no selection registrar in reach it builds a bare `RichText`, whose
    // settings the value's own paragraph takes, the registrar handed over
    // here.
    final Widget paragraph = SelectionContainer.disabled(
      child: Builder(
        builder: (context) => _InfoParagraph.of(
          super.build(context) as RichText,
          stackedAlign: stackedAlign,
          registrar: registrar,
        ),
      ),
    );
    if (registrar == null) return paragraph;
    return MouseRegion(
      cursor:
          DefaultSelectionStyle.of(context).mouseCursor ??
          SystemMouseCursors.text,
      child: paragraph,
    );
  }
}

/// A [RichText] laid out by [_RenderInfoParagraph]: its [textAlign] is the
/// row's, [stackedAlign] the stacked state's.
class _InfoParagraph extends RichText {
  /// Takes every setting of [text], selectable through [registrar].
  // ignore: unnecessary_type_name_in_constructor
  _InfoParagraph.of(
    RichText text, {
    required this.stackedAlign,
    required SelectionRegistrar? registrar,
  }) : super(
         text: text.text,
         textAlign: text.textAlign,
         textDirection: text.textDirection,
         softWrap: text.softWrap,
         overflow: text.overflow,
         textScaler: text.textScaler,
         maxLines: text.maxLines,
         locale: text.locale,
         strutStyle: text.strutStyle,
         textWidthBasis: text.textWidthBasis,
         textHeightBehavior: text.textHeightBehavior,
         selectionRegistrar: registrar,
         selectionColor: text.selectionColor,
       );

  /// The lines' alignment once the table stacks its rows.
  final TextAlign stackedAlign;

  @override
  _RenderInfoParagraph createRenderObject(BuildContext context) {
    final paragraph = _RenderInfoParagraph(
      text,
      textDirection: textDirection ?? Directionality.of(context),
      stackedAlign: stackedAlign,
    );
    // The SDK's update sets every other setting the widget holds.
    updateRenderObject(context, paragraph);
    return paragraph;
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderInfoParagraph renderObject,
  ) {
    super.updateRenderObject(context, renderObject);
    renderObject.stackedAlign = stackedAlign;
  }
}

/// A value's paragraph: [textAlign] is its widget's alignment for a row beside
/// its key, [stackedAlign] for a stacked row, and [stacked] (the table's, set
/// as it lays out) picks which one the lines take. A change of the alignment
/// in use lays the lines out again.
class _RenderInfoParagraph extends RenderParagraph {
  /// Constructs the paragraph.
  // ignore: unnecessary_type_name_in_constructor
  _RenderInfoParagraph(
    super.text, {
    required super.textDirection,
    required this._stackedAlign,
  }) : _rowAlign = TextAlign.start;

  TextAlign _rowAlign;

  /// The alignment in use: [stackedAlign] once [stacked], else the row's.
  @override
  TextAlign get textAlign => super.textAlign;

  /// Sets the row's alignment.
  @override
  set textAlign(TextAlign value) {
    if (value == _rowAlign) return;
    _rowAlign = value;
    _align();
  }

  TextAlign _stackedAlign;

  /// The alignment the lines take once the table stacks its rows.
  TextAlign get stackedAlign => _stackedAlign;

  /// Sets the stacked alignment.
  set stackedAlign(TextAlign value) {
    if (value == _stackedAlign) return;
    _stackedAlign = value;
    _align();
  }

  bool _stacked = false;

  /// Whether the table's rows stack.
  bool get stacked => _stacked;

  /// Sets whether the table's rows stack.
  set stacked(bool value) {
    if (value == _stacked) return;
    _stacked = value;
    _align();
  }

  void _align() {
    final align = _stacked ? _stackedAlign : _rowAlign;
    if (align == super.textAlign) return;
    super.textAlign = align;
    markNeedsLayout();
  }

  // The max width the last layout wrapped at.
  double? _laidOutWidth;

  // The answer [holdsLoneWord] gave for [_laidOutWidth], once asked.
  bool? _loneAtLaidOutWidth;

  /// Whether the lines the last layout painted hold one word alone by
  /// [holdsLoneWord]'s rule; null before the paragraph lays out. The table's
  /// layout reads this right after it lays a text value out beside its key;
  /// the first read breaks the whole text out once more at that width and
  /// keeps the answer.
  bool? get loneWordAtLastLayout {
    final width = _laidOutWidth;
    if (width == null) return null;
    return _loneAtLaidOutWidth ??= holdsLoneWord(width);
  }

  @override
  void performLayout() {
    super.performLayout();
    _laidOutWidth = constraints.maxWidth;
    _loneAtLaidOutWidth = null;
  }

  // A run between the text's own hard line breaks; U+0085 is not one, the
  // engine drawing no break there (`aa bb`, U+0085, `cc dd` on one line,
  // measured).
  static final RegExp _hardLine = RegExp(
    r'[^\n\r\v\f\u{2028}\u{2029}]+',
    unicode: true,
  );

  // A word: a run of non-whitespace characters. A run of CJK characters with
  // no space between them is one word, so a mixed English and CJK value
  // stacks sooner than its lines need.
  static final RegExp _word = RegExp(r'\S+', unicode: true);

  /// Whether the lines this paragraph lays out at [maxWidth] hold one word
  /// alone on a line of a hard-break run of two or more words: a line with no
  /// whitespace between two visible characters. The line breaker's own lines
  /// ([TextPainter.getLineBoundary]) decide where a run wraps, and the painter
  /// is set as this paragraph sets its own, so its lines are the lines the
  /// paragraph paints at that width. A hard-break run of one word never
  /// counts. One pass lays out the value's whole text: no word or unit gets a
  /// painter of its own.
  bool holdsLoneWord(double maxWidth) {
    // The table's `DefaultTextStyle` and `_InfoText` fix these three; an
    // ambient text setting never reaches a value's paragraph.
    assert(
      overflow == TextOverflow.visible,
      'the info table forces its values visible overflow',
    );
    assert(softWrap, 'the info table soft-wraps its values');
    assert(maxLines == null, 'the info table caps no value line count');
    final plain = text.toPlainText(includeSemanticsLabels: false);
    final painter = (_lonePainter ??= TextPainter())
      ..text = text
      ..textAlign = textAlign
      ..textDirection = textDirection
      ..textScaler = textScaler
      ..locale = locale
      ..strutStyle = strutStyle
      ..textWidthBasis = textWidthBasis
      ..textHeightBehavior = textHeightBehavior
      ..layout(maxWidth: maxWidth);
    for (final run in _hardLine.allMatches(plain)) {
      if (_words(plain, run.start, run.end) < 2) continue;
      var start = run.start;
      while (start < run.end) {
        final line = painter.getLineBoundary(TextPosition(offset: start));
        final end = math.min(math.max(line.end, start + 1), run.end);
        if (_words(plain, start, end) < 2) return true;
        start = end;
      }
    }
    return false;
  }

  // The check's painter, kept across checks so its paragraph keeps the
  // shaping; set from the paragraph's own text and style before each layout.
  TextPainter? _lonePainter;

  // The words of [plain] between [start] and [end]: runs of non-whitespace
  // characters.
  static int _words(String plain, int start, int end) =>
      _word.allMatches(plain.substring(start, end)).length;

  @override
  void dispose() {
    _lonePainter?.dispose();
    super.dispose();
  }
}
