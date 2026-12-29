// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The words of a voice inside a draft. They come letter by letter, soft at
// first and firmer as they stand; the careful reading takes the place of the
// last one word by word, along the lines; and the caret after the last word
// breathes with the voice. It lays out only when the words change and builds
// nothing in between. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;
import 'dart:ui' show BoxHeightStyle;

import 'package:cloudy_xui/src/control_paint.dart' show cloudyInkBetween;
import 'package:cloudy_xui/src/native_bar.dart' show cloudyShow;
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// How far the words are from being the writer's own.
enum CloudySpokenPhase {
  /// More may come.
  heard,

  /// They are being put right.
  checked,

  /// This is how they stay.
  settled,
}

final RegExp _blank = RegExp(r'\s');

/// The draft round [heard]: [before] and [after] with the blanks that part them
/// from it, as `CloudyComposerController.add` writes them.
(String, String) cloudyRoundSpoken(String before, String heard, String after) {
  if (heard.isEmpty) return (before, after);
  final parts =
      before.isNotEmpty &&
      !_blank.hasMatch(before[before.length - 1]) &&
      !_blank.hasMatch(heard[0]);
  return (
    parts ? '$before ' : before,
    after.isEmpty || _blank.hasMatch(after[0]) ? after : ' $after',
  );
}

double _smooth(double at) {
  final x = clampDouble(at, 0, 1);
  return x * x * (3 - 2 * x);
}

/// The draft and what was heard, in one paragraph.
class CloudySpokenWords extends StatefulWidget {
  /// Constructs the paragraph.
  const CloudySpokenWords({
    required this.before,
    required this.heard,
    required this.after,
    required this.phase,
    required this.level,
    required this.caret,
    required this.lent,
    required this.gone,
    required this.settles,
    super.key,
  });

  /// The draft up to where the voice writes.
  final String before;

  /// What was understood so far.
  final String heard;

  /// The draft after it.
  final String after;

  /// How far the words are.
  final CloudySpokenPhase phase;

  /// How loud the voice is.
  final ValueListenable<double> level;

  /// Whether the caret stands after the last word.
  final bool caret;

  /// Whether the field in the same place shows the draft now.
  final bool lent;

  /// Whether the words have left for somewhere else and are not drawn here.
  final bool gone;

  /// How long they take to settle.
  final Duration settles;

  @override
  State<CloudySpokenWords> createState() => _CloudySpokenWordsState();
}

class _CloudySpokenWordsState extends State<CloudySpokenWords>
    with SingleTickerProviderStateMixin {
  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    const style = CloudyType.reading;
    final CloudySpokenWords(:heard) = widget;
    final (before, after) = cloudyRoundSpoken(
      widget.before,
      heard,
      widget.after,
    );
    return _Spoken(
      vsync: this,
      words: widget,
      before: before,
      after: after,
      palette: p,
      still: cloudyReduceMotion(context),
      child: Text.rich(
        TextSpan(
          text: before,
          style: style.copyWith(color: p.text),
          children: [
            if (heard.isNotEmpty)
              TextSpan(
                text: heard,
                style: TextStyle(color: p.text2),
              ),
            if (after.isNotEmpty) TextSpan(text: after),
          ],
        ),
      ),
    );
  }
}

class _Spoken extends SingleChildRenderObjectWidget {
  const _Spoken({
    required this.vsync,
    required this.words,
    required this.before,
    required this.after,
    required this.palette,
    required this.still,
    required super.child,
  });

  final TickerProvider vsync;
  final CloudySpokenWords words;
  final String before;
  final String after;
  final CloudyPalette palette;
  final bool still;

  @override
  RenderCloudySpoken createRenderObject(BuildContext context) =>
      RenderCloudySpoken(vsync).._take(this);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudySpoken renderObject,
  ) => renderObject._take(this);
}

/// A sign of what was heard.
class _Letter {
  _Letter(this.text, this.start, this.born);

  final String text;
  final int start;

  /// When it begins to show.
  double born;

  late final bool blank = text.trim().isEmpty;

  /// Its place; null until the next layout.
  Rect? at;

  /// Which way it is read.
  TextDirection way = TextDirection.ltr;
}

/// A run of letters that look the same now.
class _Mark {
  _Mark(this.at, this.seen, this.ink);

  Rect at;
  final int seen;
  final Color? ink;
}

/// The words as they stood before a change.
class _Was {
  _Was(
    this.paragraph,
    this.letters,
    this.marks,
    this.first, {
    required this.settles,
  }) : text = paragraph.text,
       within = paragraph.constraints;

  final RenderParagraph paragraph;
  final List<_Letter> letters;
  final InlineSpan text;
  final BoxConstraints within;
  final List<_Mark> marks;

  /// From which sign on they are other ones now.
  final int first;
  final bool settles;

  /// Whether the change has to be seen, or is only more words at the end.
  bool shows = false;

  /// Whether they cross all at once; else one takes the other's place word by
  /// word.
  bool atOnce = false;

  /// The lines from [first] on.
  List<Rect> lines = const [];

  /// Where the word at the end stood, which more letters may send to the next
  /// line.
  Rect? word;
  int wordAt = 0;
}

/// One reading taking the place of another.
class _Turn {
  _Turn(
    this.was,
    this.painter,
    this.lines, {
    required this.way,
    required this.since,
    required this.lasts,
  });

  final _Was was;
  final TextPainter painter;

  /// The lines it goes over, in reading order.
  final List<Rect> lines;
  final TextDirection way;
  final double since;
  final double lasts;

  double get length => lines.fold(0, (sum, line) => sum + line.width);

  /// What is left of [line], [from] so far along it.
  Rect restOf(Rect line, double from) => way == TextDirection.ltr
      ? Rect.fromLTRB(line.left + from, line.top, line.right, line.bottom)
      : Rect.fromLTRB(line.left, line.top, line.right - from, line.bottom);
}

/// The box behind [CloudySpokenWords].
class RenderCloudySpoken extends RenderProxyBox {
  /// Constructs the box, which moves on [vsync].
  RenderCloudySpoken(TickerProvider vsync) {
    _ticker = vsync.createTicker(_tick);
  }

  late final Ticker _ticker;

  // How long a letter comes up, how long until it is as firm as the words
  // before it, and how the letters of one arrival follow each other.
  static final double _comes = CloudyMotion.words.inMilliseconds.toDouble();
  static const double _soft = 180;
  static const double _firms = 1000;
  static const double _quick = 26;
  static const double _slow = 70;
  static const double _arrival = 420;

  // A line opens this long before its first letter, and the first letter of all
  // waits as long for the hint to go from its place.
  static const double _opens = 150;

  // A reading that stays, words that are heard better, and words that go for
  // good.
  double get _settles => _words.settles.inMilliseconds * 0.9;
  static const double _crosses = 180;
  static const double _goes = 70;

  // The words growing dim for the check.
  static const double _dims = 260;

  // Its own clock, in milliseconds: it stands while nothing moves.
  double _now = 0;
  Duration _last = Duration.zero;

  _Spoken? _shown;
  List<_Letter> _letters = [];
  // All the words, whether they show yet or not.
  Size? _room;
  double _width = 0;

  // Whether the words are other ones than those laid out last.
  bool _stale = false;
  _Was? _changed;
  _Turn? _turn;

  ValueListenable<double>? _level;

  double _dim = 0;
  double _loud = 0;
  double _upright = 0;
  Offset? _caretAt;

  CloudySpokenWords get _words => _shown!.words;
  bool get _still => _shown!.still;
  bool get _lent => _words.lent;
  bool get _settled => _words.phase == CloudySpokenPhase.settled;

  // Takes what the widget says.
  void _take(_Spoken shown) {
    final old = _shown;
    if (old == null) {
      _letters = _spell(shown, 0, const []);
      _shown = shown;
      _dim = shown.words.phase == CloudySpokenPhase.checked ? 1 : 0;
    } else {
      final settles =
          shown.words.phase == CloudySpokenPhase.settled && !_settled;
      final other =
          old.before != shown.before ||
          old.words.heard != shown.words.heard ||
          old.after != shown.after;
      if (other || settles) _change(shown, settles: settles);
      _shown = shown;
      _stale = _stale || other;
      // With no other word there is no layout to wait for.
      if (!other && _changed != null) _begin();
      if (shown.words.heard.isEmpty && !shown.words.caret) _upright = 0;
    }
    final CloudySpokenWords(:level) = shown.words;
    if (!identical(level, _level)) {
      if (attached) _level?.removeListener(_hears);
      _level = level;
      if (attached) level.addListener(_hears);
    }
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _level?.addListener(_hears);
  }

  @override
  void detach() {
    _level?.removeListener(_hears);
    super.detach();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _end();
    super.dispose();
  }

  void _end() {
    _turn?.painter.dispose();
    _turn = null;
  }

  // ---- the words change ----

  // The letters of [shown] from the sign [first] on, the ones before it kept.
  static List<_Letter> _spell(
    _Spoken shown,
    int first,
    List<double> born, [
    List<_Letter> kept = const [],
  ]) {
    final letters = kept.sublist(0, first);
    var at =
        shown.before.length +
        letters.fold<int>(0, (sum, letter) => sum + letter.text.length);
    for (final (i, sign) in shown.words.heard.characters.indexed) {
      if (i < first) continue;
      final since = i - first < born.length
          ? born[i - first]
          : double.negativeInfinity;
      letters.add(_Letter(sign, at, since));
      at += sign.length;
    }
    return letters;
  }

  static int _wordAt(List<_Letter> letters, int from) {
    var at = from;
    while (at > 0 && !letters[at - 1].blank) {
      at--;
    }
    return at;
  }

  void _change(_Spoken shown, {required bool settles}) {
    final old = _shown!;
    final before = _letters;
    final signs = shown.words.heard.characters.toList();
    var same = 0;
    if (old.before == shown.before) {
      while (same < before.length &&
          same < signs.length &&
          before[same].text == signs[same]) {
        same++;
      }
    }
    // A word that is another one now is so from its first letter on.
    final more = same == before.length;
    final first = settles
        ? 0
        : more
        ? same
        : _wordAt(before, same);
    final paragraph = _paragraph;
    if (_stale || _room == null) {
      // Changed again before it was seen: there is nothing to change from.
      _changed = null;
    } else if (paragraph != null) {
      _remember(paragraph, first, settles: settles)
        ..shows =
            settles ||
            !more ||
            old.before != shown.before ||
            old.after != shown.after ||
            shown.after.isNotEmpty
        ..atOnce = !settles || signs.isEmpty || old.before != shown.before;
    }
    if (old.before == shown.before && more && signs.length == same) {
      // The same words: they only settle, or the draft round them is another.
      _letters = _spell(shown, same, const [], before);
      return;
    }
    final turns = _changed?.shows ?? false;
    var last = before.fold(
      before.isEmpty
          ? _now + _opens
          : turns
          ? _now + _crosses
          : _now,
      (at, letter) => math.max(at, letter.born),
    );
    final waits = before.where((letter) => letter.born > _now).length;
    final fresh = signs.length - math.max(same, before.length);
    final step = (_arrival / math.max(1, waits + fresh)).clamp(_quick, _slow);
    _letters = _spell(shown, first, [
      for (var i = first; i < signs.length; i++)
        // One that stands where another stood is there at once: the turn from
        // one to the other shows it.
        if (i < before.length)
          math.min(before[i].born, _now - _comes)
        else if (_still)
          _now
        else
          last = math.max(last + step, _now),
    ], before);
  }

  _Was _remember(
    RenderParagraph paragraph,
    int first, {
    required bool settles,
  }) {
    final was = _changed = _Was(
      paragraph,
      _letters,
      _marksNow(),
      first,
      settles: settles,
    )..lines = _linesFrom(paragraph, _offsetOf(first));
    if (_letters.isNotEmpty) {
      was.wordAt = _wordAt(_letters, _letters.length);
      if (was.wordAt < _letters.length) was.word = _letters[was.wordAt].at;
    }
    return was;
  }

  int _offsetOf(int letter) => letter < _letters.length
      ? _letters[letter].start
      : _shown!.before.length + _words.heard.length;

  // What stands from [offset] on, a rect for each line.
  static List<Rect> _linesFrom(RenderParagraph paragraph, int offset) {
    final whole = paragraph.text.toPlainText().length;
    final lines = <Rect>[];
    if (offset >= whole) return lines;
    for (final box in paragraph.getBoxesForSelection(
      TextSelection(baseOffset: offset, extentOffset: whole),
      boxHeightStyle: BoxHeightStyle.max,
    )) {
      final rect = box.toRect();
      if (lines.isNotEmpty && (lines.last.top - rect.top).abs() < 1) {
        lines.last = lines.last.expandToInclude(rect);
      } else {
        lines.add(rect);
      }
    }
    return lines;
  }

  // ---- where they stand ----

  RenderParagraph? get _paragraph {
    RenderObject? at = child;
    while (at != null && at is! RenderParagraph) {
      RenderObject? next;
      at.visitChildren((child) => next = child);
      at = next;
    }
    return at as RenderParagraph?;
  }

  @override
  void performLayout() {
    final (room, width) = (_room, _width);
    super.performLayout();
    _stale = false;
    _room = size;
    _width = constraints.maxWidth;
    if (room != null && width != _width) {
      // Another width breaks every line anew: nothing travels over that.
      _end();
      _changed = null;
      for (final letter in _letters) {
        letter.at = null;
      }
    }
    _place();
    if (_changed != null) _begin();
    size = Size(size.width, _tall = _tallNow);
  }

  void _place() {
    final paragraph = _paragraph!;
    // The word at the end goes to the next line as a whole.
    final from = _changed?.wordAt ?? 0;
    for (final (i, letter) in _letters.indexed) {
      if (letter.at != null && i < from) continue;
      final boxes = paragraph.getBoxesForSelection(
        TextSelection(
          baseOffset: letter.start,
          extentOffset: letter.start + letter.text.length,
        ),
        boxHeightStyle: BoxHeightStyle.max,
      );
      // The blank before a word may hang at the end of the line above it.
      letter.at = boxes.isEmpty ? null : boxes.last.toRect();
      if (boxes.isNotEmpty) letter.way = boxes.last.direction;
    }
  }

  // A line that no letter has come to yet takes no room.
  double get _tallNow {
    final full = _room!.height;
    if (_settled || _still || _shown!.after.isNotEmpty) return full;
    final next = _letters.indexWhere((letter) => letter.born > _now + _opens);
    if (next < 0) return full;
    final last = next == 0 ? null : _letters[next - 1].at;
    return last?.bottom ??
        _paragraph!.getFullHeightForCaret(const TextPosition(offset: 0));
  }

  double _tall = 0;

  void _begin() {
    final was = _changed!;
    _changed = null;
    var first = was.first;
    var lines = was.lines;
    if (was.word case final word? when was.wordAt < _letters.length) {
      final at = _letters[was.wordAt].at;
      if (!was.shows && at != null && (at.top - word.top).abs() > 1) {
        first = was.wordAt;
        lines = [word];
        was
          ..shows = true
          ..atOnce = true;
      }
    }
    if (!was.shows) return;
    _end();
    final all = [...lines, ..._linesFrom(_paragraph!, _offsetOf(first))]
      ..sort((a, b) => a.top.compareTo(b.top));
    final merged = <Rect>[];
    for (final line in all) {
      if (merged.isNotEmpty && (merged.last.top - line.top).abs() < 1) {
        merged.last = merged.last.expandToInclude(line);
      } else {
        merged.add(line);
      }
    }
    if (merged.isEmpty) return;
    _turn = _Turn(
      was,
      TextPainter(
        text: was.text,
        textDirection: was.paragraph.textDirection,
        textScaler: was.paragraph.textScaler,
        strutStyle: was.paragraph.strutStyle,
        textAlign: was.paragraph.textAlign,
      )..layout(minWidth: was.within.minWidth, maxWidth: was.within.maxWidth),
      merged,
      way: _letters.isEmpty
          ? was.paragraph.textDirection
          : _letters[math.min(first, _letters.length - 1)].way,
      since: _now,
      lasts: _letters.isEmpty
          ? _goes
          : was.atOnce
          ? _crosses
          : _settles,
    );
  }

  // ---- the clock ----

  // Its clock runs from one paint to the next: scrolled out of sight it is not
  // painted, and rests however loud somebody speaks.
  bool _painted = false;

  void _hears() {
    if (!_words.caret || _ticker.isActive) return;
    if ((_level!.value - _loud).abs() > 0.02) markNeedsPaint();
  }

  void _wake() {
    _painted = true;
    if (_ticker.isActive || !_moves) return;
    _last = Duration.zero;
    _ticker.start();
  }

  double get _dimGoal => _words.phase == CloudySpokenPhase.checked ? 1 : 0;
  double get _loudGoal => _words.caret ? clampDouble(_level!.value, 0, 1) : 0;
  double get _uprightGoal => _words.caret ? 1 : 0;

  // The caret is on its way to the last letter that has begun to show.
  bool _slides = false;

  bool get _moves {
    if (_turn != null || _changed != null || _slides) return true;
    if (_dim != _dimGoal || _upright != _uprightGoal) return true;
    if ((_loud - _loudGoal).abs() > 0.004) return true;
    if (_settled) return false;
    return _letters.any(
      (letter) => _now - letter.born < _comes + _soft + _firms,
    );
  }

  static double _toward(double from, double to, double by) =>
      from < to ? math.min(to, from + by) : math.max(to, from - by);

  void _tick(Duration elapsed) {
    final passed = (elapsed - _last).inMicroseconds / 1000;
    _last = elapsed;
    _now += passed;
    _dim = _toward(_dim, _dimGoal, passed / _dims);
    _upright = _toward(_upright, _uprightGoal, passed / 120);
    final goal = _loudGoal;
    _loud +=
        (goal - _loud) * (1 - math.exp(-passed / (goal > _loud ? 45 : 130)));
    if ((_loud - goal).abs() < 0.004) _loud = goal;
    if (_turn case final turn? when _now - turn.since >= turn.lasts) _end();
    _follow(passed);
    if (_room != null && _tallNow != _tall) markNeedsLayout();
    if (!_moves || !_painted) _ticker.stop();
    _painted = false;
    markNeedsPaint();
  }

  // ---- the caret ----

  static const double _caretWide = 3;

  // From the last letter to the middle of the caret.
  static const double _caretGap = 5;

  Offset? _caretGoal() {
    final paragraph = _paragraph;
    if (paragraph == null) return null;
    final next = _letters.indexWhere((letter) => letter.born > _now);
    final seen = next < 0 ? _letters.length : next;
    if (seen > 0) {
      final _Letter(:at, :way) = _letters[seen - 1];
      if (at != null) {
        return Offset(
          way == TextDirection.ltr ? at.right + _caretGap : at.left - _caretGap,
          at.center.dy,
        );
      }
    }
    final ltr = paragraph.textDirection == TextDirection.ltr;
    final before = _shown!.before;
    final at = TextPosition(offset: before.length);
    // It begins a line where the line's first letter does, and stands in the
    // blank before a word.
    final gap = before.isEmpty || before.endsWith('\n')
        ? _caretWide / 2
        : _blank.hasMatch(before[before.length - 1])
        ? 0.0
        : _caretGap;
    return paragraph.getOffsetForCaret(at, Rect.zero) +
        Offset(ltr ? gap : -gap, paragraph.getFullHeightForCaret(at) / 2);
  }

  // Where the line the caret stands on now begins.
  Offset? _lineStart(Offset goal) {
    for (final _Letter(:at, :way) in _letters) {
      if (at == null || (at.center.dy - goal.dy).abs() > 1) continue;
      return Offset(
        way == TextDirection.ltr
            ? at.left + _caretWide / 2
            : at.right - _caretWide / 2,
        goal.dy,
      );
    }
    return null;
  }

  // It slides along its line and starts the next one at its beginning.
  void _follow(double passed) {
    final goal = _caretGoal();
    final at = _caretAt;
    if (goal == null || at == null || _still || (at.dy - goal.dy).abs() > 1) {
      final next = goal == null || at == null || _still || goal.dy < at.dy
          ? goal
          : _lineStart(goal) ?? goal;
      _caretAt = next;
      _slides = next != goal;
      // With more of the draft after it, the end is not where it writes.
      if (goal != null && _shown!.after.isNotEmpty) {
        final line = Rect.fromCenter(
          center: goal,
          width: 0,
          height:
              3 *
              _paragraph!.getFullHeightForCaret(const TextPosition(offset: 0)),
        );
        cloudyShow(
          this,
          rect: line.intersect(Offset.zero & size),
          duration: CloudyMotion.still,
          curve: Curves.easeOut,
        );
      }
      return;
    }
    final left = (goal.dx - at.dx) * math.exp(-passed / 28);
    _slides = left.abs() > 0.2;
    _caretAt = _slides ? Offset(goal.dx - left, goal.dy) : goal;
  }

  void _paintCaret(Canvas canvas, Offset offset) {
    final up = _smooth(_upright);
    if (up == 0) return;
    final at = _slides ? _caretAt : _caretAt = _caretGoal();
    if (at == null) return;
    final line = _paragraph!.getFullHeightForCaret(
      const TextPosition(offset: 0),
    );
    final tall = line * (0.45 + (_still ? 0.2 : 0.42 * _loud)) * up;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: offset + at, width: _caretWide, height: tall),
        const Radius.circular(_caretWide / 2),
      ),
      Paint()
        ..color = _shown!.palette.accent.withValues(
          alpha: (0.6 + 0.4 * _loud) * up,
        ),
    );
  }

  // ---- what is seen ----

  static const int _steps = 16;

  @override
  void paint(PaintingContext context, Offset offset) {
    _wake();
    if (_words.gone || (_lent && _settled)) return;
    final canvas = context.canvas;
    final marks = _marksNow();
    final turn = _turn;
    if (marks.isEmpty && turn == null && !_lent) {
      super.paint(context, offset);
    } else {
      // What leaves may have more lines than what is there now.
      final bounds = (turn?.lines ?? const <Rect>[])
          .fold(Offset.zero & size, (all, line) => all.expandToInclude(line))
          .shift(offset)
          .inflate(CloudySpace.between);
      canvas.saveLayer(bounds, Paint());
      super.paint(context, offset);
      _paintMarks(canvas, offset, marks);
      if (_lent) _lend(canvas, offset);
      final done = turn == null ? 0.0 : (_now - turn.since) / turn.lasts;
      if (turn != null) _hideComing(canvas, offset, turn, done);
      canvas.restore();
      if (turn != null) {
        canvas.saveLayer(bounds, Paint());
        _paintLeaving(canvas, offset, turn, done);
        canvas.restore();
      }
    }
    _paintCaret(canvas, offset);
  }

  static void _paintMarks(Canvas canvas, Offset offset, List<_Mark> marks) {
    for (final mark in marks) {
      final at = mark.at.shift(offset);
      if (mark.ink case final ink?) {
        canvas.drawRect(
          at,
          Paint()
            ..blendMode = BlendMode.srcATop
            ..color = ink,
        );
      }
      if (mark.seen < _steps) {
        canvas.drawRect(at, _out(1 - mark.seen / _steps));
      }
    }
  }

  static Paint _out(double share) => Paint()
    ..blendMode = BlendMode.dstOut
    ..color = Color.fromRGBO(0, 0, 0, share);

  // Of words that cross at once, one is nearly gone before the other is there.
  static double _goneAt(double done) => _smooth(done * 1.8);
  static double _hereAt(double done) => _smooth(done * 1.8 - 0.8);

  // Takes out of the words what has not come yet.
  void _hideComing(Canvas canvas, Offset offset, _Turn turn, double done) {
    if (turn.was.atOnce) {
      for (final line in turn.lines) {
        canvas.drawRect(line.shift(offset), _out(1 - _hereAt(done)));
      }
      return;
    }
    for (final (line, comes, _, _) in _seams(turn, done)) {
      canvas.drawRect(turn.restOf(line, comes).shift(offset), _out(1));
    }
  }

  // Draws of the words before what has not gone yet.
  void _paintLeaving(Canvas canvas, Offset offset, _Turn turn, double done) {
    void words() {
      turn.painter.paint(canvas, offset);
      _paintMarks(canvas, offset, turn.was.marks);
    }

    final whole = Path();
    if (turn.was.atOnce) {
      for (final line in turn.lines) {
        whole.addRect(line.shift(offset));
      }
      canvas.clipPath(whole);
      words();
      for (final line in turn.lines) {
        canvas.drawRect(line.shift(offset), _out(_goneAt(done)));
      }
      return;
    }
    for (final (line, _, goes, aside) in _seams(turn, done)) {
      final rest = turn.restOf(line, goes).shift(offset);
      if (rest.isEmpty) continue;
      if (aside == 0) {
        whole.addRect(rest);
        continue;
      }
      canvas
        ..save()
        ..translate(aside, 0)
        ..clipRect(rest);
      words();
      canvas.restore();
    }
    canvas
      ..save()
      ..clipPath(whole);
    words();
    canvas.restore();
  }

  // For each line: up to where the new words show, from where on the old ones
  // do, and how far aside those stand to join them.
  List<(Rect, double, double, double)> _seams(_Turn turn, double done) {
    final front = done * turn.length;
    var passed = 0.0;
    return [
      for (final line in turn.lines)
        () {
          final at = clampDouble(front - passed, 0, line.width);
          passed += line.width;
          if (at == 0 || at == line.width) return (line, at, at, 0.0);
          final (comes, goes, aside) = _seam(turn, line, at);
          return (line, comes, goes, aside);
        }(),
    ];
  }

  // More than this is another word, and not the same one a little further on.
  static const double _nudge = 12;

  // The two part between whole words: a letter that stands elsewhere now is
  // never seen twice, and none is cut.
  (double, double, double) _seam(_Turn turn, Rect line, double at) {
    var comes = 0.0;
    double? next;
    for (final (from, to) in _wordsIn(_letters, line, turn.way)) {
      if (from < at) {
        comes = math.max(comes, to);
      } else {
        next = math.min(next ?? from, from);
      }
    }
    if (next == null) comes = math.max(comes, at);
    double? goes;
    for (final (from, _) in _wordsIn(turn.was.letters, line, turn.way)) {
      if (from >= comes - _nudge / 2) goes = math.min(goes ?? from, from);
    }
    if (goes == null) return (comes, comes, 0);
    final aside = next == null ? 0.0 : next - goes;
    return (
      comes,
      goes,
      aside.abs() > _nudge
          ? 0
          : turn.way == TextDirection.ltr
          ? aside
          : -aside,
    );
  }

  // The words of [letters] in [line]: how far along it each begins and ends.
  static List<(double, double)> _wordsIn(
    List<_Letter> letters,
    Rect line,
    TextDirection way,
  ) {
    final ltr = way == TextDirection.ltr;
    final words = <(double, double)>[];
    var ended = true;
    for (final _Letter(:at, :blank) in letters) {
      final here = at != null && (at.top - line.top).abs() < 1;
      if (blank || !here) {
        ended = true;
        continue;
      }
      final from = ltr ? at.left - line.left : line.right - at.right;
      final to = ltr ? at.right - line.left : line.right - at.left;
      ended
          ? words.add((from, to))
          : words.last = (
              math.min(words.last.$1, from),
              math.max(words.last.$2, to),
            );
      ended = false;
    }
    return words;
  }

  void _lend(Canvas canvas, Offset offset) {
    final from = _shown!.before.length;
    final paragraph = _paragraph!;
    for (final (start, end) in [
      (0, from),
      (from + _words.heard.length, paragraph.text.toPlainText().length),
    ]) {
      if (start == end) continue;
      for (final box in paragraph.getBoxesForSelection(
        TextSelection(baseOffset: start, extentOffset: end),
        boxHeightStyle: BoxHeightStyle.max,
      )) {
        canvas.drawRect(box.toRect().shift(offset), _out(1));
      }
    }
  }

  // Every letter that is not simply there, in runs that look the same.
  List<_Mark> _marksNow() {
    final p = _shown!.palette;
    final settled = _settled;
    final inks = <int, Color>{};
    Color inkOf(int young) => inks[young] ??= () {
      final ink = cloudyInkBetween(
        p.textDisabled,
        p.text2,
        young / _steps,
        p.declared,
      );
      return _dim == 0 ? ink : cloudyInkBetween(ink, p.text4, _dim, p.declared);
    }();
    final marks = <_Mark>[];
    for (final letter in _letters) {
      final at = letter.at;
      if (at == null || letter.blank) continue;
      var seen = _steps;
      Color? ink = p.text;
      if (!settled) {
        final age = _now - letter.born;
        final come = clampDouble(age / _comes, 0, 1);
        seen = ((1 - (1 - come) * (1 - come)) * _steps).round();
        final young = (_smooth((age - _soft) / _firms) * _steps).round();
        ink = young == _steps && _dim == 0 ? null : inkOf(young);
        if (ink == null && seen == _steps) continue;
      }
      final last = marks.lastOrNull;
      if (last != null &&
          last.seen == seen &&
          last.ink == ink &&
          last.at.top == at.top) {
        last.at = last.at.expandToInclude(at);
      } else {
        marks.add(_Mark(at, seen, ink));
      }
    }
    return marks;
  }
}
