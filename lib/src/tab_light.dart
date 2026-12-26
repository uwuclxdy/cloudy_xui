// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The light under the open tab of a bar, and what it lights: a tab's drawing
// and its word take its colour together as it comes, and give it back as it
// goes; the number of what waits there gives way to it and comes back behind
// it. All of it follows the light's own place, so it is right on every frame of
// a slide, half way back and under a finger. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:cloudy_xui/src/foundations.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/moving.dart' show cloudyPaintFaded;
import 'package:cloudy_xui/src/oklab.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/tokens.dart' show CloudyChannels, CloudyPalette;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The fill under a finger of one of several that a light glides between: a
/// breath of a tone, or two of them would look lit until the light has come.
Color cloudyPressBesideLight(CloudyPalette p) => p.text.withValues(alpha: 0.03);

/// Where the light of one row of tabs lies.
class CloudyTabLight extends ChangeNotifier {
  /// The light under the tab [open] of [count].
  CloudyTabLight(TickerProvider vsync, {required this.count, required int open})
    : _open = open,
      _at = CloudyGlide(vsync: vsync, value: open.toDouble()),
      _there = CloudyGlide(vsync: vsync, value: 1) {
    _at.addListener(notifyListeners);
    _there.addListener(notifyListeners);
  }

  /// How many tabs there are.
  final int count;

  final CloudyGlide _at;
  // Where nothing travels it goes out under one tab and up under another.
  final CloudyGlide _there;
  int _open;
  List<double> _before = const [];

  /// The tab it lies under, or is on its way to.
  int get open => _open;

  /// Where it is, counted in tabs.
  double get at => _at.value;

  /// How fast it moves, in tabs a second.
  double get speed => _at.speed;

  /// Whether it changes places without a way between them.
  bool get steps => _there.value < 1 || _there.moving;

  /// How much of it lies on the tab [i], 0 to 1.
  double on(int i) => steps
      ? lerpDouble(
          i < _before.length ? _before[i] : 0,
          i == _open ? 1 : 0,
          _there.value.clamp(0.0, 1.0),
        )!
      : (1 - (at - i).abs()).clamp(0.0, 1.0);

  /// Sends it under the tab [to].
  void go(BuildContext context, int to, {double? speed}) {
    if (cloudyReduceMotion(context)) {
      _before = [for (var i = 0; i < count; i++) on(i)];
      _there.hold(0);
      _open = to;
      _at.hold(to.toDouble());
      _there.go(context, 1, moves: false);
      return;
    }
    _open = to;
    _at.go(context, to.toDouble(), speed: speed);
  }

  /// Puts it under a finger that is at [at].
  void follow(double at) {
    _there.hold(1);
    _at.hold(at);
  }

  /// Puts it under the tab [to] at once.
  void put(int to) {
    _open = to;
    follow(to.toDouble());
  }

  @override
  void dispose() {
    _at.dispose();
    _there.dispose();
    super.dispose();
  }
}

/// [child] in the colour the light gives the tab [index]: [lit] under it,
/// [rest] away from it, and between them on its way. It is built in the one
/// it rests in, [asLit] or not, and painted in the ones between.
class CloudyTabInk extends SingleChildRenderObjectWidget {
  /// Colours [child].
  const CloudyTabInk({
    required this.light,
    required this.index,
    required this.rest,
    required this.held,
    required this.bright,
    required this.lit,
    required this.asLit,
    required this.declared,
    required super.child,
    super.key,
  });

  /// The light.
  final CloudyTabLight light;

  /// Its tab.
  final int index;

  /// The colour away from the light.
  final Color rest;

  /// How far the ink has brightened under a finger or mouse.
  final ValueListenable<double> held;

  /// The colour under a finger away from the light.
  final Color bright;

  /// The colour under the light.
  final Color lit;

  /// Whether [child] is built in [lit].
  final bool asLit;

  /// See `CloudyPalette.declared`.
  final Map<int, CloudyChannels> declared;

  @override
  RenderProxyBox createRenderObject(BuildContext context) =>
      _RenderInk().._take(this);

  @override
  void updateRenderObject(BuildContext context, RenderProxyBox renderObject) =>
      (renderObject as _RenderInk)._take(this);
}

class _RenderInk extends RenderProxyBox {
  late CloudyTabInk _ink;

  void _hear({required bool on}) {
    for (final change in <Listenable>[_ink.light, _ink.held]) {
      if (on) {
        change.addListener(markNeedsPaint);
      } else {
        change.removeListener(markNeedsPaint);
      }
    }
  }

  void _take(CloudyTabInk ink) {
    if (attached) _hear(on: false);
    _ink = ink;
    if (attached) _hear(on: true);
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _hear(on: true);
  }

  @override
  void detach() {
    _hear(on: false);
    super.detach();
  }

  // A letter can stand out of its line's box by a little.
  static const double _over = 2;

  @override
  void paint(PaintingContext context, Offset offset) {
    final share = _ink.light.on(_ink.index);
    final held = _ink.held.value.clamp(0.0, 1.0);
    if (_ink.asLit ? share == 1 : share == 0 && held == 0) {
      return super.paint(context, offset);
    }
    final rest = cloudyOklabLerp(_ink.rest, _ink.bright, held, _ink.declared);
    final now = cloudyOklabLerp(rest, _ink.lit, share, _ink.declared);
    context.canvas.saveLayer(
      (offset & size).inflate(_over),
      Paint()..colorFilter = ColorFilter.mode(now, BlendMode.srcIn),
    );
    super.paint(context, offset);
    context.canvas.restore();
  }
}

/// What can have a [CloudyTabPlace].
enum CloudyTabSeat {
  /// The tab's drawing.
  drawing,

  /// The number.
  badge,
}

/// The place of a tab's drawing, which a number has while something waits there
/// and the light lies elsewhere. One shrinks away as the other grows in its
/// place, and both go by the light's way.
class CloudyTabPlace
    extends SlottedMultiChildRenderObjectWidget<CloudyTabSeat, RenderBox> {
  /// The place in the tab [index].
  const CloudyTabPlace({
    required this.light,
    required this.index,
    required this.waits,
    required this.height,
    required this.still,
    required this.drawing,
    required this.badge,
    super.key,
  });

  /// The light.
  final CloudyTabLight light;

  /// Its tab.
  final int index;

  /// How much of a number there is, 0 to 1.
  final ValueListenable<double> waits;

  /// How high it stands in its tab; a number may stand out of it.
  final double height;

  /// Whether nothing changes its size on the way.
  final bool still;

  /// The tab's drawing.
  final Widget drawing;

  /// The number; null for a tab that never had one.
  final Widget? badge;

  @override
  Iterable<CloudyTabSeat> get slots => CloudyTabSeat.values;

  @override
  Widget? childForSlot(CloudyTabSeat slot) => switch (slot) {
    CloudyTabSeat.drawing => drawing,
    CloudyTabSeat.badge => badge,
  };

  @override
  SlottedContainerRenderObjectMixin<CloudyTabSeat, RenderBox>
  createRenderObject(BuildContext context) => _RenderPlace().._take(this);

  @override
  void updateRenderObject(
    BuildContext context,
    SlottedContainerRenderObjectMixin<CloudyTabSeat, RenderBox> renderObject,
  ) => (renderObject as _RenderPlace)._take(this);
}

class _RenderPlace extends RenderBox
    with SlottedContainerRenderObjectMixin<CloudyTabSeat, RenderBox> {
  late CloudyTabPlace _place;

  void _take(CloudyTabPlace place) {
    if (attached) _hear(on: false);
    _place = place;
    if (attached) _hear(on: true);
    markNeedsLayout();
  }

  void _hear({required bool on}) {
    for (final way in [_place.light, _place.waits]) {
      on ? way.addListener(_moved) : way.removeListener(_moved);
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _hear(on: true);
  }

  @override
  void detach() {
    _hear(on: false);
    super.detach();
  }

  // Only a number wider than its place moves the word beside it.
  void _moved() {
    if (_shows == _shown) return;
    if ((_badge?.size.width ?? 0) > CloudyControls.pill) {
      markNeedsLayout();
    } else {
      markNeedsPaint();
    }
  }

  RenderBox get _drawing => childForSlot(CloudyTabSeat.drawing)!;
  RenderBox? get _badge => childForSlot(CloudyTabSeat.badge);

  // The number is gone before the light has half of its tab.
  static const double _gone = 0.55;

  double get _shows => _badge == null
      ? 0
      : _place.waits.value.clamp(0.0, 1.0) *
            (1 - _place.light.on(_place.index) / _gone).clamp(0.0, 1.0);
  double _shown = 0;

  Size _sized(Size? badge) => Size(
    CloudyControls.pill +
        math.max(0, (badge?.width ?? 0) - CloudyControls.pill) * _shows,
    _place.height,
  );

  @override
  double computeMinIntrinsicWidth(double height) => CloudyControls.pill;

  @override
  double computeMaxIntrinsicWidth(double height) => CloudyControls.pill;

  @override
  double computeMinIntrinsicHeight(double width) => _place.height;

  @override
  double computeMaxIntrinsicHeight(double width) => _place.height;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.constrain(
    _sized(_badge?.getDryLayout(const BoxConstraints())),
  );

  @override
  void performLayout() {
    _drawing.layout(const BoxConstraints(), parentUsesSize: true);
    _badge?.layout(const BoxConstraints(), parentUsesSize: true);
    size = constraints.constrain(_sized(_badge?.size));
    for (final child in [_drawing, ?_badge]) {
      (child.parentData! as BoxParentData).offset = Offset(
        (size.width - child.size.width) / 2,
        (size.height - child.size.height) / 2,
      );
    }
  }

  // Over how much of the way each of the two comes and goes: a little more than
  // half, so the place is never empty.
  static const double _half = 0.62;

  // How much smaller each of the two is as it comes and goes.
  static const double _least = 0.4;

  void _paintSeat(
    PaintingContext context,
    Offset offset,
    RenderBox child,
    double share,
  ) {
    if (share <= 0) return;
    final at = offset + (child.parentData! as BoxParentData).offset;
    void draw(PaintingContext context, Offset offset) =>
        context.paintChild(child, offset);
    if (share >= 1) return draw(context, at);
    final scale = _place.still ? 1.0 : lerpDouble(_least, 1, share)!;
    final middle = child.size.center(Offset.zero);
    cloudyPaintFaded(context, at, child, share, (context, offset) {
      context.pushTransform(
        needsCompositing,
        offset,
        Matrix4.translationValues(middle.dx, middle.dy, 0)
          ..scaleByDouble(scale, scale, 1, 1)
          ..translateByDouble(-middle.dx, -middle.dy, 0, 1),
        draw,
      );
    });
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final shows = _shown = _shows;
    _paintSeat(context, offset, _drawing, 1 - shows / _half);
    if (_badge case final badge?) {
      _paintSeat(context, offset, badge, (shows - 1 + _half) / _half);
    }
  }
}
