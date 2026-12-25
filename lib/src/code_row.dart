// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// Lines of code that go on in the rows below where they are too long: a number
// stays beside its line's first row, every row starts where the line itself
// does, and a small mark says which rows are no lines of their own.
//
// A paragraph costs about the same whether it holds one line or twenty, so the
// lines that surely fit are one, and numbers are drawn from ten figures laid
// out once.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/foundations.dart';
import 'package:cloudy_xui/src/steps_rail.dart' show CloudyStepsRail;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The signs in front of the code, laid out once each: figures, a plus, a
/// minus.
abstract final class _Signs {
  static final Map<(int, Color), TextPainter> _made = {};
  static TextScaler _scaler = TextScaler.noScaling;

  static TextPainter of(int sign, Color ink, TextScaler scaler) {
    // One text size at a time, and never more than a few inks: past that the
    // theme is on its way from one to another.
    if (scaler != _scaler || _made.length > 200) clear();
    _scaler = scaler;
    return _made[(sign, ink)] ??= TextPainter(
      text: TextSpan(
        text: String.fromCharCode(sign),
        style: CloudyType.codeLines.copyWith(color: ink),
      ),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
  }

  static void clear() {
    for (final painter in _made.values) {
      painter.dispose();
    }
    _made.clear();
  }
}

/// Every line of code is one line high, whatever fonts its signs come from, so
/// numbers and code stay level. Internal.
const StrutStyle cloudyCodeStrut = StrutStyle(
  fontFamily: CloudyType.monoFamily,
  fontSize: 12,
  height: 19 / 12,
  leadingDistribution: TextLeadingDistribution.even,
  forceStrutHeight: true,
);

/// How wide one sign of code is under [scaler], and how high a line of it.
/// Internal.
({double sign, double line}) cloudyCodeGrid(TextScaler scaler) {
  final painter = _Signs.of(0x30, const Color(0xFF000000), scaler);
  return (sign: painter.width, line: painter.height);
}

/// How many signs, each [sign] wide, surely fit in a row beside [gutter]
/// wherever code stands on a page: in a block, in a step, in a sheet, in a
/// list. Internal.
int cloudyCodeColumns(BuildContext context, double sign, double gutter) {
  final page = math.min(MediaQuery.sizeOf(context).width, CloudyLayout.column);
  final further = CloudyCodeFurtherIn.of(context);
  return math.max(1, (page - _aside - gutter - further) ~/ sign);
}

// What stands beside code where it is set in furthest by itself: under the
// words of a step.
const double _aside =
    2 * CloudySpace.edge + CloudyStepsRail.wordsAt + 3 * CloudySpace.inset;

/// Tells the code under it that it stands [by] further in than anywhere by
/// itself: in a list, in a quote. Internal.
class CloudyCodeFurtherIn extends InheritedWidget {
  /// Sets [child] in, [by] over all.
  const CloudyCodeFurtherIn({
    required this.by,
    required super.child,
    super.key,
  });

  /// How far, at both sides together.
  final double by;

  /// How far what is built at [context] stands in; 0 by itself.
  static double of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CloudyCodeFurtherIn>()?.by ??
      0;

  @override
  bool updateShouldNotify(CloudyCodeFurtherIn oldWidget) => by != oldWidget.by;
}

/// Whether [line] surely takes [columns] signs at the most. Internal.
bool cloudyCodeFits(String line, int columns) {
  if (line.length > columns) return false;
  for (var i = 0; i < line.length; i++) {
    final sign = line.codeUnitAt(i);
    // A tab is as wide as it is told to be, and signs of the wide scripts and
    // pictures are wider than one.
    if (sign == 0x09 || sign >= 0x1100) return false;
  }
  return true;
}

// A sign of no width that no line breaks at; the mono has it.
const String _joiner = '\u{FEFF}';

/// [spans], the signs of one line, held together so that it breaks only at its
/// blanks: an option, a path or a name is read whole, and one that is torn
/// reads as two. A word longer than [columns] signs breaks where it may; none
/// at all is held for 0. Neither a copy nor a screen reader gets the signs that
/// do it, whose places, as laid out, are handed back. Internal.
({List<TextSpan> spans, List<int> holds}) cloudyCodeHeld(
  List<TextSpan> spans,
  int columns,
) {
  if (columns <= 0) return (spans: spans, holds: const []);
  final line = [for (final span in spans) span.text ?? ''].join();
  bool letter(int sign) =>
      sign >= 0x30 && sign <= 0x39 ||
      sign >= 0x41 && sign <= 0x5A ||
      sign >= 0x61 && sign <= 0x7A ||
      sign == 0x5F;
  bool mark(int sign) => sign > 0x20 && sign < 0x7F && !letter(sign);
  final held = <int>{};
  for (var start = 0; start < line.length;) {
    final next = line.indexOf(' ', start);
    final end = next < 0 ? line.length : next;
    if (end - start <= columns) {
      for (var i = start + 1; i < end; i++) {
        if (mark(line.codeUnitAt(i - 1)) || mark(line.codeUnitAt(i))) {
          held.add(i);
        }
      }
    }
    start = end + 1;
  }
  if (held.isEmpty) return (spans: spans, holds: const []);
  final holds = <int>[];
  var at = 0;
  TextSpan hold(TextSpan span) {
    final text = span.text ?? '';
    final joined = StringBuffer();
    for (var i = 0; i < text.length; i++, at++) {
      if (held.contains(at)) {
        holds.add(at + holds.length);
        joined.write(_joiner);
      }
      joined.writeCharCode(text.codeUnitAt(i));
    }
    return joined.length == text.length
        ? span
        : TextSpan(text: '$joined', semanticsLabel: text, style: span.style);
  }

  return (spans: [for (final span in spans) hold(span)], holds: holds);
}

/// The signs before one line: [text], then [sign] in a colour of its own.
@immutable
class CloudyCodeLead {
  /// Constructs the signs.
  const CloudyCodeLead(this.text, {this.sign = ''});

  /// A number, filled up with blanks at its front.
  final String text;

  /// A plus or a minus.
  final String sign;

  @override
  bool operator ==(Object other) =>
      other is CloudyCodeLead && other.text == text && other.sign == sign;

  @override
  int get hashCode => Object.hash(text, sign);
}

/// Some lines that fit, or one that may not. Internal: the code's lines and a
/// change's lines are made of it.
class CloudyCodeRow extends SingleChildRenderObjectWidget {
  /// Constructs the row.
  const CloudyCodeRow({
    required Widget super.child,
    super.key,
    this.leads = const [],
    this.ink,
    this.signInk,
    this.gutter = 0,
    this.indent = 0,
    this.kept = 0,
    this.turn,
  });

  /// The room left free at its end.
  final double kept;

  /// What stands before each of its lines, first to last, drawn alone: a
  /// screen reader and a copy never get it.
  final List<CloudyCodeLead> leads;

  /// The colour of the numbers there.
  final Color? ink;

  /// The colour of the pluses and minuses there; null takes [ink].
  final Color? signInk;

  /// The room of [leads].
  final double gutter;

  /// The room of the blanks its signs start behind.
  final double indent;

  /// The colour of the mark before each row after the first; null draws none.
  final Color? turn;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderCodeRow()..take(this, MediaQuery.textScalerOf(context));

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderObject renderObject,
  ) => (renderObject as _RenderCodeRow).take(
    this,
    MediaQuery.textScalerOf(context),
  );
}

class _RenderCodeRow extends RenderShiftedBox
    with RelayoutWhenSystemFontsChangeMixin {
  _RenderCodeRow() : super(null);

  CloudyCodeRow? _row;
  TextScaler _scaler = TextScaler.noScaling;

  void take(CloudyCodeRow row, TextScaler scaler) {
    final was = _row;
    _row = row;
    final other = scaler != _scaler;
    _scaler = scaler;
    if (was == null ||
        other ||
        was.gutter != row.gutter ||
        was.kept != row.kept ||
        was.indent != row.indent) {
      markNeedsLayout();
    } else {
      markNeedsPaint();
    }
  }

  @override
  void systemFontsDidChange() {
    super.systemFontsDidChange();
    _Signs.clear();
  }

  // The blanks leave the signs at least this share of the row.
  static const double _mostIndent = 0.4;

  double _start(double width) {
    final CloudyCodeRow(:gutter, :indent) = _row!;
    return width.isFinite
        ? gutter + math.min(indent, math.max(0, width - gutter) * _mostIndent)
        : gutter + indent;
  }

  double _room(double width) => math.max(0, width - _start(width) - _row!.kept);

  BoxConstraints _inner(BoxConstraints constraints) =>
      BoxConstraints(maxWidth: _room(constraints.maxWidth));

  Size _around(BoxConstraints constraints, Size text) => constraints.constrain(
    Size(
      constraints.hasBoundedWidth
          ? constraints.maxWidth
          : _start(double.infinity) + text.width + _row!.kept,
      text.height,
    ),
  );

  @override
  double computeMinIntrinsicWidth(double height) =>
      _row!.gutter + child!.getMinIntrinsicWidth(height) + _row!.kept;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _start(double.infinity) +
      child!.getMaxIntrinsicWidth(height) +
      _row!.kept;

  @override
  double computeMinIntrinsicHeight(double width) =>
      child!.getMinIntrinsicHeight(_room(width));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _around(constraints, child!.getDryLayout(_inner(constraints)));

  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) => child!.getDryBaseline(_inner(constraints), baseline);

  @override
  void performLayout() {
    final child = this.child!
      ..layout(_inner(constraints), parentUsesSize: true);
    (child.parentData! as BoxParentData).offset = Offset(
      _start(constraints.maxWidth),
      0,
    );
    size = _around(constraints, child.size);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    final CloudyCodeRow(:leads, :ink, :signInk, :turn) = _row!;
    final (:sign, :line) = cloudyCodeGrid(_scaler);
    void draw(String signs, Color ink, double x, double y) {
      for (var i = 0; i < signs.length; i++) {
        final c = signs.codeUnitAt(i);
        if (c == 0x20) continue;
        _Signs.of(
          c,
          ink,
          _scaler,
        ).paint(context.canvas, offset + Offset(x + i * sign, y));
      }
    }

    for (final (i, lead) in leads.indexed) {
      draw(lead.text, ink!, 0, i * line);
      if (lead.sign.isEmpty) continue;
      draw(lead.sign, signInk ?? ink, (lead.text.length + 1) * sign, i * line);
    }
    final high = child!.size.height;
    final rows = (high / line).round();
    if (turn == null || rows < 2) return;
    _drawTurns(context.canvas, offset, turn, rows, high / rows);
  }

  // In the room before the signs of each row after the first: down, and on to
  // the right.
  void _drawTurns(
    Canvas canvas,
    Offset offset,
    Color ink,
    int rows,
    double high,
  ) {
    final sign = math.min(high / 19, 1.1);
    final pen = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2 * sign
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    // The room does not grow with the text everywhere, so neither does the mark
    // by much.
    final x = (child!.parentData! as BoxParentData).offset.dx - 8 * sign;
    for (var row = 1; row < rows; row++) {
      final at = offset + Offset(x, (row + 0.5) * high);
      canvas.drawPath(
        Path()
          ..moveTo(at.dx, at.dy - 4 * sign)
          ..relativeLineTo(0, 4 * sign)
          ..relativeLineTo(4.5 * sign, 0)
          ..relativeMoveTo(-2 * sign, -2 * sign)
          ..relativeLineTo(2 * sign, 2 * sign)
          ..relativeLineTo(-2 * sign, 2 * sign),
        pen,
      );
    }
  }
}
