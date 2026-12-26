// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// Caret's block eye between him and the words it writes. Whoever writes asks
// for it and gives it back; the times in between are the same for both, so in
// no frame both of them draw the eye. Internal.
//
// Times are those of CloudyEndlessClock.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/caret_act.dart';
import 'package:cloudy_xui/src/caret_way.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

/// Words that his eye writes.
abstract interface class CloudyWriter {
  /// What tells this answer from every other one.
  Object get answer;

  /// The box all its places are in.
  RenderBox get page;

  /// The line on which it begins, and whether that runs to the left; null
  /// until the words have been painted for the first time.
  ({Rect box, bool rtl})? get begins;

  /// How far the cursor has gone on that line; null once it is on another one.
  double? get ridden;

  /// In how many milliseconds it goes on to the next line, at its speed.
  double get goesOnIn;

  /// How high the empty room over that line is.
  double get roomOver;
}

/// Who has his eye.
enum CloudyEyeAt {
  /// He has it.
  home,

  /// He leaves it alone.
  leaves,

  /// The words have it.
  away,

  /// He comes back round it.
  comes,

  /// He was coming back when more words came: he goes the way he came.
  turnsBack,
}

/// Whether he is on his way out, told in each frame of it.
class CloudyEyeGoes extends ChangeNotifier implements ValueListenable<bool> {
  CloudyEyeGoes._();

  @override
  bool get value => _value;
  bool _value = false;

  void _step(bool goes) {
    if (!goes && !_value) return;
    _value = goes;
    notifyListeners();
  }
}

/// His eye, for one line with him on it and the words over it.
class CloudyCaretEye {
  /// Draws him anew; null while no line has him.
  VoidCallback? onChanged;

  /// Tells the line that the eye has gone or is back, or writes elsewhere.
  VoidCallback? onMoved;

  /// Whether he is on his way out: it speaks up in each of its frames.
  final CloudyEyeGoes goes = CloudyEyeGoes._();

  /// A frame of the words that it writes: [now].
  void step(double now) => goes._step(at(now) == CloudyEyeAt.leaves);

  /// How long he takes to go out or to come to light where nothing moves: for
  /// fast words, and under reduced motion.
  static const double fades = 180;

  CloudyWriter? _writer;
  CloudyEyeAt _at = CloudyEyeAt.home;
  double _since = 0;
  bool _still = false;

  /// The way he goes, once he has been drawn on it.
  CloudyCaretWay? way;

  /// When the last picture of him was drawn.
  double seenAt = double.negativeInfinity;

  /// Letters per second, carried from one writer to the next.
  double pace = 0;

  /// Most of the change is at reading speed. Both ends meet the flat part
  /// with zero slope, including the last trace of the eye at a sprint.
  double get weight {
    final x = ((pace - 80) / 820).clamp(0.0, 1.0);
    final t = 1 - x;
    return t * t * (0.8 / (t * t + 32 * x * x) + 0.2 * (1 + 2 * x));
  }

  // Where in his way back he turned, and how fast he goes there.
  double _turned = 0;
  double _pace = 1;

  // Whether the words began before he was through, and so take the eye from
  // him: he stood too far from the place where they begin.
  bool _cut = false;

  /// Who writes with it.
  CloudyWriter? get writer => _writer;

  /// The answer it writes or wrote last.
  Object? get answer => _answer;
  Object? _answer;

  /// Whether nothing moves on this part of its way.
  bool get isStill => _still;

  /// When the present part of its way began.
  double get since => _since;

  /// Where it is [now].
  CloudyEyeAt at(double now) {
    if (_at == CloudyEyeAt.leaves && now >= until) return CloudyEyeAt.away;
    if (_at == CloudyEyeAt.turnsBack && now >= until) return CloudyEyeAt.away;
    if (_at == CloudyEyeAt.comes && now >= until) return CloudyEyeAt.home;
    return _at;
  }

  /// Whether it writes, or is about to.
  bool get isGone => _at != CloudyEyeAt.home && _at != CloudyEyeAt.comes;

  CloudyCaretAct get _act {
    final way = this.way ?? CloudyCaretWay.ducks;
    return _at == CloudyEyeAt.leaves
        ? CloudyCaretAct.goes(way)
        : CloudyCaretAct.comes(way);
  }

  /// When he is through with what he does.
  double get until => switch (_at) {
    CloudyEyeAt.home || CloudyEyeAt.away => _since,
    CloudyEyeAt.turnsBack => _since + _turned / _pace,
    _ when _still => _since + fades,
    _ => _since + _act.lasts,
  };

  /// How far he is in what he does.
  double stepAt(double now) => _at == CloudyEyeAt.turnsBack
      ? math.max(0, _turned - (now - _since) * _pace)
      : now - _since;

  /// Whether he draws the eye [now], and not who writes.
  bool draws(double now) => switch (at(now)) {
    CloudyEyeAt.away => false,
    CloudyEyeAt.leaves => !_still && !(_cut && now >= writesFrom),
    _ => true,
  };

  /// How far through a fade he is [now].
  double shareAt(double now) =>
      ((now - _since) / (until - _since)).clamp(0.0, 1.0);

  /// From when on the words may come.
  double get writesFrom => _writesFrom;
  double _writesFrom = double.negativeInfinity;

  /// The words begin too far from him for the eye to stand there when he lets
  /// go: it goes there at once.
  void cut() => _cut = true;

  // Past this he has it back, though his shape still swings a little.
  static const double _isBack = 560;

  // As long as he may take to turn round.
  static const double _turns = 300;

  /// Whether some line has him, and so words wait until he is through.
  bool get hasHim => onChanged != null;

  /// [writer] has words that begin to come [now], and nobody knows yet how
  /// fast. Whether he stays where he is until that is known, and they [take]
  /// his eye.
  bool hear(CloudyWriter writer, double now) {
    if (identical(writer, _writer)) return false;
    final stood = at(now);
    if (stood != CloudyEyeAt.home && stood != CloudyEyeAt.comes) {
      take(writer, now, quietly: false, still: false);
      return false;
    }
    _writer = writer;
    _answer = writer.answer;
    _writesFrom = hasHim ? now + CloudyCaretAct.writesAt : now;
    onMoved?.call();
    return true;
  }

  /// [writer] has words that come [now]. With [quietly] they were there before
  /// anybody looked, and he has been gone for as long. At a [speed] that leaves
  /// no cursor he goes out where he stands.
  void take(
    CloudyWriter writer,
    double now, {
    required bool quietly,
    required bool still,
    double speed = 0,
  }) {
    final (stood, step) = (at(now), stepAt(now));
    final other = !identical(writer, _writer);
    _writer = writer;
    _answer = writer.answer;
    if (quietly || still) pace = 0;
    if (stood == CloudyEyeAt.away ||
        !quietly &&
            (stood == CloudyEyeAt.leaves || stood == CloudyEyeAt.turnsBack)) {
      if (other && stood == CloudyEyeAt.away) _writesFrom = now;
      if (other) onMoved?.call();
      return;
    }
    if (quietly || !hasHim) {
      pace = speed;
      way = null;
      return isUnseen(now);
    }
    if (stood == CloudyEyeAt.comes && !_still && step < _isBack) {
      _turned = step;
      _pace = math.max(1, step / _turns);
      _go(CloudyEyeAt.turnsBack, now);
      _writesFrom = until;
      return;
    }
    pace = speed;
    // One who is still coming to light goes out again from there.
    final fading = _still && stood == CloudyEyeAt.comes;
    final seen = fading ? shareAt(now) : 1.0;
    way = null;
    _cut = false;
    _still = still || weight == 0 || fading;
    _go(CloudyEyeAt.leaves, _still ? now - (1 - seen) * fades : now);
    if (still) {
      _writesFrom = now + fades;
    } else if (!_still) {
      _writesFrom = now + CloudyCaretAct.writesAt;
    }
  }

  /// Whether he was on his way in the frame of [then] and nobody drew him: his
  /// line is out of sight.
  bool missedAt(double then) =>
      at(then) == CloudyEyeAt.leaves && then > _since && seenAt < then;

  /// Nobody sees him go: the words need not wait.
  void isUnseen(double now) {
    _go(CloudyEyeAt.away, now);
    _writesFrom = now;
  }

  /// [writer] is through: he comes back, unless he never went. [still] when
  /// nobody sees the eye there, or nothing may move.
  void giveBack(CloudyWriter writer, double now, {required bool still}) {
    if (!identical(_writer, writer)) return;
    _writer = null;
    final stood = at(now);
    if (stood == CloudyEyeAt.home || stood == CloudyEyeAt.comes) {
      onMoved?.call();
      return;
    }
    final fading = _still && stood == CloudyEyeAt.leaves;
    final gone = fading ? shareAt(now) : 1.0;
    _still = still || fading;
    _go(CloudyEyeAt.comes, _still ? now - (1 - gone) * fades : now);
  }

  /// He is home again.
  void isHome() {
    _at = CloudyEyeAt.home;
    way = null;
  }

  void _go(CloudyEyeAt at, double now) {
    _at = at;
    _since = now;
    // Words may be thrown away after the last picture of a frame was drawn.
    final scheduler = SchedulerBinding.instance;
    if (scheduler.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      scheduler.addPostFrameCallback((_) => onChanged?.call());
    }
    onChanged?.call();
    onMoved?.call();
  }
}
