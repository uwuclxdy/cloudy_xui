// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// Words that come in: a cursor runs along their lines and a letter comes to
// light once it has passed. It grows finer as it speeds up. In a chat with
// Caret on its line it is his block eye. The words are laid out and read as
// they are; only what is still to come is kept out of the picture, and what
// they are painted in is kept from one picture to the next.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;
import 'dart:ui' as ui show Gradient;
import 'dart:ui' show BoxHeightStyle, clampDouble;

import 'package:cloudy_xui/src/caret_act.dart';
import 'package:cloudy_xui/src/caret_eye.dart';
import 'package:cloudy_xui/src/endless.dart';
import 'package:cloudy_xui/src/kept.dart';
import 'package:cloudy_xui/src/marks.dart' show CloudyMarkable;
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/steps_now.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/words_ground.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Words that come in: the new ones come to light one letter after the other at
/// one even pace, about half a second behind a steady stream and up to 1.2 s
/// behind one that comes in bunches, so that nothing stops between two of them.
/// The cursor stands still while it waits for more. As the words come faster
/// it gets thinner and fainter until only the soft edge of the light remains.
///
/// What comes whole takes about two seconds at the most, however long it is:
/// what lies under the edge of the screen is just there, and so is what came
/// while the app was out of sight. The box grows with the line being written.
///
/// ```dart
/// CloudyArrivingText(
///   arriving: answer.running,
///   child: Text(answer.text),
/// )
/// ```
///
/// It works over any text under it, several paragraphs and prose included.
/// Whoever reads or copies the words has all of them at once; only the picture
/// follows. A long press in a `CloudyChatView` marks one once the last letter
/// is written. With a `CloudyNowLine` in that chat the cursor is Caret's own
/// eye, and what was there before somebody looked is just there, with the
/// cursor at its end. Elsewhere it is a plain cursor, and a [PageStorageKey]
/// over the text keeps it from being written again when it comes back.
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

/// A gallery sample: play a whole paragraph at a chosen pace instead of
/// learning it from a stream. Not exported.
class CloudyWritingSample extends CloudyArrivingText {
  /// [pace] in letters per second.
  const CloudyWritingSample({
    required this.pace,
    required this.onWritten,
    required super.child,
    super.key,
  }) : super(arriving: true);

  /// Called once the last letter has come to light.
  final VoidCallback onWritten;

  /// How fast to write.
  final double pace;
}

class _CloudyArrivingTextState extends State<CloudyArrivingText>
    with SingleTickerProviderStateMixin {
  static const CloudyKept<bool> _kept = CloudyKept('written');

  late final Element? _row = cloudyChatRowOf(context);

  // Whether its first words were there before anybody looked.
  late final bool _old = _wasThere();

  bool _wasThere() {
    if (_kept.read(context) ?? false) return true;
    final now = CloudyStepsNowScope.maybeOf(context);
    final row = _row;
    if (now == null || row == null) return false;
    if (now.fresh.contains(cloudyChatRowIdOf(row))) return false;
    // In a row that stood there already the words are what is new.
    final box = row.renderObject;
    return !(box is RenderBox && box.hasSize);
  }

  // Whether nobody has seen a frame since the app was out of sight. What came
  // meanwhile is laid out in the first one after it.
  bool _slept = false;
  late final AppLifecycleListener _app;

  @override
  void initState() {
    super.initState();
    _app = AppLifecycleListener(
      onHide: () => _slept = true,
      onShow: () =>
          SchedulerBinding.instance.addPostFrameCallback((_) => _slept = false),
    );
  }

  @override
  void dispose() {
    _app.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = CloudyStepsNowScope.maybeOf(context);
    return _Arriving(
      arriving: widget.arriving,
      sample: switch (widget) {
        final CloudyWritingSample sample => sample,
        _ => null,
      },
      old: _old,
      still: cloudyReduceMotion(context),
      ink: CloudyTokens.of(context).palette.accent,
      now: now,
      answer: cloudyChatRowIdOf(_row) ?? this,
      vsync: this,
      slept: () => _slept,
      onSeen: () {
        if (mounted) _kept.write(context, true);
      },
      // Its picture is kept while the cursor runs over it.
      child: RepaintBoundary(
        child: CloudyMarkable(writes: _writes, child: widget.child),
      ),
    );
  }

  bool _writes() =>
      widget.arriving ||
      (CloudyStepsNowScope.maybeOf(context)?.writesOver(context) ?? false);
}

class _Arriving extends SingleChildRenderObjectWidget {
  const _Arriving({
    required this.arriving,
    required this.sample,
    required this.old,
    required this.still,
    required this.ink,
    required this.now,
    required this.answer,
    required this.vsync,
    required this.slept,
    required this.onSeen,
    required super.child,
  });

  final bool arriving;
  final CloudyWritingSample? sample;
  final bool old;
  final bool still;
  final Color ink;
  final CloudyStepsNow? now;
  final Object answer;
  final TickerProvider vsync;
  final ValueGetter<bool> slept;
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
    if (_shows.now?.eye != shows.now?.eye) {
      _eye.giveBack(this, _now, still: true);
    }
    if (_shows.arriving != shows.arriving) {
      _through = shows.arriving ? null : (at: _now - _held, speed: _speed);
    }
    _shows = shows;
    if (!shows.arriving && !_on) _eye.giveBack(this, _now, still: _still);
    // Words may change in a box that keeps its size.
    markNeedsLayout();
  }

  // Outside a chat, or with nobody on its line, a cursor of its own that keeps
  // the same times.
  late final CloudyCaretEye _plain = CloudyCaretEye();
  CloudyCaretEye get _eye => _shows.now?.eye ?? _plain;
  bool get _still => _shows.still;
  double get _now => CloudyEndlessClock.now;

  // -- times ------------------------------------------------------------------

  /// A letter comes to light over this time, softly at both ends, whatever the
  /// pace: at that of a real answer the edge of the light is wider than a line.
  static const double _fades = 100;

  /// What comes as one takes a little longer.
  static const double _comesIn = 110;

  /// New words are written by so long after they came: the longer the stops
  /// between them, the more is kept in hand.
  static const double _soonest = 450;
  static const double _latest = 1000;

  /// Many at once are written at so many letters a millisecond, but take no
  /// longer than this.
  static const double _calm = 0.5;
  static const double _whole = 1770;

  /// The same for all that is still in hand, or a fast stream would be left
  /// behind.
  static const double _brisk = 0.65;
  static const double _behind = 1200;

  /// Once there are no more, the rest is written in this much of its time.
  static const double _sooner = 0.75;

  /// How long the cursor takes to another speed, and to stand.
  static const double _eases = 100;
  static const double _brakes = 50;

  /// The slowest it goes, in pixels a millisecond, once there are no more.
  static const double _slowest = 0.16;

  /// It stands so long behind the last letter before it goes.
  static const double _rests = 170;

  /// A second piece tells him how fast to set out. A long first piece has
  /// a pace of its own.
  static const int _many = 60;
  static const double _isLate = 56;

  // Filter the writing speed, not the gaps between pieces. Two passes smooth
  // a reversal as well as a sudden start.
  static const double _smooths = 175;

  // -- the way ----------------------------------------------------------------

  // Whether all that the next look finds was there before.
  bool _old = false;

  // Whether words are being written.
  bool _on = false;

  // Whether nobody knows yet how fast they come.
  bool _hears = false;

  // How many signs there were before these.
  int _heardFrom = 0;

  double _drives = 0;
  double _letter = 8;

  // How many signs, over all paragraphs, need no cursor any more; null until
  // the first look when all of them are old. The same for blocks without words.
  int? _seen;
  int _blocks = 0;

  List<_Line> _lines = const [];
  int _count = 0;
  int _countOfBlocks = 0;

  // The cursor's place on its way and its speed in pixels a millisecond, and
  // where the letters have their full strength.
  double _front = 0;
  double _speed = 0;
  double _clear = 0;
  final List<(double, double)> _trail = [];

  // The speed that would write everything in its time, whatever holds it up.
  double _aims = 0;

  // Words that came together: the sign they end with, when they came, how long
  // they may take, and where on the way they end.
  final List<({int signs, double came, double takes, double way})> _bunches =
      [];

  // When words came last, and how long nothing did before the last few.
  double? _came;
  final List<double> _gaps = [];

  // The last that came together: when they began to come, and how high the
  // words over them are unless they are part of a stream.
  ({double since, double over}) _burst = _none;
  static const ({double since, double over}) _none = (
    since: double.negativeInfinity,
    over: double.infinity,
  );
  static const double _together = 100;

  // How long the cursor has waited for the chat, all in all: the times of the
  // words are told without it.
  double _held = 0;

  // Since when the next line lies under the edge of the screen.
  double? _hiddenSince;

  // Since when there are no more, and how fast the cursor went then.
  ({double at, double speed})? _through;

  // How high the box is while its words are written.
  double _room = double.infinity;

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

  // Whether what lies under it stands as it was laid out last. The box grows
  // with the line being written, and that alone leaves the words as they are.
  bool _stays = false;
  double? _width;

  @override
  void markNeedsLayout() {
    _stays = false;
    super.markNeedsLayout();
  }

  void _grow(double room) {
    if (room <= _room && room != double.infinity) return;
    _room = room;
    if (size.height < constraints.constrainHeight(math.min(room, _full))) {
      super.markNeedsLayout();
    }
  }

  // How high all of the words are.
  double _full = 0;

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final all = super.computeDryLayout(constraints);
    return constraints.constrain(Size(all.width, math.min(all.height, _room)));
  }

  @override
  void performLayout() {
    final stood = _full;
    final turned = _width != null && _width != constraints.maxWidth;
    super.performLayout();
    final all = size;
    _full = all.height;
    _width = constraints.maxWidth;
    if (!_stays || turned) _lookAtNew(stood, turned: turned);
    _stays = true;
    size = constraints.constrain(Size(all.width, math.min(_full, _room)));
  }

  void _lookAtNew(double stood, {required bool turned}) {
    _changed = true;
    // Also when the last of them came meanwhile.
    if (_shows.slept() && (_on || _shows.arriving)) _old = true;
    final writes = _on || _shows.arriving && _isNew;
    if (_full > stood && _now - _burst.since > _together) {
      final alone = _now - (_came ?? double.negativeInfinity) > _latest;
      _burst = (since: _now, over: alone ? stood : double.infinity);
    }
    // More than half a window at once is no part of a stream: whoever scrolls
    // has to know how high it is.
    final window = _window?.over;
    final whole =
        window is RenderBox &&
        _full - _burst.over > window.constraints.maxHeight / 2;
    if (!writes || whole || turned || _old || _still || _shows.sample != null) {
      _room = double.infinity;
    } else if (_on && _front >= _way) {
      // The cursor stands and goes on at once: the next line, and what is
      // between two paragraphs, are needed in this very frame.
      _room = stood + 2 * CloudyCaretAct.line;
    } else if (_room == double.infinity) {
      // The first line has yet to be found.
      _room = _seen == 0 && !_on ? CloudyCaretAct.line : stood;
    }
    if (!_shows.arriving) return;
    if (!_on) _ask();
    // He goes from where he stands: his line makes room once he is off it.
    if (_hears && !_on && _room == CloudyCaretAct.line && _eye.hasHim) {
      _room = _sliver;
    }
    if (_waits != null) return;
    _waits = _now;
    _watch();
  }

  // Whether there is anything to write.
  bool get _isNew {
    var (signs, blocks) = (0, 0);
    for (final (:words, ground: _) in _comingIn(this)) {
      words == null ? blocks++ : signs += _signsOf(words);
    }
    return _old
        ? signs + blocks > 0
        : signs > (_seen ?? signs) || blocks > _blocks;
  }

  // Asks for the eye if there is anything to write. For words that were there
  // before he has been gone as long, and nobody sees him go.
  void _ask() {
    if (!_isNew) return;
    if (_old || _still) {
      _hears = false;
      _eye.take(this, _now, quietly: _old, still: _still);
    } else if (_eye.hear(this, _now)) {
      _hears = true;
    }
  }

  // Enough to be painted, and so to have a place.
  static const double _sliver = 1;

  void _listen(double now) {
    final (count, came) = (_count - _heardFrom, _came);
    if (came == null) return;
    final began = _eye.writesFrom - (_eye.hasHim ? CloudyCaretAct.writesAt : 0);
    final pieces = _gaps.length + 1;
    if (count < _many && pieces == 1 && now - came < _isLate) return;
    _hears = false;
    final time = pieces == 1
        ? math.max(_soonest, math.min(_whole, count / _calm))
        : math.max(1, came - began) * pieces / (pieces - 1);
    _drives = _shows.sample?.pace ?? count * 1000 / time;
    _eye.take(this, now, quietly: false, still: false, speed: _drives);
  }

  void _lead(double now, double passes) {
    final eye = _eye;
    if (_still) {
      eye.pace = 0;
      return;
    }
    if (_hears || now < _from) return;
    // When the answer ends, carry the last stroke home. A pause in an
    // unfinished answer, on the other hand, brings the whole block back.
    if ((!_shows.arriving || _shows.sample != null) && _front >= _way) return;
    final speed = _speed * 1000 / _letter;
    final x = passes / _smooths;
    final left = math.exp(-x);
    eye.pace = speed + (eye.pace - speed + x * (_drives - speed)) * left;
    _drives = speed + (_drives - speed) * left;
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
    _grow(double.infinity);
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
      _count = _heardFrom = seen;
      _drives = _eye.pace;
      _opensSince = null;
      _from = _eye.writesFrom;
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
      _passed = _full;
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
      _bunches.add((
        signs: count,
        came: _now - _held,
        takes: math.max(
          math.min((count - _count) / _calm, _whole),
          math.min(
            (count - _signsAt(_front, paragraphs, texts)) / _brisk,
            _behind,
          ),
        ),
        way: 0,
      ));
      final gap = _now - (_came ?? double.negativeInfinity);
      if (gap.isFinite) _gaps.add(gap);
      if (_gaps.length > 8) _gaps.removeAt(0);
      _came = _now;
      _stands = null;
    }
    _count = count;
    _countOfBlocks = blocks;
    _layWay(found, texts, seen);
    // The still unwritten part gives the advance in this type and script.
    if (count > seen && _way > 0) _letter = _way / (count - seen);
    // What stood there before is not hidden, nor what stands beside it.
    _passed ??= quiet
        ? _full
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
        final (:signs, :came, :takes, way: _) = bunches.removeAt(0);
        final last = signs == before + length || signs <= seen
            ? null
            : _lastSeen(paragraph, signs - before);
        _bunches.add((
          signs: signs,
          came: came,
          takes: takes,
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
    // Other words have it by now.
    if (!identical(eye.writer, this)) {
      _finish(now);
      return _grow(_room);
    }
    if (_hears) _listen(now);
    if (eye.missedAt(_last)) eye.isUnseen(now);
    eye.step(now);
    _from = eye.writesFrom;
    final passes = math.max<double>(0, now - _last);
    _last = now;
    if (now >= _from) {
      _still ? _appear(now) : _run(now, math.min(passes, now - _from));
    }
    _lead(now, passes);
    // The front, not the centre of the stroke, crosses the break first.
    // Let the words share the stroke between the two lines from then on.
    if (eye.at(now) == CloudyEyeAt.leaves && ridden == null) eye.cut();
    _pass(now);
    final way = _way;
    if (_front >= way && _clear >= way) {
      _bunches.clear();
      if (now >= _from && _stands == null) {
        _stands = now;
        _shows.sample?.onWritten();
      }
      final held = now < eye.until && eye.isGone;
      final stands = now - (_stands ?? now);
      if (!_shows.arriving && !held && _stands != null && stands >= _rests) {
        return _finish(now);
      }
      // With the cursor there nothing moves any more.
      final settled = eye.weight == 1 || _shows.sample != null;
      if (_shows.arriving && !held && settled && _comes.isEmpty) {
        if (_stands != null && !_waitsUnder) _ticker.stop();
      }
    }
    if (!_waitsUnder) _keepPlace(now);
    if (_room == _sliver) {
      // One who goes out where he stands is gone before his line moves.
      final goesOut = eye.isStill && eye.at(now) == CloudyEyeAt.leaves;
      if (_hears || goesOut) return markNeedsPaint();
      _opensSince ??= now;
    }
    _grow(_room == double.infinity ? _room : _opened(now, _reached(passes)));
    markNeedsPaint();
  }

  // The room of the first line opens as softly as he goes to it.
  double? _opensSince;
  double _opened(double now, double room) {
    final since = _opensSince;
    if (since == null) return room;
    final x = 0.026 * (now - since);
    final left = math.exp(-x) * (1 + x);
    if (left < 0.01) _opensSince = null;
    return room - (room - _sliver) * left;
  }

  // How long after they came words are written: a stop of the stream no longer
  // than the last few is then not seen.
  double _inHand(double now) {
    if (_gaps.isEmpty) return _latest;
    final open = _through == null ? now - (_came ?? now) : 0.0;
    final gap = _gaps.fold(open, math.max<double>);
    return clampDouble(150 + gap * 1.25, _soonest, _latest);
  }

  // The pace at which everything is written in its time, and no faster.
  double _paceTo(double end, double now) {
    final through = _through;
    final hand = _inHand(now);
    var pace = through == null
        ? _slowest / 2
        : math.max(_slowest, through.speed);
    for (final bunch in _bunches) {
      // What came while he left has waited already.
      var due =
          math.max(bunch.came, _from - 150 - _held) +
          math.max(hand, bunch.takes);
      if (through != null && due > through.at) {
        due = through.at + (due - through.at) * _sooner;
      }
      pace = math.max(
        pace,
        (math.min(bunch.way, end) - _front) / math.max(120, due + _held - now),
      );
    }
    return pace;
  }

  void _run(double now, double passes) {
    if (_trail.isEmpty) _trail.add((now - passes, _front));
    final (:far, :end) = _seenWay();
    // A chat may still be on its way there.
    final hidden = _front >= end && end < _way;
    _hiddenSince = hidden ? _hiddenSince ?? now : null;
    if (hidden && now - _hiddenSince! >= _unseen) {
      // Nobody waits for what lies under the edge.
      _front = _clear = _way;
      _speed = 0;
      _bunches.clear();
      _trail.clear();
      return;
    }
    if (_shows.sample case final sample?) {
      _speed = sample.pace * _letter / 1000;
    } else {
      // It never leaps to another speed, and it does not stop dead.
      _aims = _front < _way ? _paceTo(end, now) : 0.0;
      final pace = math.min(_aims, _paceOfBox());
      // It does not hurry after it had to go slower either.
      if (pace < _aims) _held += passes * (1 - pace / _aims);
      _speed += (pace - _speed) * (1 - math.exp(-passes / _eases));
      _speed = math.min(_speed, _slowest / 2 + (_way - _front) / _brakes);
    }
    _front = math.min(far, _front + _speed * passes);
    if (_front >= far) {
      _speed = 0;
      // It does not hurry after it had to wait.
      if (far < _way) _held += passes;
    }
    _bunches.removeWhere((bunch) => bunch.way <= _front);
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

  // How far the cursor may go, and where on the way the edge of the screen is.
  // To a line the chat has yet to bring into sight it goes once that is there.
  ({double far, double end}) _seenWay() {
    final edge = _edge;
    for (final line in _lines) {
      if (!line.words || line.from < _front) continue;
      if (_hides(line.box)) return (far: line.from, end: _way);
      if (line.box.top >= edge) return (far: line.from, end: line.from);
    }
    return (far: _way, end: _way);
  }

  // The window in which the words are seen, and what lies right under it.
  ({RenderObject over, RenderObject at})? get _window {
    RenderObject at = this;
    for (var over = parent; over != null; over = over.parent) {
      if (over is RenderAbstractViewport || over is RenderView) {
        return (over: over, at: at);
      }
      at = over;
    }
    return null;
  }

  // Down to where that is, in the places of this box.
  double get _edge {
    final window = _window;
    if (window == null) return double.infinity;
    final (:over, :at) = window;
    final sight = over.describeApproximatePaintClip(at) ?? over.paintBounds;
    return MatrixUtils.inverseTransformRect(getTransformTo(over), sight).bottom;
  }

  // The box is so far ahead of the cursor, in milliseconds, and farther with
  // what is higher than a line. That opens at so many pixels a millisecond: a
  // chat keeps up with it.
  static const double _ahead = 100;
  static const double _aheadOfBlock = 250;
  static const double _opens = 0.9;
  static const double _mostOfLine = 3 * CloudyCaretAct.line;

  // How long it takes to that speed, and to stand again.
  static const double _setsOut = 130;
  static const double _softens = 60;

  // Down to where the box is needed: the line being written, and of the one
  // after it as much as that is full, so that the box grows evenly.
  double _reached(double passes) {
    if (_front >= _way) return _full;
    final fast = math.max(_speed, _aims) > 1;
    final speed = fast ? math.max(_speed, _aims) : _speed;
    final lead = fast ? _ahead + _softens : _ahead;
    var (low, there, even, soon) = (0.0, 0.0, 0.0, 0.0);
    for (final (i, line) in _lines.indexed) {
      final step = (line.block?.bottom ?? line.box.bottom) - low;
      if (step <= 0) continue;
      low += step;
      if (i == 0 || line.from < _front || !line.words && line.from == _front) {
        there = even = soon = low;
        continue;
      }
      final before = _lines[i - 1];
      final block = step > _mostOfLine || !before.words;
      final yet = line.from - _front - speed * (block ? _aheadOfBlock : lead);
      final long = block ? step / _opens * speed : before.to - before.from;
      even += step * clampDouble(1 - yet / math.max(1, long), 0, 1);
      // However many lines and blocks are to come, it begins early enough to be
      // there in time without opening faster.
      if (fast) soon = math.max(soon, low - _opens * math.max(0, yet) / speed);
    }
    final room = math.max(even, soon);
    // Behind a slow cursor a chat takes a block in one softer.
    if (!fast) {
      _opening = 0;
      return math.min(_full, math.max(there, room));
    }
    _opening = clampDouble(
      (room - _room) / _softens,
      0,
      math.min(_opens, _opening + _opens * passes / _setsOut),
    );
    return math.min(_full, math.max(there, _room + _opening * passes));
  }

  // How fast it opens now.
  double _opening = 0;

  // The pace at which the cursor finds every line in the box: before many short
  // lines, or a block, a fast one goes slower instead of standing there.
  double _paceOfBox() {
    var pace = double.infinity;
    var low = 0.0;
    for (final line in _lines) {
      low = math.max(low, line.block?.bottom ?? line.box.bottom);
      // Words may go on under the end of the box.
      final shut = math.min(low, _full) - _room;
      if (line.from <= _front || shut <= 0) continue;
      pace = math.min(pace, (line.from - _front) / (shut / _opens + _softens));
    }
    return math.max(_slowest, pace);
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
    if (_front >= _way) come(_full);
    _passed = passed;
  }

  void _finish(double now) {
    _on = false;
    _room = double.infinity;
    _gaps.clear();
    _came = null;
    _burst = _none;
    _seen = _count;
    _blocks = _countOfBlocks;
    _lines = const [];
    _comes.clear();
    _ticker.stop();
    _hears = false;
    // With nothing to see where it was he does not come back round it either.
    _eye.giveBack(this, now, still: _still || _eye.weight == 0);
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    // It went away while its words were written.
    if (hasSize && _room == double.infinity) super.markNeedsLayout();
  }

  @override
  void detach() {
    _on ? _finish(_now) : _eye.giveBack(this, _now, still: _still);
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
    // It is seen to have come there before it goes.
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
    return _placeOn(line, _front);
  }

  Rect _placeOn(_Line line, double front) {
    final box = line.words ? line.box : _under(line);
    final into = line.words
        ? clampDouble(front - line.from, 0, line.to - line.from)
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
    final line = _lineAt(_front);
    final cursor = line != null && line.words && _front > _clear
        ? _placeOn(line, _strokeAt(_front - _span, _front))
        : _cursor;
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
    final weight = _eye.weight;
    if (now < _from || _eye.draws(now) || weight == 0) return;
    final line = _lineAt(_front);
    if (line == null) return;
    final canvas = context.canvas;
    final ink = _shows.ink;
    void stroke(Rect box, _Line part, double share) {
      final width = box.width * CloudyCaretAct.widthOf(weight);
      final left = part.rtl ? box.right - width : box.left;
      final rect = Rect.fromLTWH(left, box.top, width, box.height);
      canvas.drawRect(
        rect.shift(offset),
        CloudyCaretAct.stroke(ink, weight, share),
      );
    }

    // Share one stroke between the lines that the leading part of the fade
    // spans. Its centre follows the light, not the still invisible letters.
    final span = _span;
    if (span <= 0 || !line.words || _still) {
      return stroke(_cursor!, line, 1);
    }
    final start = _front - span;
    for (final part in _lines) {
      if (part.from >= _front) break;
      if (!part.words || part.to <= start) continue;
      final a = math.max(start, part.from);
      final b = math.min(_front, part.to);
      final share = _soft((b - start) / span) - _soft((a - start) / span);
      stroke(_placeOn(part, _strokeAt(a, b)), part, share);
    }
  }

  double get _span => (_front - _clear) * 0.45;
  static double _strokeAt(double a, double b) => a + (b - a) * 0.7;

  static double _soft(double way) => way * way * (3 - 2 * way);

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
        // With it what stands before it on its ground: the mark of a line that
        // goes on.
        final block = line.block?.shift(offset) ?? box;
        final all = line.rtl
            ? Rect.fromLTRB(box.left, box.top, block.right, box.bottom)
            : Rect.fromLTRB(block.left, box.top, box.right, box.bottom);
        canvas.drawRect(all, cover(line.ground, 1));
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
      final wide = math.max(0.1, _front - _clear);
      canvas.drawRect(
        box,
        cover(line.ground, 1)
          ..shader = ui.Gradient.linear(
            Offset(x(_clear), 0),
            Offset(x(_clear + wide), 0),
            // Each place by when the cursor passed it.
            [
              full.withValues(alpha: 0),
              for (final (at, _) in _trail.skip(1))
                full.withValues(
                  alpha: 1 - _soft(clampDouble((now - at) / _fades, 0, 1)),
                ),
              full,
            ],
            [
              0,
              for (final (_, front) in _trail.skip(1))
                clampDouble((front - _clear) / wide, 0, 1),
              1,
            ],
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
    if (passed < _full) {
      canvas.drawRect(
        Rect.fromLTRB(0, passed, size.width, _full).shift(offset),
        cover(null, 1),
      );
    }
  }
}
