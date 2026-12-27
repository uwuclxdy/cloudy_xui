// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyDiff and CloudyDiffView: what one text became, line by line, and
// how it is shown. Where long lines are not wrapped, a drag sideways moves them
// under numbers and signs that stay, without building or laying out one.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;
import 'dart:typed_data' show Uint32List;

import 'package:cloudy_xui/src/code_head.dart';
import 'package:cloudy_xui/src/code_lines.dart';
import 'package:cloudy_xui/src/code_row.dart';
import 'package:cloudy_xui/src/code_selection.dart';
import 'package:cloudy_xui/src/code_words.dart';
import 'package:cloudy_xui/src/control_paint.dart';
import 'package:cloudy_xui/src/cut_side.dart';
import 'package:cloudy_xui/src/exact_signs.dart' show CloudyCodeText;
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/glued_text.dart' show cloudyCodeFeatures;
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/in_turn.dart';
import 'package:cloudy_xui/src/keeper.dart';
import 'package:cloudy_xui/src/marks.dart' show CloudySelectsAlone;
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// What happened to a line.
enum CloudyDiffKind {
  /// Nothing.
  same,

  /// It came.
  added,

  /// It went.
  removed,
}

/// One line of a [CloudyDiff].
@immutable
class CloudyDiffLine {
  /// Constructs the line.
  const CloudyDiffLine(
    this.text, {
    this.kind = CloudyDiffKind.same,
    this.changed = const [],
  });

  /// Its text, without its end.
  final String text;

  /// What happened to it.
  final CloudyDiffKind kind;

  /// The letters of it that differ from the line it stands for.
  final List<TextRange> changed;
}

/// What a text became.
///
/// ```dart
/// final diff = CloudyDiff.between(file.before, file.after);
/// ```
///
/// It is worked out once, when it is first asked: keep it, and make a new one
/// only for other texts.
class CloudyDiff {
  /// The diff from [before] to [after].
  CloudyDiff.between(String before, String after)
    : _make = (() => _between(_split(before), _split(after)));

  /// A diff whose [lines] somebody else has worked out.
  CloudyDiff.of(List<CloudyDiffLine> lines) : _make = (() => lines);

  final List<CloudyDiffLine> Function() _make;

  /// Its lines, in the order they are read: what went before what came for it.
  late final List<CloudyDiffLine> lines = List.unmodifiable(_make());

  /// How many lines came.
  late final int added = _count(CloudyDiffKind.added);

  /// How many lines went.
  late final int removed = _count(CloudyDiffKind.removed);

  int _count(CloudyDiffKind kind) =>
      lines.where((line) => line.kind == kind).length;

  static List<String> _split(String text) {
    if (text.isEmpty) return const [];
    final lines = text.split(RegExp('\r\n|\n'));
    // The end of the last line is no line of its own.
    if (lines.last.isEmpty) lines.removeLast();
    return lines;
  }

  static List<CloudyDiffLine> _between(List<String> old, List<String> now) {
    final lines = <CloudyDiffLine>[];
    final gone = <String>[];
    final came = <String>[];
    void turn() {
      final marks = [
        for (var i = 0; i < math.min(gone.length, came.length); i++)
          _letters(gone[i], came[i]),
      ];
      for (final (i, line) in gone.indexed) {
        lines.add(
          CloudyDiffLine(
            line,
            kind: CloudyDiffKind.removed,
            changed: i < marks.length ? marks[i].$1 : const [],
          ),
        );
      }
      for (final (i, line) in came.indexed) {
        lines.add(
          CloudyDiffLine(
            line,
            kind: CloudyDiffKind.added,
            changed: i < marks.length ? marks[i].$2 : const [],
          ),
        );
      }
      gone.clear();
      came.clear();
    }

    for (final (oldAt, nowAt) in _walk(old, now)) {
      if (oldAt != null && nowAt != null) {
        turn();
        lines.add(CloudyDiffLine(old[oldAt]));
      } else if (oldAt != null) {
        gone.add(old[oldAt]);
      } else {
        came.add(now[nowAt!]);
      }
    }
    turn();
    return lines;
  }

  // The steps from [a] to [b]: both places for what they share, one for what
  // only one of them has.
  static List<(int?, int?)> _walk<T>(List<T> a, List<T> b) {
    var start = 0;
    while (start < a.length && start < b.length && a[start] == b[start]) {
      start++;
    }
    var end = 0;
    while (end < a.length - start &&
        end < b.length - start &&
        a[a.length - 1 - end] == b[b.length - 1 - end]) {
      end++;
    }
    final rows = a.length - start - end;
    final columns = b.length - start - end;
    final middle = <(int?, int?)>[];
    if (rows * columns > _most) {
      // Two long texts with nothing in common to either side: what went, then
      // what came.
      middle
        ..addAll([for (var i = 0; i < rows; i++) (start + i, null)])
        ..addAll([for (var i = 0; i < columns; i++) (null, start + i)]);
    } else {
      final wide = columns + 1;
      final common = Uint32List((rows + 1) * wide);
      for (var i = rows - 1; i >= 0; i--) {
        for (var j = columns - 1; j >= 0; j--) {
          common[i * wide + j] = a[start + i] == b[start + j]
              ? common[(i + 1) * wide + j + 1] + 1
              : math.max(common[(i + 1) * wide + j], common[i * wide + j + 1]);
        }
      }
      var i = 0;
      var j = 0;
      while (i < rows || j < columns) {
        if (i < rows && j < columns && a[start + i] == b[start + j]) {
          middle.add((start + i++, start + j++));
        } else if (j >= columns ||
            i < rows &&
                common[(i + 1) * wide + j] >= common[i * wide + j + 1]) {
          middle.add((start + i++, null));
        } else {
          middle.add((null, start + j++));
        }
      }
    }
    return [
      for (var i = 0; i < start; i++) (i, i),
      ...middle,
      for (var i = end; i > 0; i--) (a.length - i, b.length - i),
    ];
  }

  // The most places compared at once, 8 MB of them.
  static const int _most = 2000000;

  static final RegExp _pieces = RegExp(r'\w+|\s+|[^\w\s]');

  // Which letters of two lines differ. Two lines with little in common are two
  // lines, not one that changed: nothing in them is marked.
  static (List<TextRange>, List<TextRange>) _letters(String old, String now) {
    final a = [for (final m in _pieces.allMatches(old)) m[0]!];
    final b = [for (final m in _pieces.allMatches(now)) m[0]!];
    final gone = <TextRange>[];
    final came = <TextRange>[];
    // Two that stand so close are one, or a line would be read in crumbs.
    const near = 3;
    void add(List<TextRange> to, int from, int length) {
      if (to.isNotEmpty && from - to.last.end <= near) {
        to.last = TextRange(start: to.last.start, end: from + length);
      } else {
        to.add(TextRange(start: from, end: from + length));
      }
    }

    var oldAt = 0;
    var nowAt = 0;
    var shared = 0;
    for (final (i, j) in _walk(a, b)) {
      if (i != null && j != null) {
        if (a[i].trim().isNotEmpty) shared += a[i].length;
      } else if (i != null) {
        add(gone, oldAt, a[i].length);
      } else {
        add(came, nowAt, b[j!].length);
      }
      if (i != null) oldAt += a[i].length;
      if (j != null) nowAt += b[j].length;
    }
    final longer = math.max(old.trim().length, now.trim().length);
    return shared * 3 < longer ? (const [], const []) : (gone, came);
  }
}

/// The words a [CloudyDiffView] says by itself.
@immutable
class CloudyDiffWords {
  /// Constructs the words.
  const CloudyDiffWords({
    this.unchanged = _unchanged,
    this.counts = _counts,
    // PLACEHOLDER(copy)
    this.beside = 'Side by side',
    // PLACEHOLDER(copy)
    this.inline = 'Inline',
    // PLACEHOLDER(copy)
    this.added = 'added',
    // PLACEHOLDER(copy)
    this.removed = 'removed',
  });

  /// The row that stands for lines nothing happened to.
  final String Function(int count) unchanged;

  /// The totals over a file, for a screen reader. Omit a side with no lines.
  final String Function(int added, int removed) counts;

  /// The action that puts the two texts beside each other.
  final String beside;

  /// The action that puts the two texts back in one column.
  final String inline;

  // PLACEHOLDER(copy)
  static String _counts(int added, int removed) => [
    if (added > 0) '$added added',
    if (removed > 0) '$removed removed',
  ].join(', ');

  /// A line that came, for a screen reader.
  final String added;

  /// A line that went, for a screen reader.
  final String removed;

  // PLACEHOLDER(copy)
  static String _unchanged(int count) => '$count unchanged lines';
}

/// Shows a [CloudyDiff]: lines that went on red, lines that came on green,
/// the letters that differ stronger, all in the colours of the language that
/// [fileName] or [language] tells. A line too long for the view goes on below
/// it, so nothing of a change is out of sight, and a sign that would turn its
/// line round is written out, as `<U+202E>`. Lines nothing happened to fold
/// into a row that opens them.
///
/// ```dart
/// CloudyDiffView(diff, fileName: 'auth/session.ts')
/// ```
class CloudyDiffView extends StatefulWidget {
  /// Shows [diff].
  const CloudyDiffView(
    this.diff, {
    super.key,
    this.fileName,
    this.language,
    this.sideBySide = false,
    this.onSideBySide,
    this.wraps = true,
    this.from = 1,
    this.style,
    this.words = const CloudyDiffWords(),
  });

  /// What it shows.
  final CloudyDiff diff;

  /// The file's name or path, on a strip over the lines; null shows none.
  final String? fileName;

  /// The language, where no [fileName] tells it.
  final String? language;

  /// Whether what went and what came stand beside each other.
  final bool sideBySide;

  /// With [fileName], adds a button that asks for the other layout. The app
  /// passes the new [sideBySide] back to show it.
  final ValueChanged<bool>? onSideBySide;

  /// Whether a long line goes on in the rows below it. False cuts it at the
  /// edge: a drag sideways moves all lines together under numbers and signs
  /// that stay.
  final bool wraps;

  /// The number of the first line.
  final int from;

  /// Colours a line's text in place of the package, as an app's own
  /// highlighter does. It may change colours and weights, never the letters.
  final TextSpan Function(String line)? style;

  /// The words the view says by itself.
  final CloudyDiffWords words;

  @override
  State<CloudyDiffView> createState() => _CloudyDiffViewState();
}

class _DiffHead extends StatelessWidget {
  const _DiffHead(this.view, this.path);

  final CloudyDiffView view;
  final String path;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final CloudyDiffView(:diff, :sideBySide, :onSideBySide, :words) = view;
    final style = CloudyType.codeLines.copyWith(
      fontWeight: CloudyType.w500,
      height: CloudyType.note.height,
    );
    return Directionality(
      textDirection: TextDirection.ltr,
      child: CloudyCodeStrip(
        path: path,
        trailing: diff.added == 0 && diff.removed == 0
            ? null
            : Semantics(
                container: true,
                excludeSemantics: true,
                label: words.counts(diff.added, diff.removed),
                child: SelectionContainer.disabled(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: CloudySpace.nested,
                    children: [
                      if (diff.added > 0)
                        Text(
                          '+${diff.added}',
                          style: style.copyWith(color: p.success),
                        ),
                      if (diff.removed > 0)
                        Text(
                          '-${diff.removed}',
                          style: style.copyWith(color: p.dangerText),
                        ),
                    ],
                  ),
                ),
              ),
        action: onSideBySide == null
            ? null
            : CloudyPressable(
                onPressed: () => onSideBySide(!sideBySide),
                semanticLabel: sideBySide ? words.inline : words.beside,
                pressedFill: p.surface1,
                corners: CloudyRadii.allCell,
                groundInset: const EdgeInsets.all(CloudySpace.loose),
                child: SizedBox.square(
                  dimension: CloudyControls.hit,
                  child: Center(
                    child: CloudyFollow(
                      to: sideBySide ? 1 : 0,
                      builder: (context, turn) => CustomPaint(
                        size: const Size.square(CloudyControls.glyph),
                        painter: _Columns(turn, p.text2),
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _Columns extends CustomPainter {
  _Columns(this.turn, this.ink) : super(repaint: turn);

  final CloudyGlide turn;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final t = turn.value.clamp(0.0, 1.0);
    final pen = Paint()
      ..color = ink
      ..strokeWidth = cloudyIconStrokeWidth(16)
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    // The frame stays still. The divider grows to span its longer side.
    final half = 5.25 + 0.75 * t;
    canvas
      ..save()
      ..scale(size.width / 16)
      ..drawRRect(
        RRect.fromLTRBR(2, 2.75, 14, 13.25, const Radius.circular(2)),
        pen,
      )
      ..translate(8, 8)
      ..rotate(math.pi / 2 * t)
      ..drawLine(Offset(0, -half), Offset(0, half), pen)
      ..restore();
  }

  @override
  bool shouldRepaint(_Columns old) => old.turn != turn || old.ink != ink;
}

/// A line with its numbers and its colours, or a run of unchanged ones.
class _Numbered {
  _Numbered(this.line, this.old, this.now, this.marks);

  final CloudyDiffLine line;

  /// Its text, and what is drawn of it.
  late final CloudyCodeText code = _drawn(line.text);
  final int? old;
  final int? now;

  /// Counted in the line.
  final List<CloudyCodeMark> marks;
}

class _CloudyDiffViewState extends State<CloudyDiffView> {
  final Set<int> _opened = {};
  late List<_Numbered> _lines = _number();

  // How many unchanged lines stay beside a changed one, and from how many the
  // rest is folded.
  static const int _beside = 3;
  static const int _folds = 4;

  // How many rows are there at once and how many join them with every frame
  // after that; a row is up to so many lines that fit, or one that may not.
  static const int _atOnce = 40;
  static const int _eachFrame = 10;
  static const int _most = 24;

  List<_Numbered> _number() {
    final lines = widget.diff.lines;
    // Each text by itself: a comment or a quote may run over many lines, and
    // what went tells nothing of what stands now.
    final was = _marked(
      lines.where((line) => line.kind != CloudyDiffKind.added),
    );
    final is_ = _marked(
      lines.where((line) => line.kind != CloudyDiffKind.removed),
    );
    var old = 0;
    var now = 0;
    final from = widget.from;
    return [
      for (final line in lines)
        switch (line.kind) {
          CloudyDiffKind.same => _Numbered(
            line,
            from + old++,
            from + now,
            is_[now++],
          ),
          CloudyDiffKind.removed => _Numbered(
            line,
            from + old,
            null,
            was[old++],
          ),
          CloudyDiffKind.added => _Numbered(line, null, from + now, is_[now++]),
        },
    ];
  }

  // The colours of each of [lines], read as the one text they are.
  List<List<CloudyCodeMark>> _marked(Iterable<CloudyDiffLine> lines) {
    final texts = [for (final line in lines) line.text];
    final marks = widget.style != null
        ? const <CloudyCodeMark>[]
        : cloudyCodeMarks(
            texts.join('\n'),
            language: widget.language,
            fileName: widget.fileName,
          );
    var next = 0;
    var start = 0;
    return [
      for (final text in texts)
        () {
          final end = start + text.length;
          final own = <CloudyCodeMark>[];
          while (next < marks.length && marks[next].end <= start) {
            next++;
          }
          for (var i = next; i < marks.length && marks[i].start < end; i++) {
            final CloudyCodeMark(start: a, end: b, :kind) = marks[i];
            own.add(
              CloudyCodeMark(
                math.max(a, start) - start,
                math.min(b, end) - start,
                kind,
              ),
            );
          }
          start = end + 1;
          return own;
        }(),
    ];
  }

  @override
  void didUpdateWidget(CloudyDiffView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final other = !identical(oldWidget.diff, widget.diff);
    if (other) _opened.clear();
    if (other ||
        oldWidget.from != widget.from ||
        oldWidget.fileName != widget.fileName ||
        oldWidget.language != widget.language ||
        (oldWidget.style == null) != (widget.style == null)) {
      _lines = _number();
    }
  }

  // The first line and the end of each run that is or was folded away.
  List<(int, int)> get _runs {
    final runs = <(int, int)>[];
    var start = 0;
    for (var i = 0; i <= _lines.length; i++) {
      final same =
          i < _lines.length && _lines[i].line.kind == CloudyDiffKind.same;
      if (same) continue;
      final from = start == 0 ? 0 : start + _beside;
      final to = i == _lines.length ? i : i - _beside;
      if (to - from >= _folds) runs.add((from, to));
      start = i + 1;
    }
    return runs;
  }

  @override
  Widget build(BuildContext context) {
    final grid = cloudyCodeGrid(MediaQuery.textScalerOf(context));
    final last = _lines.fold(
      0,
      (most, line) => math.max(most, math.max(line.old ?? 0, line.now ?? 0)),
    );
    final numbers = '$last'.length * grid.sign;
    final runs = {for (final (from, to) in _runs) from: to};
    final rows = <Widget>[];
    final preview = CloudyPreview.maybeOf(context);
    Widget column(List<Widget> rows) {
      if (preview == null) return _inTurn(rows, grid.line);
      // A folded run is two widgets, only one of which takes room.
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: preview.groups(rows, grid.line / 2),
      );
    }

    final columns = cloudyCodeColumns(
      context,
      grid.sign,
      _DiffRow.side + numbers + _DiffRow.gutter(grid.sign) + CloudySpace.edge,
    );
    Widget row(List<_Numbered> lines, {bool old = false}) => _DiffRow(
      lines,
      old: old,
      numbers: numbers,
      grid: grid,
      // Half a page has no room worth holding a word together for.
      columns: widget.sideBySide ? 0 : columns,
      wraps: widget.wraps,
      style: widget.style,
      words: widget.words,
    );
    bool fits(int i) {
      if (!widget.wraps) return true;
      final _Numbered(:line, :code) = _lines[i];
      return cloudyCodeFits(line.text, columns) &&
          (code.plain || cloudyCodeFits(code.shown, columns));
    }

    Iterable<Widget> lines(int from, int to) sync* {
      if (widget.sideBySide) {
        yield* _pairs(from, to, row);
        return;
      }
      var i = from;
      while (i < to) {
        final kind = _lines[i].line.kind;
        var end = i + 1;
        while (fits(i) &&
            end < to &&
            end - i < _most &&
            _lines[end].line.kind == kind &&
            fits(end)) {
          end++;
        }
        yield row(_lines.sublist(i, end));
        i = end;
      }
    }

    var at = 0;
    for (final MapEntry(key: from, value: to) in runs.entries) {
      rows.addAll(lines(at, from));
      final opened = _opened.contains(from);
      rows
        ..add(
          CloudySwap(
            room: CloudySwapRoom.glides,
            child: opened
                ? null
                : _Folded(
                    widget.words.unchanged(to - from),
                    start: _DiffRow.side + numbers,
                    onPressed: () {
                      CloudyOpenedByHand.tell(context);
                      setState(() => _opened.add(from));
                    },
                  ),
          ),
        )
        ..add(
          CloudySwap(
            room: CloudySwapRoom.glides,
            child: !opened ? null : column([...lines(from, to)]),
          ),
        );
      at = to;
    }
    rows.addAll(lines(at, _lines.length));
    final fileName = widget.fileName;
    // Two texts beside each other are no one text to select.
    final selects =
        !widget.sideBySide && SelectionContainer.maybeOf(context) == null;
    Widget body = Padding(
      padding: EdgeInsets.only(
        top: fileName == null ? CloudySpace.inset : 0,
        bottom: CloudySpace.inset,
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: _joined(column(rows)),
      ),
    );
    if (selects) body = CloudySelectsAlone(child: body);
    return CloudyCodeGround(
      clips: true,
      goesOn: widget.wraps ? null : Axis.horizontal,
      startStays: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (fileName != null) _DiffHead(widget, fileName),
          if (widget.wraps) body else _aside(context, body, numbers, grid.sign),
        ],
      ),
    );
  }

  static Widget _joined(Widget rows) => CloudyCodeSelection.joined(child: rows);

  static Widget _inTurn(List<Widget> rows, double line) => CloudyInTurn(
    around: _joined,
    atOnce: _atOnce,
    each: _eachFrame,
    rest: (i) =>
        line *
        rows
            .skip(i)
            .fold(0, (n, row) => n + (row is _DiffRow ? row.lines.length : 1)),
    children: rows,
  );

  // The lines as they are, moved sideways together.
  Widget _aside(
    BuildContext context,
    Widget body,
    double numbers,
    double sign,
  ) {
    // One face, one width: the line with the most letters is the longest.
    final longest = _lines.fold(
      0,
      (most, line) => math.max(most, line.code.shown.length),
    );
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context)
          .copyWith(scrollbars: false, overscroll: false),
      child: CloudyFingerMoves(
        child: Scrollable(
          axisDirection: AxisDirection.right,
          viewportBuilder: (context, offset) => _Sideways(
            offset: offset,
            longest: longest * sign + CloudySpace.inset,
            // What every line keeps to itself: its number and its sign.
            fixed: _DiffRow.side + numbers + _DiffRow.gutter(sign),
            halves: widget.sideBySide ? 2 : 1,
            child: _Offset(offset: offset, child: body),
          ),
        ),
      ),
    );
  }

  // What went at the left, what came for it at the right.
  Iterable<Widget> _pairs(
    int from,
    int to,
    Widget Function(List<_Numbered> lines, {bool old}) row,
  ) sync* {
    Widget pair(_Numbered? left, _Numbered? right) => IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: CloudySpace.cut,
        children: [
          Expanded(child: row([?left], old: true)),
          Expanded(child: row([?right])),
        ],
      ),
    );
    var i = from;
    while (i < to) {
      if (_lines[i].line.kind == CloudyDiffKind.same) {
        yield pair(_lines[i], _lines[i]);
        i++;
        continue;
      }
      final gone = <_Numbered>[];
      final came = <_Numbered>[];
      while (i < to && _lines[i].line.kind != CloudyDiffKind.same) {
        (_lines[i].line.kind == CloudyDiffKind.removed ? gone : came).add(
          _lines[i++],
        );
      }
      for (var k = 0; k < math.max(gone.length, came.length); k++) {
        yield pair(gone.elementAtOrNull(k), came.elementAtOrNull(k));
      }
    }
  }
}

// A tab is as wide as two signs.
CloudyCodeText _drawn(String text) => CloudyCodeText(text, tabs: true);

/// Lines of a diff one thing happened to: their numbers, their signs, their
/// letters.
class _DiffRow extends StatelessWidget {
  const _DiffRow(
    this.lines, {
    required this.old,
    required this.numbers,
    required this.grid,
    required this.columns,
    required this.wraps,
    required this.style,
    required this.words,
  });

  /// How many signs surely fit in a row.
  final int columns;

  /// None: the other side has more lines than this one.
  final List<_Numbered> lines;

  /// Whether they stand on the side of what was.
  final bool old;

  /// How wide the highest number is.
  final double numbers;
  final ({double sign, double line}) grid;
  final bool wraps;
  final TextSpan Function(String line)? style;
  final CloudyDiffWords words;

  /// The room before the number, and that of the sign behind it.
  static const double side = CloudySpace.inset;
  static double gutter(double sign) => 2 * sign + CloudySpace.nested;

  // How much of the green or the red lies on a line's ground under the letters
  // that differ: with more of it, code in its colours would not read there.
  static const double _letters = 0.2;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    if (lines.isEmpty) return ColoredBox(color: p.surface1);
    final kind = lines.first.line.kind;
    final (sign, ground, ink, said) = switch (kind) {
      CloudyDiffKind.same => ('', null, p.text4, null),
      CloudyDiffKind.added => ('+', p.successQuiet, p.success, words.added),
      CloudyDiffKind.removed => (
        '-',
        p.dangerQuiet,
        p.dangerText,
        words.removed,
      ),
    };
    final letters = ground == null
        ? null
        : CloudyMix.tint(
            kind == CloudyDiffKind.added ? p.success : p.danger,
            _letters,
            ground,
            p,
          );
    final alone = wraps && lines.length == 1;
    final indent = cloudyCodeIndent(alone ? lines.first.line.text : '');
    final code = alone
        ? lines.first.code
        : _drawn([for (final line in lines) line.line.text].join('\n'));
    var start = 0;
    final signs = <TextSpan>[];
    for (final (i, line) in lines.indexed) {
      if (i > 0) signs.add(const TextSpan(text: '\n'));
      signs.addAll(
        _spans(
          line,
          p,
          code: code,
          start: start,
          from: indent.signs,
          letters: letters,
        ),
      );
      start += line.line.text.length + 1;
    }
    final (:spans, :holds) = cloudyCodeHeld(
      signs,
      alone ? columns - indent.columns : 0,
    );
    final text = Text.rich(
      TextSpan(
        children: [
          ...spans,
          // One sign of no width, or a blank line could not be selected.
          if (alone && lines.first.line.text.length == indent.signs)
            const TextSpan(text: '\u{200B}', semanticsLabel: ''),
        ],
      ),
      softWrap: wraps,
      strutStyle: cloudyCodeStrut,
      style: CloudyType.codeLines.copyWith(
        color: p.text2,
        fontFeatures: cloudyCodeFeatures,
      ),
    );
    final digits = (numbers / grid.sign).round();
    return Semantics(
      container: true,
      value: said,
      child: ColoredBox(
        color: ground ?? const Color(0x00000000),
        child: Padding(
          padding: EdgeInsets.only(
            left: side,
            right: wraps ? CloudySpace.edge : 0,
          ),
          child: CloudyCodeRow(
            gutter: numbers + gutter(grid.sign),
            indent: indent.columns * grid.sign,
            ink: p.text4,
            signInk: ink,
            turn: alone ? p.text4 : null,
            leads: [
              for (final line in lines)
                CloudyCodeLead(
                  '${old ? line.old : line.now ?? line.old}'.padLeft(digits),
                  sign: sign,
                ),
            ],
            child: CloudyCodeSelection(
              code: code,
              places: [(start: 0, blanks: code.at(indent.signs), holds: holds)],
              child: wraps ? text : _Shifted(child: text),
            ),
          ),
        ),
      ),
    );
  }

  /// What is drawn of [numbered], which starts at [start] in [code], behind its
  /// first [from] signs: in their colours, those that differ on a ground of
  /// [letters].
  List<TextSpan> _spans(
    _Numbered numbered,
    CloudyPalette p, {
    required CloudyCodeText code,
    required int start,
    required int from,
    required Color? letters,
  }) {
    final _Numbered(:line, :marks) = numbered;
    final comment = cloudyCodeInk(p, CloudyCodeKind.comment);
    final spans = <TextSpan>[];
    int drawn(int sign) => code.at(start + math.min(sign, line.text.length));
    var at = 0;
    void add(String text, TextStyle? style) {
      var taken = math.max(0, from - at);
      while (taken < text.length) {
        final here = at + taken;
        final range = letters == null
            ? null
            : line.changed
                  .where((range) => here >= range.start && here < range.end)
                  .firstOrNull;
        final next = range != null
            ? range.end
            : line.changed
                  .where((range) => range.start > here)
                  .fold(at + text.length, (n, r) => math.min(n, r.start));
        final to = math.min(text.length, next - at);
        spans.add(
          TextSpan(
            text: code.shown.substring(drawn(here), drawn(at + to)),
            style: range == null
                ? style
                : (style ?? const TextStyle()).copyWith(
                    backgroundColor: letters,
                    // A comment's quiet colour is too quiet there.
                    color: switch (style?.color) {
                      null => p.text,
                      final ink when ink == comment => p.text4,
                      final ink => ink,
                    },
                  ),
          ),
        );
        taken = to;
      }
      at += text.length;
    }

    void walk(InlineSpan span, TextStyle? over) {
      if (span is! TextSpan) return;
      final style = over?.merge(span.style) ?? span.style;
      if (span.text case final text?) add(text, style);
      for (final child in span.children ?? const <InlineSpan>[]) {
        walk(child, style);
      }
    }

    walk(
      style?.call(line.text) ??
          TextSpan(children: cloudyCodeSpans(p, line.text, marks)),
      null,
    );
    return cloudyCodeSigned(p, code, spans, drawn(from));
  }
}

/// The row that stands for lines nothing happened to: three dots where their
/// numbers would stand, and how many they are.
class _Folded extends StatelessWidget {
  const _Folded(this.words, {required this.start, required this.onPressed});

  final String words;

  /// Where the numbers beside it end.
  final double start;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return SelectionContainer.disabled(
      child: CloudyRowPress(
        onPressed: onPressed,
        semanticLabel: words,
        expanded: false,
        pressedFill: p.surface1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: CloudyControls.inRow),
          child: Row(
            children: [
              SizedBox(
                width: math.max(start, CloudyControls.glyphInText + 6),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: IconTheme(
                    data: IconThemeData(
                      color: p.text4,
                      size: CloudyControls.glyphInText,
                    ),
                    child: const CloudyIcon(CloudyIcons.more),
                  ),
                ),
              ),
              const SizedBox(width: CloudySpace.text),
              Expanded(
                child: Text(
                  words,
                  style: CloudyType.note.copyWith(color: p.text3),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Hands the sideways place of all lines down to each.
class _Offset extends InheritedWidget {
  const _Offset({required this.offset, required super.child});

  final ViewportOffset offset;

  static ViewportOffset of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Offset>()!.offset;

  @override
  bool updateShouldNotify(_Offset oldWidget) =>
      !identical(oldWidget.offset, offset);
}

/// Tells the scrollable how far the longest line reaches past its room.
class _Sideways extends SingleChildRenderObjectWidget {
  const _Sideways({
    required this.offset,
    required this.longest,
    required this.fixed,
    required this.halves,
    required super.child,
  });

  final ViewportOffset offset;
  final double longest;
  final double fixed;
  final int halves;

  @override
  _RenderSideways createRenderObject(BuildContext context) =>
      _RenderSideways()..take(this);

  @override
  void updateRenderObject(BuildContext context, _RenderSideways renderObject) =>
      renderObject.take(this);
}

class _RenderSideways extends RenderProxyBox {
  late _Sideways _of;

  void take(_Sideways of) {
    _of = of;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    super.performLayout();
    final room = size.width / _of.halves - _of.fixed;
    _of.offset
      ..applyViewportDimension(math.max(0, room))
      ..applyContentDimensions(0, math.max(0, _of.longest - room));
  }
}

/// A line drawn as far aside as all of them are.
class _Shifted extends SingleChildRenderObjectWidget {
  const _Shifted({required super.child});

  @override
  _RenderShifted createRenderObject(BuildContext context) =>
      _RenderShifted(_Offset.of(context));

  @override
  void updateRenderObject(BuildContext context, _RenderShifted renderObject) =>
      renderObject.offset = _Offset.of(context);
}

class _RenderShifted extends RenderProxyBox {
  _RenderShifted(this._offset);

  ViewportOffset _offset;
  // Written by the widget alone, which never reads it back.
  // ignore: avoid_setters_without_getters
  set offset(ViewportOffset value) {
    if (identical(value, _offset)) return;
    if (attached) _offset.removeListener(markNeedsPaint);
    _offset = value;
    if (attached) _offset.addListener(markNeedsPaint);
    markNeedsPaint();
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

  @override
  void performLayout() {
    final child = this.child!
      ..layout(
        BoxConstraints(maxHeight: constraints.maxHeight),
        parentUsesSize: true,
      );
    size = constraints.constrain(Size(constraints.maxWidth, child.size.height));
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.constrain(
    Size(
      constraints.maxWidth,
      child!.getDryLayout(const BoxConstraints()).height,
    ),
  );

  double get _aside => _offset.hasPixels ? -_offset.pixels : 0;

  @override
  void paint(PaintingContext context, Offset offset) {
    context.canvas
      ..save()
      ..clipRect(offset & size);
    context.paintChild(child!, offset + Offset(_aside, 0));
    context.canvas.restore();
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.translateByDouble(_aside, 0, 0, 1);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintOffset(
        offset: Offset(_aside, 0),
        position: position,
        hitTest: (result, at) => child!.hitTest(result, position: at),
      );
}
