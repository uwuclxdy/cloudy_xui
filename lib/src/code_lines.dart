// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Lines of code or of a log, laid out a stretch at a time: code that arrives
// word by word lays out the stretch that grows, never the hundreds of lines
// above it.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/code_row.dart';
import 'package:cloudy_xui/src/code_selection.dart';
import 'package:cloudy_xui/src/cut_side.dart';
import 'package:cloudy_xui/src/exact_signs.dart' show CloudyCodeText;
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/glued_text.dart' show cloudyCodeFeatures;
import 'package:cloudy_xui/src/in_turn.dart';
import 'package:cloudy_xui/src/list_end.dart';
import 'package:cloudy_xui/src/marks.dart' show CloudySelectsAlone;
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/gestures.dart' show DeviceGestureSettings;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// What a stretch of code is, for its colour.
enum CloudyCodeKind {
  /// A word of the language.
  keyword,

  /// Quoted text.
  string,

  /// A number, a constant.
  number,

  /// A comment.
  comment,
}

/// One coloured stretch of a `CloudyCodeBlock`'s code: from [start] up to
/// [end], counted in the code's own characters. The block finds those of the
/// languages it knows by itself; an app with a highlighter of its own hands
/// them in.
@immutable
class CloudyCodeMark {
  /// Marks the code from [start] to [end] as [kind].
  const CloudyCodeMark(this.start, this.end, this.kind);

  /// Where it begins.
  final int start;

  /// Where it ends; the character there is no longer in it.
  final int end;

  /// What it is.
  final CloudyCodeKind kind;

  @override
  bool operator ==(Object other) =>
      other is CloudyCodeMark &&
      other.start == start &&
      other.end == end &&
      other.kind == kind;

  @override
  int get hashCode => Object.hash(start, end, kind);
}

/// The colour of [kind] on the lowest tone. Internal.
Color cloudyCodeInk(CloudyPalette p, CloudyCodeKind kind) => switch (kind) {
  CloudyCodeKind.keyword => p.accentText,
  CloudyCodeKind.string => p.success,
  CloudyCodeKind.number => p.accent2,
  CloudyCodeKind.comment => p.textDisabled,
};

/// The signs of [text] from [from] to [to] with the colours of [marks], which
/// count in [text] and lie one behind the other. Internal.
List<TextSpan> cloudyCodeSpans(
  CloudyPalette p,
  String text,
  List<CloudyCodeMark> marks, [
  int from = 0,
  int? to,
]) {
  final end = to ?? text.length;
  final spans = <TextSpan>[];
  var at = from;
  for (final mark in marks) {
    if (mark.start >= end) break;
    final start = math.max(mark.start, at);
    final stop = math.min(mark.end, end);
    if (start >= stop) continue;
    if (start > at) spans.add(TextSpan(text: text.substring(at, start)));
    spans.add(
      TextSpan(
        text: text.substring(start, stop),
        style: TextStyle(color: cloudyCodeInk(p, mark.kind)),
      ),
    );
    at = stop;
  }
  if (at < end) spans.add(TextSpan(text: text.substring(at, end)));
  return spans;
}

/// [spans], which show [code] from the place [from] in what is drawn of it on,
/// with the signs that are written out in the colour of a warning: code can
/// hold the same letters itself. Internal.
List<TextSpan> cloudyCodeSigned(
  CloudyPalette p,
  CloudyCodeText code,
  List<TextSpan> spans, [
  int from = 0,
]) {
  if (code.plain) return spans;
  final signs = [...code.written];
  final signed = <TextSpan>[];
  var start = from;
  for (final span in spans) {
    final text = span.text ?? '';
    final end = start + text.length;
    var at = start;
    void cut(int to, TextStyle? style) {
      if (to <= at) return;
      signed.add(
        TextSpan(text: text.substring(at - start, to - start), style: style),
      );
      at = to;
    }

    for (final sign in signs) {
      if (sign.end <= at || sign.start >= end) continue;
      cut(sign.start, span.style);
      cut(
        math.min(sign.end, end),
        (span.style ?? const TextStyle()).copyWith(color: p.warning),
      );
    }
    cut(end, span.style);
    start = end;
  }
  return signed;
}

/// The blanks [line] starts with: how many signs of it they are, and how many
/// columns wide, a tab two of them. Internal.
({int signs, int columns}) cloudyCodeIndent(String line) {
  var signs = 0;
  var columns = 0;
  for (; signs < line.length; signs++) {
    final sign = line.codeUnitAt(signs);
    if (sign != 0x20 && sign != 0x09) break;
    columns += sign == 0x09 ? 2 : 1;
  }
  return (signs: signs, columns: columns);
}

const TextStyle _codeStyle = CloudyType.codeLines;

/// How many lines one stretch holds.
const int _stretch = 24;

// How many stretches are there at once, more than any screen shows, and how
// many join them with every frame after that.
const int _atOnce = 3;
const int _eachFrame = 1;

class _Part {
  _Part(this._text, this._marks, this.from, this.lines, {required this.wraps});

  final String _text;

  // Counted from the part's own start, in order, none over another.
  final List<CloudyCodeMark> _marks;

  /// Whether its lines wrap: then it is selected by itself, and a copy finds
  /// its way back through [code]; else through what is drawn.
  final bool wraps;

  /// It, and what is drawn of it.
  late final CloudyCodeText code = CloudyCodeText(_text, marked: !wraps);
  String get text => code.shown;

  /// Counted in [text], in order, none over another.
  late final List<CloudyCodeMark> marks = code.plain
      ? _marks
      : [
          for (final CloudyCodeMark(:start, :end, :kind) in _marks)
            CloudyCodeMark(code.at(start), code.at(end), kind),
        ];

  /// The index of its first line, and how many it holds.
  final int from;
  final int lines;

  bool same(_Part other) =>
      _text == other._text &&
      from == other.from &&
      listEquals(_marks, other._marks);

  /// About how many rows its lines take where [columns] signs fit in one; null
  /// wraps none.
  int rows(int? columns) => columns == null
      ? lines
      : pieces(columns, columns).fold(
          0,
          (rows, piece) =>
              rows +
              (piece.alone
                  ? math.max(1, ((piece.end - piece.start) / columns).ceil())
                  : piece.lines),
        );

  /// What of it is laid out by itself where its lines wrap: a line that may be
  /// longer than [columns] signs, and the lines between two of those as one.
  /// The code's very first line has room for [first] signs.
  List<_Piece> pieces(int columns, int first) {
    if (_fits != (columns, first)) {
      _fits = (columns, first);
      _pieces = _cut(columns, first);
    }
    return _pieces;
  }

  (int, int)? _fits;
  List<_Piece> _pieces = const [];

  List<_Piece> _cut(int columns, int first) {
    final pieces = <_Piece>[];
    var start = 0;
    for (var line = 0; line < lines; line++) {
      final next = text.indexOf('\n', start);
      final end = next < 0 ? text.length : next;
      final own = text.substring(start, end);
      final last = pieces.lastOrNull;
      if (!cloudyCodeFits(own, from + line == 0 ? first : columns)) {
        final indent = cloudyCodeIndent(own);
        pieces.add(
          _Piece(
            start,
            end,
            line: line,
            signs: indent.signs,
            columns: indent.columns,
            alone: true,
          ),
        );
      } else if (last == null || last.alone) {
        pieces.add(_Piece(start, end, line: line));
      } else {
        pieces.last = _Piece(
          last.start,
          end,
          line: last.line,
          lines: last.lines + 1,
        );
      }
      start = end + 1;
    }
    return pieces;
  }
}

/// The signs of a part from [start] to [end]: some lines, or [alone] one that
/// starts behind [signs] blanks, [columns] wide.
class _Piece {
  const _Piece(
    this.start,
    this.end, {
    required this.line,
    this.lines = 1,
    this.signs = 0,
    this.columns = 0,
    this.alone = false,
  });

  final int start;
  final int end;

  /// The index of its first line in the part, and how many it holds.
  final int line;
  final int lines;
  final int signs;
  final int columns;
  final bool alone;
}

/// The lines of [code]. Internal: the code block and the log view show it.
///
/// Code longer than a few screens comes a few stretches with each frame, the
/// first screens at once, so however long it is, no frame waits for it.
class CloudyCodeLines extends StatefulWidget {
  /// Constructs the lines.
  const CloudyCodeLines({
    required this.code,
    super.key,
    this.marks = const [],
    this.firstLine,
    this.wraps = false,
    this.kept = 0,
  });

  /// The text.
  final String code;

  /// The room at the end of the first line that something else stands in: a
  /// line that wraps ends before it, one that scrolls can be moved out from
  /// under it.
  final double kept;

  /// Its coloured stretches.
  final List<CloudyCodeMark> marks;

  /// The number of the first line; null draws no numbers.
  final int? firstLine;

  /// Whether a line longer than the box goes on in the next one; false scrolls
  /// sideways.
  final bool wraps;

  @override
  State<CloudyCodeLines> createState() => _CloudyCodeLinesState();
}

class _CloudyCodeLinesState extends State<CloudyCodeLines> {
  List<_Part> _parts = const [];
  List<Widget> _texts = const [];
  List<_Numbers> _numbers = const [];

  @override
  void initState() {
    super.initState();
    _cut();
  }

  @override
  void didUpdateWidget(CloudyCodeLines oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.code != widget.code ||
        oldWidget.wraps != widget.wraps ||
        !listEquals(oldWidget.marks, widget.marks)) {
      _cut();
    } else if (oldWidget.firstLine != widget.firstLine ||
        oldWidget.kept != widget.kept) {
      _count();
    }
    if (oldWidget.wraps != widget.wraps ||
        oldWidget.kept != widget.kept ||
        (oldWidget.firstLine == null) != (widget.firstLine == null)) {
      _frame = null;
    }
  }

  void _cut() {
    final parts = _cutUp(widget.code, widget.marks, wraps: widget.wraps);
    if (!widget.wraps) {
      if (widget.kept > 0) {
        final longer = _longerThanFirst(widget.code);
        if (longer != _longer) _frame = null;
        _longer = longer;
      }
      _texts = [
        for (final (i, part) in parts.indexed)
          switch (_texts.elementAtOrNull(i)) {
            final _PartText stood when stood.part.same(part) => stood,
            _ => _PartText(part),
          },
      ];
    }
    _parts = parts;
    _count();
  }

  void _count() {
    final first = widget.firstLine;
    if (widget.wraps) {
      final last = _parts.last.from + _parts.last.lines;
      final digits = first == null ? 0 : '${first + last - 1}'.length;
      _texts = [
        for (final (i, part) in _parts.indexed)
          switch (_texts.elementAtOrNull(i)) {
            final _PartRows stood
                when stood.part.same(part) &&
                    stood.first == first &&
                    stood.digits == digits &&
                    stood.kept == (i == 0 ? widget.kept : 0) =>
              stood,
            _ => _PartRows(
              part,
              first: first,
              digits: digits,
              kept: i == 0 ? widget.kept : 0,
            ),
          },
      ];
      return;
    }
    if (first == null) return;
    _numbers = [
      for (final (i, part) in _parts.indexed)
        if (i < _numbers.length &&
            _numbers[i].first == first + part.from &&
            _numbers[i].count == part.lines)
          _numbers[i]
        else
          _Numbers(first + part.from, part.lines),
    ];
  }

  static List<_Part> _cutUp(
    String code,
    List<CloudyCodeMark> marks, {
    required bool wraps,
  }) {
    final sorted = [...marks]..sort((a, b) => a.start.compareTo(b.start));
    final parts = <_Part>[];
    var start = 0;
    var from = 0;
    var passed = 0;
    while (true) {
      var end = start;
      var lines = 0;
      var last = false;
      while (lines < _stretch) {
        final next = code.indexOf('\n', end);
        lines++;
        if (next < 0) {
          end = code.length;
          last = true;
          break;
        }
        if (lines == _stretch) {
          end = next;
          break;
        }
        end = next + 1;
      }
      final inside = <CloudyCodeMark>[];
      var at = start;
      while (passed < sorted.length && sorted[passed].end <= start) {
        passed++;
      }
      for (final mark in sorted.skip(passed)) {
        if (mark.start >= end) break;
        final a = math.max(mark.start, at);
        final b = math.min(mark.end, end);
        if (a >= b) continue;
        inside.add(CloudyCodeMark(a - start, b - start, mark.kind));
        at = b;
      }
      parts.add(
        _Part(code.substring(start, end), inside, from, lines, wraps: wraps),
      );
      if (last) return parts;
      start = end + 1;
      from += lines;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _frame = null;
  }

  // The scroller and the selection round the lines: lines that grow reach
  // their column through [_Stretches] and build none of it.
  Widget? _frame;

  @override
  Widget build(BuildContext context) {
    return _Stretches(
      texts: _texts,
      numbers: _numbers,
      parts: _parts,
      child: _frame ??= _buildFrame(context),
    );
  }

  // How many signs the longest line has more than the first. It takes the first
  // one along as far as that; what is left of the room something stands in
  // goes to the end of the way.
  int _longer = 0;

  static int _longerThanFirst(String code) {
    final lines = CloudyCodeText(code).shown.split('\n');
    final longest = lines.fold(0, (most, line) => math.max(most, line.length));
    return longest - lines.first.length;
  }

  double _outFromUnder(BuildContext context) => math.max(
    0,
    widget.kept -
        _longer * cloudyCodeGrid(MediaQuery.textScalerOf(context)).sign,
  );

  Widget _buildFrame(BuildContext context) {
    Widget lines = CloudyCodeSelection.joined(
      drawn: !widget.wraps,
      child: _StretchColumn(
        align: widget.wraps
            ? CrossAxisAlignment.stretch
            : CrossAxisAlignment.start,
      ),
    );
    // Inside an app's own selection the code is a part of it; alone it is
    // selectable by itself.
    if (SelectionContainer.maybeOf(context) == null) {
      lines = CloudySelectsAlone(child: lines);
    }
    if (widget.wraps) return lines;
    // Half of the room between the numbers and the code stays with the numbers,
    // so code that moved never touches them.
    const between = CloudySpace.inset / 2;
    final numbered = widget.firstLine != null;
    final scroller = CloudyFingerMoves(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.fromLTRB(
          numbered ? between : CloudySpace.inset,
          0,
          CloudySpace.inset + (widget.kept == 0 ? 0 : _outFromUnder(context)),
          0,
        ),
        child: lines,
      ),
    );
    if (!numbered) return scroller;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      textDirection: TextDirection.ltr,
      children: [
        const Padding(
          padding: EdgeInsets.only(left: CloudySpace.inset, right: between),
          child: SelectionContainer.disabled(
            child: ExcludeSemantics(
              child: _NumbersRoom(
                child: _StretchColumn(align: CrossAxisAlignment.end),
              ),
            ),
          ),
        ),
        Expanded(child: scroller),
      ],
    );
  }
}

/// Lets a finger move the scroller in [child] sideways although the text in it
/// can be selected. Where the platform names no distance of its own (the web)
/// both wait for the finger to go equally far, and the text would win. It ends
/// as the platform has it: its outline says what is left. Internal.
class CloudyFingerMoves extends StatelessWidget {
  /// Constructs the widget.
  const CloudyFingerMoves({required this.child, super.key});

  /// What holds the scroller.
  final Widget child;

  // The way a finger goes on Android before it moves something.
  static const DeviceGestureSettings _soon = DeviceGestureSettings(
    touchSlop: 8,
  );

  @override
  Widget build(BuildContext context) {
    final slop = MediaQuery.maybeGestureSettingsOf(context)?.touchSlop;
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(
        gestureSettings: slop == null || slop > _soon.touchSlop! ? _soon : null,
      ),
      child: CloudyListEnds(ends: CloudyEnds.none, child: child),
    );
  }
}

/// Hands the stretches to their columns.
class _Stretches extends InheritedWidget {
  const _Stretches({
    required this.texts,
    required this.numbers,
    required this.parts,
    required super.child,
  });

  final List<Widget> texts;
  final List<Widget> numbers;

  /// What each of them is made of.
  final List<_Part> parts;

  @override
  bool updateShouldNotify(_Stretches oldWidget) =>
      !identical(texts, oldWidget.texts) ||
      !identical(numbers, oldWidget.numbers);
}

/// The column of the code, or with [CrossAxisAlignment.end] that of its
/// numbers.
class _StretchColumn extends StatelessWidget {
  const _StretchColumn({required this.align});

  final CrossAxisAlignment align;

  @override
  Widget build(BuildContext context) {
    final stretches = context.dependOnInheritedWidgetOfExactType<_Stretches>()!;
    final parts = stretches.parts;
    final (:sign, :line) = cloudyCodeGrid(MediaQuery.textScalerOf(context));
    final children = align == CrossAxisAlignment.end
        ? stretches.numbers
        : stretches.texts;
    final preview = CloudyPreview.maybeOf(context);
    if (preview != null) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: align,
        children: preview.groups(children, line * _stretch),
      );
    }
    // Only stretched lines wrap; the others scroll.
    final columns = align == CrossAxisAlignment.stretch
        ? cloudyCodeColumns(context, sign, 0)
        : null;
    return CloudyInTurn(
      atOnce: _atOnce,
      each: _eachFrame,
      align: align,
      rest: (i) =>
          line *
          parts.skip(i).fold(0, (rows, part) => rows + part.rows(columns)),
      children: children,
    );
  }
}

/// The room of the numbers. When the tenth or the hundredth line arrives it
/// glides wider, and the code beside it glides along; no text is laid out for
/// it.
class _NumbersRoom extends StatefulWidget {
  const _NumbersRoom({required this.child});

  final Widget child;

  @override
  State<_NumbersRoom> createState() => _NumbersRoomState();
}

class _NumbersRoomState extends State<_NumbersRoom>
    with SingleTickerProviderStateMixin {
  @override
  Widget build(BuildContext context) => _Widening(
    vsync: this,
    scaler: MediaQuery.textScalerOf(context),
    child: widget.child,
  );
}

class _Widening extends SingleChildRenderObjectWidget {
  const _Widening({
    required this.vsync,
    required this.scaler,
    required super.child,
  });

  final TickerProvider vsync;
  final TextScaler scaler;

  @override
  _RenderWidening createRenderObject(BuildContext context) =>
      _RenderWidening(vsync)..take(context, scaler);

  @override
  void updateRenderObject(BuildContext context, _RenderWidening renderObject) =>
      renderObject.take(context, scaler);
}

class _RenderWidening extends RenderShiftedBox {
  _RenderWidening(this._vsync) : super(null);

  final TickerProvider _vsync;
  late BuildContext _context;
  TextScaler? _scaler;
  CloudyGlide? _way;
  bool _setting = false;

  // The room it comes from and the one it heads for; null before the first.
  double _from = 0;
  double? _to;

  void take(BuildContext context, TextScaler scaler) {
    _context = context;
    if (scaler == _scaler) return;
    _scaler = scaler;
    // Another text size lands at once, here as in the lines.
    _to = null;
    markNeedsLayout();
  }

  double get _share => _way?.value ?? 1;

  double _width(double to) => _from + (to - _from) * _share;

  void _head(double to) {
    final was = _to;
    if (was == to) return;
    _to = to;
    _from = was == null ? to : _width(was);
    if (was == null) return;
    final way = _way ??= CloudyGlide(vsync: _vsync, value: 1)
      ..addListener(_moved);
    // It stands where it stood in this frame, so nobody has to hear of it.
    _setting = true;
    way
      ..hold(0)
      ..go(_context, 1);
    _setting = false;
  }

  void _moved() {
    if (!_setting) markNeedsLayout();
  }

  @override
  void performLayout() {
    final child = this.child!
      ..layout(constraints.loosen(), parentUsesSize: true);
    _head(child.size.width);
    size = constraints.constrain(
      Size(_width(child.size.width), child.size.height),
    );
    // The numbers stand at the code, and reach over the room's start while it
    // is still too narrow for them.
    (child.parentData! as BoxParentData).offset = Offset(
      size.width - child.size.width,
      0,
    );
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      constraints.constrain(child!.getDryLayout(constraints.loosen()));

  @override
  void dispose() {
    _way?.dispose();
    super.dispose();
  }
}

/// Reads left to right whatever stands round it, and takes nothing of the
/// text around it.
class _Mono extends StatelessWidget {
  const _Mono(this.span, {required this.color, this.align = TextAlign.left});

  final InlineSpan span;
  final Color color;
  final TextAlign align;

  @override
  Widget build(BuildContext context) => DefaultTextStyle(
    style: const TextStyle(inherit: false),
    child: Text.rich(
      span,
      textAlign: align,
      textDirection: TextDirection.ltr,
      strutStyle: cloudyCodeStrut,
      style: _codeStyle.copyWith(
        color: color,
        fontFeatures: cloudyCodeFeatures,
      ),
    ),
  );
}

class _PartText extends StatelessWidget {
  const _PartText(this.part);

  final _Part part;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return _Mono(
      part.marks.isEmpty && part.code.plain
          ? TextSpan(text: part.text)
          : TextSpan(
              children: cloudyCodeSigned(
                p,
                part.code,
                cloudyCodeSpans(p, part.text, part.marks),
              ),
            ),
      color: p.text2,
    );
  }
}

/// A part whose long lines go on below: each of those is a row of its own.
///
/// Its rows are one thing to select: thousands of them in one list would be
/// sorted anew with every stretch that joins.
class _PartRows extends StatelessWidget {
  const _PartRows(
    this.part, {
    required this.first,
    required this.digits,
    required this.kept,
  });

  final _Part part;

  /// The room its first line leaves free at the end.
  final double kept;

  /// The number of the code's first line; null draws none.
  final int? first;

  /// How many figures the highest number has.
  final int digits;

  @override
  Widget build(BuildContext context) {
    final part = this.part;
    final first = this.first;
    final p = CloudyTokens.of(context).palette;
    final sign = cloudyCodeGrid(MediaQuery.textScalerOf(context)).sign;
    final gutter = first == null ? 0.0 : digits * sign + CloudySpace.inset;
    final columns = cloudyCodeColumns(context, sign, gutter + kept);
    final pieces = part.pieces(
      cloudyCodeColumns(context, sign, gutter),
      columns,
    );
    final texts = [
      for (final piece in pieces)
        cloudyCodeHeld(
          cloudyCodeSigned(
            p,
            part.code,
            cloudyCodeSpans(
              p,
              part.text,
              part.marks,
              piece.start + piece.signs,
              piece.end,
            ),
            piece.start + piece.signs,
          ),
          // Lines that fit break nowhere.
          piece.alone ? columns - piece.columns : 0,
        ),
    ];
    return CloudyCodeSelection(
      code: part.code,
      places: [
        for (final (i, piece) in pieces.indexed)
          (start: piece.start, blanks: piece.signs, holds: texts[i].holds),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, piece) in pieces.indexed)
            CloudyCodeRow(
              gutter: gutter,
              ink: p.textDisabled,
              indent: piece.columns * sign,
              kept: piece.alone && piece.start == 0 ? kept : 0,
              turn: piece.alone ? p.textDisabled : null,
              leads: [
                if (first != null)
                  for (var i = 0; i < piece.lines; i++)
                    CloudyCodeLead(
                      '${first + part.from + piece.line + i}'.padLeft(digits),
                    ),
              ],
              child: _Mono(
                piece.start + piece.signs >= piece.end
                    // One sign of no width, or a blank line could not be
                    // selected.
                    ? const TextSpan(text: '\u{200B}', semanticsLabel: '')
                    : TextSpan(children: texts[i].spans),
                color: p.text2,
              ),
            ),
        ],
      ),
    );
  }
}

class _Numbers extends StatelessWidget {
  const _Numbers(this.first, this.count);

  final int first;
  final int count;

  @override
  Widget build(BuildContext context) => _Mono(
    TextSpan(text: [for (var i = 0; i < count; i++) '${first + i}'].join('\n')),
    color: CloudyTokens.of(context).palette.textDisabled,
    align: TextAlign.right,
  );
}
