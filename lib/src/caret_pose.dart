// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// How Caret stands at a moment. Every part of him is a spring on a goal that
// changes in steps, and where a part stands is the sum of what each step has
// become by now. Nothing is kept from one frame to the next, so a mood that
// changes half way through another goes on from every part's place at its
// speed.
//
// Lengths are in a box of 100, angles in degrees, times in milliseconds.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show clampDouble, mergeSort;

/// How Caret feels, which says how something stands.
enum CloudyCaretMood {
  /// Nothing to do. He looks about and blinks.
  idle,

  /// He reads: something is at work.
  working,

  /// Ears back, head down: he uses a tool.
  tool,

  /// He looks up and nods: it is the person's turn.
  waiting,

  /// It is done, and the person knows: glad for a second when it happens, then
  /// he has nothing to do.
  done,

  /// Glad with one eye, looking with the other: something new.
  unread,

  /// His ears hang: it broke off.
  stopped,

  /// Asleep: it is over.
  ended,

  /// He does not know either.
  unknown,
}

/// A part of him that moves by itself. Internal.
enum CloudyCaretPart {
  /// Where his head is.
  x(18, 0.95, 30, 50),

  /// How low his head is.
  y(20, 0.92, 25, 57),

  /// How far his head leans to the right.
  tilt(18, 0.92, 25, 0),

  /// How far his head is stretched; pressed flat below 0.
  stretch(24, 0.92, 25, 0),

  /// How far the ears hang out.
  leftEar(30, 0.78, 45, 0),

  /// See [leftEar].
  rightEar(30, 0.78, 60, 0),

  /// How long the ears are.
  leftLength(24, 0.9, 45, 1),

  /// See [leftLength].
  rightLength(24, 0.9, 55, 1),

  /// Where he looks, in halves of his head.
  lookX(34, 1, 0, 0),

  /// See [lookX].
  lookY(34, 1, 0, 0),

  /// How far his left eye, the prompt's sign, is open.
  chevron(32, 1, 0, 1),

  /// How wide his right eye, the cursor, is.
  cursorWidth(30, 1, 10, 1),

  /// How high the cursor is.
  cursorHeight(30, 0.95, 10, 1),

  /// The cursor's lid: shut to a line at 0.
  lid(72, 3, 0, 1),

  /// How deep he breathes.
  breath(6, 1, 0, 0),

  /// How far his left eye smiles.
  leftSmile(32, 1, 0, 0),

  /// How far his right eye smiles.
  rightSmile(32, 1, 0, 0),

  /// How far both eyes sleep.
  sleep(32, 1, 0, 0),

  /// How far the cursor has become a question mark.
  asks(32, 1, 0, 0),

  /// How far he has the colour of waiting.
  amber(17, 1, 0, 0),

  /// How far he has the colour of a failure.
  red(17, 1, 0, 0),

  /// How far he has no colour.
  grey(17, 1, 0, 0),

  /// The ears follow the head late: where it is for them.
  lateTilt(15, 0.8, 25, 0),

  /// See [lateTilt].
  lateY(15, 0.8, 25, 57);

  CloudyCaretPart(this.pace, this.damping, this.delay, this.rest);

  /// Radians a second.
  final double pace;

  /// 1 is critical. 3 stands for three equal lags in a row, the lid's: it
  /// neither passes its goal nor starts at once.
  final double damping;

  /// How long after the others it starts.
  final double delay;

  /// Where it stands in the plainest pose.
  final double rest;

  /// How much of a step has happened [ms] after it.
  double after(double ms) {
    if (ms <= 0) return 0;
    final x = pace * ms / 1000;
    if (x > 36) return 1;
    if (damping == 3) return 1 - math.exp(-x) * (1 + x + x * x / 2);
    if (damping == 1) return 1 - math.exp(-x) * (1 + x);
    final q = math.sqrt(1 - damping * damping);
    return 1 -
        math.exp(-damping * x) *
            (math.cos(q * x) + damping / q * math.sin(q * x));
  }
}

typedef _Goals = Map<CloudyCaretPart, double>;

/// Where every part of him stands. Internal.
class CloudyCaretPose {
  CloudyCaretPose._(this._at, this.sway, this.turn);

  /// The plainest pose with [goals] over it.
  factory CloudyCaretPose._of(_Goals goals) {
    final at = _resting();
    goals.forEach((part, to) => _aim(at, part, to));
    return CloudyCaretPose._(at, 0, 0);
  }

  /// How [mood] looks when nothing may move.
  factory CloudyCaretPose.still(CloudyCaretMood mood, {bool stale = false}) =>
      CloudyCaretPose._of(_stillOf(mood, stale: stale));

  /// How he looks glad when nothing may move.
  factory CloudyCaretPose.beaming() => CloudyCaretPose._of(_glad);

  final Float64List _at;

  /// Where his breath is, -1 to 1.
  final double sway;

  /// How far his face has gone round, 0 to 1; 0 once it is round.
  final double turn;

  /// Where [part] stands.
  double operator [](CloudyCaretPart part) => _at[part.index];

  /// How far an ear hangs out, its swing after the head in it.
  double get leftEar => this[CloudyCaretPart.leftEar] + _swing(-1);

  /// See [leftEar].
  double get rightEar => this[CloudyCaretPart.rightEar] + _swing(1);

  // The same with what [own] does laid over it.
  CloudyCaretPose _with(CloudyCaretPose own) {
    final at = Float64List.fromList([
      for (final part in CloudyCaretPart.values)
        this[part] + own[part] - part.rest,
    ]);
    _keepLook(at);
    return CloudyCaretPose._(at, sway, turn);
  }

  double _swing(int side) {
    final tilt =
        (this[CloudyCaretPart.lateTilt] - this[CloudyCaretPart.tilt]) / 1.15;
    final y = (this[CloudyCaretPart.lateY] - this[CloudyCaretPart.y]) / 0.75;
    return 0.88 * clampDouble(0.9 * (side * tilt + y), -16, 16);
  }
}

Float64List _resting() => Float64List.fromList([
  for (final part in CloudyCaretPart.values) part.rest,
]);

// Further out an eye would leave his head.
void _keepLook(Float64List at) {
  final look = CloudyCaretPart.lookX.index;
  at[look] = clampDouble(at[look], -0.2, 0.2);
}

// The ears hear of the head's goals too.
void _aim(Float64List at, CloudyCaretPart part, double to) {
  at[part.index] = to;
  if (part == CloudyCaretPart.tilt) at[CloudyCaretPart.lateTilt.index] = to;
  if (part == CloudyCaretPart.y) at[CloudyCaretPart.lateY.index] = to;
}

/// What he does and has done: his moods, the pull that holds him and the turns
/// of his face, each at its time. Internal.
class CloudyCaretStory {
  /// He stands in [mood] and always has. One that [rests] only stands in it.
  CloudyCaretStory(
    CloudyCaretMood mood, {
    bool stale = false,
    bool rests = false,
    this.who = 0,
  }) : _turns = [],
       _scenes = [_Mood(_ever, mood, stale: stale, rests: rests)];

  /// A finger holds him, [pulled] of the way.
  CloudyCaretStory.held(double pulled)
    : who = 0,
      _turns = [],
      _scenes = [_Held(_ever)..pulled = pulled];

  /// What [other] does and has done; from here on each has his own.
  CloudyCaretStory.like(CloudyCaretStory other)
    : who = other.who,
      _scenes = [...other._scenes],
      _turns = [...other._turns],
      _spin = other._spin;

  /// Nobody sees him yet: he stands in [pose], the plainest one but for that.
  CloudyCaretStory.standing(Map<CloudyCaretPart, double> pose)
    : who = 0,
      _turns = [],
      _scenes = [
        _Acts(_ever, [(0, pose)], CloudyCaretMood.idle),
      ];

  /// Which one he is. All of him at work or waiting move in step, but whatever
  /// else he does each does when he likes: twelve that blink as one look at
  /// you.
  int who;

  final List<_Scene> _scenes;
  final List<double> _turns;
  _Spin? _spin;

  static const double _ever = double.negativeInfinity;

  /// By then nothing is left of a step.
  static const double _gone = 1700;

  /// A face goes round once before it goes again.
  static const double _oneTurn = 700;

  /// His mood changes [at] a time. Something that has just been done makes him
  /// glad, for a second or as long as he [beams].
  void feel(
    CloudyCaretMood mood,
    double at, {
    bool stale = false,
    bool rests = false,
    bool beams = false,
  }) {
    _forget(at);
    _land(at);
    final before = _scenes.last;
    final news =
        mood == CloudyCaretMood.done &&
        !stale &&
        !(before is _Mood && before.mood == mood);
    _scenes.add(
      _Mood(
        at,
        mood,
        stale: stale,
        rests: rests,
        gladFor: beams
            ? double.infinity
            : news
            ? _Mood.aMoment
            : 0,
      ),
    );
  }

  /// He does [keys], each at its time after [at], and stays in the last of
  /// them; one that names no parts puts him where [mood] has him.
  void act(CloudyCaretKeys keys, double at, {required CloudyCaretMood mood}) {
    _forget(at);
    _land(at);
    _scenes.add(_Acts(at, keys, mood));
  }

  /// Something loads: his face goes round and round, until he feels something
  /// or a finger takes him. It comes to rest at the front of his head.
  void load(double at) {
    _forget(at);
    _spin = _Spin.on(at, after: _spin);
    _scenes.add(_Loads(at));
  }

  void _land(double at) {
    if (_scenes.last is _Loads) _spin = _Spin.off(at, after: _spin!);
  }

  /// His face goes round once. One more is kept for later while it does.
  void goRound(double at) {
    _forget(at);
    if (_turns.isEmpty) return _turns.add(at);
    final last = _turns.last;
    if (at < last) return;
    _turns.add(math.max(at, last + _oneTurn));
  }

  /// A finger holds him, [pulled] of the way: 0 is at rest, 1 is armed.
  void hold(double pulled, double at) {
    var scene = _scenes.last;
    if (scene is! _Held) {
      _forget(at);
      _land(at);
      _scenes.add(scene = _Held(at));
    }
    scene.pulled = pulled;
  }

  /// Whether a finger holds him.
  bool get isHeld => _scenes.last is _Held;

  /// He feels that letting go would start it.
  void perkUp(double at) {
    final scene = _scenes.last;
    if (scene is _Held) scene.perked.add(at);
  }

  void _forget(double now) {
    while (_scenes.length > 1 && _scenes[1].start < now - _gone) {
      _scenes.removeAt(0);
    }
    _turns.removeWhere((at) => at < now - _Turn.long - _gone);
  }

  double get _lastStep {
    final scene = _scenes.last;
    return [
      scene.start,
      ..._turns,
      if (scene is _Held) ...scene.perked,
    ].reduce(math.max);
  }

  /// By then nobody sees anything more of a change.
  static const double _changed = 600;

  /// Whether something still changes him [now]: another mood, a finger, a turn
  /// of his face, something that loads. What he does by himself in a mood is
  /// no change.
  bool changesAt(double now) {
    final scene = _scenes.last;
    if (scene is _Loads) return true;
    final last = [
      scene.changes,
      for (final at in _turns) at + _Turn.long,
    ].reduce(math.max);
    return now < last + _changed;
  }

  /// When he moves next: [now] while he does, infinity when he never will.
  double nextMove(double now) =>
      _scenes.last.lives || now <= _lastStep + _Turn.long + _gone
      ? now
      : _scenes.last.wakes(now, who);

  // Everyone who has been in a mood for a while stands alike.
  static final Map<CloudyCaretMood, (double, CloudyCaretPose)> _alike = {};

  /// How he stands [now].
  CloudyCaretPose at(double now) {
    _forget(now);
    final steps = <_Step>[];
    for (final (i, scene) in _scenes.indexed) {
      if (scene is! _Mood) continue;
      final end = i + 1 < _scenes.length ? _scenes[i + 1].start : now;
      scene.playAlone(steps, now, end, who);
    }
    final pose = _inStep(now);
    return steps.isEmpty ? pose : pose._with(_Sum(now).of(steps, 0));
  }

  CloudyCaretPose _inStep(double now) {
    final scene = _scenes.last;
    final settled =
        _scenes.length == 1 &&
        _turns.isEmpty &&
        scene is _Mood &&
        !scene.stale &&
        !scene.rests &&
        now > scene.start + _Mood.longestEntry + _gone;
    if (!settled) return _at(now);
    scene.start = double.negativeInfinity;
    final known = _alike[scene.mood];
    if (known != null && (known.$1 == now || !scene.lives)) return known.$2;
    final pose = _at(now);
    _alike[scene.mood] = (now, pose);
    return pose;
  }

  CloudyCaretPose _at(double now) {
    final steps = <_Step>[];
    for (final (i, scene) in _scenes.indexed) {
      final end = i + 1 < _scenes.length ? _scenes[i + 1].start : now;
      scene.play(steps, now - _gone, end);
    }
    for (final at in _turns) {
      _Turn.play(steps, at);
    }
    // One of the same moment keeps its place in the line.
    mergeSort(steps, compare: (a, b) => a.at.compareTo(b.at));
    return _Sum(now).of(steps, _round(now));
  }

  double _round(double now) {
    var turn = 0.0;
    for (final at in _turns) {
      turn += _smooth((now - at - 120) / 460);
    }
    turn += _spin?.at(now).$1 ?? 0;
    return turn - turn.floorToDouble();
  }
}

/// His face going round and round: it gathers speed, keeps it, and comes to
/// rest a whole number of rounds on. Each goes on from the place and the speed
/// of the one before it.
class _Spin {
  _Spin._(this._start, (double, double) from, this._length, this._to)
    : _place = from.$1,
      _speed = from.$2;

  factory _Spin.on(double at, {_Spin? after}) =>
      _Spin._(at, after?.at(at) ?? (0, 0), 260, null);

  factory _Spin.off(double at, {required _Spin after}) {
    final from = after.at(at);
    final to = from.$1.floorToDouble() + 1;
    // Close to the front he passes it a little and comes back.
    return _Spin._(at, from, 240 + 260 * (to - from.$1), to);
  }

  /// Rounds a millisecond.
  static const double _pace = 1 / 850;

  final double _start;
  final double _place;
  final double _speed;

  /// How long it takes to its full speed, or to its rest.
  final double _length;

  /// Where it comes to rest; null while it goes on.
  final double? _to;

  /// How many rounds it has gone by [now], and its speed then.
  (double, double) at(double now) {
    final ms = math.max<double>(0, now - _start);
    final t = math.min<double>(1, ms / _length);
    final to = _to;
    if (to != null) {
      final way = to - _place;
      final push = _speed * _length;
      return (
        _place + t * (push + t * (3 * way - 2 * push + t * (push - 2 * way))),
        (push + t * (6 * way - 4 * push + 3 * t * (push - 2 * way))) / _length,
      );
    }
    final gain = _pace - _speed;
    return (
      _place +
          _speed * math.min(ms, _length) +
          gain * _length * t * t * t * (1 - t / 2) +
          _pace * math.max(0, ms - _length),
      _speed + gain * t * t * (3 - 2 * t),
    );
  }
}

double _smooth(double x) {
  final t = clampDouble(x, 0, 1);
  return t * t * t * (t * (6 * t - 15) + 10);
}

// The same number between 0 and 1 for the same question.
double _chance(int n, int of) {
  final x = math.sin(n * 12.9898 + of * 78.233) * 43758.5453;
  return x - x.floorToDouble();
}

/// Who sets a goal: his mood, and laid on top of it a turn of the face and a
/// twitch.
enum _Layer { mood, turn, twitch }

class _Step {
  const _Step(this.at, this.layer, this.goals, {this.slow = 1});

  final double at;
  final _Layer layer;

  /// How many times longer than usual the parts take for it.
  final double slow;

  /// What it sets; null gives a goal back, and no map gives all of them back.
  final Map<CloudyCaretPart, double?>? goals;
}

class _Sum {
  _Sum(this.now);

  final double now;
  final Float64List _value = _resting();
  final Float64List _goal = _resting();
  final Float64List _mood = _resting();
  _Goals _home = const {};
  final Float64List _turn = Float64List(_count);
  final Float64List _twitch = Float64List(_count);
  static final int _count = CloudyCaretPart.values.length;

  CloudyCaretPose of(List<_Step> steps, double turn) {
    for (final step in steps) {
      if (step is _Home) _home = step.home;
      final goals = step.goals;
      if (goals == null) {
        for (final part in CloudyCaretPart.values) {
          _set(step, part, null);
        }
      } else {
        goals.forEach((part, to) => _set(step, part, to));
      }
    }
    _keepLook(_value);
    return CloudyCaretPose._(_value, math.sin(now / 3400 * 2 * math.pi), turn);
  }

  void _set(_Step step, CloudyCaretPart part, double? to) {
    final i = part.index;
    switch (step.layer) {
      case _Layer.mood:
        _mood[i] = to ?? _home[part] ?? part.rest;
      case _Layer.turn:
        _turn[i] = to ?? 0;
      case _Layer.twitch:
        _twitch[i] = to ?? 0;
    }
    _go(part, step, _mood[i] + _turn[i] + _twitch[i]);
    if (part == CloudyCaretPart.tilt) {
      _go(CloudyCaretPart.lateTilt, step, _goal[i]);
    } else if (part == CloudyCaretPart.y) {
      _go(CloudyCaretPart.lateY, step, _goal[i]);
    }
  }

  void _go(CloudyCaretPart part, _Step step, double to) {
    final i = part.index;
    final way = to - _goal[i];
    if (way == 0) return;
    _goal[i] = to;
    _value[i] += way * part.after((now - step.at - part.delay) / step.slow);
  }
}

/// The step into a mood: every part goes to its place in it.
class _Home extends _Step {
  const _Home(double at, this.home) : super(at, _Layer.mood, null);

  final _Goals home;
}

sealed class _Scene {
  _Scene(this.start);

  double start;

  /// Whether something in it moves all the time.
  bool get lives => false;

  /// When the last thing happens that is part of the way into it.
  double get changes => start;

  /// When something in it moves by itself again: [now] while it does, infinity
  /// when nothing ever will.
  double wakes(double now, int who) => double.infinity;

  /// Writes down every step up to [end] of which something is left after
  /// [from].
  void play(List<_Step> steps, double from, double end);
}

/// He hangs on a finger: no spring and no breath, each part stands where the
/// pull puts it.
class _Held extends _Scene {
  _Held(super.start);

  double pulled = 0;
  final List<double> perked = [];

  @override
  double get changes => [start, ...perked].reduce(math.max);

  // From the plainest pose to the one of waiting, without its colour.
  static final _Goals _armed = {..._homes[CloudyCaretMood.waiting]!}
    ..remove(CloudyCaretPart.amber)
    ..remove(CloudyCaretPart.breath);

  @override
  void play(List<_Step> steps, double from, double end) {
    final u = _smooth(pulled);
    steps
      ..add(
        _Home(start, {
          for (final MapEntry(key: part, value: to) in _armed.entries)
            part: part.rest + (to - part.rest) * u,
        }),
      )
      ..add(_Step(start, _Layer.twitch, null));
    for (final at in perked) {
      steps
        ..add(
          _Step(at, _Layer.twitch, const {
            CloudyCaretPart.leftEar: 4.4,
            CloudyCaretPart.rightEar: 4.4,
          }),
        )
        ..add(_Step(at, _Layer.mood, const {CloudyCaretPart.lid: 0}))
        ..add(_Step(at + 90, _Layer.twitch, null))
        ..add(_Step(at + 100, _Layer.mood, const {CloudyCaretPart.lid: null}));
    }
  }
}

/// He waits for something that loads, while his face goes round and round.
class _Loads extends _Scene {
  _Loads(super.start);

  @override
  bool get lives => true;

  @override
  void play(List<_Step> steps, double from, double end) => steps
    ..add(_Home(start, _loading))
    ..add(_Step(start, _Layer.twitch, null));
}

/// He does something once that has its own times.
class _Acts extends _Scene {
  _Acts(super.start, this.keys, this.mood);

  final CloudyCaretKeys keys;

  /// How he feels meanwhile.
  final CloudyCaretMood mood;

  @override
  double get changes => start + (keys.lastOrNull?.$1 ?? 0);

  @override
  void play(List<_Step> steps, double from, double end) {
    steps
      ..add(_Home(start, _homes[mood]!))
      ..add(_Step(start, _Layer.twitch, null));
    for (final (at, goals) in keys) {
      if (start + at <= end) {
        steps.add(_Step(start + at, _Layer.mood, goals));
      }
    }
  }
}

class _Mood extends _Scene {
  _Mood(
    super.start,
    this.mood, {
    required this.stale,
    required this.rests,
    this.gladFor = 0,
  });

  final CloudyCaretMood mood;
  final bool stale;
  final bool rests;

  /// How long he is glad before he stands in it.
  final double gladFor;

  static const double aMoment = 1000;

  static const double longestEntry = aMoment;

  bool get _stands => stale || rests;

  _Loop? get _loop => _stands ? null : _loops[mood];

  List<_Habit> get _own => _stands ? const [] : _habits[mood]!;

  // How long he only stands in a mood before he does something in it.
  double get _joins => start + _leads[mood]!;

  @override
  bool get lives => _loop != null;

  _Keys get _entry =>
      stale ? const [] : (gladFor > 0 ? _hop : _entries[mood] ?? _blink);

  @override
  double get changes {
    final glad = gladFor.isFinite ? gladFor : 0.0;
    return start + math.max(glad, _entry.lastOrNull?.$1 ?? 0);
  }

  @override
  double wakes(double now, int who) {
    var next = double.infinity;
    for (final (i, habit) in _own.indexed) {
      for (var n = habit.lastBefore(now, who, i); ; n++) {
        final at = habit.nth(n, who, i, shared: !lives);
        final keys = habit.act(n + who);
        if (at < _joins || keys.isEmpty) continue;
        if (now >= at + keys.last.$1 + habit.settles) continue;
        next = math.min(next, math.max(now, at + keys.first.$1));
        break;
      }
    }
    return next;
  }

  @override
  void play(List<_Step> steps, double from, double end) {
    final home = _stands ? _stillOf(mood, stale: stale) : _homes[mood]!;
    final glad = gladFor > 0;
    steps
      ..add(_Home(start, glad ? _glad : home))
      ..add(_Step(start, _Layer.twitch, null));
    if (glad && start + gladFor <= end) {
      steps.add(_Home(start + gladFor, home));
    }
    if (start.isFinite) {
      for (final (at, goals) in _entry) {
        if (start + at <= end) {
          steps.add(_Step(start + at, _Layer.mood, goals));
        }
      }
    }
    final loop = _loop;
    if (loop == null) return;
    // Every one of him in a mood is at the same place in it, so he comes in
    // where the others are.
    final first = math.max(from, start);
    for (var n = first ~/ loop.long; n * loop.long <= end; n++) {
      for (final (at, goals) in loop.steps(n)) {
        final when = n * loop.long + at;
        if (when <= end && _joins <= end) {
          steps.add(_Step(math.max(when, _joins), _Layer.mood, goals));
        }
      }
    }
  }

  /// Writes down what [who] does by himself up to [end], as far as something
  /// is left of it [now].
  void playAlone(List<_Step> steps, double now, double end, int who) {
    // Two habits of a mood never move the same part, so each part's steps lie
    // in the order of their time.
    for (final (i, habit) in _own.indexed) {
      final since = now - habit.settles;
      if (end < since) continue;
      for (var n = habit.lastBefore(since, who, i); ; n++) {
        final at = habit.nth(n, who, i, shared: !lives);
        if (at > end) break;
        final keys = habit.act(n + who);
        if (at < _joins || keys.isEmpty || at + keys.last.$1 < since) continue;
        for (final (after, goals) in keys) {
          if (at + after <= end) {
            steps.add(
              _Step(at + after, _Layer.twitch, goals, slow: habit.slow),
            );
          }
        }
      }
    }
    if (end < now) steps.add(_Step(end, _Layer.twitch, null));
  }
}

/// His face goes round once: he looks after it, and blinks when it is back.
/// It is laid on his mood, so his ears hang on in it when they did before.
abstract final class _Turn {
  static const double long = 830;

  static const _Keys _steps = [
    (
      0,
      {
        CloudyCaretPart.lookX: 0.2,
        CloudyCaretPart.lookY: 0.06,
        CloudyCaretPart.tilt: 6.9,
        CloudyCaretPart.y: -1.05,
        CloudyCaretPart.chevron: -0.0825,
        CloudyCaretPart.leftEar: 4.4,
        CloudyCaretPart.rightEar: 4.4,
      },
    ),
    (
      270,
      {
        CloudyCaretPart.lookX: 0.14,
        CloudyCaretPart.lookY: -0.008,
        CloudyCaretPart.tilt: -1.15,
        CloudyCaretPart.y: -2.1,
        CloudyCaretPart.chevron: 0.0275,
        CloudyCaretPart.cursorHeight: 0.042,
        CloudyCaretPart.leftEar: -4.4,
        CloudyCaretPart.rightEar: -4.4,
      },
    ),
    (540, {CloudyCaretPart.y: 0.3, CloudyCaretPart.tilt: 2.3}),
    (650, null),
    (720, {CloudyCaretPart.lid: -1}),
    (long, null),
  ];

  static void play(List<_Step> steps, double at) {
    for (final (after, goals) in _steps) {
      steps.add(_Step(at + after, _Layer.turn, goals));
    }
  }
}

/// Where each part stands in a mood; what is not named is at rest.
const Map<CloudyCaretMood, _Goals> _homes = {
  CloudyCaretMood.idle: {},
  CloudyCaretMood.working: {
    CloudyCaretPart.x: 50.36,
    CloudyCaretPart.y: 55.35,
    CloudyCaretPart.tilt: 8.05,
    CloudyCaretPart.leftEar: -2.64,
    CloudyCaretPart.rightEar: 3.52,
    CloudyCaretPart.lookY: 0.04,
    CloudyCaretPart.chevron: 0.923,
    CloudyCaretPart.cursorHeight: 0.874,
    CloudyCaretPart.breath: 0.7,
  },
  CloudyCaretMood.tool: {
    CloudyCaretPart.x: 47.9,
    CloudyCaretPart.y: 59.325,
    CloudyCaretPart.tilt: 5.75,
    CloudyCaretPart.stretch: -0.042,
    CloudyCaretPart.leftEar: 22.88,
    CloudyCaretPart.rightEar: 21.12,
    CloudyCaretPart.leftLength: 0.88,
    CloudyCaretPart.rightLength: 0.88,
    CloudyCaretPart.lookX: 0.14,
    CloudyCaretPart.lookY: 0.03,
    CloudyCaretPart.chevron: 0.846,
    CloudyCaretPart.cursorWidth: 1.08,
    CloudyCaretPart.cursorHeight: 0.694,
    CloudyCaretPart.breath: 0.4,
  },
  CloudyCaretMood.waiting: {
    CloudyCaretPart.x: 48.8,
    CloudyCaretPart.y: 58.2,
    CloudyCaretPart.tilt: -10.35,
    CloudyCaretPart.stretch: 0.024,
    CloudyCaretPart.leftEar: -6.16,
    CloudyCaretPart.rightEar: -6.16,
    CloudyCaretPart.leftLength: 1.1,
    CloudyCaretPart.rightLength: 1.1,
    CloudyCaretPart.lookX: -0.028,
    CloudyCaretPart.lookY: -0.012,
    CloudyCaretPart.chevron: 1.055,
    CloudyCaretPart.cursorWidth: 1.12,
    CloudyCaretPart.cursorHeight: 1.056,
    CloudyCaretPart.breath: 1,
    CloudyCaretPart.amber: 1,
  },
  // Nothing to do, and no colour: blue is for what runs or is new.
  CloudyCaretMood.done: {CloudyCaretPart.grey: 1},
  // Upright, his ears up and the eye that looks wide open: at a glance he is
  // taller than one at work, even where that one looks up.
  CloudyCaretMood.unread: {
    CloudyCaretPart.y: 56,
    CloudyCaretPart.stretch: 0.03,
    CloudyCaretPart.leftEar: -6,
    CloudyCaretPart.rightEar: -6,
    CloudyCaretPart.leftLength: 1.16,
    CloudyCaretPart.rightLength: 1.16,
    CloudyCaretPart.cursorWidth: 1.15,
    CloudyCaretPart.cursorHeight: 1.12,
    CloudyCaretPart.leftSmile: 1,
  },
  CloudyCaretMood.stopped: {
    CloudyCaretPart.y: 60.825,
    CloudyCaretPart.tilt: -5.75,
    CloudyCaretPart.stretch: -0.054,
    CloudyCaretPart.leftEar: 63.36,
    CloudyCaretPart.rightEar: 58.08,
    CloudyCaretPart.leftLength: 0.95,
    CloudyCaretPart.rightLength: 0.95,
    CloudyCaretPart.lookX: -0.056,
    CloudyCaretPart.lookY: 0.05,
    CloudyCaretPart.chevron: 0.879,
    CloudyCaretPart.cursorWidth: 1.12,
    CloudyCaretPart.lid: 0,
    CloudyCaretPart.red: 1,
  },
  CloudyCaretMood.ended: {CloudyCaretPart.sleep: 1, CloudyCaretPart.grey: 1},
  CloudyCaretMood.unknown: {CloudyCaretPart.asks: 1, CloudyCaretPart.grey: 1},
};

// Settled, his ears at ease: at a glance he is lower than one at work.
const _Goals _glad = {
  CloudyCaretPart.y: 58.5,
  CloudyCaretPart.stretch: -0.04,
  CloudyCaretPart.leftEar: 12,
  CloudyCaretPart.rightEar: 12,
  CloudyCaretPart.leftLength: 0.86,
  CloudyCaretPart.rightLength: 0.86,
  CloudyCaretPart.leftSmile: 1,
  CloudyCaretPart.rightSmile: 1,
};

// He leans into it, his ears in the wind, and looks straight ahead: his face
// alone tells that something runs.
const _Goals _loading = {
  CloudyCaretPart.y: 56.2,
  CloudyCaretPart.tilt: 4,
  CloudyCaretPart.leftEar: 9,
  CloudyCaretPart.rightEar: 3,
  CloudyCaretPart.breath: 0.7,
};

// Standing still, one who reads and one who rests would be hard to tell apart:
// he is caught where he reads the end of a line, the lid half down.
const _Goals _reading = {
  CloudyCaretPart.tilt: 10.925,
  CloudyCaretPart.lookX: 0.196,
  CloudyCaretPart.lookY: 0.05,
  CloudyCaretPart.lid: 0.45,
};

_Goals _stillOf(CloudyCaretMood mood, {required bool stale}) => {
  ..._homes[mood]!,
  if (mood == CloudyCaretMood.working) ..._reading,
  CloudyCaretPart.breath: 0,
  if (stale) ...{
    CloudyCaretPart.amber: 0,
    CloudyCaretPart.red: 0,
    CloudyCaretPart.grey: 1,
  },
};

/// What his parts do, each at its time: null gives a part back to his mood, and
/// no parts give all of them back. Internal.
typedef CloudyCaretKeys = List<(double, Map<CloudyCaretPart, double?>?)>;

typedef _Keys = CloudyCaretKeys;

const _Keys _blink = [
  (0, {CloudyCaretPart.lid: 0}),
  (100, {CloudyCaretPart.lid: null}),
];

/// What he does on the way into a mood; a blink where nothing is named.
const Map<CloudyCaretMood, _Keys> _entries = {
  CloudyCaretMood.tool: [],
  CloudyCaretMood.unread: _hop,
  // He starts, then his ears fall.
  CloudyCaretMood.stopped: [
    (
      0,
      {
        CloudyCaretPart.y: 55.2,
        CloudyCaretPart.tilt: 2.3,
        CloudyCaretPart.stretch: 0.024,
        CloudyCaretPart.leftEar: -7.04,
        CloudyCaretPart.rightEar: -7.04,
        CloudyCaretPart.cursorHeight: 1.0875,
        CloudyCaretPart.chevron: 1.0825,
        CloudyCaretPart.lid: 1,
        CloudyCaretPart.lookX: 0,
        CloudyCaretPart.lookY: -0.012,
      },
    ),
    (
      190,
      {
        CloudyCaretPart.y: null,
        CloudyCaretPart.tilt: null,
        CloudyCaretPart.stretch: -0.078,
        CloudyCaretPart.leftEar: null,
        CloudyCaretPart.rightEar: null,
        CloudyCaretPart.cursorHeight: null,
        CloudyCaretPart.chevron: null,
        CloudyCaretPart.lid: null,
        CloudyCaretPart.lookX: null,
        CloudyCaretPart.lookY: null,
      },
    ),
    (420, {CloudyCaretPart.stretch: null}),
  ],
};

// A little hop with a smile.
const _Keys _hop = [
  (0, {CloudyCaretPart.lid: 0}),
  (
    60,
    {
      CloudyCaretPart.y: 53.5,
      CloudyCaretPart.stretch: 0.03,
      CloudyCaretPart.leftEar: -5,
      CloudyCaretPart.rightEar: -5,
    },
  ),
  (100, {CloudyCaretPart.lid: null}),
  (
    210,
    {
      CloudyCaretPart.y: null,
      CloudyCaretPart.stretch: null,
      CloudyCaretPart.leftEar: null,
      CloudyCaretPart.rightEar: null,
    },
  ),
];

/// What he does over and over in a mood, all of him in step.
class _Loop {
  const _Loop(this.long, this.steps);

  final double long;
  final _Keys Function(int n) steps;
}

const Map<CloudyCaretMood, _Loop> _loops = {
  CloudyCaretMood.working: _Loop(3200, _reads),
  CloudyCaretMood.tool: _Loop(2500, _uses),
  CloudyCaretMood.waiting: _Loop(2640, _nods),
};

const Map<CloudyCaretMood, double> _leads = {
  CloudyCaretMood.idle: 260,
  CloudyCaretMood.working: 480,
  CloudyCaretMood.tool: 260,
  CloudyCaretMood.waiting: 520,
  CloudyCaretMood.done: 2000,
  CloudyCaretMood.unread: 900,
  CloudyCaretMood.stopped: 900,
  CloudyCaretMood.ended: 700,
  CloudyCaretMood.unknown: 700,
};

/// Something small he does now and then, each of him when he likes. Between
/// two of them one without a loop stands and costs nothing, and all of those
/// keep to the same moments, or in a long list somebody would always move.
class _Habit {
  const _Habit(this.every, this.act, {this.slow = 1});

  final double every;

  /// How many times longer than usual the parts take for it.
  final double slow;

  /// What he does one time; nothing when he lets it pass.
  final _Keys Function(int n) act;

  /// By then nothing is left of its last step.
  double get settles => 500 * slow;

  // From one shared moment to the next. No habit of one without a loop comes
  // more often, so none of its times fall together.
  static const double _moment = 3600;

  // In a moment they do not all start at once, or a list would dance.
  static const double _spread = 500;

  // How late in each [every] it comes for [who]; [i] tells his habits apart.
  double _lateFor(int who, int i) => every * _chance(who, 11 + i);

  /// When [who] does it for the [n]th time.
  double nth(int n, int who, int i, {required bool shared}) {
    final at = n * every + _lateFor(who, i);
    return shared ? at - at % _moment + _spread * _chance(who, 17 + i) : at;
  }

  /// The number of a time that is over by [now], no more than two ago.
  int lastBefore(double now, int who, int i) =>
      ((now - _lateFor(who, i)) / every).floor() - 1;
}

final List<_Habit> _atEase = [
  _Habit(6200, _blinks(shut: 130)),
  const _Habit(8800, _glances, slow: 2),
];

final Map<CloudyCaretMood, List<_Habit>> _habits = {
  CloudyCaretMood.idle: _atEase,
  CloudyCaretMood.working: [
    _Habit(3200, _blinks(often: 0.7)),
    _Habit(4700, _twitches(0.88)),
  ],
  CloudyCaretMood.tool: [_Habit(2500, _blinks(often: 0.5))],
  CloudyCaretMood.waiting: [
    _Habit(1320, _blinks(shut: 210)),
    _Habit(4700, _twitches(0.53)),
  ],
  CloudyCaretMood.done: _atEase,
  CloudyCaretMood.unread: [
    _Habit(3800, _blinks(shut: 150)),
    const _Habit(5400, _bobs, slow: 1.2),
  ],
  CloudyCaretMood.stopped: const [_Habit(5800, _sighs, slow: 1.5)],
  CloudyCaretMood.ended: const [_Habit(5200, _dozes, slow: 4)],
  CloudyCaretMood.unknown: const [_Habit(6800, _wonders, slow: 1.8)],
};

_Keys Function(int n) _blinks({double shut = 110, double often = 1}) =>
    (n) => [
      if (_chance(n, 8) < often) ...[
        (0, const {CloudyCaretPart.lid: -1}),
        (shut, const {CloudyCaretPart.lid: null}),
      ],
    ];

CloudyCaretPart _anEar(int n) =>
    _chance(n, 3) < 0.5 ? CloudyCaretPart.leftEar : CloudyCaretPart.rightEar;

// An ear twitches, now and then twice.
_Keys Function(int n) _twitches(double weight) => (n) {
  final ear = _anEar(n);
  final far = (13 + 9 * _chance(n, 4)) * weight;
  return [
    (0, {ear: far}),
    (75, {ear: null}),
    if (_chance(n, 5) > 0.45) ...[
      (210, {ear: far}),
      (275, {ear: null}),
    ],
  ];
};

// He looks about: down in front of him or up over his shoulder.
_Keys _glances(int n) {
  final far = _chance(n, 4);
  final glance = _chance(n, 3) < 0.5
      ? {
          CloudyCaretPart.lookX: 0.16,
          CloudyCaretPart.lookY: 0.08,
          CloudyCaretPart.tilt: 3 + 2 * far,
          CloudyCaretPart.chevron: -0.066,
        }
      : {
          CloudyCaretPart.lookX: -0.16,
          CloudyCaretPart.lookY: -0.02,
          CloudyCaretPart.tilt: -3 - 2 * far,
          CloudyCaretPart.leftEar: -5.28,
        };
  return [
    (0, glance),
    (1300 - 300 * far, {for (final part in glance.keys) part: null}),
  ];
}

// He bobs up twice, his ears after him: look here.
_Keys _bobs(int n) => const [
  (0, {CloudyCaretPart.y: -6, CloudyCaretPart.stretch: 0.03}),
  (190, {CloudyCaretPart.y: 1, CloudyCaretPart.stretch: -0.04}),
  (400, {CloudyCaretPart.y: -3.5, CloudyCaretPart.stretch: 0.02}),
  (580, {CloudyCaretPart.y: null, CloudyCaretPart.stretch: null}),
];

// Asleep, he breathes in and out.
_Keys _dozes(int n) => [
  (0, const {CloudyCaretPart.stretch: 0.085, CloudyCaretPart.leftEar: 3}),
  (1400, const {CloudyCaretPart.stretch: null, CloudyCaretPart.leftEar: null}),
];

// He lays his head on one side, and thinks about it.
_Keys _wonders(int n) {
  final side = _chance(n, 3) < 0.5 ? 1 : -1;
  return [
    (
      0,
      {CloudyCaretPart.tilt: 10.0 * side, CloudyCaretPart.lookX: 0.08 * side},
    ),
    (
      1500 + 700 * _chance(n, 4),
      const {CloudyCaretPart.tilt: null, CloudyCaretPart.lookX: null},
    ),
  ];
}

// Three looks along a line, and back to its start.
_Keys _reads(int n) {
  final at = 120 + 140 * _chance(n, 9);
  final step = 460 + 80 * _chance(n, 8);
  _Keys dip(double from) => [
    (from + 20, const {CloudyCaretPart.lid: 0.6}),
    (from + 110, const {CloudyCaretPart.lid: null}),
  ];
  final last = at + 2 * step;
  return [
    (
      at,
      const {
        CloudyCaretPart.tilt: 3.45,
        CloudyCaretPart.lookX: -0.168,
        CloudyCaretPart.lookY: 0.075,
      },
    ),
    ...dip(at),
    (
      at + step,
      const {
        CloudyCaretPart.tilt: 6.9,
        CloudyCaretPart.lookX: 0,
        CloudyCaretPart.lookY: 0.06,
      },
    ),
    ...dip(at + step),
    (
      last,
      const {
        CloudyCaretPart.tilt: 10.925,
        CloudyCaretPart.lookX: 0.196,
        CloudyCaretPart.lookY: 0.05,
      },
    ),
    (
      last + 1050,
      const {
        CloudyCaretPart.tilt: null,
        CloudyCaretPart.lookX: null,
        CloudyCaretPart.lookY: null,
      },
    ),
  ];
}

_Keys _uses(int n) {
  final late = 110 * _chance(n, 7);
  return [
    (
      60,
      const {
        CloudyCaretPart.y: 60.825,
        CloudyCaretPart.stretch: -0.06,
        CloudyCaretPart.lookX: 0.2,
        CloudyCaretPart.lookY: 0.05,
      },
    ),
    (
      200,
      const {
        CloudyCaretPart.y: 56.7,
        CloudyCaretPart.stretch: 0,
        CloudyCaretPart.chevron: 0.9725,
        CloudyCaretPart.cursorHeight: 0.982,
        CloudyCaretPart.leftEar: 8.8,
        CloudyCaretPart.rightEar: 7.04,
        CloudyCaretPart.lookY: 0.02,
      },
    ),
    (
      1180 + late,
      const {
        CloudyCaretPart.chevron: null,
        CloudyCaretPart.cursorHeight: null,
        CloudyCaretPart.leftEar: null,
        CloudyCaretPart.rightEar: null,
        CloudyCaretPart.lookX: null,
        CloudyCaretPart.lookY: null,
      },
    ),
    (
      1310 + late,
      const {CloudyCaretPart.y: null, CloudyCaretPart.stretch: null},
    ),
  ];
}

// Twice, and higher than anything the others do: his is the row to look at.
_Keys _nods(int n) => const [
  (230, _nod),
  (500, _nodded),
  (760, _nod),
  (1030, _nodded),
];

const Map<CloudyCaretPart, double?> _nod = {
  CloudyCaretPart.y: 54.5,
  CloudyCaretPart.tilt: -15,
  CloudyCaretPart.leftEar: -8.8,
  CloudyCaretPart.rightEar: -8.8,
};

const Map<CloudyCaretPart, double?> _nodded = {
  CloudyCaretPart.y: null,
  CloudyCaretPart.tilt: null,
  CloudyCaretPart.leftEar: null,
  CloudyCaretPart.rightEar: null,
};

// A sigh, and later a look with one eye and one ear.
_Keys _sighs(int n) => [
  (0, const {CloudyCaretPart.y: -2.2, CloudyCaretPart.stretch: 0.05}),
  (700, const {CloudyCaretPart.y: null, CloudyCaretPart.stretch: null}),
  (1900, const {CloudyCaretPart.rightEar: -20, CloudyCaretPart.lid: 0.55}),
  (
    2700 + 300 * _chance(n, 7),
    const {CloudyCaretPart.rightEar: null, CloudyCaretPart.lid: null},
  ),
];
