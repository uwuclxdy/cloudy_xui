// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// Words that come in: a cursor runs along their lines and a letter is there
// once it has passed. In a chat with Caret on its line the cursor is his block
// eye. The words are laid out and read as they are; only what is still to come
// is kept out of the picture, and what they are painted in is kept from one
// picture to the next.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui show Gradient;
import 'dart:ui' show BoxHeightStyle, clampDouble;

import 'package:cloudy_xui/src/caret_act.dart';
import 'package:cloudy_xui/src/caret_eye.dart';
import 'package:cloudy_xui/src/endless.dart';
import 'package:cloudy_xui/src/kept.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/steps_now.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/words_ground.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Words that come in: a cursor writes the new ones, never more than about
/// 0.3 s behind them, and waits blinking for the next.
///
/// ```dart
/// CloudyArrivingText(
///   arriving: answer.running,
///   child: Text(answer.text),
/// )
/// ```
///
/// It works over any text under it, several paragraphs and prose included.
/// Whoever reads, marks or copies the words has all of them at once; only the
/// picture follows. In a `CloudyChatView` with a `CloudyNowLine` the cursor is
/// Caret's own eye, and what was there before somebody looked is just there,
/// with the cursor at its end. Elsewhere it is a plain cursor, and a
/// [PageStorageKey] over the text keeps it from being written again when it
/// comes back.
class CloudyArrivingText extends StatefulWidget {
  /// Lets new words in [child] be written while [arriving].
  const CloudyArrivingText({
    required this.child,
    required this.arriving,
    super.key,
  });

  /// The text.
  final Widget child;

  /// Whether more may come. Words that change while it is false are just
  /// there.
  final bool arriving;

  @override
  State<CloudyArrivingText> createState() => _CloudyArrivingTextState();
}

class _CloudyArrivingTextState extends State<CloudyArrivingText>
    with SingleTickerProviderStateMixin {
  static const CloudyKept<bool> _kept = CloudyKept('written');

  late final Element? _row = _rowOf(context);

  // Whether its first words were there before anybody looked.
  late final bool _old = _wasThere();

  static Element? _rowOf(BuildContext context) {
    Element? row;
    context.visitAncestorElements((element) {
      if (element.widget is PageStorage) return false;
      if (element.widget.key is PageStorageKey<Object>) row = element;
      return true;
    });
    return row;
  }

  bool _wasThere() {
    if (_kept.read(context) ?? false) return true;
    final now = CloudyStepsNowScope.maybeOf(context);
    final row = _row;
    if (now == null || row == null) return false;
    if (now.fresh.contains((row.widget.key! as PageStorageKey<Object>).value)) {
      return false;
    }
    // In a row that stood there already the words are what is new.
    final box = row.renderObject;
    return !(box is RenderBox && box.hasSize);
  }

  @override
  Widget build(BuildContext context) {
    final now = CloudyStepsNowScope.maybeOf(context);
    return _Arriving(
      arriving: widget.arriving,
      old: _old,
      still: cloudyReduceMotion(context),
      runs: TickerMode.valuesOf(context).enabled,
      ink: CloudyTokens.of(context).palette.accent,
      now: now,
      answer: switch (_row?.widget.key) {
        PageStorageKey<Object>(:final value) => value,
        _ => this,
      },
      vsync: this,
      onSeen: () {
        if (mounted) _kept.write(context, true);
      },
      // Its picture is kept while the cursor runs over it.
      child: RepaintBoundary(child: widget.child),
    );
  }
}

class _Arriving extends SingleChildRenderObjectWidget {
  const _Arriving({
    required this.arriving,
    required this.old,
    required this.still,
    required this.runs,
    required this.ink,
    required this.now,
    required this.answer,
    required this.vsync,
    required this.onSeen,
    required super.child,
  });

  final bool arriving;
  final bool old;
  final bool still;
  final bool runs;
  final Color ink;
  final CloudyStepsNow? now;
  final Object answer;
  final TickerProvider vsync;
  final VoidCallback onSeen;

  @override
  _RenderArriving createRenderObject(BuildContext context) =>
      _RenderArriving(this);

  @override
  void updateRenderObject(BuildContext context, _RenderArriving renderObject) =>
      renderObject._take(this);
}

/// A part of the way the cursor goes: a line of new words, or a block without
/// words, which comes as one and takes nothing of the way.
///
/// On a ground of its own it is that colour that hides what is to come, and
/// the block is the whole of it, which stands there from its first word on.
typedef _Line = ({
  Rect box,
  double from,
  double to,
  bool rtl,
  Color? ground,
  Rect? block,
  bool words,
});

/// The words that come in under [root], each with the ground it lies on, and
/// the grounds whose words are just there, in reading order.
List<({RenderParagraph? words, RenderCloudyWordsGround? ground})> _comingIn(
  RenderObject root,
) {
  final found = <({RenderParagraph? words, RenderCloudyWordsGround? ground})>[];
  void look(RenderObject at, RenderCloudyWordsGround? ground) {
    if (at is RenderParagraph) found.add((words: at, ground: ground));
    if (at is RenderCloudyWordsGround && at.ground == null) {
      return found.add((words: null, ground: at));
    }
    final under = at is RenderCloudyWordsGround ? at : ground;
    at.visitChildren((child) => look(child, under));
  }

  root.visitChildren((child) => look(child, null));
  return found;
}

int _signsOf(RenderParagraph paragraph) =>
    paragraph.text.toPlainText(includeSemanticsLabels: false).length;

class _RenderArriving extends RenderProxyBox implements CloudyWriter {
  _RenderArriving(this._shows) {
    _ticker = _shows.vsync.createTicker((_) => _tick());
    _old = _shows.old;
    if (_shows.arriving && !_old) _seen = 0;
  }

  _Arriving _shows;
  late final Ticker _ticker;

  void _take(_Arriving shows) {
    if (_eye != shows.now?.eye) _eye?.giveBack(this, _now, still: true);
    _shows = shows;
    if (!shows.arriving && !_on) _eye?.giveBack(this, _now, still: _still);
    // Words may change in a box that keeps its size.
    markNeedsLayout();
  }

  CloudyCaretEye? get _eye => _shows.now?.eye;
  bool get _still => _shows.still;
  double get _now => CloudyEndlessClock.now;

  // -- times ------------------------------------------------------------------

  /// A letter has its full strength so long after the cursor has passed it.
  static const double _fades = 70;

  /// What comes as one takes a little longer.
  static const double _comesIn = 110;

  /// New words are written by then, a little sooner than anybody may notice.
  static const double _due = 220;

  /// The slowest the cursor goes, in pixels a millisecond.
  static const double _slowest = 0.16;

  /// It stands so long before it blinks, and then half of that time each.
  static const double _blinks = 500;

  /// It stands so long behind the last letter before it goes.
  static const double _rests = 200;

  // -- the way ----------------------------------------------------------------

  // Whether all that the next look finds was there before.
  bool _old = false;

  // Whether the cursor is out.
  bool _on = false;

  // How many signs, over all paragraphs, need no cursor any more; null until
  // the first look when all of them are old. The same for blocks without words.
  int? _seen;
  int _blocks = 0;

  List<_Line> _lines = const [];
  int _count = 0;
  int _countOfBlocks = 0;

  // The cursor's place on its way and its speed, and where the letters have
  // their full strength.
  double _front = 0;
  double _speed = 0;
  double _clear = 0;
  final List<(double, double)> _trail = [];

  // Words that came together: the sign they end with, when they came, and where
  // on the way they end.
  final List<({int signs, double came, double way})> _bunches = [];

  // When it may begin, its last picture, and since when it stands.
  double _from = 0;
  double _last = 0;
  double? _stands;

  // What came into sight beside the words, and when: a table, a ground.
  final List<(Rect, double)> _comes = [];

  // Down to where all of it is in sight; null until the first way is laid.
  double? _passed;

  double get _way => _lines.isEmpty ? 0 : _lines.last.to;

  // Whether the way has to be found anew. That is done as it is painted: only
  // then may the places of what lies under it be asked for.
  bool _changed = false;

  @override
  void performLayout() {
    super.performLayout();
    _changed = true;
    if (!_shows.arriving) return;
    if (!_on) _ask();
    if (_waits != null) return;
    _waits = _now;
    _watch();
  }

  // Asks for the eye if there is anything to write. For words that were there
  // before he has been gone as long, and nobody sees him go.
  void _ask() {
    var (signs, blocks) = (0, 0);
    for (final (:words, ground: _) in _comingIn(this)) {
      words == null ? blocks++ : signs += _signsOf(words);
    }
    final isNew = _old
        ? signs + blocks > 0
        : signs > (_seen ?? signs) || blocks > _blocks;
    if (isNew) _eye?.take(this, _now, quietly: _old, still: _still);
  }

  // Since when something waits to be painted for the first time. A new row
  // comes up from behind the line under a chat and is painted a few frames
  // late; what is not even then is out of sight, and just there for whoever
  // comes to it.
  double? _waits;
  static const double _unseen = 200;

  void _watch() => SchedulerBinding.instance.addPostFrameCallback((_) {
    if (!attached || !_changed || !_shows.arriving) {
      _waits = null;
      return;
    }
    if (_now - _waits! < _unseen) {
      SchedulerBinding.instance.ensureVisualUpdate();
      return _watch();
    }
    _waits = null;
    _old = true;
    if (!_on) _ask();
  });

  // Finds the way through what is new. What has its full strength is old by
  // now, so the way never grows longer than what is still to come.
  void _measure() {
    _changed = false;
    final found = _comingIn(this);
    final paragraphs = [for (final one in found) ?one.words];
    final texts = [for (final p in paragraphs) _signsOf(p)];
    final count = texts.fold(0, (sum, length) => sum + length);
    final blocks = found.length - paragraphs.length;
    var seen = _seen ?? count;
    final quiet = !_on && _old && _shows.arriving && count + blocks > 0;
    if (!_on) {
      if (_old) _blocks = blocks;
      _old = false;
      if (!_shows.arriving) {
        _seen = count;
        _blocks = blocks;
        return;
      }
      if (quiet) seen = count;
      seen = _seen = math.min(seen, count);
      if (!quiet && count == seen && blocks <= _blocks) return;
      _on = true;
      _count = seen;
      _from = _eye?.writesFrom ?? _now;
      _front = _clear = _speed = 0;
      _passed = null;
      _stands = null;
      _trail.clear();
      _begins = _stood = _stoodUnder = null;
    } else if (_old) {
      _old = false;
      seen = count;
      _blocks = blocks;
      _bunches.clear();
      _count = count;
      _countOfBlocks = blocks;
      _front = _clear = _speed = 0;
      _lines = const [];
      _trail.clear();
      _passed = size.height;
    } else {
      seen = math.min(
        math.max(seen, _signsAt(_clear, paragraphs, texts)),
        count,
      );
      if (_clear >= _way) _blocks = math.min(_countOfBlocks, blocks);
    }
    _seen = seen;
    _shows.onSeen();
    if (count > _count || blocks > _countOfBlocks) {
      _bunches.add((signs: count, came: _now, way: 0));
      _stands = null;
    }
    _count = count;
    _countOfBlocks = blocks;
    _layWay(found, texts, seen);
    // What stood there before is not hidden, nor what stands beside it.
    _passed ??= quiet
        ? size.height
        : _lines.where((line) => line.from < 0).firstOrNull?.box.bottom ?? 0;
    if (!_ticker.isActive) {
      _last = _now;
      _ticker.start();
    }
  }

  void _layWay(
    List<({RenderParagraph? words, RenderCloudyWordsGround? ground})> found,
    List<int> texts,
    int seen,
  ) {
    final lines = <_Line>[];
    final bunches = [..._bunches];
    _bunches.clear();
    var before = 0;
    var way = 0.0;
    var i = 0;
    var block = 0;
    for (final (words: paragraph, :ground) in found) {
      final whole = ground == null
          ? null
          : MatrixUtils.transformRect(
              ground.getTransformTo(this),
              Offset.zero & ground.size,
            );
      if (paragraph == null) {
        // It waits for the words over it that are still on their way.
        final isOld = block++ < _blocks && way == 0;
        // Behind an old one the cursor stands until it goes on, as it does
        // behind the last old letter.
        if (isOld) lines.clear();
        lines.add((
          box: whole!,
          from: isOld ? -1 : way,
          to: isOld ? 0 : way,
          rtl: _directionOf(ground!) == TextDirection.rtl,
          ground: null,
          block: whole,
          words: false,
        ));
        continue;
      }
      final length = texts[i++];
      final at = paragraph.getTransformTo(this);
      if (before == 0) {
        _margin = MatrixUtils.transformRect(at, Offset.zero & paragraph.size);
      }
      final rtl = paragraph.textDirection == TextDirection.rtl;
      _Line line(Rect box, double from, double to) => (
        box: box,
        from: from,
        to: to,
        rtl: rtl,
        ground: ground?.ground,
        block: whole,
        words: true,
      );
      // The last old letter: the cursor stands behind it until it goes on.
      if (seen > before && seen <= before + length) {
        final old = _lastSeen(paragraph, seen - before);
        if (old != null) {
          lines
            ..clear()
            ..add(line(MatrixUtils.transformRect(at, old), -old.width, 0));
        }
      }
      final from = math.max(0, seen - before);
      if (from < length) {
        for (final box in _byLine(paragraph, from, length)) {
          var there = MatrixUtils.transformRect(at, box);
          // A line of code may go on past its block.
          if (whole != null) there = there.intersect(whole);
          if (there.width <= 0) continue;
          lines.add(line(there, way, way + there.width));
          way += there.width;
        }
      }
      while (bunches.isNotEmpty && bunches.first.signs <= before + length) {
        final (:signs, :came, way: _) = bunches.removeAt(0);
        final last = signs == before + length || signs <= seen
            ? null
            : _lastSeen(paragraph, signs - before);
        _bunches.add((
          signs: signs,
          came: came,
          way: last == null
              ? way
              : _wayTo(MatrixUtils.transformRect(at, last), lines, way),
        ));
      }
      before += length;
    }
    final stood = _front;
    if (_lines.isNotEmpty) {
      final start = lines.where((line) => line.from >= 0 && line.words);
      _front = _front >= _way && _clear >= _way
          ? 0
          : math.min(_standsAt(start.firstOrNull?.box), way);
    }
    final by = _front - stood;
    _clear = math.max(0, _clear + by);
    for (var i = 0; i < _trail.length; i++) {
      final (at, front) = _trail[i];
      _trail[i] = (at, front + by);
    }
    _lines = lines;
    if (_begins == null) {
      _begins = _firstLine();
      roomOver = _roomNow();
    }
  }

  static TextDirection _directionOf(RenderObject under) {
    TextDirection? found;
    void look(RenderObject at) {
      if (found != null) return;
      if (at is RenderParagraph) {
        found = at.textDirection;
        return;
      }
      at.visitChildren(look);
    }

    look(under);
    return found ?? TextDirection.ltr;
  }

  // The box of the last sign before [end] that takes room.
  static Rect? _lastSeen(RenderParagraph paragraph, int end) {
    for (var i = end - 1; i >= 0 && i > end - 9; i--) {
      final boxes = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: i, extentOffset: i + 1),
        boxHeightStyle: BoxHeightStyle.max,
      );
      if (boxes.isEmpty) continue;
      final box = boxes.last.toRect();
      if (box.width > 0) return box;
    }
    return null;
  }

  static double _wayTo(Rect sign, List<_Line> lines, double end) {
    for (final line in lines) {
      if (!line.words || line.from < 0 || !_isOn(sign, line.box)) continue;
      return line.from +
          (line.rtl ? line.box.right - sign.left : sign.right - line.box.left);
    }
    return end;
  }

  static bool _isOn(Rect box, Rect line) =>
      box.center.dy > line.top && box.center.dy < line.bottom;

  // How far the cursor is past [start], where the way begins anew.
  double _standsAt(Rect? start) {
    if (start != null) {
      for (final line in _lines) {
        if (!line.words || !_isOn(start, line.box)) continue;
        final into = line.rtl
            ? line.box.right - start.right
            : start.left - line.box.left;
        return math.max(0, _front - line.from - into);
      }
    }
    // The words have moved to other lines.
    return math.max(0, _front - _clear);
  }

  static List<Rect> _byLine(RenderParagraph paragraph, int from, int to) {
    final lines = <Rect>[];
    for (final box in paragraph.getBoxesForSelection(
      TextSelection(baseOffset: from, extentOffset: to),
      boxHeightStyle: BoxHeightStyle.max,
    )) {
      final rect = box.toRect();
      if (lines.isNotEmpty &&
          rect.center.dy > lines.last.top &&
          rect.center.dy < lines.last.bottom) {
        lines.last = lines.last.expandToInclude(rect);
      } else {
        lines.add(rect);
      }
    }
    return lines;
  }

  // How many signs lie before [way].
  int _signsAt(double way, List<RenderParagraph> paragraphs, List<int> texts) {
    if (way >= _way) return _count;
    var passed = _seen ?? 0;
    for (final line in _lines) {
      if (line.from >= way) break;
      if (!line.words || line.from < 0) continue;
      final x = math.min(way, line.to) - line.from;
      final at = Offset(
        line.rtl ? line.box.right - x : line.box.left + x,
        line.box.center.dy,
      );
      var before = 0;
      for (final (i, paragraph) in paragraphs.indexed) {
        final inside = MatrixUtils.transformPoint(
          Matrix4.inverted(paragraph.getTransformTo(this)),
          at,
        );
        if ((Offset.zero & paragraph.size).contains(inside)) {
          passed = math.max(
            passed,
            before + paragraph.getPositionForOffset(inside).offset,
          );
          break;
        }
        before += texts[i];
      }
    }
    return passed;
  }

  // -- moving -----------------------------------------------------------------

  void _tick() {
    final now = _now;
    final eye = _eye;
    if (eye != null) {
      // Other words have it by now.
      if (!identical(eye.writer, this)) return _finish(now);
      if (eye.missedAt(_last)) eye.isUnseen(now);
      eye.step(now);
      _from = eye.writesFrom;
    }
    final passes = math.max<double>(0, now - _last);
    _last = now;
    if (now >= _from) {
      _still ? _appear(now) : _run(now, math.min(passes, now - _from));
    }
    // It has left the line on which he let go of it.
    if (eye != null && eye.at(now) == CloudyEyeAt.leaves && ridden == null) {
      eye.cut();
    }
    _pass(now);
    final way = _way;
    if (_front >= way && _clear >= way) {
      _bunches.clear();
      if (now >= _from) _stands ??= now;
      final held = eye != null && now < eye.until && eye.isGone;
      final stands = now - (_stands ?? now);
      if (!_shows.arriving && !held && _stands != null && stands >= _rests) {
        return _finish(now);
      }
      if (_shows.arriving && !held && _comes.isEmpty && _stands != null) {
        if (!_waitsUnder) _ticker.stop();
      }
    }
    if (!_waitsUnder) _keepPlace(now);
    markNeedsPaint();
  }

  void _run(double now, double passes) {
    if (_trail.isEmpty) _trail.add((now - passes, _front));
    var speed = _front < _way ? _slowest : 0.0;
    for (final bunch in _bunches) {
      speed = math.max(
        speed,
        (bunch.way - _front) /
            math.max(16, math.max(bunch.came, _from) + _due - now),
      );
    }
    _bunches.removeWhere((bunch) => bunch.way <= _front);
    // It never leaps to another speed, and it does not stop dead: the faster it
    // comes, the shorter it brakes, or the last words would be late.
    _speed += (speed - _speed) * (1 - math.exp(-passes / 40));
    final brakes = math.max(12, 30 / (1 + _speed / 4));
    final soft = _slowest + (_way - _front) / brakes;
    final step = clampDouble(_speed, _slowest, soft) * passes;
    final far = _seenWay();
    _front = math.min(far, _front + step);
    if (_front >= far) _speed = 0;
    // Nobody has seen a frame for so long that nothing is left to fade.
    if (passes >= _fades) {
      _clear = _front;
      _trail
        ..clear()
        ..add((now, _front));
      return;
    }
    _trail.add((now, _front));
    while (_trail.length > 1 && _trail[1].$1 <= now - _fades) {
      _trail.removeAt(0);
    }
    final (at, front) = _trail.first;
    final next = _trail.length > 1 ? _trail[1] : _trail.first;
    final long = next.$1 - at;
    final into = long <= 0
        ? 1.0
        : clampDouble((now - _fades - at) / long, 0, 1);
    _clear = at > now - _fades && _trail.length > 1
        ? front
        : front + (next.$2 - front) * into;
  }

  bool _hides(Rect place) => _shows.now?.hides?.call(this, place) ?? false;

  // How far the cursor may go: to a line the chat has yet to bring into sight
  // it goes once that is there.
  double _seenWay() {
    for (final line in _lines) {
      if (!line.words || line.from < _front) continue;
      if (_hides(line.box)) return line.from;
    }
    return _way;
  }

  // Under reduced motion nothing runs: what is there comes up together, and
  // what comes meanwhile after it.
  double _appears = 0;
  void _appear(double now) {
    if (_clear >= _front) {
      if (_front >= _way) return;
      _front = _way;
      _appears = now;
      _bunches.clear();
    }
    if (now - _appears >= CloudyCaretEye.fades) _clear = _front;
  }

  // What stands beside the words comes with the line it stands at.
  void _pass(double now) {
    _comes.removeWhere((one) => now - one.$2 >= _comesIn);
    if (now < _from) return;
    var passed = _passed ?? 0;
    // Comes as one: a gap between two lines with what stands in it, a ground
    // with the first letter on it. A line of words the cursor writes.
    void come(double to) {
      if (to <= passed + 1) return;
      _comes.add((Rect.fromLTRB(0, passed, size.width, to), now));
      passed = to;
    }

    for (final line in _lines) {
      if (line.words ? line.from >= _front : line.from > _front) break;
      come(line.block?.bottom ?? line.box.top);
      passed = math.max(passed, line.box.bottom);
    }
    if (_front >= _way) come(size.height);
    _passed = passed;
  }

  void _finish(double now) {
    _on = false;
    _seen = _count;
    _blocks = _countOfBlocks;
    _lines = const [];
    _comes.clear();
    _ticker.stop();
    _blink?.cancel();
    _blink = null;
    _eye?.giveBack(this, now, still: _still);
    markNeedsPaint();
  }

  @override
  void detach() {
    _on ? _finish(_now) : _eye?.giveBack(this, _now, still: _still);
    super.detach();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  // -- the cursor -------------------------------------------------------------

  // The part of the way that the cursor stands on at [front]: behind the last
  // word of a line until it goes on to the next, and under a block without
  // words once that is there.
  _Line? _lineAt(double front) {
    _Line? found;
    for (final line in _lines) {
      if (line.words) {
        if (line.from >= front) break;
      } else {
        if (line.from > front) break;
        final there = _comes.isEmpty && line.box.bottom <= (_passed ?? 0) + 1;
        if (line.from >= 0 && !there) continue;
      }
      found = line;
    }
    return found ?? _lines.firstOrNull;
  }

  static const double _high = CloudyCaretAct.cursorHigh / CloudyCaretAct.line;
  static const double _wide = CloudyCaretAct.cursorWide / CloudyCaretAct.line;

  // Where the cursor was last, and under which block: it stays there until the
  // place under a new one is in sight.
  Rect? _stood;
  double? _stoodUnder;

  bool get _waitsUnder {
    final line = _stood == null ? null : _lineAt(_front);
    if (line == null || line.words) return false;
    final same = _stoodUnder != null && (line.box.top - _stoodUnder!).abs() < 1;
    return !same && _hides(_under(line));
  }

  void _keepPlace(double now) {
    final line = _lineAt(_front);
    final under = line == null || line.words ? null : line.box.top;
    // It is seen to have come there before it blinks.
    if (under != null && _stoodUnder == null && _stands != null) _stands = now;
    _stood = _cursor;
    _stoodUnder = under;
  }

  // The line under a block without words, where the next words come.
  Rect _under(_Line block) {
    final Rect(:left, :right, :bottom) = block.box;
    final margin = _margin ?? block.box;
    return Rect.fromLTRB(
      math.max(left, margin.left),
      bottom + 4,
      math.min(right, margin.right),
      bottom + 4 + CloudyCaretAct.line,
    );
  }

  // The box of the first words, whose sides a block may stand over.
  Rect? _margin;

  Rect? get _cursor {
    if (_waitsUnder) return _stood;
    final line = _lineAt(_front);
    if (line == null) return null;
    final box = line.words ? line.box : _under(line);
    final into = line.words
        ? clampDouble(_front - line.from, 0, line.to - line.from)
        : 0.0;
    final scale = box.height / CloudyCaretAct.line;
    final wide = _wide * box.height;
    // A hair behind the letter.
    final gone = into + scale * clampDouble(into / 8, 0, 1);
    var left = line.rtl ? box.right - gone - wide : box.left + gone;
    if (line.block case final block? when line.words) {
      left = clampDouble(
        left,
        block.left,
        math.max(block.left, block.right - wide),
      );
    }
    return Rect.fromLTWH(
      left,
      box.center.dy - _high * box.height / 2,
      wide,
      _high * box.height,
    );
  }

  @override
  Object get answer => _shows.answer;

  @override
  RenderBox get page => this;

  ({Rect box, bool rtl})? _begins;

  @override
  ({Rect box, bool rtl})? get begins => _changed && !_on ? null : _begins;

  ({Rect box, bool rtl})? _firstLine() {
    final line = _lines.where((line) => line.from >= 0).firstOrNull;
    if (line == null) return null;
    return (box: line.words ? line.box : _under(line), rtl: line.rtl);
  }

  @override
  double? get ridden {
    final first = _begins;
    final cursor = _cursor;
    if (first == null || cursor == null || !_isOn(cursor, first.box)) {
      return null;
    }
    return math.max(
      0,
      first.rtl ? first.box.right - cursor.right : cursor.left - first.box.left,
    );
  }

  @override
  double get goesOnIn {
    final line = _lineAt(_front);
    if (line == null || !line.words) return 0;
    // More words may still come on this line, as far as the page goes.
    final ends = identical(line, _lines.last)
        ? line.from + (line.rtl ? line.box.right : size.width - line.box.left)
        : line.to;
    return (ends - _front) / math.max(_slowest, _speed);
  }

  @override
  double roomOver = 0;

  // The words over it are old ones of this answer, or those of the row above.
  double _roomNow() => _seen == 0
      ? (_begins?.box.top ?? 0) + (_shows.now?.roomOver?.call() ?? 0)
      : 0;

  Timer? _blink;

  // Whether the cursor shows [now]. Standing, it goes and comes at once, and
  // asks for a picture only then and only while somebody looks at it.
  bool _showsAt(double now) {
    _blink?.cancel();
    _blink = null;
    final since = _stands;
    if (since == null || _still || !_shows.arriving) return true;
    final stood = now - since;
    if (_shows.runs) {
      final next = (stood ~/ _blinks + 1) * _blinks - stood;
      _blink = Timer(
        Duration(microseconds: (next * 1000 * timeDilation).ceil()),
        markNeedsPaint,
      );
    }
    return (stood ~/ _blinks).isEven;
  }

  // -- drawing ----------------------------------------------------------------

  @override
  bool get isRepaintBoundary => true;

  @override
  bool get alwaysNeedsCompositing => child != null;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_changed) _measure();
    if (!_on) return super.paint(context, offset);
    final now = _now;
    if (_clear >= _way && _comes.isEmpty && now >= _from) {
      super.paint(context, offset);
    } else {
      // A group of its own, a hair under full strength so that it stays one:
      // what is still to come is taken out of it, whatever lies behind.
      context.pushOpacity(offset, 254, (context, offset) {
        super.paint(context, offset);
        _hide(context.canvas, offset, now);
      });
    }
    final shows = _showsAt(now);
    if (now < _from || !shows || (_eye?.draws(now) ?? false)) return;
    final cursor = _cursor;
    if (cursor == null) return;
    context.canvas.drawRect(cursor.shift(offset), Paint()..color = _shows.ink);
  }

  void _hide(Canvas canvas, Offset offset, double now) {
    // Off a ground of its own a word is taken out of the picture; on one that
    // would leave a hole, so the ground's own colour covers it there.
    Paint cover(Color? ground, double much) => Paint()
      ..blendMode = ground == null ? BlendMode.dstOut : BlendMode.srcOver
      ..color = (ground ?? const Color(0xFF000000)).withValues(
        alpha: clampDouble(much, 0, 1),
      );
    final faint = _still && _front > _clear
        ? 1 - (now - _appears) / CloudyCaretEye.fades
        : 0.0;
    for (final line in _lines) {
      if (!line.words || line.to <= _clear) continue;
      final box = line.box.shift(offset);
      if (line.from >= _front) {
        canvas.drawRect(box, cover(line.ground, 1));
        continue;
      }
      if (_still) {
        canvas.drawRect(box, cover(line.ground, faint));
        continue;
      }
      double x(double way) => line.rtl
          ? box.right - (way - line.from)
          : box.left + (way - line.from);
      final full = line.ground ?? const Color(0xFF000000);
      canvas.drawRect(
        box,
        cover(line.ground, 1)
          ..shader = ui.Gradient.linear(
            Offset(x(_clear), 0),
            Offset(x(math.max(_front, _clear + 0.1)), 0),
            [full.withValues(alpha: 0), full],
          ),
      );
    }
    for (final (rect, since) in _comes) {
      canvas.drawRect(
        rect.shift(offset),
        cover(null, 1 - (now - since) / _comesIn),
      );
    }
    // What stands under the line of the cursor has not come yet either.
    final passed = _passed ?? 0;
    if (passed < size.height) {
      canvas.drawRect(
        Rect.fromLTRB(0, passed, size.width, size.height).shift(offset),
        cover(null, 1),
      );
    }
  }
}
