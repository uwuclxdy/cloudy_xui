// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A text and what stands at the end of its line: beside it while both have
// room, under it when they do not. A row's control, a slider's value, a card's
// pills and a group's count all stand by this one rule. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/keeper.dart'
    show CloudyRests, cloudyStackedAtRest;
import 'package:cloudy_xui/src/moving.dart'
    show CloudyTintRun, cloudyPaintFaded;
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/swap.dart'
    show CloudyRoomAhead, cloudyWidthAhead;
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/with_buttons.dart' show CloudySpot;
import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Where the second of a [CloudyPair] goes once it has no room beside the
/// first.
enum CloudyUnder {
  /// Under it at its own width, at the start.
  start,

  /// Under it at its own width, at the end.
  end,

  /// Under it, as wide as both.
  full,
}

/// What a [CloudyPair] that is a whole row takes on the clock of its owner when
/// it changes: the colour of the text and the row's least height, for as long
/// as it speaks of the same thing.
typedef CloudyPairRow = ({
  TickerProvider vsync,
  Object of,
  Color colour,
  double least,
});

/// Lays its `end` at the end of its `text`'s line, or under it. A `note` lies
/// under the text and belongs to it.
///
/// It stands beside while the text keeps its own width or half the line,
/// whichever is less; past that it goes under. Neither is built anew for it,
/// so a field keeps its words and its focus when the window changes.
class CloudyPair extends MultiChildRenderObjectWidget {
  /// Pairs `text` with `end`.
  CloudyPair({
    required Widget text,
    required Widget? end,
    Widget? note,
    super.key,
    this.row,
    this.gap = CloudySpace.inset,
    this.underGap = CloudySpace.nested,
    this.under,
    this.column,
    this.moves = false,
    this.top = false,
  }) : _noted = note != null,
       _ended = end != null,
       super(children: [text, ?note, ?end]);

  final bool _noted;
  final bool _ended;

  /// What it moves as a row; null for a pair that only stands.
  final CloudyPairRow? row;

  /// The least space between the two on one line.
  final double gap;

  /// The space between them one under the other.
  final double underGap;

  /// Where the second goes, read at every layout; null is
  /// [CloudyUnder.start].
  final ValueGetter<CloudyUnder>? under;

  /// How far from the start the second begins, for pairs under each other whose
  /// seconds share one edge. It may take several lines there. A column of more
  /// than half the line is none: the second then goes where it always does.
  final double? column;

  /// Whether the end of a [row] goes from the line to the place under it as one
  /// move, in a room round the pair that takes the new height as one.
  final bool moves;

  /// Whether the end stands at the top of the text instead of in its middle.
  final bool top;

  @override
  RenderCloudyPair createRenderObject(BuildContext context) => RenderCloudyPair(
    gap: gap,
    underGap: underGap,
    under: under,
    column: column,
    textDirection: Directionality.of(context),
  ).._take(context, this);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudyPair renderObject,
  ) => renderObject
    ..gap = gap
    ..underGap = underGap
    ..under = under
    ..column = column
    ..textDirection = Directionality.of(context)
    .._take(context, this);
}

class _PairData extends ContainerBoxParentData<RenderBox>;

/// The render object of a [CloudyPair]. Internal.
class RenderCloudyPair extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _PairData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _PairData>
    implements CloudyRests {
  /// A pair with no children yet.
  RenderCloudyPair({
    required this._gap,
    required this._underGap,
    required this.under,
    required this._column,
    required this._textDirection,
  });

  bool _top = false;

  /// See [CloudyPair.under].
  ValueGetter<CloudyUnder>? under;

  double? _column;

  /// See [CloudyPair.column].
  double? get column => _column;
  set column(double? value) {
    if (value == _column) return;
    _column = value;
    markNeedsLayout();
  }

  // Where the end starts in a line [width] wide; null where it has no edge to
  // share.
  double? _columnIn(double width) {
    final column = _column;
    if (column == null || !_ended || !width.isFinite) return null;
    return column > width / 2 ? null : column;
  }

  double _gap;

  /// See [CloudyPair.gap].
  double get gap => _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  double _underGap;

  /// See [CloudyPair.underGap].
  double get underGap => _underGap;
  set underGap(double value) {
    if (value == _underGap) return;
    _underGap = value;
    markNeedsLayout();
  }

  TextDirection _textDirection;

  /// Which side is the end.
  TextDirection get textDirection => _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  bool _noted = false;
  bool _ended = false;
  CloudyPairRow? _row;
  CloudyTintRun? _tint;
  CloudyGlide? _least;

  void _take(BuildContext context, CloudyPair pair) {
    _noted = pair._noted;
    _ended = pair._ended;
    if (_top != pair.top) {
      _top = pair.top;
      markNeedsLayout();
    }
    final before = _row;
    final row = _row = pair.row;
    if (row == null) return;
    if (pair.moves) {
      _context = context;
      _spot ??= CloudySpot(row.vsync, _moved);
      _wordsSpot ??= CloudySpot(row.vsync, _moved);
    }
    (_tint ??= CloudyTintRun(
      row.vsync,
      markNeedsPaint,
    )).take(context, row.colour, at: before?.of != row.of);
    if (before == null || before.least == row.least) return;
    final least = _least ??= CloudyGlide(vsync: row.vsync, value: before.least)
      ..addListener(markNeedsLayout);
    before.of == row.of ? least.go(context, row.least) : least.hold(row.least);
  }

  @override
  void dispose() {
    _tint?.dispose();
    _least?.dispose();
    _spot?.dispose();
    _wordsSpot?.dispose();
    super.dispose();
  }

  // Where the end stands while it goes from one place to the other.
  CloudySpot? _spot;

  // The words, which stand level with the end or over it.
  CloudySpot? _wordsSpot;
  late BuildContext _context;
  bool? _wasBeside;
  double? _within;
  bool _laying = false;

  void _moved() {
    if (_laying) return;
    if (_wordsSpot case final spot?) _standWords(spot.at.dy);
    if (_end case final last?) {
      final data = last.parentData! as _PairData;
      data.offset = Offset(data.offset.dx, _spot!.at.dy);
    }
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  void _standWords(double top) {
    var at = top;
    for (final words in [_text, ?_note]) {
      final data = words.parentData! as _PairData;
      data.offset = Offset(data.offset.dx, at);
      at += words.size.height;
    }
  }

  // Both at these heights, or on their way there.
  void _go({required double words, required double end, required bool beside}) {
    final spot = _spot;
    final wordsSpot = _wordsSpot;
    if (spot == null || wordsSpot == null) return;
    final fresh = _wasBeside == null || _within != size.width;
    final leaps = _wasBeside != beside;
    _laying = true;
    if (fresh || cloudyReduceMotion(_context)) {
      wordsSpot.stand(Offset(0, words));
    } else {
      wordsSpot.go(_context, Offset(0, words), leaps: leaps);
    }
    if (fresh) {
      spot.stand(Offset(0, end));
    } else {
      spot.go(_context, Offset(0, end), leaps: leaps);
    }
    _laying = false;
    _wasBeside = beside;
    _within = size.width;
    _moved();
  }

  // The room round it shows what it is too low for thing by thing; the end on
  // its way is always inside it.
  @override
  bool paintsChild(RenderBox child) =>
      child != _end || !(_spot?.moving ?? false);

  double get _atLeast => _least?.value ?? _row?.least ?? 0;

  RenderBox get _text => firstChild!;
  RenderBox? get _note => _noted ? childAfter(_text) : null;
  RenderBox? get _end => _ended ? lastChild : null;

  // The text with its note, laid out through [layout]. With [fill] the text
  // takes the whole line, as a room that changes its own content keeps to it.
  Size _words(
    BoxConstraints constraints,
    ChildLayouter layout, {
    bool fill = false,
  }) {
    final text = layout(
      _text,
      fill ? BoxConstraints.tightFor(width: constraints.maxWidth) : constraints,
    );
    final note = _note;
    if (note == null) return text;
    final under = layout(note, constraints);
    return Size(math.max(text.width, under.width), text.height + under.height);
  }

  double _widest(double Function(RenderBox) of) =>
      math.max(of(_text), _note == null ? 0 : of(_note!));

  double _tall(double Function(RenderBox) of) =>
      of(_text) + (_note == null ? 0 : of(_note!));

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _PairData) child.parentData = _PairData();
  }

  // What the text keeps for itself of a line [width] wide.
  double _keeps(double width) => math.min(
    _widest((words) => words.getMaxIntrinsicWidth(double.infinity)),
    width / 2,
  );

  bool _beside(double width, double end) =>
      end <= width - gap - _keeps(width) + precisionErrorTolerance;

  // The lay of both at [width], through [layout], which lays a child out for
  // real or only measures it. The end is laid out rather than asked for its
  // width: what builds itself while it is laid out has no answer to that.
  // While [live], the words keep the room of the end at the width it will have
  // once it stands, so they are laid out once, for the width they will have at
  // the end.
  ({bool beside, Size text, Size end}) _lay(
    BoxConstraints constraints,
    ChildLayouter layout, {
    bool live = false,
  }) {
    final width = constraints.maxWidth;
    final last = _end;
    if (last == null) {
      return (
        beside: true,
        text: _words(BoxConstraints(maxWidth: width), layout),
        end: Size.zero,
      );
    }
    if (!width.isFinite) {
      return (
        beside: true,
        text: _words(const BoxConstraints(), layout),
        end: layout(last, const BoxConstraints()),
      );
    }
    if (_columnIn(width) case final column?) {
      return (
        beside: true,
        text: _words(
          BoxConstraints(maxWidth: math.max(0, column - gap)),
          layout,
        ),
        end: layout(last, BoxConstraints(maxWidth: width - column)),
      );
    }
    var end = layout(last, BoxConstraints(maxWidth: width));
    final ahead = live
        ? math.min(width, math.max<double>(0, cloudyWidthAhead(last)))
        : end.width;
    if (_beside(width, ahead)) {
      final text = _words(
        BoxConstraints(maxWidth: math.max(0, width - gap - ahead)),
        layout,
        fill: _text is CloudyRoomAhead,
      );
      return (beside: true, text: text, end: end);
    }
    if (under?.call() == CloudyUnder.full) {
      end = layout(last, BoxConstraints.tightFor(width: width));
    }
    return (
      beside: false,
      text: _words(BoxConstraints(maxWidth: width), layout),
      end: end,
    );
  }

  Size _sizeOf(
    ({bool beside, Size text, Size end}) lay,
    BoxConstraints constraints,
  ) {
    final width = constraints.maxWidth;
    final (:beside, :text, :end) = lay;
    return constraints.constrain(
      Size(
        width.isFinite ? width : text.width + (_ended ? gap + end.width : 0),
        math.max(_atLeast, _tallOf(lay)),
      ),
    );
  }

  // How far down the words begin: level with an end beside them, or with the
  // first line of one that takes several in its column.
  double _wordsTop(({bool beside, Size text, Size end}) lay, Size size) {
    if (_top) return 0;
    final several =
        _columnIn(size.width) != null &&
        lay.end.height > 2 * lay.text.height - 1;
    return (size.height -
            (lay.beside && !several ? lay.text.height : _tallOf(lay))) /
        2;
  }

  double _tallOf(({bool beside, Size text, Size end}) lay) => lay.beside
      ? math.max(lay.text.height, lay.end.height)
      : lay.text.height + underGap + lay.end.height;

  @override
  double restsAt(double Function(RenderBox child) of) =>
      math.max(_atLeast, cloudyStackedAtRest(this, of));

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      _sizeOf(_lay(constraints, ChildLayoutHelper.dryLayoutChild), constraints);

  @override
  void performLayout() {
    final lay = _lay(constraints, ChildLayoutHelper.layoutChild, live: true);
    size = _sizeOf(lay, constraints);
    final (:beside, :text, :end) = lay;
    final atEnd =
        beside || (under?.call() ?? CloudyUnder.start) == CloudyUnder.end;
    final rtl = textDirection == TextDirection.rtl;
    final column = _columnIn(size.width);
    var at = _wordsTop(lay, size);
    for (final words in [_text, ?_note]) {
      (words.parentData! as _PairData).offset = Offset(
        rtl ? size.width - words.size.width : 0,
        at,
      );
      at += words.size.height;
    }
    if (_end case final last?) {
      (last.parentData! as _PairData).offset = Offset(switch (column) {
        null => atEnd == rtl ? 0 : size.width - end.width,
        final column => rtl ? size.width - column - end.width : column,
      }, beside ? (_top ? 0 : (size.height - end.height) / 2) : at + underGap);
      _go(
        words: (_text.parentData! as _PairData).offset.dy,
        end: (last.parentData! as _PairData).offset.dy,
        beside: beside,
      );
    }
  }

  double _height(double width, double Function(RenderBox, double) of) {
    double words(double width) => _tall((words) => of(words, width));
    final last = _end;
    final double height;
    if (last == null) {
      height = words(width);
    } else if (!width.isFinite) {
      height = math.max(words(width), of(last, width));
    } else if (_columnIn(width) case final column?) {
      height = math.max(
        words(math.max(0, column - gap)),
        of(last, width - column),
      );
    } else {
      final end = math.min(last.getMaxIntrinsicWidth(double.infinity), width);
      height = _beside(width, end)
          ? math.max(words(math.max(0, width - gap - end)), of(last, end))
          : words(width) + underGap + of(last, width);
    }
    return math.max(_atLeast, height);
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      _height(width, (child, w) => child.getMinIntrinsicHeight(w));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _height(width, (child, w) => child.getMaxIntrinsicHeight(w));

  @override
  double computeMinIntrinsicWidth(double height) => math.max(
    _widest((words) => words.getMinIntrinsicWidth(height)),
    _end?.getMinIntrinsicWidth(height) ?? 0,
  );

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _widest((words) => words.getMaxIntrinsicWidth(height)) +
      switch (_end) {
        null => 0,
        final end => gap + end.getMaxIntrinsicWidth(height),
      };

  // The line's baseline is its text's, so a parent lines up on the name.
  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    final distance = _text.getDistanceToActualBaseline(baseline);
    if (distance == null) return null;
    return distance + (_text.parentData! as _PairData).offset.dy;
  }

  @override
  double? computeDryBaseline(
    covariant BoxConstraints constraints,
    TextBaseline baseline,
  ) {
    final lay = _lay(constraints, ChildLayoutHelper.dryLayoutChild);
    final width = constraints.maxWidth;
    final distance = _text.getDryBaseline(
      !width.isFinite
          ? const BoxConstraints()
          : BoxConstraints(
              maxWidth: switch (_columnIn(width)) {
                final column? => math.max(0, column - gap),
                null when _ended && lay.beside => math.max(
                  0,
                  width - gap - lay.end.width,
                ),
                null => width,
              },
            ),
      baseline,
    );
    if (distance == null) return null;
    return distance + _wordsTop(lay, _sizeOf(lay, constraints));
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in getChildrenAsList()) {
      final at = offset + (child.parentData! as _PairData).offset;
      final tint = child == _text ? _tint : null;
      if (tint == null) {
        cloudyPaintFaded(
          context,
          at,
          child,
          child == _end ? _spot?.seen ?? 1 : 1,
          (context, at) => context.paintChild(child, at),
        );
      } else {
        tint.paint(
          context,
          at & child.size,
          () => context.paintChild(child, at),
        );
      }
    }
  }
}
