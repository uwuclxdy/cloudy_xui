// CloudyInfoTable: the key-value / metadata table (components.css
// "---- Key-value / metadata table ----"), rows divided by a line-soft
// hairline that drops on the last row. Two layouts: the key column (a fixed
// 140px sentence-case key column beside the value, the web's own; when the
// table holds a child row its value floor widens the value column, so the 140
// gives way and clips, and the rows stack once it has no room left) and the
// trailing one (each row's content a --space-5 inset in from the table's
// edges while its hairline runs the full width, the key column the widest
// key's own width unless the values' floor needs the room, values ending the
// row a --space-6 gap past it; when the floor leaves the key column no room
// at all, every row stacks, the key over the value). A row holds a mono
// value, a body-face text value wrapped balanced, or any widget (a
// `CloudyCopyChip`); the key sits on the value's first baseline
// (`.copy-chip-fill`'s baseline rule), the key column layout's mono rows
// keeping their top alignment. Mono values lay out left to right whatever
// the ambient direction, aligned to the ambient direction's side.
import 'dart:math' as math;

import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Where a [CloudyInfoTable] puts its values.
enum CloudyInfoLayout {
  /// The web's table: a 140px key column, each value starting beside it.
  keyColumn,

  /// Each row's content inset from the table's edges while its hairline runs
  /// the full width, the key column the widest key's own width unless the
  /// values' floor needs the room, values ending the row; mirrored under
  /// right-to-left text.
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
  /// running to two lines never leaves one word alone on the last.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyInfoRow.text({required this.key, required String this.text})
    : value = null,
      child = null;

  /// A row whose value is [child], laid out at its own size.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyInfoRow.child({required this.key, required Widget this.child})
    : value = null,
      text = null;

  /// The row's key, sentence case; it never wraps.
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

  BoxDecoration? _hairline(CloudyPalette p, int i) => i < rows.length - 1
      ? BoxDecoration(
          border: Border(bottom: BorderSide(color: p.lineSoft)),
        )
      : null;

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
  }) => _BalancedText(
    child: _InfoText(
      text,
      key: ValueKey('cloudyInfoValue$i'),
      textAlign: row,
      stackedAlign: stacked,
      style: CloudyType.base.copyWith(height: 1.5, color: p.text),
    ),
  );

  // A table of mono or text values only keeps the web's fixed 140px key
  // column. A child row floors the value column the way the trailing layout
  // does, so the key column gives way and clips, and the rows stack once the
  // floor leaves it no room.
  Widget _keyColumn(CloudyPalette p, {required bool rtl}) {
    if (!rows.any((row) => row.child != null)) {
      return _keyColumnPlain(p, rtl: rtl);
    }
    final monoAlign = rtl ? TextAlign.right : TextAlign.left;
    return _InfoRows(
      key: const ValueKey('cloudyInfoRows'),
      layout: CloudyInfoLayout.keyColumn,
      gap: 0,
      inline: CloudySpace.s3,
      lineColor: p.lineSoft,
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      childRows: [for (final row in rows) row.child != null],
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

  Widget _keyColumnPlain(CloudyPalette p, {required bool rtl}) {
    final monoAlign = rtl ? TextAlign.right : TextAlign.left;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, row) in rows.indexed)
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: CloudySpace.s3,
              vertical: 8,
            ),
            decoration: _hairline(p, i),
            child: Row(
              // A mono row keeps the web table's top alignment; a text or
              // widget value takes the key onto its first baseline.
              crossAxisAlignment: row.value != null
                  ? CrossAxisAlignment.start
                  : CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                SizedBox(width: 140, child: _key(p, row)),
                Expanded(
                  child: switch (row) {
                    CloudyInfoRow(:final String value) => _mono(
                      p,
                      i,
                      value,
                      row: monoAlign,
                      stacked: monoAlign,
                    ),
                    CloudyInfoRow(:final String text) => Align(
                      alignment: AlignmentDirectional.topStart,
                      child: _text(
                        p,
                        i,
                        text,
                        row: TextAlign.start,
                        stacked: TextAlign.start,
                      ),
                    ),
                    _ => Align(
                      alignment: AlignmentDirectional.topStart,
                      child: row.child,
                    ),
                  },
                ),
              ],
            ),
          ),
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
/// width; the key column is the layout's own (140 in the key column layout,
/// the widest key's width in the trailing one) unless the values' floor needs
/// the room, and when the floor leaves it none every row stacks, the key over
/// the value at the full content width; the trailing layout ends each value
/// [gap] past the key and aligns every row on its first baseline, the key
/// column layout starts its values and top-aligns the rows its [baselineRows]
/// flags leave off; a hairline [lineColor] runs under every row but the last.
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
      ..baselineRows = baselineRows;
  }
}

class _InfoRowParentData extends ContainerBoxParentData<RenderBox>;

/// Lays out one of the info table's layouts: each row inset inline while its
/// hairline runs the table's full width; the key column the layout's own
/// (140 in the key column layout, the widest key's width in the trailing one,
/// clipped rather than grown past the value column's floor), the trailing
/// layout ending each value a gap past it, the key column layout starting its
/// values, and a row sharing its first baseline where its flag says so. When
/// the floor leaves the key column no room, every row stacks instead: the key
/// on its own line at the row's start, the value below it at the full content
/// width. Answers the intrinsic sizes, dry layout, dry baseline and actual
/// baseline an ancestor asks for. Internal.
class RenderCloudyInfoRows extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _InfoRowParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _InfoRowParentData> {
  /// Constructs the layout.
  // ignore: unnecessary_type_name_in_constructor
  RenderCloudyInfoRows(
    this._layout,
    this._gap,
    this._inline,
    this._lineColor,
    this._textDirection,
    this._childRows,
    this._baselineRows,
  );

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

  // The key column layout's fixed key column while the values need no more
  // room than it leaves.
  static const double _keyColumnWidth = 140;

  // The narrowest value column the table keeps: the key column clips its keys
  // rather than squeeze the values further.
  static const double _minValueColumn = 42;

  // The value column's floor: the widest minimum intrinsic width among the
  // child values, and never under [_minValueColumn]. A mono or text value
  // wraps, so it floors nothing.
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

  // The key column's width, the values' room and whether the rows stack at
  // [maxWidth]: the layout's own key column, but never so wide that the value
  // column falls under its floor; when the floor alone leaves the key column
  // no room, every row stacks instead and the value takes the whole room.
  (double, double, bool) _columns(
    List<(RenderBox, RenderBox)> pairs,
    double maxWidth,
  ) {
    var key = _keyColumnWidth;
    if (_layout == CloudyInfoLayout.trailing) {
      key = 0.0;
      for (final (k, _) in pairs) {
        key = math.max(k.getMaxIntrinsicWidth(double.infinity), key);
      }
    }
    if (!maxWidth.isFinite) return (key, double.infinity, false);
    final room = math.max<double>(0, maxWidth - 2 * _inline);
    final keyRoom = room - _gap - _valueFloor(pairs);
    if (keyRoom <= 0) return (0, room, true);
    key = math.min(key, keyRoom);
    return (key, room - key - _gap, false);
  }

  // The constraints row [i]'s value lays out under: the key column layout
  // gives a mono value the whole value column, as its plain rows' Expanded
  // does, so the rows read alike on both paths; the trailing layout leaves
  // every value at its own width.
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

  // The pixel the key column layout's plain rows give their hairline: the row
  // container's own bottom border, on every row but the last.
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
    final (keyWidth, valueMax, stacked) = _columns(pairs, maxWidth);
    _tellValues(pairs, stacked: stacked);
    var widestValue = 0.0;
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
      // The key column layout's plain rows keep the hairline's pixel in the
      // row they draw it in, so both paths read alike: the row's box grows by
      // that pixel and the line sits on its last row of pixels.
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
    var widestValue = 0.0;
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
  double computeMinIntrinsicWidth(double height) =>
      _intrinsicWidth(height, (child, h) => child.getMinIntrinsicWidth(h));

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _intrinsicWidth(height, (child, h) => child.getMaxIntrinsicWidth(h));

  // The inline insets, the key column, the gap, and the widest value's
  // [measure].
  double _intrinsicWidth(
    double height,
    double Function(RenderBox child, double height) measure,
  ) {
    final pairs = _pairs();
    if (pairs.isEmpty) return 0;
    final (keyWidth, _, _) = _columns(pairs, double.infinity);
    var value = 0.0;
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
  // answers, and its key's own when the rows stack. Read off the current
  // constraints, never off a dry pass.
  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    final pairs = _pairs();
    if (pairs.isEmpty) return null;
    final (key, value) = pairs.first;
    final keyBaseline = key.getDistanceToActualBaseline(baseline);
    if (_columns(pairs, constraints.maxWidth).$3) return keyBaseline;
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

/// A text value wrapped balanced, the web's `text-wrap: balance`: laid out
/// at the narrowest width that keeps the line count its full width gives,
/// never narrower than its widest word, so a balanced value breaks only where
/// a plain wrap could and runs to as many lines.
class _BalancedText extends SingleChildRenderObjectWidget {
  /// Constructs the balanced box.
  // ignore: unnecessary_type_name_in_constructor
  const _BalancedText({required Widget super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderBalanced();
}

class _RenderBalanced extends RenderProxyBox {
  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final child = this.child;
    if (child == null) return constraints.smallest;
    return constraints.constrain(child.getDryLayout(_balanced(constraints)));
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    child.layout(_balanced(constraints), parentUsesSize: true);
    size = constraints.constrain(child.size);
  }

  // The child's box protocol alone (its widest word, its dry height at a
  // width), so it holds whatever the child builds under it.
  BoxConstraints _balanced(BoxConstraints constraints) {
    final child = this.child!;
    final max = constraints.maxWidth;
    if (!max.isFinite || child.getMaxIntrinsicWidth(double.infinity) <= max) {
      return constraints.loosen();
    }
    double height(double width) => child
        .getDryLayout(
          BoxConstraints(maxWidth: width, maxHeight: constraints.maxHeight),
        )
        .height;
    final full = height(max);
    bool keeps(double width) => (height(width) - full).abs() < 0.5;
    var low = child.getMinIntrinsicWidth(double.infinity).clamp(0.0, max);
    var high = max;
    if (keeps(low)) {
      high = low;
    } else {
      // `keeps` fails at low and holds at high: halve until a quarter pixel.
      while (high - low > 0.25) {
        final mid = (low + high) / 2;
        if (keeps(mid)) {
          high = mid;
        } else {
          low = mid;
        }
      }
    }
    return BoxConstraints(maxWidth: high, maxHeight: constraints.maxHeight);
  }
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
}
