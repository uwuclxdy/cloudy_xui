// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The one clock of everything that goes on moving by itself: a mark at work, a
// light through words, a ring that waits. Each picture of the screen costs the
// phone the same, however little of it moved, so all of them share theirs and
// the clock asks for one only when a person could see a difference. What nobody
// sees is not painted, and what is not painted asks for nothing.
//
// Times are in milliseconds of the frames' own clock.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/src/foundations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// How many pictures a second something slow gets at the most.
const double cloudySlowPictures = 45;

/// The farthest something may have gone from its picture, in logical pixels: a
/// phone at arm's length shows no eye less than that.
const double cloudyUnseenWay = 0.1;

/// Something drawn that goes on moving by itself. It tells the
/// [CloudyEndlessClock] of each of its paints and hears from it when the next
/// one is due. Internal.
abstract interface class CloudyEndless {
  /// Whether it wants every picture the screen can show: it turns too fast for
  /// fewer, or something has just changed it.
  bool get isQuick;

  /// When it moves again: [now] while it does, infinity when it never will.
  double movesAgain(double now);

  /// How far it will have gone at [at] from how it was painted last; above 1 a
  /// person can see it.
  double wayTo(double at);

  /// Paints it anew in this frame.
  void markNeedsPaint();
}

/// The clock. Internal.
abstract final class CloudyEndlessClock {
  /// Another number for [cloudySlowPictures], to compare two in a running app.
  static double? debugPictures;

  // Those painted since they were last asked to be, and so on the screen.
  static final Set<CloudyEndless> _quick = {};
  static final Set<CloudyEndless> _slow = {};

  // Those the last frame of the clock was for.
  static List<CloudyEndless> _up = [];

  // The frame asked for, and whether it is one for the slow too.
  static int? _frame;
  static bool _forSlow = false;

  static Timer? _alarm;
  static double _rings = 0;

  static bool get _inFrame =>
      SchedulerBinding.instance.schedulerPhase != SchedulerPhase.idle;

  /// The time every widget of a frame shares; between two frames, the last
  /// one's.
  static double get now => _inFrame
      ? _now =
            SchedulerBinding.instance.currentFrameTimeStamp.inMicroseconds /
            1000
      : _now;
  static double _now = 0;

  /// All that is on the screen and may move.
  static Set<CloudyEndless> get seen => {..._up, ..._quick, ..._slow};

  static double get _apart =>
      1000 / (debugPictures ?? cloudySlowPictures) / timeDilation;

  // A frame is asked for this long before its picture is due. The screen then
  // shows it with its next refresh, which at 60, 90 and 120 Hz is the same
  // number of refreshes after the last one every time.
  static double get _early => math.min(4.5 / timeDilation, _apart);

  // How far apart the clock looks ahead, and how far in one go.
  static const double _stride = 11;
  static const double _far = 150;

  /// [one] has just been painted.
  static void painted(CloudyEndless one) {
    // Somebody takes a picture of it that no screen shows.
    if (!_inFrame) return;
    if (one.isQuick) {
      _slow.remove(one);
      _quick.add(one);
      return _ask();
    }
    _quick.remove(one);
    final next = one.movesAgain(now);
    if (next == double.infinity) {
      _slow.remove(one);
      return;
    }
    _slow.add(one);
    _lookAt(math.max(next, now + _apart - _early), now);
  }

  /// [one] is gone.
  static void forget(CloudyEndless one) {
    _up.remove(one);
    _quick.remove(one);
    _slow.remove(one);
    if (_quick.isNotEmpty || _slow.isNotEmpty) return;
    _alarm?.cancel();
    _alarm = null;
    if (_frame case final frame?) {
      SchedulerBinding.instance.cancelFrameCallbackWithId(frame);
    }
    _frame = null;
    _forSlow = false;
  }

  static void _ask() =>
      _frame ??= SchedulerBinding.instance.scheduleFrameCallback(_beat);

  static void _askForSlow() {
    _forSlow = true;
    _ask();
  }

  static void _beat(Duration _) {
    _frame = null;
    _up = [
      ..._quick,
      if (_forSlow)
        for (final one in _slow)
          if (one.movesAgain(now) <= now) one,
    ];
    _quick.clear();
    _slow.removeAll(_up);
    if (_forSlow) {
      _forSlow = false;
      // Counted from the start of the frame, not from the end of its work, so
      // that every picture is as far from the last one.
      _lookAt(now + _apart - _early, now);
    }
    for (final one in _up) {
      one.markNeedsPaint();
    }
  }

  static void _lookAt(double at, double from) {
    if (_alarm != null && _rings <= at) return;
    _ringAt(at, from, () => _look(at));
  }

  static void _ringAt(double at, double from, VoidCallback then) {
    _alarm?.cancel();
    _rings = at;
    _alarm = Timer(
      Duration(microseconds: ((at - from) * 1000 * timeDilation).ceil()),
      () {
        _alarm = null;
        then();
      },
    );
  }

  // Looks from [at] on for the last moment at which everybody still stands as
  // painted, and asks for the picture of that one.
  static void _look(double at) {
    if (_slow.isEmpty) return;
    final first = at + _early;
    final moves = {for (final one in _slow) one: one.movesAgain(at)};
    final next = moves.values.reduce(math.min);
    if (next > first) {
      if (next < double.infinity) _lookAt(next, at);
      return;
    }
    var stands = first;
    for (var ahead = first; ahead < first + _far; ahead += _stride) {
      final seen = moves.entries.any(
        (entry) => entry.value <= ahead && entry.key.wayTo(ahead) > 1,
      );
      if (seen && ahead == first) return _askForSlow();
      if (seen) return _ringAt(stands - _early, at, _askForSlow);
      stands = ahead;
    }
    _lookAt(stands - _early, at);
  }
}

/// Something endless that a `CustomPainter` draws: it repaints with this, and
/// its paint calls [painted]. Internal.
abstract class CloudyEndlessPicture extends ChangeNotifier
    implements CloudyEndless {
  /// The time of the last picture.
  double get shown => _shown;
  double _shown = 0;

  /// Whether it goes on by itself. It is painted anew when that changes.
  bool get runs => _runs;
  bool _runs = false;
  set runs(bool runs) {
    if (_runs == runs) return;
    _runs = runs;
    if (!runs) CloudyEndlessClock.forget(this);
    notifyListeners();
  }

  /// It is being painted; gives the time to paint it at.
  double painted() {
    if (_runs) {
      _shown = CloudyEndlessClock.now;
      CloudyEndlessClock.painted(this);
    }
    return _shown;
  }

  @override
  double movesAgain(double now) => now;

  @override
  void markNeedsPaint() => notifyListeners();

  @override
  void dispose() {
    CloudyEndlessClock.forget(this);
    super.dispose();
  }
}

/// The round of something at work, once in [CloudyMotion.turn]. Its place is
/// the clock's, so all of them go together. It is quick: what goes round goes
/// too far for fewer pictures. Internal.
abstract class CloudyTurn extends CloudyEndlessPicture {
  /// How much of a round it is turned at [ms].
  static double at(double ms) =>
      ms * 1000 / CloudyMotion.turn.inMicroseconds % 1;

  /// How much of a round it stands turned.
  double get value => at(shown);

  /// It goes round while something is [on]. When nothing may move, [still], it
  /// stands where a round begins.
  void go({required bool on, required bool still}) {
    runs = on && !still;
    if (!still || _shown == 0) return;
    _shown = 0;
    notifyListeners();
  }

  @override
  bool get isQuick => true;

  @override
  double wayTo(double at) => double.infinity;
}

/// The blink of a text caret: half a second there, half a second gone, with a
/// short fade between. Internal.
class CloudyBlink extends CloudyEndlessPicture
    implements ValueListenable<double> {
  static const double _half = 500;
  static const double _fade = 120;

  // When it began; null until it is painted for the first time.
  double? _from;

  /// It is there at once, and blinks from then on.
  void start() {
    _from = null;
    runs = true;
    notifyListeners();
  }

  /// It is there and stays.
  void rest() {
    _from = null;
    runs = false;
    notifyListeners();
  }

  /// How much of it shows.
  @override
  double get value => _from == null ? 1 : _valueAt(shown);

  // How long it has been in this blink, and how many it has done. One that has
  // just started and is still to be painted can be asked too: it begins then.
  (double, int) _blinkAt(double ms) {
    final since = ms - (_from ?? ms);
    return (since % (2 * _half), since ~/ (2 * _half));
  }

  double _valueAt(double ms) {
    final (at, blinks) = _blinkAt(ms);
    if (at >= _half) return clampDouble(1 - (at - _half) / _fade, 0, 1);
    return blinks == 0 ? 1 : clampDouble(at / _fade, 0, 1);
  }

  @override
  double painted() {
    if (runs) _from ??= CloudyEndlessClock.now;
    return super.painted();
  }

  bool _fadesAt(double ms) {
    final (at, blinks) = _blinkAt(ms);
    return at % _half < _fade && (blinks > 0 || at >= _half);
  }

  @override
  bool get isQuick => _fadesAt(shown);

  @override
  double movesAgain(double now) => _fadesAt(now) || _valueAt(now) != value
      ? now
      : now - (now - (_from ?? now)) % _half + _half;

  @override
  double wayTo(double at) => _valueAt(at) == value ? 0 : double.infinity;
}
