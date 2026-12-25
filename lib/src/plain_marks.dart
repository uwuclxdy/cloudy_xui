// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The package's own marks: a small stone that changes its shape, its colour and
// its sign from one state into the next, in place, and the arrow of a pull that
// becomes such a stone while it runs.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:cloudy_xui/src/endless.dart';
import 'package:cloudy_xui/src/fade.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/mark_drawing.dart';
import 'package:cloudy_xui/src/oklab.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/state_mark.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';

/// The generic mark of a state. Every one at work turns by the same clock, so
/// two of them turn in step and one that travels into its page never skips.
/// Internal.
class CloudyPlainMark extends StatefulWidget {
  /// The mark of [state], as large as it is let.
  const CloudyPlainMark(this.state, {super.key, this.stale = false});

  /// How the thing stands.
  final CloudyMarkState state;

  /// Whether that is not from now.
  final bool stale;

  @override
  State<CloudyPlainMark> createState() => _CloudyPlainMarkState();
}

class _CloudyPlainMarkState extends State<CloudyPlainMark>
    with SingleTickerProviderStateMixin {
  // How far the look has gone from the one before to this state's.
  late final CloudyGlide _way = CloudyGlide(vsync: this, value: 1);
  final _Turning _turn = _Turning();
  // What was drawn last, and what it was as the state changed.
  _Stone? _shown;
  _Stone? _before;
  bool _still = false;
  late int _firstTurn = _turns.floor();

  // The shared clock, in quarter turns.
  static double get _turns =>
      CloudyEndlessClock.now * 1000 / CloudyMotion.turn.inMicroseconds;

  bool get _alive =>
      widget.state == CloudyMarkState.working && !widget.stale && !_still;

  _Stone _now(CloudyPalette p) {
    _turn.painted();
    final turns = _alive ? _turns - _firstTurn : 0.0;
    final goal = _Stone.of(widget.state, p, stale: widget.stale, turns: turns);
    final before = _before;
    return _shown = before == null || _way.value >= 1
        ? goal
        : _Stone.lerp(before, goal, _way.value, p, still: _still);
  }

  @override
  void didUpdateWidget(CloudyPlainMark oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state == widget.state && oldWidget.stale == widget.stale) {
      return;
    }
    _before = _shown?.unwound;
    _firstTurn = _turns.floor();
    _way
      ..hold(0)
      ..go(context, 1, moves: false);
  }

  @override
  void dispose() {
    _way.dispose();
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    _still = cloudyReduceMotion(context);
    _turn.runs = _alive && TickerMode.valuesOf(context).enabled;
    return CustomPaint(
      painter: _StonePainter(() => _now(p), (
        widget.state,
        widget.stale,
        _still,
        p,
      ), Listenable.merge([_way, _turn])),
    );
  }
}

/// The generic drawing of a pull: an arrow that comes round once as the finger
/// pulls and lights up when letting go would start it; the stone of something
/// at work while it runs, and then the one of how it went. Internal.
class CloudyPlainPull extends StatefulWidget {
  /// Draws [pull] in a square of [size].
  const CloudyPlainPull({required this.pull, required this.size, super.key});

  /// The pull.
  final ValueListenable<CloudyPull> pull;

  /// The edge of its place.
  final double size;

  @override
  State<CloudyPlainPull> createState() => _CloudyPlainPullState();
}

class _CloudyPlainPullState extends State<CloudyPlainPull>
    with SingleTickerProviderStateMixin {
  // How far the arrow has become the stone.
  late final CloudyGlide _there = CloudyGlide(
    vsync: this,
    value: _stone == null ? 0 : 1,
  );
  late CloudyPullPhase _phase;
  // What the stone says; null while the arrow stands there.
  CloudyMarkState? _stone;
  CloudyMarkState _last = CloudyMarkState.working;

  @override
  void initState() {
    super.initState();
    _read();
    widget.pull.addListener(_onPull);
  }

  @override
  void didUpdateWidget(CloudyPlainPull oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.pull, widget.pull)) return;
    oldWidget.pull.removeListener(_onPull);
    widget.pull.addListener(_onPull);
    _read();
  }

  @override
  void dispose() {
    widget.pull.removeListener(_onPull);
    _there.dispose();
    super.dispose();
  }

  void _onPull() {
    if (widget.pull.value.phase == _phase) return;
    setState(_read);
    final to = _stone == null ? 0.0 : 1.0;
    if (_there.goal != to) _there.go(context, to, moves: false);
  }

  static double _ramp(double at, double from, double to) =>
      ((at - from) / (to - from)).clamp(0.0, 1.0);

  // Nothing of it before the room holds all of it, or an edge would cut it.
  double _room() => _ramp(widget.pull.value.share, 0.35, 0.75);

  void _read() {
    _phase = widget.pull.value.phase;
    _stone = switch (_phase) {
      CloudyPullPhase.pulling || CloudyPullPhase.armed => null,
      CloudyPullPhase.running => CloudyMarkState.working,
      CloudyPullPhase.succeeded => CloudyMarkState.unread,
      CloudyPullPhase.failed => CloudyMarkState.stopped,
      CloudyPullPhase.closing => _last,
    };
    _last = _stone ?? CloudyMarkState.working;
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final arrow = CloudyGlideBuilder(
      to: _phase == CloudyPullPhase.pulling ? 0 : 1,
      moves: false,
      builder: (context, lit, _) => IconTheme(
        data: IconThemeData(
          size: widget.size * 2 / 3,
          color: cloudyOklabLerp(
            p.text4,
            p.accent,
            lit.clamp(0.0, 1.0),
            p.declared,
          ),
        ),
        child: const CloudyIcon(CloudyIcons.refresh),
      ),
    );
    final still = cloudyReduceMotion(context);
    // The arrow has all but gone before the stone is there: one becomes the
    // other, and the two never stand over each other whole.
    return CloudyFade(
      on: widget.pull,
      shows: _room,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CloudyFade(
            on: _there,
            shows: () => 1 - _ramp(_there.value, 0, 0.6),
            scale: still ? null : () => 1 - 0.4 * _ramp(_there.value, 0, 0.6),
            child: Flow(
              clipBehavior: Clip.none,
              delegate: _Pulled(widget.pull, still: still),
              children: [Center(child: arrow)],
            ),
          ),
          CloudyFade(
            on: _there,
            shows: () => _ramp(_there.value, 0.3, 0.75),
            scale: still ? null : () => 0.6 + 0.4 * _ramp(_there.value, 0.3, 1),
            child: FractionallySizedBox(
              widthFactor: 5 / 6,
              heightFactor: 5 / 6,
              child: TickerMode(
                enabled: _stone != null,
                child: CloudyPlainMark(_stone ?? _last),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Turns the arrow as far as a pull has gone, only by painting.
class _Pulled extends FlowDelegate {
  const _Pulled(this.pull, {required this.still}) : super(repaint: pull);

  final ValueListenable<CloudyPull> pull;
  final bool still;

  @override
  void paintChildren(FlowPaintingContext context) {
    final share = pull.value.share;
    final centre = context.size.center(Offset.zero);
    context.paintChild(
      0,
      transform: Matrix4.translationValues(centre.dx, centre.dy, 0)
        ..rotateZ(still ? 0 : math.min(share, 1.25) * 2 * math.pi)
        ..translateByDouble(-centre.dx, -centre.dy, 0, 1),
    );
  }

  @override
  bool shouldRepaint(_Pulled oldDelegate) =>
      !identical(oldDelegate.pull, pull) || oldDelegate.still != still;
}

/// The stone at work: it turns a quarter, round on the way, and rests a little.
/// Between two pictures of the turn its corners go farther than a person can
/// miss, so it takes every one that something slow gets; the rest takes none.
class _Turning extends CloudyEndlessPicture {
  static final double _long = CloudyMotion.turn.inMicroseconds / 1000;

  /// The share of a quarter's time in which it turns.
  static const double _turns = 0.72;

  static double _into(double at) => at / _long % 1;

  /// How far a quarter begun at a whole number has turned at [turns].
  static double wayOf(double turns) =>
      Curves.easeInOutCubic.transform(math.min(1, turns % 1 / _turns));

  @override
  bool get isQuick => false;

  @override
  double movesAgain(double now) {
    final into = _into(now);
    // The end of the turn is painted too before it rests.
    if (into < _turns || _into(shown) < _turns) return now;
    return now + (1 - into) * _long;
  }

  @override
  double wayTo(double at) =>
      _into(at) < _turns || _into(shown) < _turns ? double.infinity : 0;
}

enum _Sign { none, question, check, bang, dash }

/// How the mark looks: a stone, and a sign on it. In a place of 20.
@immutable
class _Stone {
  const _Stone({
    required this.edge,
    required this.corner,
    required this.fill,
    required this.ink,
    double? tail,
    this.sign = _Sign.none,
    this.turn = 0,
    this.hollow = 0,
    this.signShows = 1,
    this.last = _Sign.none,
    this.lastInk = const Color(0x00000000),
    this.lastShows = 0,
  }) : tail = tail ?? corner;

  factory _Stone.of(
    CloudyMarkState state,
    CloudyPalette p, {
    required bool stale,
    required double turns,
  }) {
    final grey = p.text4;
    switch (state) {
      case CloudyMarkState.waiting:
        return _Stone(
          edge: 18,
          corner: 7,
          tail: 2,
          fill: stale ? grey : p.warning,
          ink: stale ? p.bg : p.well,
          sign: _Sign.question,
        );
      case CloudyMarkState.working:
        final way = _Turning.wayOf(turns);
        final round = math.sin(way * math.pi);
        final edge = 14.5 - 1.5 * round;
        return _Stone(
          edge: edge,
          corner: lerpDouble(4.2, edge / 2, round)!,
          turn: way * math.pi / 2,
          fill: stale ? grey : p.accent,
          ink: p.bg,
        );
      case CloudyMarkState.done:
        return _Stone(
          edge: 6,
          corner: 3,
          fill: grey.withValues(alpha: 0),
          ink: grey,
          sign: _Sign.check,
        );
      case CloudyMarkState.unread:
        return _Stone(
          edge: 17,
          corner: 5.5,
          fill: stale ? grey : p.success,
          ink: stale ? p.bg : p.well,
          sign: _Sign.check,
        );
      case CloudyMarkState.stopped:
        return _Stone(
          edge: 15,
          corner: 3.5,
          turn: math.pi / 4,
          fill: stale ? grey : p.danger,
          ink: stale ? p.bg : p.onDanger,
          sign: _Sign.bang,
        );
      case CloudyMarkState.ended:
        return _Stone(edge: 9, corner: 4.5, hollow: 1, fill: grey, ink: grey);
      case CloudyMarkState.unknown:
        return _Stone(
          edge: 15,
          corner: 5,
          hollow: 1,
          fill: grey,
          ink: grey,
          sign: _Sign.dash,
        );
    }
  }

  /// The look [t] of the way from [a] to [b]. Under [still] its shape is
  /// already [b]'s and only the colours cross.
  factory _Stone.lerp(
    _Stone a,
    _Stone b,
    double t,
    CloudyPalette p, {
    required bool still,
  }) {
    final shape = still ? 1.0 : t;
    double at(double from, double to) => lerpDouble(from, to, shape)!;
    // A stone that comes or goes has no colour to come from.
    final from = a.fill.a == 0 ? b.fill.withValues(alpha: 0) : a.fill;
    final to = b.fill.a == 0 ? a.fill.withValues(alpha: 0) : b.fill;
    final same = a.sign == b.sign;
    return _Stone(
      edge: at(a.edge, b.edge),
      corner: at(a.corner, b.corner),
      tail: at(a.tail, b.tail),
      turn: at(a.turn, b.turn),
      hollow: at(a.hollow, b.hollow),
      fill: cloudyOklabLerp(from, to, t.clamp(0.0, 1.0), p.declared),
      ink: same
          ? cloudyOklabLerp(a.ink, b.ink, t.clamp(0.0, 1.0), p.declared)
          : b.ink,
      sign: b.sign,
      signShows: same
          ? lerpDouble(a.signShows, 1, t.clamp(0.0, 1.0))!
          : ((t - 0.4) / 0.6).clamp(0.0, 1.0),
      last: same ? _Sign.none : a.sign,
      lastInk: a.ink,
      lastShows: same ? 0 : a.signShows * (1 - t / 0.4).clamp(0.0, 1.0),
    );
  }

  final double edge;
  final double corner;

  /// The corner at the lower left, towards what the thing says.
  final double tail;
  final double turn;

  /// 0 for a filled stone, 1 for its line alone.
  final double hollow;
  final Color fill;
  final Color ink;
  final _Sign sign;
  final double signShows;
  final _Sign last;
  final Color lastInk;
  final double lastShows;

  /// The same look by its shortest turn: a square looks alike each quarter.
  _Stone get unwound {
    const quarter = math.pi / 2;
    var turn = this.turn % quarter;
    if (turn > quarter / 2) turn -= quarter;
    return _Stone(
      edge: edge,
      corner: corner,
      tail: tail,
      turn: turn,
      hollow: hollow,
      fill: fill,
      ink: ink,
      sign: sign,
      signShows: signShows,
      last: last,
      lastInk: lastInk,
      lastShows: lastShows,
    );
  }
}

class _StonePainter extends CustomPainter {
  _StonePainter(this.stone, this.what, Listenable repaint)
    : super(repaint: repaint);

  final _Stone Function() stone;

  /// What the look depends on beside the clocks.
  final Object what;

  static const double _place = 20;
  static const double _line = 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    final s = stone();
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..scale(size.width / _place);
    if (s.fill.a > 0 && s.edge > 0) {
      canvas
        ..save()
        ..rotate(s.turn);
      final corner = Radius.circular(math.min(s.corner, s.edge / 2));
      final outline = RRect.fromRectAndCorners(
        Rect.fromCenter(center: Offset.zero, width: s.edge, height: s.edge),
        topLeft: corner,
        topRight: corner,
        bottomRight: corner,
        bottomLeft: Radius.circular(math.min(s.tail, s.edge / 2)),
      );
      final paint = Paint()..color = s.fill;
      if (s.hollow <= 0) {
        canvas.drawRRect(outline, paint);
      } else {
        // The hole opens from the middle until the line alone is left.
        final wall = lerpDouble(s.edge / 2, _line, s.hollow.clamp(0.0, 1.0))!;
        canvas.drawDRRect(outline, outline.deflate(wall), paint);
      }
      canvas.restore();
    }
    // The signs are drawn on a grid of 18.
    canvas.translate(-9, -9);
    _sign(canvas, s.last, s.lastInk, s.lastShows);
    _sign(canvas, s.sign, s.ink, s.signShows);
  }

  void _sign(Canvas canvas, _Sign sign, Color ink, double shows) {
    if (sign == _Sign.none || shows <= 0) return;
    final color = ink.withValues(alpha: ink.a * shows);
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final dot = Paint()..color = color;
    switch (sign) {
      case _Sign.none:
        break;
      case _Sign.question:
        canvas
          ..drawPath(
            Path()
              ..moveTo(6.6, 6.9)
              ..arcToPoint(
                const Offset(9.6, 9.1),
                radius: const Radius.circular(2.45),
                largeArc: true,
              )
              ..quadraticBezierTo(9, 9.5, 9, 10.4),
            line,
          )
          ..drawCircle(const Offset(9, 13), 1.1, dot);
      case _Sign.bang:
        canvas
          ..drawLine(const Offset(9, 5.2), const Offset(9, 10), line)
          ..drawCircle(const Offset(9, 13), 1.1, dot);
      case _Sign.check:
        canvas.drawPath(
          Path()
            ..moveTo(5, 9.4)
            ..lineTo(7.8, 12.2)
            ..lineTo(13, 6),
          line..strokeWidth = 1.7,
        );
      case _Sign.dash:
        canvas.drawLine(const Offset(6.8, 9), const Offset(11.2, 9), line);
    }
  }

  @override
  bool shouldRepaint(_StonePainter oldDelegate) => oldDelegate.what != what;
}
