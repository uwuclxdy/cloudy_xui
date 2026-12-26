// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// How Caret and his block eye part and meet: his pose from caret_pose.dart, and
// over it what happens to him as a whole and to the eye. Where each thing
// stands is a sum over the steps that have begun, so a move can be read at any
// time, backwards too.
//
// Lengths are those of a line 22 high that begins at 0, with him 20 high on it,
// and are scaled with the text. Times are milliseconds. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/caret_figure.dart';
import 'package:cloudy_xui/src/caret_pose.dart';
import 'package:cloudy_xui/src/caret_way.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/rendering.dart';

typedef _Move = double Function(double ms);

_Move _spring(double pace, [double damping = 1]) => (ms) {
  if (ms <= 0) return 0;
  final x = pace * ms / 1000;
  if (x > 36) return 1;
  if (damping == 1) return 1 - math.exp(-x) * (1 + x);
  final q = math.sqrt(1 - damping * damping);
  return 1 -
      math.exp(-damping * x) *
          (math.cos(q * x) + damping / q * math.sin(q * x));
};

_Move _ease(double long, Curve curve) =>
    (ms) => ms <= 0
    ? 0
    : ms >= long
    ? 1
    : curve.transform(ms / long);

/// Something that stands somewhere and goes elsewhere in steps.
class _Track {
  const _Track(this.first, [this.steps = const []]);

  final double first;
  final List<(double at, double to, _Move how)> steps;

  double at(double ms) {
    var value = first;
    var goal = first;
    for (final (at, to, how) in steps) {
      value += (to - goal) * how(ms - at);
      goal = to;
    }
    return value;
  }
}

/// One half of a way: he goes, or he comes back.
class CloudyCaretAct {
  const CloudyCaretAct._({
    required this.keys,
    required this.lasts,
    this.stands = const {},
    this._wide = const _Track(1),
    this._tall = const _Track(1),
    this._middle = const _Track(_cat / 2),
    this._low = const _Track(0),
    this._free = const _Track(1),
    this._left = const _Track(_home),
    this._width = const _Track(cursorWide),
    this._rim = const _Track(0),
    this._lit = (0, 0),
    this._wipes = (0, 0),
    this.rides = false,
  });

  /// He goes [way].
  factory CloudyCaretAct.goes(CloudyCaretWay way) => switch (way) {
    CloudyCaretWay.ducks => _ducks,
    CloudyCaretWay.backsOut => _backsOut,
    CloudyCaretWay.isWiped => _isWiped,
  };

  /// He comes back from where he went [way].
  factory CloudyCaretAct.comes(CloudyCaretWay way) => switch (way) {
    CloudyCaretWay.ducks => _peeks,
    CloudyCaretWay.backsOut => _runsIn,
    CloudyCaretWay.isWiped => _isTyped,
  };

  /// What his parts do.
  final CloudyCaretKeys keys;

  /// How he stands before anybody sees him: one who comes back.
  final Map<CloudyCaretPart, double> stands;

  /// How far from the start of the line the eye stands as it begins.
  double get beginsAt => _left.first;

  /// By then he is gone, or all of him is back.
  final double lasts;

  // How much wider and taller he is than usual, about his chin.
  final _Track _wide;
  final _Track _tall;

  // Where the middle of his head is, and how much lower than usual.
  final _Track _middle;
  final _Track _low;

  // 0: the eye in his face. 1: the cursor.
  final _Track _free;

  // Where the cursor stands, and how wide it is.
  final _Track _left;
  final _Track _width;

  // How wide the dark rim is that parts a lit eye from him behind it.
  final _Track _rim;

  // From when to when the eye is lit in his face too: the light comes and goes
  // in it while it stays open. Else it is dark where it lies on him and lit
  // where it does not.
  final (double, double) _lit;

  // How long the light takes to come, and to go.
  static const double _lights = 80;

  // From when to when nothing of him is seen past the cursor.
  final (double, double) _wipes;

  /// Whether he goes along behind the cursor while it writes.
  final bool rides;

  /// How high the line is that all of this is drawn for.
  static const double line = 22;

  /// The cursor on that line.
  static const double cursorWide = 9;

  /// Fraction of the block's width. A fine stroke keeps a core even when
  /// almost transparent.
  static double widthOf(double weight) => 0.14 + 0.86 * weight;

  /// See [cursorWide].
  static const double cursorHigh = 19;

  static const double _cat = 20;

  // Where the cursor stands with him round it.
  static const double _home = 9.2;

  // What he stands on: the cursor's foot.
  static const double _floor = 20.5;

  /// The eye is where the first letter comes by then, and writes.
  static const double writesAt = 375;

  /// One who rides along ducks then.
  static const double ducksAt = 560;

  /// Where his ears would lie over words he does so before the first letter.
  static const double ducksEarly = 215;

  /// And with no room over him at all he never gets up.
  static const double crouches = 0;

  /// The least room he gets up in.
  static const double headroom = 3;

  /// How long that takes.
  static const double duckTakes = 190;

  /// How far over the line his ears reach while he rides.
  static const double ears = 6;

  /// The farthest from the edge of the screen that he can back out over it.
  static const double reach = 32;

  double _tallAt(double ms, double? ducks) {
    final tall = _tall.at(ms);
    if (!rides || ducks == null) return tall;
    if (ducks == crouches) {
      return math.min(tall, 1.1) - 0.3 * _spring(30)(ms - ducksEarly);
    }
    // He makes himself tall once more, then he is gone.
    return tall +
        0.06 * _spring(40)(ms - ducks) -
        0.61 * _spring(30)(ms - ducks - 65);
  }

  Matrix4 _place(CloudyCaretPose pose, double ms, double ridden, double? duck) {
    final box = Matrix4.translationValues(0, (line - _cat) / 2, 0)
      ..multiply(cloudyCaretPlace(pose, _cat));
    return Matrix4.identity()
      ..translateByDouble(
        _middle.at(ms) + (rides ? ridden : 0),
        _floor + _low.at(ms),
        0,
        1,
      )
      ..scaleByDouble(_wide.at(ms), _tallAt(ms, duck), 1, 1)
      ..translateByDouble(-_cat / 2, -_floor, 0, 1)
      ..multiply(box);
  }

  /// Whether the eye is lit in his face too at [ms].
  bool isLitAt(double ms) => _litAt(ms) > 0;

  double _litAt(double ms) =>
      (math.min(ms - _lit.$1, _lit.$2 - ms) / _lights).clamp(0.0, 1.0);

  /// The corners of the eye at [ms], from its upper left one round, while the
  /// cursor stands [ridden] from the start of the line.
  List<Offset> eyeAt(
    double ms,
    CloudyCaretPose pose, {
    double ridden = 0,
    double? ducks,
  }) {
    final all = _place(pose, ms, ridden, ducks);
    final block = Rect.fromLTWH(
      _left.at(ms) + ridden,
      (line - cursorHigh) / 2,
      _width.at(ms),
      cursorHigh,
    );
    final free = _free.at(ms).clamp(0.0, 1.0);
    final goal = [
      block.topLeft,
      block.topRight,
      block.bottomRight,
      block.bottomLeft,
    ];
    return [
      for (final (i, at) in cloudyCaretEye(pose, open: isLitAt(ms)).indexed)
        Offset.lerp(MatrixUtils.transformPoint(all, at), goal[i], free)!,
    ];
  }

  /// Draws him and his eye at [ms] on a line that begins at 0. [ridden] is how
  /// far the cursor has written, [ducks] when one who rides along ducks. With
  /// [eye] false the eye is somebody else's to draw.
  void paint(
    Canvas canvas,
    Paint ink,
    CloudyCaretPose pose,
    double ms, {
    double ridden = 0,
    double? ducks,
    bool eye = true,
    double weight = 1,
  }) {
    final corners = eyeAt(ms, pose, ridden: ridden, ducks: ducks);
    final head = cloudyCaretHead(pose)
        .transform(_place(pose, ms, ridden, ducks).storage);
    if (!eye) return canvas.drawPath(head, ink);
    final lit = _litAt(ms);
    if (lit == 0 && weight == 1) {
      canvas.drawPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addPath(head, Offset.zero)
          ..addPolygon(corners, true),
        ink,
      );
      return;
    }
    // He is cut, not painted over, so the rim is there on every ground.
    canvas
      ..save()
      ..clipPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(const Rect.fromLTRB(-99, -99, 9999, 99))
          ..addPolygon(_widened(corners, _rim.at(ms) * lit), true),
      );
    if (ms >= _wipes.$1 && ms < _wipes.$2) {
      canvas.clipRect(Rect.fromLTRB(-99, -99, _left.at(ms) + ridden, 99));
    }
    canvas
      ..drawPath(head, ink)
      ..restore();
    // The whole block still hides him. Only the part catching the light
    // narrows, or a piece of his face rides along with a fine stroke.
    final width = widthOf(weight);
    corners[1] = Offset.lerp(corners[0], corners[1], width)!;
    corners[2] = Offset.lerp(corners[3], corners[2], width)!;
    canvas.drawPath(
      Path()..addPolygon(corners, true),
      stroke(ink.color, weight, lit == 0 ? 1 : lit),
    );
  }

  /// The same ink on either side of the handoff.
  static Paint stroke(Color ink, double weight, double share) => Paint()
    ..color = ink.withValues(alpha: ink.a * weight * share)
    ..maskFilter = weight < 1
        ? MaskFilter.blur(BlurStyle.normal, 1 - weight)
        : null;

  static List<Offset> _widened(List<Offset> eye, double by) {
    final right = eye[1] - eye[0];
    final down = eye[3] - eye[0];
    final x = right / math.max(0.01, right.distance) * by;
    final y = down / math.max(0.01, down.distance) * by;
    return [eye[0] - x - y, eye[1] + x - y, eye[2] + x + y, eye[3] - x + y];
  }
}

const Map<CloudyCaretPart, double> _pricked = {
  CloudyCaretPart.leftEar: -8,
  CloudyCaretPart.rightEar: -8,
};

// The words are coming: he sits up, and stands still for it.
const Map<CloudyCaretPart, double> _sees = {
  CloudyCaretPart.x: 50,
  CloudyCaretPart.y: 57,
  CloudyCaretPart.lookX: 0,
  CloudyCaretPart.lookY: 0,
  CloudyCaretPart.lid: 1,
  CloudyCaretPart.breath: 0,
  CloudyCaretPart.chevron: 1,
  CloudyCaretPart.cursorHeight: 1,
  ..._pricked,
};

// His eye lights up, and he hides behind it as behind a post.
final CloudyCaretAct _ducks = CloudyCaretAct._(
  keys: const [
    (0, {..._sees, CloudyCaretPart.tilt: 0}),
    (75, {CloudyCaretPart.lookX: -0.1}),
    (110, {CloudyCaretPart.lookX: 0.1}),
    // His ears hang back while he rides along.
    (390, {CloudyCaretPart.leftEar: 4, CloudyCaretPart.rightEar: -14}),
    (600, _pricked),
  ],
  lasts: CloudyCaretAct.ducksAt + CloudyCaretAct.duckTakes,
  middle: _Track(10, [
    (95, 13.7, _ease(115, Curves.easeInOut)),
    (230, 4.5, _ease(145, Curves.easeInOut)),
  ]),
  wide: _Track(1, [
    (95, 0.93, _ease(115, Curves.easeInOut)),
    (230, 0.56, _ease(150, Curves.easeInOut)),
  ]),
  tall: _Track(1, [(90, 1.34, _spring(30)), (235, 1.4, _spring(24))]),
  free: _Track(0, [(85, 1, _spring(34))]),
  left: _Track(CloudyCaretAct._home, [(230, 0, _ease(145, Curves.easeInOut))]),
  rim: _Track(1.4, [(285, 1.1, _ease(100, Curves.easeInOut))]),
  lit: (15, double.infinity),
  rides: true,
);

final CloudyCaretAct _peeks = CloudyCaretAct._(
  stands: const {CloudyCaretPart.leftEar: -8, CloudyCaretPart.rightEar: 30},
  keys: const [
    (110, {CloudyCaretPart.rightEar: -8, CloudyCaretPart.lookX: 0.1}),
    (330, {CloudyCaretPart.lookX: 0}),
    (520, null),
  ],
  lasts: 700,
  middle: _Track(13.7, [(315, 10, _spring(24, 0.9))]),
  wide: _Track(0.58, [(190, 1, _spring(28, 0.72))]),
  tall: _Track(0.85, [
    (40, 1.4, _spring(28)),
    (190, 1.32, _spring(24)),
    (330, 1, _spring(24)),
  ]),
  free: _Track(1, [(315, 0, _spring(30))]),
  rim: _Track(1.1, [
    (180, 1.4, _ease(60, Curves.easeOut)),
    (350, 1, _ease(80, Curves.easeInOut)),
  ]),
  lit: (double.negativeInfinity, 455),
);

// He holds on to the eye as he backs away, long as the line is high; then it
// lets go, and he springs back into his shape.
final CloudyCaretAct _backsOut = CloudyCaretAct._(
  keys: const [
    (0, {..._sees, CloudyCaretPart.tilt: 4, CloudyCaretPart.stretch: 0.53}),
    (165, {CloudyCaretPart.tilt: -9}),
    (
      335,
      {
        CloudyCaretPart.tilt: -14,
        CloudyCaretPart.stretch: -0.06,
        CloudyCaretPart.leftEar: 24,
        CloudyCaretPart.rightEar: 30,
      },
    ),
  ],
  lasts: 530,
  middle: _Track(10, [
    (20, 11, _spring(26)),
    (155, -42, _ease(365, Curves.easeInQuad)),
  ]),
  low: _Track(0, [(0, 1.4, _spring(26)), (335, 0, _spring(24))]),
  free: _Track(0, [(50, 1, _spring(28))]),
  left: _Track(11.2, [(170, 0, _ease(205, Curves.easeInOut))]),
  width: _Track(5, [
    (200, CloudyCaretAct.cursorWide, _ease(110, Curves.easeOut)),
  ]),
);

final CloudyCaretAct _runsIn = CloudyCaretAct._(
  stands: const {
    CloudyCaretPart.tilt: 13,
    CloudyCaretPart.leftEar: 22,
    CloudyCaretPart.rightEar: 16,
  },
  keys: const [
    (20, {CloudyCaretPart.stretch: 0.5}),
    (170, {CloudyCaretPart.tilt: -6, ..._pricked}),
    (300, null),
  ],
  lasts: 700,
  middle: _Track(-42, [(0, 10, _spring(20, 0.82))]),
  low: _Track(0, [(20, 1.4, _spring(28)), (300, 0, _spring(22))]),
  free: _Track(1, [(260, 0, _spring(26))]),
  left: _Track(CloudyCaretAct._home, [
    (140, 11.2, _ease(100, Curves.easeInOut)),
  ]),
  width: _Track(CloudyCaretAct.cursorWide, [
    (140, 5, _ease(100, Curves.easeInOut)),
  ]),
);

// The lit eye covers half of his face, and takes the other half along on its
// way to the start of the line.
final CloudyCaretAct _isWiped = CloudyCaretAct._(
  keys: const [
    (0, {..._sees, CloudyCaretPart.tilt: 0}),
    (
      230,
      {
        CloudyCaretPart.tilt: -7,
        CloudyCaretPart.chevron: 0.6,
        CloudyCaretPart.leftEar: 14,
      },
    ),
  ],
  lasts: CloudyCaretAct.writesAt,
  middle: _Track(10, [
    (120, 9.4, _spring(28)),
    (200, 8.8, _ease(150, Curves.easeIn)),
  ]),
  free: _Track(0, [(85, 1, _spring(34))]),
  left: _Track(CloudyCaretAct._home, [
    (175, 0, _ease(200, Curves.easeInOutSine)),
  ]),
  rim: const _Track(1.4),
  lit: (15, double.infinity),
  wipes: (190, double.infinity),
);

final CloudyCaretAct _isTyped = CloudyCaretAct._(
  keys: const [(0, _pricked), (480, null)],
  lasts: 700,
  left: _Track(0, [(60, CloudyCaretAct._home, _ease(230, Curves.easeInOut))]),
  free: _Track(1, [(275, 0, _spring(34))]),
  rim: _Track(1.4, [(310, 1, _ease(80, Curves.easeInOut))]),
  lit: (double.negativeInfinity, 415),
  wipes: (double.negativeInfinity, 280),
);
