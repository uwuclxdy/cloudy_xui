// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyExactText: a command, a path or an address in a sunk box, drawn so that
// what is read is what runs. exact_signs.dart decides what each sign is shown
// as; this file lays the lines out and copies the text itself.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/code_selection.dart' show cloudySelectedIn;
import 'package:cloudy_xui/src/cut_side.dart';
import 'package:cloudy_xui/src/exact_signs.dart';
import 'package:cloudy_xui/src/marks.dart' show CloudySelectsAlone;
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/words_joined.dart' show CloudyHoldsWords;
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Text somebody decides about, shown so nobody is fooled: a command, a path,
/// an address.
///
/// All of it is there: it never scrolls, never ends in dots, and a line breaks
/// at a space only; a word longer than the line goes on in the next one behind
/// a small hook. No two signs are joined into one. A sign that hides, turns
/// the line round or passes for another one is written out in the warning
/// colour, as `<U+202E>`, and so are blanks at a line's end. What is copied is
/// [text] itself, every sign as it came.
///
/// ```dart
/// CloudyExactText('git push --force origin main')
/// ```
///
/// A long press or a drag of the mouse selects, as in any text.
class CloudyExactText extends StatefulWidget {
  /// Shows [text] whole.
  const CloudyExactText(this.text, {super.key, this.numbers});

  /// The text.
  final String text;

  /// Whether its lines are numbered, so a wrapped line is never taken for two.
  /// Null numbers a text of more than one line.
  final bool? numbers;

  @override
  State<CloudyExactText> createState() => _CloudyExactTextState();
}

class _CloudyExactTextState extends State<CloudyExactText> {
  late List<CloudyExactLine> _lines = cloudyExactLines(widget.text);
  late final _ExactSelection _selection = _ExactSelection()
    ..show(widget.text, _lines);

  // Joining signs is the font's `calt`; the rest are other fonts' names for it.
  static const List<FontFeature> _apart = [
    FontFeature.disable('calt'),
    FontFeature.disable('liga'),
    FontFeature.disable('clig'),
    FontFeature.disable('dlig'),
  ];

  @override
  void didUpdateWidget(CloudyExactText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text == widget.text) return;
    _lines = cloudyExactLines(widget.text);
    _selection.show(widget.text, _lines);
  }

  @override
  void dispose() {
    _selection.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final scaler = MediaQuery.textScalerOf(context);
    final style = CloudyType.codeLines.copyWith(
      color: p.text,
      fontFeatures: _apart,
    );
    final written = TextStyle(color: p.warning, fontWeight: CloudyType.w600);
    // A sign from another font keeps the line's height, so none reaches into
    // the lines beside it.
    final strut = StrutStyle.fromTextStyle(style, forceStrutHeight: true);
    // A line break at the very end ends the last line and starts none.
    final shown = _lines.length > 1 && _lines.last.start == _lines.last.end
        ? _lines.length - 1
        : _lines.length;
    final numbered = widget.numbers ?? shown > 1;
    final sign = TextPainter(
      text: TextSpan(text: '0', style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    final column = sign.width;
    final lineHeight = sign.height;
    sign.dispose();
    final lines = SelectionContainer(
      delegate: _selection,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, line) in _lines.take(shown).indexed)
            _ExactLineBox(
              gutter: numbered ? '$shown'.length * column + _gap : 0,
              indent: line.indent * column,
              lineHeight: lineHeight,
              hook: p.warning,
              shown: line,
              number: numbered
                  ? SelectionContainer.disabled(
                      child: ExcludeSemantics(
                        child: Text(
                          '${i + 1}',
                          textAlign: TextAlign.right,
                          style: style.copyWith(color: p.text4),
                          strutStyle: strut,
                          maxLines: 1,
                          softWrap: false,
                        ),
                      ),
                    )
                  : null,
              child: Text.rich(
                TextSpan(
                  children: [
                    // One sign of no width, or a blank line could not be
                    // selected.
                    if (line.runs.isEmpty) const TextSpan(text: '\u{200B}'),
                    for (final run in line.runs)
                      TextSpan(
                        text: run.shown,
                        style: run.written ? written : null,
                      ),
                  ],
                ),
                style: style,
                strutStyle: strut,
                textAlign: TextAlign.left,
                textDirection: TextDirection.ltr,
                overflow: TextOverflow.visible,
                semanticsLabel: line.spoken,
              ),
            ),
        ],
      ),
    );
    final preview = CloudyPreview.maybeOf(context);
    final block = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: CloudySpace.inset,
        vertical: 10,
      ),
      child: DefaultTextStyle(
        style: style,
        child: SelectionContainer.maybeOf(context) == null
            ? CloudySelectsAlone(child: lines)
            : lines,
      ),
    );
    return Directionality(
      textDirection: TextDirection.ltr,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: p.well,
          borderRadius: CloudyRadii.allNested,
        ),
        child: preview?.lines(block, inset: 10) ?? block,
      ),
    );
  }

  // Between the numbers and the text.
  static const double _gap = 10;
}

/// Selects over the lines as one text and copies what they stand for.
class _ExactSelection extends StaticSelectionContainerDelegate
    with CloudyHoldsWords {
  String _text = '';
  List<CloudyExactLine> _lines = const [];

  void show(String text, List<CloudyExactLine> lines) {
    _text = text;
    _lines = lines;
  }

  @override
  SelectedContent? getSelectedContent() {
    int? from;
    var to = 0;
    var last = 0;
    for (final (i, line) in selectables.indexed) {
      final range = cloudySelectedIn(line);
      if (range == null || i >= _lines.length) continue;
      final low = math.min(range.startOffset, range.endOffset);
      final high = math.max(range.startOffset, range.endOffset);
      if (low == high) continue;
      from ??= _lines[i].before(low);
      to = _lines[i].after(high);
      last = i;
    }
    if (from == null) return null;
    // All of it is the text itself, the break that ends it included.
    if (from == 0 && last == selectables.length - 1 && to == _lines[last].end) {
      to = _text.length;
    }
    return SelectedContent(plainText: _text.substring(from, to));
  }
}

enum _Slot { number, text }

/// One line of the text: its number, its indent as room, its signs, and a hook
/// where a word had to break.
class _ExactLineBox
    extends SlottedMultiChildRenderObjectWidget<_Slot, RenderBox> {
  const _ExactLineBox({
    required this.gutter,
    required this.indent,
    required this.lineHeight,
    required this.hook,
    required this.shown,
    required this.number,
    required this.child,
  });

  final double gutter;
  final double indent;
  final double lineHeight;
  final Color hook;
  final CloudyExactLine shown;
  final Widget? number;
  final Widget child;

  @override
  Iterable<_Slot> get slots => _Slot.values;

  @override
  Widget? childForSlot(_Slot slot) => switch (slot) {
    _Slot.number => number,
    _Slot.text => child,
  };

  @override
  _RenderExactLine createRenderObject(BuildContext context) =>
      _RenderExactLine()..take(this);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderExactLine renderObject,
  ) => renderObject.take(this);
}

class _RenderExactLine extends RenderBox
    with SlottedContainerRenderObjectMixin<_Slot, RenderBox> {
  double _gutter = 0;
  double _indent = 0;
  double _lineHeight = 1;
  Color _hook = const Color(0x00000000);
  String _shown = '';

  // Which of its rows, from the top, end inside a word.
  List<int> _broken = const [];

  void take(_ExactLineBox box) {
    _gutter = box.gutter;
    _indent = box.indent;
    _lineHeight = box.lineHeight;
    _hook = box.hook;
    _shown = [for (final run in box.shown.runs) run.shown].join();
    markNeedsLayout();
  }

  RenderBox get _text => childForSlot(_Slot.text)!;
  RenderBox? get _number => childForSlot(_Slot.number);

  @override
  Iterable<RenderBox> get children => [?_number, ?childForSlot(_Slot.text)];

  // An indent leaves the signs at least this share of the line.
  static const double _mostIndent = 0.4;

  double _start(double width) =>
      _gutter + math.min(_indent, math.max(0, width - _gutter) * _mostIndent);

  BoxConstraints _forText(double width) =>
      BoxConstraints(maxWidth: math.max(0, width - _start(width)));

  @override
  double computeMinIntrinsicWidth(double height) =>
      _gutter + _text.getMinIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _gutter + _indent + _text.getMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) =>
      _text.getMinIntrinsicHeight(math.max(0, width - _start(width)));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    if (!constraints.hasBoundedWidth) {
      final text = _text.getDryLayout(const BoxConstraints());
      return constraints.constrain(
        Size(_gutter + _indent + text.width, text.height),
      );
    }
    final width = constraints.maxWidth;
    return constraints.constrain(
      Size(width, _text.getDryLayout(_forText(width)).height),
    );
  }

  @override
  void performLayout() {
    final text = _text;
    final double start;
    if (constraints.hasBoundedWidth) {
      start = _start(constraints.maxWidth);
      text.layout(_forText(constraints.maxWidth), parentUsesSize: true);
    } else {
      start = _gutter + _indent;
      text.layout(const BoxConstraints(), parentUsesSize: true);
    }
    (text.parentData! as BoxParentData).offset = Offset(start, 0);
    if (_number case final number?) {
      number.layout(
        BoxConstraints.tightFor(
          width: math.max(0, _gutter - _CloudyExactTextState._gap),
        ),
      );
      (number.parentData! as BoxParentData).offset = Offset.zero;
    }
    size = constraints.constrain(
      Size(
        constraints.hasBoundedWidth
            ? constraints.maxWidth
            : start + text.size.width,
        text.size.height,
      ),
    );
    _findBroken();
  }

  void _findBroken() {
    final rows = (_text.size.height / _lineHeight).round();
    _broken = const [];
    if (rows < 2) return;
    RenderParagraph? paragraph;
    void find(RenderObject at) {
      if (at is RenderParagraph) {
        paragraph = at;
      } else {
        at.visitChildren(find);
      }
    }

    find(_text);
    final signs = paragraph;
    if (signs == null) return;
    final height = _text.size.height / rows;
    _broken = [
      for (var row = 1; row < rows; row++)
        if (signs.getPositionForOffset(Offset(0, (row + 0.5) * height)).offset
            case final at when at > 0 && at <= _shown.length)
          if (_shown[at - 1] != ' ') row - 1,
    ];
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in children) {
      context.paintChild(
        child,
        offset + (child.parentData! as BoxParentData).offset,
      );
    }
    if (_broken.isEmpty) return;
    final line = Paint()
      ..color = _hook
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    // In the box's own margin, so it takes no room from the signs.
    final height =
        size.height / math.max(1, (size.height / _lineHeight).round());
    for (final row in _broken) {
      final at = offset + Offset(size.width + 3, (row + 0.5) * height);
      context.canvas.drawPath(
        Path()
          ..moveTo(at.dx + 4.5, at.dy - 3.5)
          ..relativeLineTo(0, 5)
          ..relativeLineTo(-4.5, 0)
          ..moveTo(at.dx + 2, at.dy - 0.5)
          ..relativeLineTo(-2, 2)
          ..relativeLineTo(2, 2),
        line,
      );
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final child in children) {
      final hit = result.addWithPaintOffset(
        offset: (child.parentData! as BoxParentData).offset,
        position: position,
        hitTest: (result, at) => child.hitTest(result, position: at),
      );
      if (hit) return true;
    }
    return false;
  }
}
