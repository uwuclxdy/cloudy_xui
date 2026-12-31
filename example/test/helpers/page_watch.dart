// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// Watches a page picture by picture while a step plays, and says what in it
// went another way than straight to its new place.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cloudy_xui/src/chat_scroll.dart';
import 'package:cloudy_xui/src/tokens.dart' show cloudyLatte, cloudyMocha;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'drawn_things.dart';

/// From one picture to the next.
const Duration picture = Duration(milliseconds: 16);

/// How many pictures something stands still for before it is at rest.
const int restful = 19;

/// What moves for as long as it is there, or is no thing of the page, by the
/// widget that draws it, each with the reason it is not looked at.
const Map<String, String> alive = {
  'CloudyCaret': 'the mascot breathes and blinks',
  'CloudyBigCaret': 'the mascot breathes and blinks',
  'CloudyCaretFigure': 'the mascot breathes and blinks',
  'CloudySpinner': 'it turns until the work is done',
  'CloudyPlainMark': 'the mark of work that goes on breathes',
  'CloudyTypingBubble': 'its dots go up and down until the words come',
  'CloudyWave': 'it is as high as a voice is loud',
};

/// What plays in its own place and is not followed on its way, by the widget
/// that draws it. At rest it is looked at like everything else.
const Map<String, String> turning = {
  '_TurnWords': 'its letters turn one after the other into the next words',
  'CloudyCopyGlyph': 'the sheets of its sign turn into a tick',
};

/// What is meant to be otherwise on a page opened anew, by the widget that
/// draws it, each with the reason. Beside these it is the room under a message
/// just sent, until the answer has filled it once, and the reader's place.
const Map<String, String> persons = {
  'CloudySeenGate': 'it waits until the reader has seen what it decides about',
  'CloudyJumpRow': 'it says what came while the reader was further up',
  '_Models': 'a press on the microphone has asked for a voice',
};

/// Shows the page as a phone does, picture by picture: the keyboard comes up
/// for a field that is written in and goes down after it.
class Phone {
  /// Drives [tester]'s app.
  Phone(this.tester);

  /// Drives the app.
  final WidgetTester tester;

  /// How high a keyboard is.
  static const double keyboard = 300;

  // A quarter of a second.
  static const int _way = 16;
  double _up = 0;

  /// Whether the keyboard was put away and the field kept.
  bool putAway = false;

  /// Keeps the keyboard where it is, whatever has the focus.
  bool held = false;

  /// Whether the keyboard moves now.
  bool get moves => _up > 0 && _up < 1;

  /// How much of the screen the keyboard covers.
  double get covered => keyboard * Curves.easeInOut.transform(_up);

  bool _hears = false;

  /// Runs once a picture is drawn that is not the one before, while nothing has
  /// changed since.
  VoidCallback? onDrawn;

  /// Shows the next picture.
  Future<void> next() async {
    if (!_hears) {
      _hears = true;
      tester.binding.addPersistentFrameCallback((_) {
        onDrawn?.call();
        final change = _change;
        _change = null;
        change?.call();
      });
    }
    final input = tester.testTextInput;
    if (!held) {
      final wants = input.hasAnyClients && input.isVisible;
      if (!wants) putAway = false;
      final to = wants && !putAway ? 1.0 : 0.0;
      if (_up != to) {
        _up = to > _up
            ? math.min(1, _up + 1 / _way)
            : math.max(0, _up - 1 / _way);
        _place();
      }
    }
    await tester.pump(picture);
  }

  VoidCallback? _change;

  /// What [read] finds as the next picture is drawn: some parts can only be
  /// painted, and so read, in one.
  Future<T> drawn<T>(T Function() read) async {
    late T found;
    _change = () => found = read();
    tester.binding.scheduleFrame();
    await next();
    return found;
  }

  /// Does [change] as the next picture begins, so that what the page loses by
  /// it is gone for good at its end, and shows that picture.
  Future<void> without(VoidCallback change) async {
    tester.binding.scheduleFrameCallback((_) => change());
    await next();
  }

  void _place() {
    final view = tester.view;
    final ratio = view.devicePixelRatio;
    view
      ..viewInsets = FakeViewPadding(bottom: covered * ratio)
      ..padding = FakeViewPadding(
        top: 36 * ratio,
        bottom: math.max(0, 24 - covered) * ratio,
      );
  }

  /// Puts the phone into the hand: its size, its safe areas, no keyboard.
  void set(Size size) {
    const ratio = 3.0;
    _up = 0;
    putAway = held = false;
    tester.view
      ..devicePixelRatio = ratio
      ..physicalSize = size * ratio
      ..viewPadding = const FakeViewPadding(
        top: 36 * ratio,
        bottom: 24 * ratio,
      );
    _place();
  }
}

/// One picture of a step.
class Moment {
  /// Constructs the moment.
  Moment(this.screen, {this.app = false, this.keyboard = false, this.image});

  /// What was drawn.
  final Screen screen;

  /// Whether the app had something new to show in it.
  final bool app;

  /// Whether the keyboard moved in it.
  final bool keyboard;

  /// The picture itself, where pictures are kept.
  final ui.Image? image;
}

/// The forms a fault takes.
enum Fault {
  /// The page at rest is another one than the same page opened anew.
  leftover,

  /// Something passes its place and comes back, or turns round on its way.
  turn,

  /// What had come to rest moves once more by itself.
  again,

  /// Something stands elsewhere from one picture to the next.
  jump,

  /// Something is gone for a few pictures.
  blink,

  /// Something is there twice.
  twice,
}

/// One thing that is wrong.
class Found {
  /// Constructs the finding.
  Found(
    this.form, {
    required this.who,
    required this.what,
    required this.size,
    this.says = '',
    this.at = 0,
    this.places = const [],
    this.anew = const [],
  });

  /// Its form.
  final Fault form;

  /// What it is: the widgets it stands in, the nearest first.
  final String who;

  /// What it says.
  final String says;

  /// What it does, with its numbers.
  final String what;

  /// How far off it is, in logical pixels.
  final double size;

  /// The picture of the step it is seen in.
  final int at;

  /// Where it stands then, and where it stands on the page opened anew.
  final List<Rect> places;

  /// Where it stands on the page opened anew.
  final List<Rect> anew;

  /// Where it was from picture to picture round that moment.
  List<double?> way = const [];

  /// How many other things did the same.
  int others = 0;
}

/// Follows what is on a page through the pictures of a step.
class Watch {
  /// Watches [tester]'s app.
  Watch(this.tester, this.makers);

  /// Drives the app.
  final WidgetTester tester;

  /// Tells whose a widget is.
  final Makers makers;

  final Expando<String> _who = Expando();
  final Expando<String> _row = Expando();
  final Expando<bool> _apps = Expando();
  final Expando<bool> _alive = Expando();
  final Expando<bool> _persons = Expando();
  final Expando<bool> _turns = Expando();
  final Expando<bool> _glides = Expando();
  final Expando<RenderObject> _chat = Expando();

  /// Whether the app draws [object] itself, with no part of the package round
  /// it that is not round the whole page: whether it is there is up to the app.
  bool isApps(RenderObject object) {
    whoIs(object);
    return _apps[object] ?? false;
  }

  /// What [object] is: the package's widgets round it, the nearest first.
  String whoIs(RenderObject object) {
    if (_who[object] case final known?) return known;
    final element = elementOf(object);
    if (element == null) return '${object.runtimeType}';
    final round = <String>[];
    var last = Maker.flutter;
    void add(Element at) {
      final name = Makers.nameOf(at.widget);
      last = makers.of(at);
      if (last != Maker.flutter && !round.contains(name)) round.add(name);
    }

    add(element);
    element.visitAncestorElements((at) {
      add(at);
      return round.length < 4 && makers.of(at) != Maker.app;
    });
    if (round.isEmpty) round.add('${object.runtimeType}');
    _apps[object] = round.length == 1 && last == Maker.app;
    element.visitAncestorElements((at) {
      if (at.widget.key case PageStorageKey<Object?>(:final value)) {
        _row[object] = '${value.hashCode}';
        return false;
      }
      return true;
    });
    return _who[object] = round.join(' < ');
  }

  /// Whether [object] is one of those that are never at rest.
  bool isAlive(RenderObject object) => _alive[object] ??= () {
    // The cursor of a field.
    if ('${object.runtimeType}' == '_RenderEditableCustomPaint') return true;
    // The pen of an answer, and not the words round it.
    final made = elementOf(object)?.widget;
    if (made != null && Makers.nameOf(made) == '_Arriving') return true;
    return _standsIn(object, alive);
  }();

  bool _isTurning(RenderObject object) => _turns[object] ?? false;

  /// Learns what is on [screen] while it is there to be asked.
  void learn(Screen screen) {
    for (final Drawn(:object) in screen.things.values) {
      whoIs(object);
      isAlive(object);
      _turns[object] ??= _standsIn(object, turning);
      _glides[object] ??= _standsIn(object, const {'CloudyGlideSliver': ''});
    }
  }

  /// Whether [object] shows what the person has done, and not the app.
  bool isPersons(RenderObject object) => _persons[object] ??= () {
    final element = elementOf(object);
    if (element == null) return false;
    var found = false;
    // What the app puts into such a part is the app's.
    bool look(Element at) {
      found = persons.containsKey(Makers.nameOf(at.widget));
      return !found && makers.of(at) != Maker.app && !makers.writtenInApp(at);
    }

    if (look(element)) element.visitAncestorElements(look);
    return found;
  }();

  static bool _standsIn(RenderObject object, Map<String, String> widgets) {
    final element = elementOf(object);
    if (element == null) return false;
    var found = false;
    bool look(Element at) =>
        !(found = found || widgets.containsKey(Makers.nameOf(at.widget)));
    if (look(element)) element.visitAncestorElements(look);
    return found;
  }

  /// The chat [object] stands in.
  RenderCloudyChat? chatOf(RenderObject object) {
    if (_chat[object] case final known?) {
      return known is RenderCloudyChat ? known : null;
    }
    RenderObject? at = object;
    while (at != null && at is! RenderCloudyChat) {
      at = at.parent;
    }
    _chat[object] = at ?? object;
    return at as RenderCloudyChat?;
  }

  /// What on [screen] can be followed.
  Iterable<Drawn> onScreen(Screen screen) => screen.things.values.where(
    (one) =>
        one.shows &&
        !_page.contains(one.colour?.toARGB32()) &&
        !isAlive(one.object),
  );

  // A ground in the page's own colour has no edge that could be seen.
  static final Set<int> _page = {
    cloudyMocha.bg.toARGB32(),
    cloudyLatte.bg.toARGB32(),
  };

  /// Whether something moved, came or went between two pictures.
  bool moved(Screen one, Screen next) {
    if (identical(one, next)) return false;
    var count = 0;
    for (final Drawn(:object, :rect, :strength) in onScreen(next)) {
      count++;
      final was = one.things[object];
      if (was == null || !was.shows) return true;
      if (_apart(was.rect, rect) > 0.05) return true;
      if ((was.strength - strength).abs() > 0.01) return true;
    }
    return count != onScreen(one).length;
  }

  static double _apart(Rect a, Rect b) => [
    a.left - b.left,
    a.top - b.top,
    a.right - b.right,
    a.bottom - b.bottom,
  ].map((by) => by.abs()).reduce(math.max);

  /// What moved in [moments] otherwise than it should; [scrolled] when a hand
  /// moved the page in the first of them.
  List<Found> movement(List<Moment> moments, {required bool scrolled}) {
    final tracks = _tracks(moments);
    final found = <Found>[
      ..._missing(tracks, moments),
      ..._twice(moments),
      for (final track in tracks) ...[
        ?_jump(track, moments, scrolled: scrolled),
        ?_turn(track, moments, scrolled: scrolled),
        ?_again(track, moments),
      ],
    ];
    return _grouped(found);
  }

  static List<Found> _grouped(List<Found> all) {
    final firsts = <(Fault, int, int), Found>{};
    all.sort((a, b) {
      // One with words tells more than a ground, and a large way more than a
      // small one.
      final words = (a.says.isEmpty ? 1 : 0) - (b.says.isEmpty ? 1 : 0);
      return words != 0 ? words : b.size.compareTo(a.size);
    });
    for (final one in all) {
      final key = (one.form, one.at ~/ 6, 0);
      final first = firsts[key];
      if (first == null) {
        firsts[key] = one;
      } else {
        first.others++;
      }
    }
    return [...firsts.values];
  }

  // Words that go in one place and come in another one far off, as those of a
  // card do that folds into the line over a typing box, are two things.
  static bool _isNear(Rect one, Rect other) =>
      (one.topLeft - other.topLeft).distance < 48;

  List<_Track> _tracks(List<Moment> moments) {
    final tracks = <_Track>[];
    final on = <RenderObject, _Track>{};
    Screen? before;
    for (final (i, Moment(:screen)) in moments.indexed) {
      if (identical(screen, before)) {
        for (final track in on.values) {
          track.stay(i);
        }
        continue;
      }
      final lay = before?.things ?? const {};
      before = screen;
      final fresh = <Drawn>[];
      final seen = <RenderObject>{};
      for (final thing in onScreen(screen)) {
        if (_isTurning(thing.object)) continue;
        seen.add(thing.object);
        final track = on[thing.object];
        track == null ? fresh.add(thing) : track.add(i, thing);
      }
      final gone = {
        for (final track in tracks)
          if (track.last < i && track.last > i - _shortly - 2) track,
      };
      for (final thing in fresh) {
        // The same words drawn by another part are the same thing.
        final heir = gone
            .where(
              (track) =>
                  identical(track.object, thing.object) ||
                  thing.says.isNotEmpty &&
                      // One that was hidden so far was there all the time.
                      !lay.containsKey(thing.object) &&
                      track.says == thing.says &&
                      _isNear(track.at.values.last, thing.rect),
            )
            .fold<_Track?>(null, (best, track) {
              if (best == null) return track;
              double far(_Track one) =>
                  (one.at.values.last.center - thing.rect.center).distance;
              return far(track) < far(best) ? track : best;
            });
        if (heir != null) {
          gone.remove(heir);
          on.remove(heir.object);
          on[thing.object] = heir
            ..object = thing.object
            ..add(i, thing);
        } else {
          final track = _Track(thing.object, thing.says)..add(i, thing);
          tracks.add(track);
          on[thing.object] = track;
        }
      }
    }
    return tracks;
  }

  // A few pictures in which something is gone that is there before and after.
  static const int _shortly = 12;

  Iterable<Found> _missing(List<_Track> tracks, List<Moment> moments) sync* {
    for (final track in tracks) {
      final pictures = [...track.at.keys];
      for (var i = 1; i < pictures.length; i++) {
        final (last, next) = (pictures[i - 1], pictures[i]);
        final gone = next - last - 1;
        if (gone < 1 || gone > _shortly) continue;
        if (_isPictured(moments, last, next)) continue;
        // One that goes past the edge of its list is not gone.
        if (track.cut.contains(last) || track.cut.contains(next)) continue;
        // Neither is one that something else lies over.
        final hidden = moments[last + 1].screen.things[track.object];
        if (hidden != null && hidden.strength > 0.05) continue;
        // Other words have come in its place, or a part that flies sets the same
        // ones anew.
        if (!track.keepsWords(last, next)) continue;
        final spot = track.at[last]!.inflate(24);
        final flies = moments[last + 1].screen.things.values.any(
          (one) => one.silent && one.shows && one.rect.overlaps(spot),
        );
        if (track.says.isNotEmpty && flies) continue;
        double strength(int i) => moments[i].screen.things.values
            .where(
              (one) =>
                  identical(one.object, track.object) ||
                  one.says.isNotEmpty && one.says == track.says,
            )
            .map((one) => one.strength)
            .fold(0, math.max);
        final (before, after) = (strength(last), strength(next));
        // One drawing fades out before another one comes in in its place.
        if (track.says.isEmpty && before < 0.4 && after < 0.4) continue;
        final at = track.at[last]!;
        yield Found(
          Fault.blink,
          who: whoIs(track.object),
          says: track.says,
          what:
              'gone for $gone pictures, at ${(before * 100).round()} % before '
              'and ${(after * 100).round()} % after',
          size: gone.toDouble(),
          at: last + 1,
          places: [at],
        );
      }
    }
  }

  static bool _isPictured(List<Moment> moments, int from, int to) => moments
      .getRange(from, math.min(to + 1, moments.length))
      .any((moment) => moment.screen.pictured);

  Iterable<Found> _twice(List<Moment> moments) sync* {
    // By their words, the part that shows them and the row it stands in: two
    // rows may say the same.
    Map<(String, String, String), List<Drawn>> words(Iterable<Drawn> things) {
      final all = <(String, String, String), List<Drawn>>{};
      for (final thing in things) {
        if (thing.says.trim().length < 3) continue;
        final who = whoIs(thing.object);
        // Without a row of its own it may well be one of several.
        final row = _row[thing.object];
        if (row == null || _isTurning(thing.object)) continue;
        (all[(thing.says, who, row)] ??= []).add(thing);
      }
      return all;
    }

    if (moments.length < 2) return;
    // One that lies past an edge is there too.
    final (first, last) = (
      words(moments.first.screen.things.values),
      words(moments.last.screen.things.values),
    );
    final told = <(String, String, String)>{};
    Screen? before;
    for (final (i, Moment(:screen)) in moments.indexed) {
      if (identical(screen, before)) continue;
      before = screen;
      final plain = onScreen(screen).where((thing) => thing.strength > 0.5);
      for (final thing in plain) {
        final twin = thing.twin;
        final key = (thing.says, whoIs(thing.object), 'twin');
        if (twin == null || _isTurning(thing.object)) continue;
        if (!told.add(key)) continue;
        final far = (twin.topLeft - thing.rect.topLeft).distance;
        // A figure that changes stands over the one before it for a moment.
        if (far < 12) continue;
        yield Found(
          Fault.twice,
          who: key.$2,
          says: key.$1,
          what: 'drawn twice, ${far.toStringAsFixed(1)} px apart',
          size: far,
          at: i,
          places: [thing.rect, twin],
        );
      }
      for (final MapEntry(:key, value: all) in words(plain).entries) {
        final most = math.max(first[key]?.length ?? 0, last[key]?.length ?? 0);
        // One is right. Words that stand on a page more than once stand on the
        // next one as well.
        if (most != 1 || all.length <= most || told.contains(key)) continue;
        final far = [
          for (final one in all)
            for (final other in all)
              (one.rect.topLeft - other.rect.topLeft).distance,
        ].reduce(math.max);
        if (far < 2) continue;
        told.add(key);
        yield Found(
          Fault.twice,
          who: key.$2,
          says: key.$1,
          what: 'there ${all.length} times, ${far.toStringAsFixed(1)} px apart',
          size: far,
          at: i,
          places: [for (final one in all) one.rect],
        );
      }
    }
  }

  Found? _jump(_Track track, List<Moment> moments, {required bool scrolled}) {
    for (final (edge, places) in track.edges()) {
      double by(int i) {
        final (a, b) = (places[i - 1], places[i]);
        return a == null || b == null ? 0 : b - a;
      }

      for (var i = scrolled ? 3 : 1; i < places.length; i++) {
        final here = by(i).abs();
        if (here < 6) continue;
        // Half of its way may lie where it cannot be seen.
        if (i > 1 && places[i - 2] == null) continue;
        if (i + 1 < moments.length &&
            (i + 1 >= places.length || places[i + 1] == null)) {
          continue;
        }
        // Something on its way goes nearly as far in the pictures beside it.
        final beside = math.max(
          i > 1 ? by(i - 1).abs() : 0,
          i + 1 < places.length ? by(i + 1).abs() : 0,
        );
        if (here < beside * 3 + 4 || _isPictured(moments, i - 1, i)) continue;
        if (moments[i].app && _isPut(track, moments, i, by(i))) continue;
        return Found(
          Fault.jump,
          who: whoIs(track.object),
          says: track.says,
          what:
              '$edge ${by(i).toStringAsFixed(1)} px in one picture'
              '${moments[i].app ? ', with something new from the app' : ''}',
          size: here,
          at: i,
          places: [?track.at[i]],
        )..way = _round(places, i);
      }
    }
    return null;
  }

  static List<double?> _round(List<double?> places, int i) =>
      places.sublist(math.max(0, i - 12), math.min(places.length, i + 20));

  // Whether the app itself has put it there in the picture [i]: a ground is as
  // large as what is on it, and what stands under another part goes as far as
  // that one is higher or lower than the one before it.
  bool _isPut(_Track track, List<Moment> moments, int i, double by) {
    final (a, b) = (track.at[i - 1]!, track.at[i]!);
    if ((a.size - b.size as Offset).distance > 1) return true;
    final (before, now) = (moments[i - 1].screen, moments[i].screen);
    // A row of a list that the app put before another one, or behind it.
    final row = _row[track.object];
    for (final thing in onScreen(now)) {
      final was = before.things[thing.object];
      if (was == null || row == null || _row[thing.object] == row) continue;
      if (_row[thing.object] == null || !was.shows) continue;
      final over = was.rect.top - a.top;
      if (over * (thing.rect.top - b.top) < 0) return true;
    }
    var most = 0.0;
    void look(Screen one, Screen other) {
      for (final thing in onScreen(one)) {
        if (thing.rect.bottom > a.bottom + 1) continue;
        final high = other.things[thing.object]?.rect.height ?? 0;
        most = math.max(most, (thing.rect.height - high).abs());
      }
    }

    look(before, now);
    look(now, before);
    return by.abs() <= most + 1;
  }

  // Whether anything but the parts themselves moves the page anew.
  static bool _stirred(List<Moment> moments, int from, int to) {
    for (var i = math.max(0, from); i <= to && i < moments.length; i++) {
      if (moments[i].app || moments[i].keyboard) return true;
    }
    return false;
  }

  Found? _turn(_Track track, List<Moment> moments, {required bool scrolled}) {
    for (final (edge, places) in track.edges()) {
      // Ways between the places it turned at. The hand's own is none.
      final ends = <(int, double)>[];
      for (final (i, place) in places.indexed) {
        if (place == null || scrolled && i < 2) continue;
        if (ends.isEmpty) {
          ends.add((i, place));
          continue;
        }
        final by = place - ends.last.$2;
        final way = ends.length < 2
            ? 0.0
            : ends.last.$2 - ends[ends.length - 2].$2;
        if (way == 0 ? by.abs() > 0.5 : by * way < 0 && by.abs() > 0.5) {
          ends.add((i, place));
        } else if (by * way > 0) {
          ends.last = (i, place);
        }
      }
      for (var i = 2; i < ends.length; i++) {
        final there = ends[i - 1].$2 - ends[i - 2].$2;
        final back = ends[i].$2 - ends[i - 1].$2;
        // The package's quickest spring passes its place by a tenth of its way,
        // of which only the end may be in sight.
        final free = math.max(8, there.abs() * 0.12);
        final passes = back.abs() < there.abs();
        if (passes ? back.abs() <= free : there.abs() < 4) continue;
        // Something new since it set out sends it elsewhere.
        var turns = ends[i - 1].$1 + 1;
        while ((places[turns]! - ends[i - 1].$2).abs() < 0.3) {
          turns++;
        }
        if (_stirred(moments, ends[i - 2].$1 + 3, turns + 1)) continue;
        if (_isLetGo(track, turns)) continue;
        if (_flies(moments, ends[i - 2].$1, turns)) continue;
        // Nor is the first way one of its own where the app put it elsewhere.
        var put = false;
        for (var k = ends[i - 2].$1 + 1; k <= ends[i - 1].$1; k++) {
          final by = places[k]! - places[k - 1]!;
          put =
              put ||
              moments[k].app && by.abs() > 6 && _isPut(track, moments, k, by);
        }
        if (put) continue;
        return Found(
          Fault.turn,
          who: whoIs(track.object),
          says: track.says,
          what:
              '$edge ${there.toStringAsFixed(1)} px and then '
              '${back.toStringAsFixed(1)} px back',
          size: math.min(there.abs(), back.abs()),
          at: ends[i - 1].$1,
          places: [?track.at[ends[i - 1].$1], ?track.at[ends[i].$1]],
        )..way = _round(places, ends[i - 1].$1);
      }
    }
    return null;
  }

  // Whether a page grows out of its row then, or goes back into it: what is on
  // it goes with the page's edge and with the page.
  static bool _flies(List<Moment> moments, int from, int to) {
    Color? shade(int i) => moments[i].screen.things.entries
        .where((one) => '${one.key.runtimeType}' == '_RenderOpening')
        .firstOrNull
        ?.value
        .colour;
    for (var i = from + 1; i <= to && i < moments.length; i++) {
      if (shade(i) != shade(i - 1)) return true;
    }
    return false;
  }

  // A list of rows that glide lets them stand for a third of a second after the
  // finger that touched it, so that the next touch meets the row it is for.
  bool _isLetGo(_Track track, int i) =>
      i >= 19 && i <= 24 && (_glides[track.object] ?? false);

  // 80 ms.
  static const int _pause = 5;

  Found? _again(_Track track, List<Moment> moments) {
    for (final (edge, places) in track.edges()) {
      final runs = <(int, int, double)>[];
      for (var i = 1; i < places.length; i++) {
        final (a, b) = (places[i - 1], places[i]);
        if (a == null || b == null || (b - a).abs() < 0.05) continue;
        if (runs.isNotEmpty && i - runs.last.$2 <= _pause) {
          final (from, _, way) = runs.last;
          runs.last = (from, i, way + (b - a).abs());
        } else {
          runs.add((i, i, (b - a).abs()));
        }
      }
      // A pixel is what a place is rounded by.
      runs.removeWhere((run) => run.$3 < 1.5);
      for (var i = 1; i < runs.length; i++) {
        final (from, to, way) = runs[i];
        if (_stirred(moments, from - 3, from)) continue;
        if (_isLetGo(track, from)) continue;
        return Found(
          Fault.again,
          who: whoIs(track.object),
          says: track.says,
          what:
              '$edge once more by ${way.toStringAsFixed(1)} px after '
              '${(from - runs[i - 1].$2) * 16} ms of rest',
          size: way,
          at: from,
          places: [?track.at[from - 1], ?track.at[to]],
        )..way = _round(places, from);
      }
    }
    return null;
  }
}

/// One thing through the pictures of a step.
class _Track {
  _Track(this.object, this.says);

  RenderObject object;
  final String says;

  /// Where it was in each picture that shows it.
  final Map<int, Rect> at = {};

  /// The pictures in which something cuts a part of it off.
  final Set<int> cut = {};

  // The runs of pictures in which it is one thing that can be made out, from
  // the first to the last of each.
  final List<(int, int)> _runs = [];

  // Its words changed on the way: it is as wide as they are.
  bool _rewritten = false;
  Drawn? _was;

  int get last => at.keys.last;

  // Its words, by the picture in which they changed.
  final Map<int, String> _said = {};

  /// Whether it says the same in both pictures.
  bool keepsWords(int one, int next) =>
      !_said.keys.any((i) => i > one && i <= next);

  // Weaker than this nobody sees where it stands while it moves.
  static const double _plain = 0.25;

  void add(int i, Drawn thing) {
    final was = _was;
    final goes = at.isNotEmpty && last == i - 1;
    at[i] = thing.rect;
    _was = thing;
    if (thing.seen.height < thing.rect.height - 0.5) cut.add(i);
    _rewritten = _rewritten || thing.says != says;
    if (_said.isEmpty || _said.values.last != thing.says) {
      _said[i] = thing.says;
    }
    if (thing.strength < _plain) return;
    final same =
        goes &&
        was != null &&
        was.strength >= _plain &&
        (says.isNotEmpty ||
            was.pieces == thing.pieces && was.isOne && thing.isOne);
    if (same) {
      _runs.last = (_runs.last.$1, i);
    } else {
      _runs.add((i, i));
    }
  }

  void stay(int i) {
    if (last != i - 1) return;
    if (cut.contains(last)) cut.add(i);
    at[i] = at[last]!;
    if (_runs.isNotEmpty && _runs.last.$2 == i - 1) {
      _runs.last = (_runs.last.$1, i);
    }
  }

  // How far words have gone sideways. Set in other lines they are wider or
  // narrower, and stand where one of their sides does.
  List<double?> _across(int from, int to) {
    final way = <double?>[for (var i = 0; i < from; i++) null, at[from]!.left];
    for (var i = from + 1; i <= to; i++) {
      final (was, now) = (at[i - 1]!, at[i]!);
      final by = [
        now.left - was.left,
        now.right - was.right,
        now.center.dx - was.center.dx,
      ].reduce((a, b) => a.abs() <= b.abs() ? a : b);
      way.add(way.last! + by);
    }
    return way;
  }

  static bool _stands(List<double?> places) {
    final known = places.nonNulls;
    return known.reduce(math.max) - known.reduce(math.min) < 1;
  }

  /// Each of its edges that has a way of its own, by name, picture by picture.
  Iterable<(String, List<double?>)> edges() sync* {
    for (final (from, to) in _runs) {
      List<double?> all(double Function(Rect rect) edge) => [
        for (var i = 0; i <= to; i++)
          if (i < from) null else edge(at[i]!),
      ];

      final (top, left) = (all((rect) => rect.top), all((rect) => rect.left));
      yield ('top', top);
      if (says.isNotEmpty) {
        if (!_rewritten) yield ('side', _across(from, to));
        continue;
      }
      yield ('left', left);
      // A ground grows from an edge that stands; one that grows and goes at
      // once may well do one after the other.
      if (_stands(top)) yield ('bottom', all((rect) => rect.bottom));
      if (_stands(left)) yield ('right', all((rect) => rect.right));
    }
  }
}
