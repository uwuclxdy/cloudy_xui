// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// Caret on the screen: one filled path, his eyes holes in it. An eye takes
// another sign only while it is shut, and his face goes round on a round head,
// so his outline is whole in every frame. A frame paints his own box and
// nothing else.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:cloudy_xui/src/caret_act.dart';
import 'package:cloudy_xui/src/caret_eye.dart';
import 'package:cloudy_xui/src/caret_pose.dart';
import 'package:cloudy_xui/src/caret_way.dart';
import 'package:cloudy_xui/src/endless.dart';
import 'package:cloudy_xui/src/mark_drawing.dart';
import 'package:cloudy_xui/src/mascot.dart' show CloudyMascotChoice;
import 'package:cloudy_xui/src/oklab.dart';
import 'package:cloudy_xui/src/opening.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Him in a box of [size], the text size already in it. Internal.
class CloudyCaretFigure extends StatelessWidget {
  /// Him in a [mood].
  const CloudyCaretFigure({
    required CloudyCaretMood this.mood,
    required this.size,
    super.key,
    this.stale = false,
    this.rests = false,
    this.turns,
    this.eye,
  }) : pull = null;

  /// Him over a list that is pulled.
  const CloudyCaretFigure.pulled({
    required ValueListenable<CloudyPull> this.pull,
    required this.size,
    super.key,
  }) : mood = null,
       stale = false,
       rests = false,
       turns = null,
       eye = null;

  /// How he feels; null leaves it to [pull].
  final CloudyCaretMood? mood;

  /// The edge of his box.
  final double size;

  /// Whether his mood is not from now: he goes grey and stands still.
  final bool stale;

  /// Whether he only stands in his mood.
  final bool rests;

  /// His face goes round once when it changes.
  final Object? turns;

  /// His eye, where it writes. He then looks the way the words run.
  final CloudyCaretEye? eye;

  /// The pull he hangs on.
  final ValueListenable<CloudyPull>? pull;

  // The mark of a row and the one it travels to in its page are one and the
  // same cat; anybody else is one of his own.
  static int? _whoOf(BuildContext context) {
    if (context.findAncestorWidgetOfExactType<CloudyHero>() == null) {
      return null;
    }
    final row = context
        .dependOnInheritedWidgetOfExactType<CloudyOpenerScope>()
        ?.opener;
    final id = row == null ? cloudyOpeningOf(context)?.from : row.id;
    return id == null ? null : id.hashCode % 1024;
  }

  @override
  Widget build(BuildContext context) => _CaretBox(
    figure: this,
    who: _whoOf(context),
    palette: CloudyTokens.of(context).palette,
    still: cloudyReduceMotion(context),
    runs: TickerMode.valuesOf(context).enabled,
    ways: eye == null
        ? const {}
        : CloudyMascotChoice.maybeOf(context)?.ways ??
              CloudyCaretWay.values.toSet(),
    turned: eye != null && Directionality.of(context) == TextDirection.rtl,
    screen: eye == null ? 0 : MediaQuery.sizeOf(context).width,
  );
}

class _CaretBox extends LeafRenderObjectWidget {
  const _CaretBox({
    required this.figure,
    required this.who,
    required this.palette,
    required this.still,
    required this.runs,
    required this.ways,
    required this.turned,
    required this.screen,
  });

  /// The ways he may go while his eye writes.
  final Set<CloudyCaretWay> ways;

  /// Whether he is turned round: words run to the left.
  final bool turned;

  /// How wide the screen is.
  final double screen;

  final CloudyCaretFigure figure;
  final int? who;
  final CloudyPalette palette;
  final bool still;
  final bool runs;

  @override
  CloudyRenderCaret createRenderObject(BuildContext context) =>
      CloudyRenderCaret._(this);

  @override
  void updateRenderObject(
    BuildContext context,
    CloudyRenderCaret renderObject,
  ) => renderObject._take(this);
}

/// Paints him. Internal: tests count its paints and read his pose.
class CloudyRenderCaret extends RenderBox implements CloudyEndless {
  CloudyRenderCaret._(this._box) {
    _story = _begin();
  }

  _CaretBox _box;
  late CloudyCaretStory _story;

  // Under reduced motion: the pictures of him that cross over, newest last.
  final List<({CloudyCaretPose pose, double at})> _pictures = [];
  CloudyPullPhase? _phase;
  bool _armed = false;
  double _seen = 0;

  static int _born = 0;
  final int _self = _born++ % 1024;

  static const double _fade = 180;

  /// How he stood in the last frame; null under reduced motion.
  CloudyCaretPose? get shown => _box.still ? null : _shown;
  CloudyCaretPose? _shown;

  CloudyCaretFigure get _figure => _box.figure;

  double get _now => CloudyEndlessClock.now;

  // Whether his pictures cross over.
  bool _crosses = false;

  @override
  bool get isQuick => switch (_eyeAt) {
    CloudyEyeAt.home => _box.still ? _crosses : _story.changesAt(_seen),
    CloudyEyeAt.away => false,
    _ => true,
  };

  @override
  double movesAgain(double now) => _box.still || _eyeAt == CloudyEyeAt.away
      ? double.infinity
      : _story.nextMove(now);

  // His colours are not counted: they change with his mood alone, and then he
  // is quick.
  @override
  double wayTo(double at) =>
      _farthest(_shown!, _story.at(at)) * _figure.size / 100 / cloudyUnseenWay;

  CloudyCaretStory _begin({bool still = false}) {
    final pull = _figure.pull;
    if (pull == null) {
      // In his page he goes on with what he was doing in his row.
      final row = _box.who == null || still
          ? null
          : CloudyEndlessClock.seen
                .whereType<CloudyRenderCaret>()
                .where(_isSame)
                .firstOrNull;
      if (row != null) return CloudyCaretStory.like(row._story);
      return CloudyCaretStory(
        _figure.mood!,
        stale: _figure.stale,
        rests: still || _figure.rests,
        who: _box.who ?? _self,
      );
    }
    final CloudyPull(:phase, :share) = pull.value;
    _phase = phase;
    _armed = phase == CloudyPullPhase.armed;
    final story = CloudyCaretStory.held(share);
    _work(story, phase, _now);
    return story;
  }

  bool _isSame(CloudyRenderCaret other) =>
      other._box.who == _box.who &&
      !other._box.still &&
      other._figure.mood == _figure.mood &&
      other._figure.stale == _figure.stale &&
      other._figure.rests == _figure.rests;

  // What the work of a pull makes him do.
  static void _work(CloudyCaretStory story, CloudyPullPhase phase, double at) =>
      switch (phase) {
        CloudyPullPhase.running => story.load(at),
        CloudyPullPhase.succeeded => story.feel(
          CloudyCaretMood.done,
          at,
          beams: true,
        ),
        CloudyPullPhase.failed => story.feel(CloudyCaretMood.stopped, at),
        _ => null,
      };

  void _take(_CaretBox box) {
    final old = _box;
    if (box.still != old.still) {
      // From how he stands into the picture of it, and back.
      final pose = _pose(_now);
      _pictures.clear();
      if (box.still) _pictures.add((pose: pose, at: double.negativeInfinity));
      _box = box;
      if (box.still) {
        _picture();
      } else {
        _story = _begin(still: true);
        if (_figure.mood case final mood?) {
          _story.feel(mood, _now, stale: _figure.stale, rests: _figure.rests);
        }
      }
    }
    _box = box;
    _story.who = box.who ?? _self;
    final was = old.figure;
    final next = box.figure;
    if (was.pull != next.pull) {
      if (attached) {
        was.pull?.removeListener(_onPull);
        next.pull?.addListener(_onPull);
      }
      _story = _begin();
    } else if (next.pull == null) {
      if (was.eye != next.eye) {
        if (attached) {
          _letGo(was.eye);
          _hold(next.eye);
        }
        _eyeAt = CloudyEyeAt.home;
      }
      // One who is away feels it once he is back.
      if (_eyeAt == CloudyEyeAt.home &&
          (was.mood != next.mood ||
              was.stale != next.stale ||
              was.rests != next.rests)) {
        _story.feel(next.mood!, _now, stale: next.stale, rests: next.rests);
        _picture();
      }
      if (was.turns != next.turns && !next.stale) _story.goRound(_now);
    }
    if (was.size != next.size) {
      markNeedsLayout();
    } else {
      markNeedsPaint();
    }
  }

  // A finger speaks between two frames, where there is no time to put a change
  // at: the next frame hears all of it.
  final List<CloudyPull> _said = [];

  void _onPull() {
    final pull = _figure.pull!.value;
    if (_said.lastOrNull?.phase == pull.phase) _said.removeLast();
    _said.add(pull);
    markNeedsPaint();
  }

  void _hear(CloudyPull pull, double now) {
    final phase = pull.phase;
    final before = _phase;
    _phase = phase;
    switch (phase) {
      case CloudyPullPhase.pulling || CloudyPullPhase.armed:
        _story.hold(pull.share, now);
        if (phase == CloudyPullPhase.armed && before != phase) {
          _story.perkUp(now);
        }
      // He keeps the face he has while his room closes.
      case CloudyPullPhase.closing:
        if (_story.isHeld) _story.hold(pull.share, now);
      case CloudyPullPhase.running ||
          CloudyPullPhase.succeeded ||
          CloudyPullPhase.failed:
        if (before != phase) _work(_story, phase, now);
    }
    if (phase != before) {
      _armed =
          phase == CloudyPullPhase.armed ||
          (_armed && phase == CloudyPullPhase.closing);
      _picture();
    }
  }

  // The still picture of what he is told now.
  CloudyCaretPose get _stillNow {
    final mood = _figure.mood;
    if (mood != null) return CloudyCaretPose.still(mood, stale: _figure.stale);
    return switch (_phase!) {
      CloudyPullPhase.running => CloudyCaretPose.still(CloudyCaretMood.working),
      CloudyPullPhase.succeeded => CloudyCaretPose.beaming(),
      CloudyPullPhase.failed => CloudyCaretPose.still(CloudyCaretMood.stopped),
      CloudyPullPhase.closing when _pictures.isNotEmpty => _pictures.last.pose,
      _ => CloudyCaretStory.held(_armed ? 1 : 0).at(0),
    };
  }

  void _picture() {
    if (!_box.still) return;
    final now = _now;
    while (_pictures.length > 1 && _pictures[1].at < now - _fade) {
      _pictures.removeAt(0);
    }
    _pictures.add((pose: _stillNow, at: now));
  }

  // Over a list he comes and goes with his room: in less than half of it he
  // would stand cut off at the list's edge.
  double get _there => clampDouble(2 * (_figure.pull?.value.share ?? 1), 0, 1);

  CloudyCaretPose _pose(double now) =>
      _box.still ? _pictures.lastOrNull?.pose ?? _stillNow : _story.at(now);

  @override
  bool get isRepaintBoundary => true;

  @override
  void performLayout() {
    size = constraints.constrain(Size.square(_figure.size));
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrain(Size.square(_figure.size));

  @override
  double computeMinIntrinsicWidth(double height) => _figure.size;
  @override
  double computeMaxIntrinsicWidth(double height) => _figure.size;
  @override
  double computeMinIntrinsicHeight(double width) => _figure.size;
  @override
  double computeMaxIntrinsicHeight(double width) => _figure.size;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _figure.pull?.addListener(_onPull);
    _hold(_figure.eye);
  }

  @override
  void detach() {
    _figure.pull?.removeListener(_onPull);
    _letGo(_figure.eye);
    CloudyEndlessClock.forget(this);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final now = _seen = _now;
    for (final pull in _said) {
      _hear(pull, now);
    }
    _said.clear();
    if (_figure.eye case final eye?) {
      eye.seenAt = now;
      if (_isOut(eye, now)) {
        context.canvas
          ..save()
          ..translate(offset.dx, offset.dy);
        _paintOut(context.canvas, eye, now);
        context.canvas.restore();
        if (_box.runs) CloudyEndlessClock.painted(this);
        return;
      }
    }
    _paintHome(context.canvas, offset, now);
    if (_box.runs) CloudyEndlessClock.painted(this);
  }

  void _paintHome(Canvas canvas, Offset offset, double now) {
    canvas
      ..save()
      ..translate(offset.dx + size.width / 2, offset.dy + size.height / 2)
      ..scale(_figure.size / 100 * (_box.turned ? -1 : 1), _figure.size / 100)
      ..translate(-50, -50);
    if (_box.still) {
      _crosses = _paintPictures(canvas, now);
    } else {
      _draw(canvas, _shown = _story.at(now));
    }
    canvas.restore();
  }

  // -- while his eye writes --------------------------------------------------

  // Where it was in his last picture.
  CloudyEyeAt _eyeAt = CloudyEyeAt.home;

  // The part of its way that picture was of, by the time it began.
  double? _part;

  // When he came to the place he is coming back from.
  double _cameAt = 0;

  // Where he stood on the screen when he set out; the same seen from where the
  // words begin, once they have a place; whether that is too far to go there;
  // and when he ducks.
  Offset _stood = Offset.zero;
  Offset? _off;
  bool _far = false;
  double _ducks = CloudyCaretAct.ducksAt;

  // On the way a step off his line is no more than this.
  static const double _near = 48;

  void _hold(CloudyCaretEye? eye) => eye?.onChanged = markNeedsPaint;

  void _letGo(CloudyCaretEye? eye) {
    if (eye?.onChanged == markNeedsPaint) eye?.onChanged = null;
  }

  double get _scale => _figure.size / 20;

  // Where a line that he stands on begins, at half its height.
  Offset get _home => Offset(_box.turned ? size.width : 0, size.height / 2);

  // Whether he can back out over the edge of the screen.
  bool get _nearEdge {
    final x = localToGlobal(_home).dx;
    return (_box.turned ? _box.screen - x : x) <= CloudyCaretAct.reach * _scale;
  }

  CloudyCaretWay _wayOf(CloudyCaretEye eye) => CloudyCaretWays.ofApp.of(
    eye.answer ?? this,
    _box.ways,
    nearEdge: _nearEdge,
  );

  // Whether his eye is not in his face. Back from there, he feels what he was
  // told meanwhile.
  bool _isOut(CloudyCaretEye eye, double now) {
    final was = _eyeAt;
    _eyeAt = eye.at(now);
    if (_eyeAt != CloudyEyeAt.home) return true;
    if (was == CloudyEyeAt.home) return false;
    eye.isHome();
    _part = null;
    if (eye.answer case final answer?) CloudyCaretWays.ofApp.isOver(answer);
    if (_box.still) {
      _pictures.clear();
    } else {
      _story.feel(
        _figure.mood!,
        now,
        stale: _figure.stale,
        rests: _figure.rests,
      );
    }
    return false;
  }

  // The mood he comes back in.
  CloudyCaretMood get _comesAs => switch (_figure.mood!) {
    // He is glad of it once he is here.
    CloudyCaretMood.done || CloudyCaretMood.unread => CloudyCaretMood.idle,
    final mood => mood,
  };

  void _paintOut(Canvas canvas, CloudyCaretEye eye, double now) {
    if (_eyeAt == CloudyEyeAt.away) return;
    final sets = _part != eye.since;
    _part = eye.since;
    if (eye.isStill || _box.still) {
      final share = eye.shareAt(now);
      final leaves = _eyeAt == CloudyEyeAt.leaves;
      canvas.saveLayer(
        null,
        Paint()..color = Color.fromRGBO(0, 0, 0, leaves ? 1 - share : share),
      );
      if (!leaves) _pictures.clear();
      // He may have ducked behind his eye before.
      if (sets && !leaves && !_box.still) {
        _story = CloudyCaretStory(_comesAs, who: _box.who ?? _self);
      }
      _paintHome(canvas, Offset.zero, now);
      return canvas.restore();
    }
    switch (_eyeAt) {
      case CloudyEyeAt.leaves:
        _paintLeaving(canvas, eye, now, sets: sets);
      case CloudyEyeAt.comes || CloudyEyeAt.turnsBack:
        _paintComing(canvas, eye, now, sets: sets);
      case CloudyEyeAt.home || CloudyEyeAt.away:
        break;
    }
  }

  // Where the line that he stands on begins [ms] after he has set out for the
  // words of [writer], and how large he is there. Until they have a place he
  // stays where he was; then he goes along with the line they begin on,
  // wherever the chat takes it.
  (Offset, double) _onTheWay(
    CloudyWriter writer,
    double ms, {
    required bool sets,
  }) {
    if (sets) {
      _stood = localToGlobal(_home);
      _off = null;
      _far = false;
    }
    final stood = globalToLocal(_stood);
    if (writer.begins case (:final box, :final rtl)) {
      final line = globalToLocal(
        writer.page.localToGlobal(rtl ? box.centerRight : box.centerLeft),
      );
      if (_off == null) {
        final Offset(:dx, :dy) = _off = stood - line;
        final near = _near * _scale;
        _far = rtl != _box.turned || dx.abs() > near || dy.abs() > near;
      }
      final gone = _far ? 0.0 : 1 - math.exp(-0.026 * ms) * (1 + 0.026 * ms);
      return (
        line + _off! * (1 - gone),
        lerpDouble(_scale, box.height / CloudyCaretAct.line, gone)!,
      );
    }
    return (stood, _scale);
  }

  void _paintLeaving(
    Canvas canvas,
    CloudyCaretEye eye,
    double now, {
    required bool sets,
  }) {
    final writer = eye.writer;
    if (writer == null || !writer.page.attached) return;
    if (sets) {
      _ducks = lerpDouble(
        CloudyCaretAct.ducksEarly,
        CloudyCaretAct.ducksAt,
        eye.weight * eye.weight,
      )!;
      eye.way = _wayOf(eye);
      _story.act(
        CloudyCaretAct.goes(eye.way!).keys,
        eye.since,
        mood: CloudyCaretMood.working,
      );
    }
    final act = CloudyCaretAct.goes(eye.way!);
    final ms = eye.stepAt(now);
    final (at, size) = _onTheWay(writer, ms, sets: sets);
    if (_far) eye.cut();
    // His ears touch no word: under a line of them he is gone before the first
    // letter is there, and else before the cursor goes to the next line. Where
    // the cursor goes on without him he is gone by then too.
    if (_far) {
      _ducks = CloudyCaretAct.ducksEarly;
    } else if (writer.begins case (:final box, rtl: _)) {
      final room = writer.roomOver * CloudyCaretAct.line / box.height;
      if (room < CloudyCaretAct.headroom) {
        _ducks = CloudyCaretAct.crouches;
      } else if (room < CloudyCaretAct.ears) {
        _ducks = CloudyCaretAct.ducksEarly;
      } else if (ms >= CloudyCaretAct.writesAt &&
          writer.goesOnIn < CloudyCaretAct.duckTakes) {
        _ducks = math.min(_ducks, ms);
      }
    }
    final draws = eye.draws(now);
    if (act.rides && !draws) return;
    final pose = _shown = _story.at(now);
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(_box.turned ? -size : size, size)
      ..translate(0, -CloudyCaretAct.line / 2);
    act.paint(
      canvas,
      Paint()..color = _ink(pose, _box.palette),
      pose,
      ms,
      ridden: (writer.ridden ?? 0) / size,
      ducks: _ducks,
      eye: draws,
      weight: lerpDouble(
        1,
        eye.weight,
        Curves.easeInOut.transform(
          clampDouble((ms - 190) / (CloudyCaretAct.writesAt - 190), 0, 1),
        ),
      )!,
    );
    canvas.restore();
  }

  void _paintComing(
    Canvas canvas,
    CloudyCaretEye eye,
    double now, {
    required bool sets,
  }) {
    if (sets && _eyeAt == CloudyEyeAt.comes) {
      _cameAt = eye.since;
      final known = eye.way ?? _wayOf(eye);
      eye.way = known == CloudyCaretWay.backsOut && !_nearEdge
          ? CloudyCaretWay.ducks
          : known;
      final act = CloudyCaretAct.comes(eye.way!);
      _story = CloudyCaretStory.standing(act.stands)
        ..who = _box.who ?? _self
        ..act(act.keys, _cameAt, mood: _comesAs);
    }
    final ms = eye.stepAt(now);
    final pose = _shown = _story.at(_cameAt + ms);
    final act = CloudyCaretAct.comes(eye.way!);
    var (at, size) = (_home, _scale);
    var back = 0.0;
    if (_eyeAt == CloudyEyeAt.turnsBack) {
      final writer = eye.writer;
      if (writer == null || !writer.page.attached) return;
      (at, size) = _onTheWay(writer, now - eye.since, sets: sets);
      // The eye comes to where the words begin with the end of his way.
      const last = 110.0;
      back = Curves.easeInOut.transform(
        clampDouble((now - eye.until + last) / last, 0, 1),
      );
      if (_far) back = 0;
    }
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(_box.turned ? -size : size, size)
      ..translate(-act.beginsAt * back, -CloudyCaretAct.line / 2);
    act.paint(
      canvas,
      Paint()..color = _ink(pose, _box.palette),
      pose,
      ms,
      weight: lerpDouble(
        eye.weight,
        1,
        Curves.easeInOut.transform(clampDouble(ms / 180, 0, 1)),
      )!,
    );
    canvas.restore();
  }

  // Each picture comes over the ones before it. They are added up in a layer,
  // so all of them together are always one of him and nothing shines through.
  bool _paintPictures(Canvas canvas, double now) {
    if (_pictures.isEmpty) {
      _pictures.add((pose: _stillNow, at: double.negativeInfinity));
    }
    if (now - _pictures.last.at >= _fade) {
      _draw(canvas, _pictures.last.pose);
      return false;
    }
    canvas.saveLayer(const Rect.fromLTRB(-25, -25, 125, 125), Paint());
    var left = 1.0;
    for (final (i, (:pose, :at)) in _pictures.indexed.toList().reversed) {
      final comes = clampDouble((now - at) / _fade, 0, 1);
      final shows = i == 0 ? left : left * comes;
      if (shows > 0) _draw(canvas, pose, shows: shows);
      left -= shows;
    }
    canvas.restore();
    return true;
  }

  void _draw(Canvas canvas, CloudyCaretPose pose, {double shows = 1}) {
    final ink = _ink(pose, _box.palette);
    final paint = Paint()
      ..color = ink.withValues(alpha: ink.a * shows * _there);
    if (shows < 1) paint.blendMode = BlendMode.plus;
    final breath = pose.sway * pose[CloudyCaretPart.breath];
    final tall = 1 + pose[CloudyCaretPart.stretch] + breath * 0.006;
    // He leans and stretches about his chin.
    canvas
      ..save()
      ..translate(
        pose[CloudyCaretPart.x],
        pose[CloudyCaretPart.y] + breath * 0.35 + _unit / 2,
      )
      ..rotate(pose[CloudyCaretPart.tilt] * math.pi / 180)
      ..scale(1 / math.sqrt(tall), tall)
      ..translate(0, -_unit / 2)
      ..scale(_unit)
      ..drawPath(_Shape.of(pose).whole, paint)
      ..restore();
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(EnumProperty('mood', _figure.mood))
      ..add(DoubleProperty('size', _figure.size));
  }
}

/// Where he lies in [pose] in a box of [size]. Internal.
Matrix4 cloudyCaretPlace(CloudyCaretPose pose, double size) {
  final breath = pose.sway * pose[CloudyCaretPart.breath];
  final tall = 1 + pose[CloudyCaretPart.stretch] + breath * 0.006;
  // He leans and stretches about his chin.
  return Matrix4.identity()
    ..scaleByDouble(size / 100, size / 100, 1, 1)
    ..translateByDouble(
      pose[CloudyCaretPart.x],
      pose[CloudyCaretPart.y] + breath * 0.35 + _unit / 2,
      0,
      1,
    )
    ..rotateZ(pose[CloudyCaretPart.tilt] * math.pi / 180)
    ..scaleByDouble(1 / math.sqrt(tall), tall, 1, 1)
    ..translateByDouble(0, -_unit / 2, 0, 1)
    ..scaleByDouble(_unit, _unit, 1, 1);
}

/// His head in [pose] with the prompt's sign in it, but without his block eye.
/// Internal.
Path cloudyCaretHead(CloudyCaretPose pose) => _Shape.of(pose)._withoutCursor;

/// The corners of his block eye in [pose], from its upper left one round, or
/// those it has wide [open]. Internal.
List<Offset> cloudyCaretEye(CloudyCaretPose pose, {bool open = false}) =>
    _Shape.of(pose)._eyeAlone(open: open);

/// Half of his head's width, in the box of 100.
const double _unit = 44.5;

// The farthest any point of him goes from [a] to [b], or a little more. Each
// part counts with the point of him it moves most.
double _farthest(CloudyCaretPose a, CloudyCaretPose b) {
  double way(CloudyCaretPart part) => (a[part] - b[part]).abs();
  double breath(CloudyCaretPose pose) =>
      pose.sway * pose[CloudyCaretPart.breath];
  const radian = math.pi / 180;
  // His ears' tips are farthest from his chin, 1.8 halves of his head.
  final head =
      way(CloudyCaretPart.x) +
      way(CloudyCaretPart.y) +
      way(CloudyCaretPart.tilt) * radian * 1.8 * _unit +
      way(CloudyCaretPart.stretch) * 1.8 * _unit +
      (breath(a) - breath(b)).abs() * (0.35 + 0.006 * 1.8 * _unit);
  // An ear is 24 long.
  final ears = math.max(
    (a.leftEar - b.leftEar).abs() * radian * 24 +
        way(CloudyCaretPart.leftLength) * 24,
    (a.rightEar - b.rightEar).abs() * radian * 24 +
        way(CloudyCaretPart.rightLength) * 24,
  );
  // An eye that takes another sign shuts and opens on the way.
  const sign = 0.8 * _unit;
  final left =
      way(CloudyCaretPart.chevron) * 0.36 * _unit +
      way(CloudyCaretPart.leftSmile) * sign;
  final right =
      way(CloudyCaretPart.cursorWidth) * 0.21 * _unit +
      (way(CloudyCaretPart.cursorHeight) + way(CloudyCaretPart.lid)) *
          0.76 *
          _unit +
      (way(CloudyCaretPart.rightSmile) + way(CloudyCaretPart.asks)) * sign;
  final round = (a.turn - b.turn).abs();
  final face =
      (way(CloudyCaretPart.lookX) + way(CloudyCaretPart.lookY)) * _unit +
      math.max(left, right) +
      way(CloudyCaretPart.sleep) * sign +
      math.min(round, 1 - round) * _Shape._round * _unit;
  return head + math.max(ears, face);
}

// Blue, amber while he waits, red when something broke off, and grey where
// nothing runs or is new.
Color _ink(CloudyCaretPose pose, CloudyPalette p) {
  double share(CloudyCaretPart part) => clampDouble(pose[part], 0, 1);
  Color toward(Color from, Color to, double t) =>
      cloudyOklabLerp(from, to, t, p.declared);
  final amber = share(CloudyCaretPart.amber);
  final red = share(CloudyCaretPart.red);
  final grey = share(CloudyCaretPart.grey);
  // Between two colours he grows pale, so blue never turns olive on its way.
  final pale = 1.7 * math.max(amber * (1 - amber), 0.6 * red * (1 - red));
  var tint = toward(toward(p.accent, p.warning, amber), p.danger, red);
  if (pale > 0) {
    final dark = p.bg.computeLuminance() < p.text.computeLuminance();
    tint = toward(tint, dark ? p.text : p.bg, pale);
  }
  return toward(tint, p.text4, grey);
}

/// An eye that is one bar: the cursor, a smile once it is bent into a `^`, or
/// shut.
class _Bar {
  const _Bar(
    this.x,
    this.y, {
    required this.half,
    required this.thick,
    this.bend = 0,
  });

  factory _Bar.lerp(_Bar a, _Bar b, double t) {
    if (t <= 0) return a;
    if (t >= 1) return b;
    double at(double from, double to) => lerpDouble(from, to, t)!;
    return _Bar(
      at(a.x, b.x),
      at(a.y, b.y),
      half: at(a.half, b.half),
      thick: at(a.thick, b.thick),
      bend: at(a.bend, b.bend),
    );
  }

  final double x;
  final double y;

  /// Half of its length.
  final double half;
  final double thick;

  /// How far its middle stands over its ends.
  final double bend;

  double get _long => math.sqrt(half * half + bend * bend);

  /// How far it reaches to either side.
  double get reach => half + thick / 2 * bend / _long;

  List<Offset> get outline {
    final long = _long;
    final top = -bend / 2;
    final across = thick / 2 * bend / long;
    final down = thick / 2 * half / long;
    final peak = thick / 2 * long / half;
    return [
      Offset(x - half - across, y - top - down),
      Offset(x, y + top - peak),
      Offset(x + half + across, y - top - down),
      Offset(x + half - across, y - top + down),
      Offset(x, y + top + peak),
      Offset(x - half + across, y - top + down),
    ];
  }
}

/// The paths of a pose, in halves of his head round the middle of his cheeks.
class _Shape {
  _Shape._(this._pose);

  factory _Shape.of(CloudyCaretPose pose) => _of[pose] ??= _Shape._(pose);

  // Those who stand alike share the shape too.
  static final Expando<_Shape> _of = Expando();

  final CloudyCaretPose _pose;

  /// His head, his eyes holes in it.
  late final Path whole = () {
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addPath(_headOf(_pose), Offset.zero);
    // The one that goes and the one that comes; at rest there is only one.
    final turn = _pose.turn;
    _addFace(path, turn * _round, clampDouble(turn / _turning, 0, 1));
    if (turn > 0) {
      _addFace(
        path,
        (turn - 1) * _round,
        clampDouble((1 - turn) / _turning, 0, 1),
      );
    }
    return path;
  }();

  late final Path _withoutCursor = Path()
    ..fillType = PathFillType.evenOdd
    ..addPath(_headOf(_pose), Offset.zero)
    ..addPolygon([
      for (final at in _sign(1 - _share(CloudyCaretPart.sleep)))
        at + _face(-_eye),
    ], true);

  List<Offset> _eyeAlone({required bool open}) {
    final outline = (open ? _openCursor : _cursor).outline;
    return [
      for (final corner in const [0, 2, 3, 5]) outline[corner] + _face(_eye),
    ];
  }

  Offset _face(double x) =>
      Offset(x + _at(CloudyCaretPart.lookX), _at(CloudyCaretPart.lookY));

  double _at(CloudyCaretPart part) => _pose[part];
  double _share(CloudyCaretPart part) => clampDouble(_pose[part], 0, 1);

  /// How far a face goes until the next one stands in its place.
  static const double _round = 2.2;

  // Where his head begins to turn away, and where it is out of sight: short of
  // his outline, so his cheeks stay whole.
  static const double _bends = 0.5;
  static const double _edge = 0.86;

  // How much of a round it takes until his face is all on his round head.
  static const double _turning = 0.06;

  // Where something at [x] of his face is seen on a head as round as that.
  static double _seen(double x, double round) {
    final out = x.abs() - _bends;
    if (round == 0 || out <= 0) return x;
    const room = _edge - _bends;
    final seen = _bends + room * math.sin(math.min(out / room, math.pi / 2));
    return lerpDouble(x, x.sign * seen, round)!;
  }

  static const double _eye = 0.42;
  static const double _line = 0.2;

  static const _Bar _smile = _Bar(
    0,
    -0.25,
    half: 0.28,
    bend: 0.38,
    thick: 0.21,
  );
  static const _Bar _shut = _Bar(0, -0.06, half: 0.24, thick: _line);

  // An eye takes another sign only while it is shut, so [turned] of the way
  // from one to the next is a blink. This is how far it is open then.
  static double _open(double turned) => (1 - 2 * turned).abs();

  void _addFace(Path path, double right, double round) {
    final awake = 1 - _share(CloudyCaretPart.sleep);
    final winks = _share(CloudyCaretPart.leftSmile);
    final leftOpen = _open(winks) * awake;
    final smile = _share(CloudyCaretPart.rightSmile);
    final asks = _share(CloudyCaretPart.asks);
    final rightOpen = _open(smile) * _open(asks) * awake;
    // First there is a dot, then the rest of the question mark grows out of it.
    const dot = 0.4;
    final bar = smile > 0.5
        ? _Bar.lerp(_shut, _smile, rightOpen)
        : asks > 0.5
        ? _Bar.lerp(_shut, _dot, rightOpen / dot)
        : _Bar.lerp(_shut, _cursor, rightOpen);

    // A smile is wide: he looks less far with it, or it would reach his cheek.
    final look = math.min(_at(CloudyCaretPart.lookX), _edge - _eye - bar.reach);
    void add(double eye, List<Offset> outline) => path.addPolygon([
      for (final at in outline)
        Offset(
          _seen(right + eye + look + at.dx, round),
          _at(CloudyCaretPart.lookY) + at.dy,
        ),
    ], true);

    add(
      -_eye,
      winks > 0.5
          ? _Bar.lerp(_shut, _smile, leftOpen).outline
          : _sign(leftOpen),
    );
    add(_eye, bar.outline);
    if (smile <= 0.5 && asks > 0.5 && rightOpen > dot) {
      add(_eye, _hook((rightOpen - dot) / (1 - dot)));
    }
  }

  _Bar get _cursor => _cursorAt(clampDouble(_at(CloudyCaretPart.lid), 0, 1.05));
  _Bar get _openCursor => _cursorAt(1);

  _Bar _cursorAt(double lid) {
    const high = 0.76;
    final full = high * _at(CloudyCaretPart.cursorHeight);
    final tall = lerpDouble(0.22, full, lid)!;
    final foot = 0.17 + (full - high) / 2;
    final wide =
        0.42 *
        _at(CloudyCaretPart.cursorWidth) *
        lerpDouble(1.16, 1, math.min(1, lid))!;
    return _Bar(0, foot - tall / 2, half: wide / 2, thick: tall);
  }

  /// The prompt's sign, a stroke with a point. Its two arms fold together as
  /// it shuts.
  List<Offset> _sign(double open) {
    double at(double shut, double full) => lerpDouble(shut, full, open)!;
    final y = at(_shut.y, -0.2);
    final wide = at(2 * _shut.half, 0.31);
    final thick = at(_line, 0.225) / 2;
    final high = math.max(
      1e-6,
      at(0, 0.36 * _at(CloudyCaretPart.chevron) - 0.07875),
    );
    final long = math.sqrt(wide * wide + high * high);
    final across = thick * high / long;
    final down = thick * wide / long;
    // Shut, the point would reach far out.
    final point = thick * long / high;
    final most = math.min(point, 0.25 * open);
    final blunt = (point - most) * high / wide;
    final outer = Offset(across - wide / 2, high + down);
    var inner = Offset(-across - wide / 2, high - down);
    var notch = wide / 2 - point;
    if (inner.dy < 0) {
      inner = Offset.lerp(outer, inner, outer.dy / (outer.dy - inner.dy))!;
      notch = inner.dx;
    }
    return [
      Offset(outer.dx, y - outer.dy),
      Offset(wide / 2 + most, y - blunt),
      Offset(wide / 2 + most, y + blunt),
      Offset(outer.dx, y + outer.dy),
      Offset(inner.dx, y + inner.dy),
      Offset(notch, y),
      Offset(inner.dx, y - inner.dy),
    ];
  }

  static const _Bar _dot = _Bar(-0.01, 0.07, half: 0.1, thick: 0.2);

  // The bow of a question mark, grown out of its dot to [share] of its size.
  static List<Offset> _hook(double share) {
    const middle = Offset(-0.01, -0.36);
    const radius = 0.165;
    const stem = 0.08;
    const thick = 0.18;
    const long = stem + 1.42 * math.pi * radius;
    const parts = 14;
    final from = Offset(_dot.x, _dot.y - 0.1);
    final outer = <Offset>[];
    final inner = <Offset>[];
    for (var i = 0; i <= parts; i++) {
      final way = long * i / parts;
      final Offset at;
      final Offset out;
      if (way < stem) {
        at = middle + Offset(0, radius + stem - way);
        out = const Offset(1, 0);
      } else {
        final angle = math.pi / 2 - (way - stem) / radius;
        out = Offset(math.cos(angle), math.sin(angle));
        at = middle + out * radius;
      }
      outer.add(from + (at + out * (thick / 2) - from) * share);
      inner.add(from + (at - out * (thick / 2) - from) * share);
    }
    return [...outer, ...inner.reversed];
  }
}

Path _headOf(CloudyCaretPose pose) {
  final left = _ear(pose.leftEar, pose[CloudyCaretPart.leftLength]);
  final right = _ear(pose.rightEar, pose[CloudyCaretPart.rightLength]);
  final path = Path()
    ..moveTo(-1, 0)
    ..cubicTo(-1, -0.12, -0.988, -0.238, _outer.dx, _outer.dy);
  for (var i = 0; i < 9; i += 3) {
    final (a, b, c) = (left[i], left[i + 1], left[i + 2]);
    path.cubicTo(a.dx, a.dy, b.dx, b.dy, c.dx, c.dy);
  }
  path
    ..cubicTo(-0.185, -0.754, -0.096, -0.760, 0, -0.760)
    ..cubicTo(0.096, -0.760, 0.185, -0.754, -_inner.dx, _inner.dy);
  final back = [_outer, ...right];
  for (var i = 8; i > 0; i -= 3) {
    final (a, b, c) = (back[i], back[i - 1], back[i - 2]);
    path.cubicTo(-a.dx, a.dy, -b.dx, b.dy, -c.dx, c.dy);
  }
  return path
    ..cubicTo(0.988, -0.238, 1, -0.12, 1, 0)
    ..cubicTo(1, 0.490, 0.615, 0.740, 0, 0.740)
    ..cubicTo(-0.615, 0.740, -1, 0.490, -1, 0)
    ..close();
}

const Offset _hinge = Offset(-0.60, -0.62);
const Offset _outer = Offset(-0.963, -0.350);
const Offset _inner = Offset(-0.269, -0.740);

// The nine points of his left ear from its outer foot to its inner one, hung
// [out] degrees and [long] times as long. Hanging, its outer edge is a fold.
List<Offset> _ear(double out, double long) {
  Offset turned(double x, double y, double share) {
    final angle = -out * share * math.pi / 180;
    final cos = math.cos(angle);
    final sin = math.sin(angle);
    final dx = x - _hinge.dx;
    final dy = (y - _hinge.dy) * (1 + (long - 1) * share);
    return _hinge + Offset(dx * cos - dy * sin, dx * sin + dy * cos);
  }

  final x = clampDouble(out / 34, 0, 1);
  final fold = x * x * x * (x * (6 * x - 15) + 10);
  final foot = turned(-0.862, -0.994, 1);
  Offset folded(Offset round, double share) {
    final straight = Offset.lerp(_outer, foot, share)! + Offset(0.02 * fold, 0);
    return Offset.lerp(round, straight, fold)!;
  }

  return [
    folded(turned(-0.925, -0.555, 0.45), 0.35),
    folded(turned(-0.888, -0.80, 0.92), 0.70),
    foot,
    turned(-0.849, -1.087, 1),
    turned(-0.761, -1.118, 1),
    turned(-0.693, -1.063, 1),
    turned(-0.558, -0.963, 0.97),
    turned(-0.404, -0.840, 0.45),
    _inner,
  ];
}
