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

import 'package:cloudy_xui/src/foot_fold.dart' show CloudyFootFold;
import 'package:cloudy_xui/src/foundations.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/moving.dart' show cloudyPaintFaded;
import 'package:cloudy_xui/src/oklab.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/tokens.dart' show CloudyChannels;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Where the light of one row of tabs lies.
class CloudyTabLight extends ChangeNotifier {
  /// The light under the tab [open] of [count].
  CloudyTabLight(TickerProvider vsync, {required this.count, required int open})
    : _open = open,
      _from = open,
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
  // The tab it was picked from, which it is still leaving.
  int _from;
  List<double> _before = const [];

  /// The tab it lies under, or is on its way to.
  int get open => _open;

  /// Where it is, counted in tabs.
  double get at => _at.value;

  /// How fast it moves, in tabs a second.
  double get speed => _at.speed;

  /// How far the row of tabs is folded into the open one's drawing.
  double get folded => _fold?.value ?? 0;

  /// The fold it follows, for tabs that have one.
  CloudyFootFold? get fold => _fold;
  set fold(CloudyFootFold? to) {
    if (identical(to, _fold)) return;
    _fold?.removeListener(notifyListeners);
    _fold = to?..addListener(notifyListeners);
  }

  CloudyFootFold? _fold;

  /// The round piece it runs along the inside of, less the room between them,
  /// seen from the upper left corner of a row in it; null on a block.
  RRect Function(RenderBox row)? within;

  final Map<int, _RenderPlace> _places = {};

  /// The middle of the drawing it lies on, seen from the upper left corner of
  /// [row], which holds the tabs. On its way from one to another it is between
  /// theirs.
  Offset? drawingIn(RenderBox row) {
    Offset? of(int i) => _places[i]?.middleIn(row);
    final on = at.clamp(0.0, count - 1.0);
    return Offset.lerp(of(on.floor()), of(on.ceil()), on - on.floor());
  }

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

  /// How much of it the tab [i] is picked with, 0 to 1: only the tab it is
  /// going to or leaving, never one it passes on the way.
  double picked(int i) => i == _open || i == _from ? on(i) : 0;

  /// Sends it under the tab [to].
  void go(BuildContext context, int to, {double? speed}) {
    if (cloudyReduceMotion(context)) {
      _before = [for (var i = 0; i < count; i++) on(i)];
      _there.hold(0);
      _from = _open;
      _open = to;
      _at.hold(to.toDouble());
      _there.go(context, 1, moves: false);
      return;
    }
    _from = _open;
    _open = to;
    _at.go(context, to.toDouble(), speed: speed);
  }

  /// Puts it under a finger that is at [at].
  void follow(double at) {
    if (steps) _there.hold(1);
    _at.hold(at);
  }

  /// Puts it under the tab [to] at once.
  void put(int to) {
    _from = _open = to;
    follow(to.toDouble());
  }

  @override
  void dispose() {
    fold = null;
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
    this.isWord = false,
  });

  /// Whether [child] is the tab's word, which goes as the tabs fold.
  final bool isWord;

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

  // The words are gone by the third part of the tabs' way, and faint before the
  // end of the piece they lie on cuts one.
  double get _shows {
    if (!_ink.isWord) return 1;
    final left = math.max<double>(0, 1 - 3 * _ink.light.folded);
    return left * left;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final share = _ink.light.on(_ink.index);
    final held = _ink.held.value.clamp(0.0, 1.0);
    final shows = _shows;
    if (shows == 0) return;
    if (shows == 1 && (_ink.asLit ? share == 1 : share == 0 && held == 0)) {
      return super.paint(context, offset);
    }
    final rest = cloudyOklabLerp(_ink.rest, _ink.bright, held, _ink.declared);
    final now = cloudyOklabLerp(rest, _ink.lit, share, _ink.declared);
    context.canvas.saveLayer(
      (offset & size).inflate(_over),
      Paint()
        ..color = Color.fromRGBO(0, 0, 0, shows)
        ..colorFilter = ColorFilter.mode(now, BlendMode.srcIn),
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
    required this.beside,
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

  /// The way the line runs that goes on with the tab's word; null where the
  /// word stands under the place.
  final TextDirection? beside;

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
    final CloudyTabPlace(:index, light: CloudyTabLight(_places: places)) =
        _place;
    if (on) {
      places[index] = this;
    } else if (identical(places[index], this)) {
      places.remove(index);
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

  /// The middle of the drawing, seen from the upper left corner of [row].
  Offset middleIn(RenderBox row) => MatrixUtils.transformPoint(
    _drawing.getTransformTo(row),
    _drawing.size.center(Offset.zero),
  );

  // The number is gone before the words are, and the tabs' way has begun.
  static const double _early = 0.14;

  // Beside a word the two take rooms of their own; over one only a number wider
  // than its place does.
  void _moved() {
    if (_badge != null && _place.light.folded != _folded) markNeedsPaint();
    if (_shows == _shown) return;
    if (_badge != null &&
        (_place.beside != null || _badge!.size.width > CloudyControls.pill)) {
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
            (1 - _place.light.picked(_place.index) / _gone).clamp(0.0, 1.0);
  double _shown = 0;
  double _folded = 0;

  // A drawing beside a word starts where its room does and keeps the air of the
  // number's room on the word's side alone, or the two of them would stand
  // beside the middle of their tab by half of it.
  Size _sized(Size drawing, Size? badge) {
    final alone = _place.beside == null
        ? CloudyControls.pill
        : (CloudyControls.pill + drawing.width) / 2;
    final number = math.max(CloudyControls.pill, badge?.width ?? 0);
    return Size(lerpDouble(alone, number, _shows)!, _place.height);
  }

  // How far from the place's start the middle of both lies.
  double get _middle => _place.beside == null
      ? size.width / 2
      : lerpDouble(_drawing.size.width, size.width, _shows)! / 2;

  @override
  double computeMinIntrinsicWidth(double height) =>
      computeMaxIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      getDryLayout(const BoxConstraints()).width;

  @override
  double computeMinIntrinsicHeight(double width) => _place.height;

  @override
  double computeMaxIntrinsicHeight(double width) => _place.height;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.constrain(
    _sized(
      _drawing.getDryLayout(const BoxConstraints()),
      _badge?.getDryLayout(const BoxConstraints()),
    ),
  );

  @override
  void performLayout() {
    _drawing.layout(const BoxConstraints(), parentUsesSize: true);
    _badge?.layout(const BoxConstraints(), parentUsesSize: true);
    size = constraints.constrain(_sized(_drawing.size, _badge?.size));
    final middle = _place.beside == TextDirection.rtl
        ? size.width - _middle
        : _middle;
    for (final child in [_drawing, ?_badge]) {
      (child.parentData! as BoxParentData).offset = Offset(
        middle - child.size.width / 2,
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
    double share, {
    double strength = 1,
  }) {
    if (share <= 0 || strength <= 0) return;
    final at = offset + (child.parentData! as BoxParentData).offset;
    void draw(PaintingContext context, Offset offset) =>
        context.paintChild(child, offset);
    if (share >= 1 && strength == 1) return draw(context, at);
    final scale = _place.still
        ? 1.0
        : lerpDouble(_least, 1, math.min(1, share))!;
    final middle = child.size.center(Offset.zero);
    final shows = math.min(1, share) * strength;
    cloudyPaintFaded(context, at, child, shows, (context, offset) {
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

  static double _drawingShows(double shows) => 1 - shows / _half;
  static double _badgeShows(double shows) => (shows - 1 + _half) / _half;

  @override
  bool paintsChild(RenderBox child) =>
      (identical(child, _drawing)
          ? _drawingShows(_shows)
          : _badgeShows(_shows)) >
      0;

  @override
  void paint(PaintingContext context, Offset offset) {
    final shows = _shown = _shows;
    final folded = _folded = _place.light.folded;
    _paintSeat(context, offset, _drawing, _drawingShows(shows));
    if (_badge case final badge?) {
      _paintSeat(
        context,
        offset,
        badge,
        _badgeShows(shows),
        strength: 1 - folded / _early,
      );
    }
  }
}
