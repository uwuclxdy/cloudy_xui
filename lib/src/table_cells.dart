// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// What stands in the cells of a data table: the name of a column and the press
// that sorts by it, the box that picks a row, and the content of the app.
// Internal: data_table.dart builds with it.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/checkbox.dart';
import 'package:cloudy_xui/src/glued_text.dart' show cloudyNoWords;
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/moving.dart';
import 'package:cloudy_xui/src/pose.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/table_frame.dart';
import 'package:cloudy_xui/src/table_values.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Which edge of its column a cell keeps to.
enum CloudyCellSide {
  /// Where a line begins.
  start,

  /// The middle: a box to press.
  middle,

  /// The right in any language, where the figures of a column stand under each
  /// other.
  right,
}

/// The place of one cell's content. Cells of one line stand in the middle of
/// their row; beside a text of several lines they stand on its first one, where
/// a row is read from.
class CloudyCellBox extends SingleChildRenderObjectWidget {
  /// Constructs the place of [child].
  const CloudyCellBox({
    required super.child,
    super.key,
    this.side = CloudyCellSide.start,
    this.cut = false,
    this.pressed = false,
    this.names = false,
    this.room,
  });

  /// Whether it holds the name of its row, which is set larger than the rest.
  final bool names;

  /// The edge it keeps to.
  final CloudyCellSide side;

  /// Whether the cut to another row follows.
  final bool cut;

  /// Whether its row is one a finger picks, and so as high as one.
  final bool pressed;

  /// The least height of its place, for a placeholder that keeps a row's own.
  final double? room;

  /// The room beside the content.
  static const double beside = CloudySpace.inset;

  static const double _over = CloudySpace.edge;

  EdgeInsets get _pad => EdgeInsets.fromLTRB(
    side == CloudyCellSide.middle ? 0 : beside,
    _over,
    side == CloudyCellSide.middle ? 0 : beside,
    _over + (cut ? CloudySpace.cut : 0),
  );

  double _line(BuildContext context) {
    final style = names ? CloudyType.row : CloudyType.note;
    return MediaQuery.textScalerOf(context).scale(style.fontSize!) *
        style.height!;
  }

  @override
  RenderCloudyCellBox createRenderObject(BuildContext context) =>
      RenderCloudyCellBox()
        ..take(this, _line(context), Directionality.of(context));

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudyCellBox renderObject,
  ) => renderObject.take(this, _line(context), Directionality.of(context));
}

/// The box of a [CloudyCellBox].
class RenderCloudyCellBox extends RenderShiftedBox {
  /// Constructs the box.
  RenderCloudyCellBox() : super(null);

  EdgeInsets _pad = EdgeInsets.zero;
  Alignment _side = Alignment.topLeft;
  double _line = 0;
  Size _least = Size.zero;

  /// Takes what the widget says, the height of a line and the direction.
  void take(CloudyCellBox cell, double line, TextDirection direction) {
    final side = switch (cell.side) {
      CloudyCellSide.start when direction == TextDirection.ltr =>
        Alignment.topLeft,
      CloudyCellSide.middle => Alignment.topCenter,
      _ => Alignment.topRight,
    };
    // A row nobody picks is as high as a button: enough for an eye to stay in.
    final high = cell.pressed ? CloudyControls.row : CloudyControls.button;
    final least = Size(
      cell.side == CloudyCellSide.middle ? CloudyControls.hit : 0,
      math.max(
        high - 2 * CloudyCellBox._over,
        (cell.room ?? 0) - cell._pad.vertical,
      ),
    );
    if (cell._pad == _pad &&
        side == _side &&
        line == _line &&
        least == _least) {
      return;
    }
    _pad = cell._pad;
    _side = side;
    _line = line;
    _least = least;
    markNeedsLayout();
  }

  // What stands over the first line of a text where the row is higher than it.
  double get _lead => math.max(0, (_least.height - _line) / 2);

  double _high(double child) => child <= math.max(_line, _least.height)
      ? math.max(child, _least.height)
      : child + 2 * _lead;

  double _top(double child, double room) {
    // Under two lines everything in the row is one line, whatever stands there.
    if (room < 1.9 * _line + 2 * _lead) return (room - child) / 2;
    final first = math.max(_line, _least.height);
    return child <= first ? (first - child) / 2 : _lead;
  }

  BoxConstraints _inner(BoxConstraints constraints) => BoxConstraints(
    maxWidth: math.max(0, constraints.maxWidth - _pad.horizontal),
  );

  Size _size(BoxConstraints constraints, Size child) => constraints.constrain(
    Size(
      constraints.hasBoundedWidth
          ? constraints.maxWidth
          : math.max(_least.width, child.width + _pad.horizontal),
      _high(child.height) + _pad.vertical,
    ),
  );

  Offset _place(Size size, Size child) => Offset(
    _side
        .alongOffset(Offset(size.width - _pad.horizontal - child.width, 0))
        .translate(_pad.left, 0)
        .dx,
    _pad.top + _top(child.height, size.height - _pad.vertical),
  );

  @override
  double computeMinIntrinsicWidth(double height) => math.max(
    _least.width,
    child!.getMinIntrinsicWidth(double.infinity) + _pad.horizontal,
  );

  @override
  double computeMaxIntrinsicWidth(double height) => math.max(
    _least.width,
    child!.getMaxIntrinsicWidth(double.infinity) + _pad.horizontal,
  );

  @override
  double computeMinIntrinsicHeight(double width) =>
      _high(
        child!.getMinIntrinsicHeight(math.max(0, width - _pad.horizontal)),
      ) +
      _pad.vertical;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _high(
        child!.getMaxIntrinsicHeight(math.max(0, width - _pad.horizontal)),
      ) +
      _pad.vertical;

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _size(constraints, child!.getDryLayout(_inner(constraints)));

  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) {
    final inner = _inner(constraints);
    final line = child!.getDryBaseline(inner, baseline);
    if (line == null) return null;
    final content = child!.getDryLayout(inner);
    return line + _place(_size(constraints, content), content).dy;
  }

  @override
  void performLayout() {
    final child = this.child!
      ..layout(_inner(constraints), parentUsesSize: true);
    size = _size(constraints, child.size);
    (child.parentData! as BoxParentData).offset = _place(size, child.size);
  }
}

/// What a column is called.
class CloudyCellHead extends StatelessWidget {
  /// Constructs the name of a column that does not sort.
  const CloudyCellHead(
    this.label, {
    required this.cut,
    required this.numeric,
    super.key,
  });

  /// The name.
  final String label;

  /// Whether a row follows.
  final bool cut;

  /// Whether the column's cells end at the right.
  final bool numeric;

  static Widget _text(String label, Color color, {required bool numeric}) =>
      Text.rich(
        label.isEmpty ? cloudyNoWords : TextSpan(text: label),
        textAlign: numeric ? TextAlign.right : null,
        style: CloudyType.word.copyWith(color: color),
      );

  @override
  Widget build(BuildContext context) => CloudyCellBox(
    side: numeric ? CloudyCellSide.right : CloudyCellSide.start,
    cut: cut,
    child: _text(
      label,
      CloudyTokens.of(context).palette.text4,
      numeric: numeric,
    ),
  );
}

/// The name of a column that sorts: all of the cell is pressed. The column that
/// sorts now is said in ink, with an arrow in the room beside its name, so that
/// no column changes its width for it.
class CloudyCellSorter extends StatefulWidget {
  /// Constructs the press.
  const CloudyCellSorter(
    this.label, {
    required this.arrow,
    required this.numeric,
    required this.sort,
    required this.onPressed,
    super.key,
  });

  /// The name.
  final String label;

  /// What the arrow is found by.
  final Key arrow;

  /// Whether the column's cells end at the right.
  final bool numeric;

  /// How the column is sorted now.
  final CloudySortDirection sort;

  /// Runs on a press.
  final VoidCallback onPressed;

  @override
  State<CloudyCellSorter> createState() => _CloudyCellSorterState();
}

class _CloudyCellSorterState extends State<CloudyCellSorter>
    with SingleTickerProviderStateMixin {
  // The way the arrow points, kept while it goes, and how often it came: one
  // that comes points where it should, one that is there turns.
  late bool _down = widget.sort == CloudySortDirection.descending;
  int _came = 0;

  @override
  void didUpdateWidget(CloudyCellSorter oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.sort == CloudySortDirection.none) return;
    _down = widget.sort == CloudySortDirection.descending;
    if (oldWidget.sort == CloudySortDirection.none) _came++;
  }

  // The arrow fills the room between the name and the column's edge.
  static const double _side = CloudyCellBox.beside;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final sorts = widget.sort != CloudySortDirection.none;
    final color = sorts ? p.text : p.text4;
    final CloudyCellSorter(:label, :numeric) = widget;
    final ltr = Directionality.of(context) == TextDirection.ltr;
    final before = numeric || !ltr;
    return CloudyBlockRow.pressable(
      onPressed: widget.onPressed,
      semanticLabel: switch (widget.sort) {
        CloudySortDirection.none => label,
        CloudySortDirection.ascending => '$label, sorted ascending',
        CloudySortDirection.descending => '$label, sorted descending',
      },
      minHeight: CloudyControls.button,
      groundInset: const EdgeInsets.all(CloudySpace.loose),
      child: Align(
        alignment: numeric
            ? Alignment.centerRight
            : AlignmentDirectional.centerStart,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            CloudyTinted(
              vsync: this,
              colour: color,
              child: CloudyCellHead._text(label, color, numeric: numeric),
            ),
            Positioned(
              key: widget.arrow,
              top: 0,
              bottom: 0,
              width: _side,
              left: before ? -_side : null,
              right: before ? null : -_side,
              child: Align(
                alignment: before
                    ? Alignment.centerLeft
                    : Alignment.centerRight,
                child: CloudyPosed(
                  to: sorts ? 1 : 0,
                  at: _shown,
                  child: CloudyPosed(
                    key: ValueKey(_came),
                    to: _down ? 1 : 0,
                    at: _turned,
                    child: IconTheme(
                      data: IconThemeData(color: p.text, size: _side - 2),
                      child: const CloudyIcon(CloudyIcons.chevronUp),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static CloudyStand _shown(double t) =>
      (opacity: t.clamp(0, 1), scale: 0.6 + 0.4 * t, turn: 0);

  static CloudyStand _turned(double t) => (opacity: 1, scale: 1, turn: t / 2);
}

/// The cell that picks a row, or all of them: one target as large as the cell,
/// and one node for a screen reader, which hears the name, the state and
/// whether the box has the focus. The box in it is what is seen and what a key
/// reaches.
class CloudyCellPick extends StatefulWidget {
  /// Constructs the cell.
  const CloudyCellPick({
    required this.value,
    required this.label,
    required this.onToggle,
    required this.around,
    super.key,
    this.focusable = true,
    this.holdsFocus = false,
  });

  /// On, off, or null for some of them.
  final bool? value;

  /// What a screen reader calls it.
  final String label;

  /// Runs on a press; null where nothing can be picked.
  final VoidCallback? onToggle;

  /// Puts the cell round the box.
  final Widget Function(Widget box) around;

  /// Whether a screen reader can put the focus here.
  final bool focusable;

  /// Whether a box nothing can be picked with still keeps the focus: the one
  /// over all rows, which come and go under it.
  final bool holdsFocus;

  @override
  State<CloudyCellPick> createState() => _CloudyCellPickState();
}

class _CloudyCellPickState extends State<CloudyCellPick> {
  late final FocusNode _focus = FocusNode()..addListener(_focused);

  @override
  void dispose() {
    _focus
      ..removeListener(_focused)
      ..dispose();
    super.dispose();
  }

  void _focused() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final CloudyCellPick(:value, :onToggle, :focusable) = widget;
    final box = CloudyCheckbox(
      value: value,
      onChanged: onToggle == null ? null : (_) => onToggle(),
      focusNode: _focus,
      // The cell's own node says it.
      semanticLabel: '',
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: onToggle,
      child: Semantics(
        container: true,
        checked: value ?? false,
        mixed: value == null ? true : null,
        enabled: onToggle != null,
        focusable: focusable,
        // Anything but null makes the node one that takes the focus.
        focused: focusable ? _focus.hasFocus : null,
        label: widget.label,
        onTap: cloudyReaderTap(onToggle),
        onFocus: onToggle == null ? null : _focus.requestFocus,
        child: widget.around(
          ExcludeSemantics(
            child: widget.holdsFocus
                ? CloudyFocusWhileDisabled(child: box)
                : box,
          ),
        ),
      ),
    );
  }
}

/// A cell of the body: the app's content in the letters of its column, and its
/// part of the row's press.
class CloudyCellBody extends StatelessWidget {
  /// Constructs the cell.
  const CloudyCellBody({
    required this.box,
    required this.names,
    required this.tone,
    required this.onTap,
    required this.child,
    super.key,
    this.side = CloudyCellSide.start,
    this.cut = false,
    this.pressed = false,
  });

  /// What the place of the content is found by.
  final Key box;

  /// Whether its column names the row.
  final bool names;

  /// How the row stands.
  final CloudyRowTone tone;

  /// Picks the row; null where it cannot be picked.
  final VoidCallback? onTap;

  /// See [CloudyCellBox.side].
  final CloudyCellSide side;

  /// See [CloudyCellBox.cut].
  final bool cut;

  /// See [CloudyCellBox.pressed].
  final bool pressed;

  /// The content.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final figures = side == CloudyCellSide.right;
    final tap = onTap;
    // It stands there whether or not the row can be picked, so that a row
    // whose turn that is keeps the state and the focus of what is in it.
    return MouseRegion(
      cursor: tap == null ? MouseCursor.defer : SystemMouseCursors.click,
      onEnter: tap == null ? null : (_) => tone.hover(context, hovered: true),
      onExit: (_) => tone.hover(context, hovered: false),
      child: GestureDetector(
        behavior: tap == null
            ? HitTestBehavior.deferToChild
            : HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: tap,
        onTapDown: tap == null
            ? null
            : (_) => tone.press(context, pressed: true),
        onTapUp: tap == null
            ? null
            : (_) => tone.press(context, pressed: false),
        onTapCancel: tap == null
            ? null
            : () => tone.press(context, pressed: false),
        child: CloudyCellBox(
          key: box,
          side: side,
          cut: cut,
          pressed: pressed,
          names: names,
          child: DefaultTextStyle(
            style: names
                ? CloudyType.row.copyWith(color: p.text)
                : CloudyType.note.copyWith(
                    color: figures ? p.text : p.text2,
                    fontFeatures: figures ? CloudyType.tnum : null,
                  ),
            textAlign: figures ? TextAlign.right : TextAlign.start,
            child: child,
          ),
        ),
      ),
    );
  }
}
