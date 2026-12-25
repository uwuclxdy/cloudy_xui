// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// How a button of the typing box becomes the next one in its place: a plus
// turns into a cross, and any other sign goes out through the button's top as
// the next one comes in from below, while the ground goes over into the next
// one's. At no moment is the button empty, and it can be turned round half way.
// Everything here only paints. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/control_paint.dart';
import 'package:cloudy_xui/src/foundations.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/oklab.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/tokens.dart' show CloudyChannels;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

double _smooth(double at) {
  final x = at.clamp(0.0, 1.0);
  return x * x * (3 - 2 * x);
}

/// The way from one sign to the next in one button, 0 to 1 of [turn].
@immutable
class CloudySignTurn {
  /// The way away from the sign [from].
  const CloudySignTurn(this.turn, this.from);

  /// How far it is.
  final CloudyGlide turn;

  /// The sign that leaves.
  final CloudyIcons from;
}

/// [now] in its place, and what [next] builds once [turn] has gone from 0 to 1.
class CloudyBecomes extends StatefulWidget {
  /// Constructs the place.
  const CloudyBecomes({
    required this.turn,
    required this.now,
    required this.next,
    super.key,
  });

  /// How far the next one has taken the place.
  final CloudyGlide turn;

  /// What stands there at 0, a widget of the app's; null for nothing.
  final Widget? now;

  /// Builds what stands there at 1, a button's size; null while there is none.
  /// Given a way it draws all of it, from the sign that stood there. Given none
  /// it stands still: the two only cross, as nobody knows what [now] draws, or
  /// nothing may move.
  final Widget Function(CloudySignTurn? way)? next;

  @override
  State<CloudyBecomes> createState() => _CloudyBecomesState();
}

class _CloudyBecomesState extends State<CloudyBecomes> {
  CloudyIcons? _from;

  static CloudyIcons? _signIn(Element element) {
    if (element.widget case CloudyIcon(:final icon)) return icon;
    CloudyIcons? found;
    element.visitChildren((child) => found ??= _signIn(child));
    return found;
  }

  @override
  void didUpdateWidget(CloudyBecomes oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.next == null && widget.next != null) {
      _from = _signIn(context as Element);
    }
  }

  @override
  Widget build(BuildContext context) {
    final way = switch (_from) {
      final from? when !cloudyReduceMotion(context) => CloudySignTurn(
        widget.turn,
        from,
      ),
      _ => null,
    };
    return _Place(
      turn: widget.turn,
      crosses: way == null,
      now: widget.now,
      next: widget.next?.call(way),
    );
  }
}

enum _Seat { now, next }

class _Place extends SlottedMultiChildRenderObjectWidget<_Seat, RenderBox> {
  const _Place({
    required this.turn,
    required this.crosses,
    required this.now,
    required this.next,
  });

  final CloudyGlide turn;
  final bool crosses;
  final Widget? now;
  final Widget? next;

  @override
  Iterable<_Seat> get slots => _Seat.values;

  @override
  Widget? childForSlot(_Seat slot) => switch (slot) {
    _Seat.now => now,
    _Seat.next => next,
  };

  @override
  _RenderPlace createRenderObject(BuildContext context) =>
      _RenderPlace(turn).._crosses = crosses;

  @override
  void updateRenderObject(BuildContext context, _RenderPlace renderObject) =>
      renderObject.crosses = crosses;
}

class _RenderPlace extends RenderBox
    with SlottedContainerRenderObjectMixin<_Seat, RenderBox> {
  _RenderPlace(this._turn);

  final CloudyGlide _turn;

  /// Whether the two only cross.
  bool get crosses => _crosses;
  bool _crosses = true;
  set crosses(bool value) {
    if (value == _crosses) return;
    _crosses = value;
    markNeedsPaint();
  }

  // Where nothing stood before, the room comes with what takes it.
  bool _opens = false;

  void _moved() => _opens ? markNeedsLayout() : markNeedsPaint();

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _turn.addListener(_moved);
  }

  @override
  void detach() {
    _turn.removeListener(_moved);
    super.detach();
  }

  RenderBox? get _now => childForSlot(_Seat.now);
  RenderBox? get _next => childForSlot(_Seat.next);

  double get _at => _turn.value.clamp(0.0, 1.0);

  Size _sized(Size? now, Size? next) {
    final had = now ?? Size.zero;
    if (next == null) return had;
    return Size(
      math.max(had.width, next.width * _at),
      math.max(had.height, next.height),
    );
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.constrain(
    _sized(
      _now?.getDryLayout(constraints.loosen()),
      _next?.getDryLayout(constraints.loosen()),
    ),
  );

  @override
  void performLayout() {
    final loose = constraints.loosen();
    final now = _now?..layout(loose, parentUsesSize: true);
    final next = _next?..layout(loose, parentUsesSize: true);
    _opens = next != null && (now?.size.width ?? 0) < next.size.width;
    size = constraints.constrain(_sized(now?.size, next?.size));
    for (final child in [?now, ?next]) {
      (child.parentData! as BoxParentData).offset =
          size.center(Offset.zero) - child.size.center(Offset.zero);
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    void faint(RenderBox? child, double share) {
      final alpha = (share * 255).round();
      if (child == null || alpha == 0) return;
      final at = offset + (child.parentData! as BoxParentData).offset;
      if (alpha == 255) return context.paintChild(child, at);
      context.pushOpacity(
        at,
        alpha,
        (context, offset) => context.paintChild(child, offset),
      );
    }

    final next = _next;
    if (next == null || _at == 0) return faint(_now, 1);
    if (_crosses) {
      // One thins out ahead of the other, and neither is alone to be gone.
      faint(_now, 1 - _smooth(_at * 1.4));
      return faint(next, _smooth(_at * 1.4 - 0.4));
    }
    faint(_now, 1 - _begun(_at));
    faint(next, 1);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final child in [?_next, ?_now]) {
      final hit = result.addWithPaintOffset(
        offset: (child.parentData! as BoxParentData).offset,
        position: position,
        hitTest: (result, at) => child.hitTest(result, position: at),
      );
      if (hit) return true;
    }
    return false;
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final at = (child.parentData! as BoxParentData).offset;
    transform.translateByDouble(at.dx, at.dy, 0, 1);
  }
}

// The first of the way: what was drawn there, under the finger that pressed it,
// goes over into the picture of itself.
double _begun(double at) => _smooth(at / 0.12);

/// The two signs of a [CloudySignTurn] and the ground they lie on, a button's
/// size.
class CloudyTurningSign extends StatelessWidget {
  /// Constructs the picture.
  const CloudyTurningSign({
    required this.way,
    required this.to,
    required this.inks,
    required this.grounds,
    required this.declared,
    super.key,
  });

  /// The way, and the sign that leaves.
  final CloudySignTurn way;

  /// The sign that comes.
  final CloudyIcons to;

  /// The ink of a sign at the one end and at the other.
  final (Color, Color) inks;

  /// The ground at the one end and at the other; null for none.
  final (Color, Color)? grounds;

  /// The palette's declared colours.
  final Map<int, CloudyChannels> declared;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size.square(CloudyControls.button),
    painter: _TurnPainter(this),
  );
}

class _TurnPainter extends CustomPainter {
  _TurnPainter(this.sign) : super(repaint: sign.way.turn);

  final CloudyTurningSign sign;

  // How far one sign goes as the next one comes: they never touch, and half way
  // both are nearly whole. Close to the edge a sign thins out, so that its last
  // pixels do not hang there while a spring comes to rest.
  static const double _apart = 32;

  @override
  void paint(Canvas canvas, Size size) {
    final CloudyTurningSign(:way, :to, :inks, :grounds, :declared) = sign;
    final at = way.turn.value.clamp(0.0, 1.0);
    if (at == 0) return;
    final gone = _smooth(at);
    final box = CloudyRadii.allNested.toRRect(Offset.zero & size);
    if (grounds case (final from, final next)) {
      final ground = cloudyOklabLerp(from, next, gone, declared);
      canvas.drawRRect(
        box,
        Paint()..color = ground.withValues(alpha: ground.a * _begun(at)),
      );
    }
    final ink = cloudyInkBetween(inks.$1, inks.$2, gone, declared);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = cloudyIconStrokeWidth(16)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    void draw(CloudyIcons icon, {double down = 0, double turned = 0}) {
      paint.color = ink.withValues(
        alpha: ink.a * (1 - _smooth((down.abs() - 16) / 9)),
      );
      canvas
        ..save()
        ..translate(size.width / 2, size.height / 2 + down)
        ..scale(CloudyControls.glyph / 16)
        ..rotate(turned)
        ..translate(-8, -8);
      for (final path in cloudyIconPaths(icon)) {
        canvas.drawPath(path, paint);
      }
      canvas.restore();
    }

    if (way.from == CloudyIcons.plus && to == CloudyIcons.x) {
      return draw(CloudyIcons.plus, turned: math.pi / 4 * way.turn.value);
    }
    if (gone == 1) return draw(to);
    canvas
      ..save()
      ..clipRRect(box);
    draw(way.from, down: -_apart * gone);
    draw(to, down: _apart * (1 - gone));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TurnPainter oldDelegate) =>
      oldDelegate.sign.way.turn != sign.way.turn ||
      oldDelegate.sign.way.from != sign.way.from ||
      oldDelegate.sign.to != sign.to ||
      oldDelegate.sign.inks != sign.inks ||
      oldDelegate.sign.grounds != sign.grounds;
}
