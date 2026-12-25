// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// Where each toast stands. The newest stands over the block at the bottom, the
// others over it, and every place is read off how far each one is there: those
// that come and go together never meet and never hop. All of it is settled
// while painting, when the block under them has its place on the screen.
// Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/moving.dart' show cloudyPaintFaded;
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/toast_capsule.dart';
import 'package:cloudy_xui/src/toast_edge.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

double _ramp(double at, double from, double to) =>
    ((at - from) / (to - from)).clamp(0.0, 1.0);

double _soft(double at) => at * at * (3 - 2 * at);

/// How one toast moves.
class CloudyToastPlace {
  /// One that is still behind the block; [_onMove] runs with every step.
  CloudyToastPlace(TickerProvider vsync, this._onMove)
    : _there = CloudyGlide(vsync: vsync),
      _aside = CloudyGlide(vsync: vsync),
      _nod = CloudyGlide(vsync: vsync, spring: CloudyMotion.fingerUp) {
    for (final glide in [_there, _aside, _nod]) {
      glide.addListener(_onMove);
    }
  }

  final VoidCallback _onMove;

  // How far it is there: 0 behind the block, 1 in its place.
  final CloudyGlide _there;

  // How far it stands beside its place, in px.
  final CloudyGlide _aside;

  // How far it stands over its place for a nod, in px.
  final CloudyGlide _nod;

  /// How much of its words shows.
  final CloudyToastShow show = CloudyToastShow();

  // How far beside its place it is out of sight; the painter knows.
  double _off = double.infinity;

  bool _leaves = false;
  bool _thrown = false;

  // How far it was there when it began to go where it stands; null for one that
  // goes back behind the block.
  double? _fadesFrom;

  /// Whether it has been painted.
  bool seen = false;

  // Back behind the block in about 180 ms, softly at first. It heads past its
  // place there, or a last sliver would creep into the edge.
  static const SpringDescription _sinks = SpringDescription(
    mass: 1,
    stiffness: 250,
    damping: 31.6,
  );

  void _sink(BuildContext context) =>
      _there.go(context, -0.3, spring: _sinks, moves: false);

  /// Comes out from behind the block.
  void come(BuildContext context) => _there.go(context, 1, moves: false);

  /// Goes back behind it; with another one [under] it, which is in the way, it
  /// goes where it stands.
  void leave(BuildContext context, {required bool under}) {
    _leaves = true;
    // The finger's speed takes it off first, and its place closes then.
    if (_thrown) return;
    _sink(context);
    if (under) fade();
  }

  /// One that is leaving goes where it stands: another one comes under it.
  void fade() {
    if (_leaves && !_thrown) _fadesFrom ??= _there.value;
  }

  void _throw(BuildContext context, double to, double speed) {
    _thrown = true;
    void off() {
      if (_out < 0.85 || _fadesFrom != null) return;
      _fadesFrom = _there.value;
      _sink(context);
    }

    _aside
      ..addListener(off)
      ..go(context, to, speed: speed);
  }

  /// Starts up a little and falls back: the same words were said again.
  void nod(BuildContext context) => _nod.go(context, 0, speed: _nodSpeed);

  // It rises by 6 at the most, px a second.
  static const double _nodSpeed = 320;

  /// A finger takes it sideways by [by].
  void drag(double by) {
    _aside.hold(_aside.value + by);
    _farthest = math.max(_farthest, _aside.value.abs());
  }

  double _farthest = 0;

  // px a second: a flick.
  static const double _flick = 500;

  // A finger that has come back by this much changed its mind, however far out
  // it still is.
  static const double _back = 12;

  /// The finger lets go at [speed], px a second. True when it goes off the
  /// screen with it; else it comes back to its place.
  bool letGo(BuildContext context, double speed) {
    final at = _aside.value;
    final outward = speed * at.sign;
    final returns = outward < 0 || _farthest - at.abs() > _back;
    final far = at.abs() > math.min(120, _off * 0.4);
    _farthest = 0;
    if (outward < _flick && (returns || !far)) {
      _aside.go(context, 0, speed: speed);
      return false;
    }
    // Past its end, so that it does not creep the last of the way.
    if (!cloudyReduceMotion(context)) {
      _throw(context, at.sign * _off * 1.3, speed);
    }
    return true;
  }

  double get _out =>
      _off.isFinite ? (_aside.value.abs() / _off).clamp(0, 1) : 0;

  double get _left => switch (_fadesFrom) {
    null || 0 => 0,
    final from => (_there.value / from).clamp(0.0, 1.0),
  };

  /// Whether nothing of it is left.
  bool get gone => _leaves && _there.value <= 0;

  /// How strongly it shows; [still] where nothing travels. Beside its place it
  /// pales late: what is under it would be read through its words.
  double _strength({required bool still}) {
    final beside = 1 - math.pow(_ramp(_out, 0.1, 1), 1.5);
    return beside *
        (still
            ? _ramp(_there.value, 0, 0.6)
            : _fadesFrom == null
            ? 1
            : _ramp(_left, 0.4, 0.8));
  }

  /// How much of its words shows for that alone: they go before the ground
  /// does and come after it, or the words of the page would be seen through
  /// them.
  double _said({required bool still}) => still
      ? _ramp(_there.value, 0.4, 1)
      : _fadesFrom == null
      ? 1
      : _ramp(_left, 0.65, 1);

  /// The share of its place it takes: those over it stand on that. The place of
  /// one that goes where it stands closes once nothing of it is seen there.
  double get _room => switch (_fadesFrom) {
    null => _there.value.clamp(0.0, 1.0),
    final from => from * _soft(_thrown ? _left : _ramp(_left, 0, 0.4)),
  };

  /// How far under its place it is: 1 is all the way behind the block.
  double get _under =>
      _fadesFrom == null ? 1 - _there.value.clamp(0.0, 1.0) : 1 - _fadesFrom!;

  /// How much of that those under it hang lower for: none any more once it has
  /// gone where it stood.
  double get _holdsDown => _fadesFrom == null ? 1 : _soft(_left);

  double get _scale =>
      1 - 0.1 * (_fadesFrom == null ? _under : 1 - _fadesFrom! * _left);

  /// Frees its clocks.
  void dispose() {
    _there.dispose();
    _aside.dispose();
    _nod.dispose();
  }
}

/// Every toast in its place over the page.
class CloudyToastPlaces extends MultiChildRenderObjectWidget {
  /// Constructs the places.
  const CloudyToastPlaces({
    required this.places,
    required this.edges,
    required this.sight,
    required this.still,
    required this.safe,
    required this.keyboard,
    required this.onCrowded,
    required super.children,
    super.key,
  });

  /// Where each child stands, the oldest first.
  final List<CloudyToastPlace> places;

  /// What they stand over.
  final CloudyToastEdges edges;

  /// How strongly all of them show.
  final CloudyGlide sight;

  /// Whether nothing travels.
  final bool still;

  /// The safe area.
  final EdgeInsets safe;

  /// The height of the keyboard.
  final double keyboard;

  /// Runs after a frame in which they reached the top of the screen.
  final VoidCallback onCrowded;

  /// From the block at the bottom to the lowest toast.
  static const double gap = CloudySpace.action;

  /// From a toast to the side of the page.
  static const double side = CloudySpace.inset;

  @override
  RenderCloudyToastPlaces createRenderObject(BuildContext context) =>
      RenderCloudyToastPlaces()..take(this);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudyToastPlaces renderObject,
  ) => renderObject.take(this);
}

class _PlaceData extends ContainerBoxParentData<RenderBox> {
  double scale = 1;
  double strength = 0;

  /// How far it hangs under its place.
  double under = 0;

  /// Whether a part of it is behind the block.
  bool behind = false;
}

/// See [CloudyToastPlaces].
class RenderCloudyToastPlaces extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _PlaceData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _PlaceData> {
  late CloudyToastPlaces _toasts;
  CloudyGlide? _sight;

  /// Takes what [toasts] says.
  void take(CloudyToastPlaces toasts) {
    _toasts = toasts;
    if (_sight != toasts.sight) {
      if (attached) _sight?.removeListener(markNeedsPaint);
      _sight = toasts.sight;
      if (attached) _sight?.addListener(markNeedsPaint);
    }
    markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _sight?.addListener(markNeedsPaint);
    _toasts.edges.onMove = markNeedsPaint;
  }

  @override
  void detach() {
    _sight?.removeListener(markNeedsPaint);
    _toasts.edges.onMove = null;
    super.detach();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _PlaceData) child.parentData = _PlaceData();
  }

  // A toast on its way repaints no page, and a page no toast.
  @override
  bool get isRepaintBoundary => true;

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  double get _page =>
      math.min(CloudyLayout.column, size.width - _toasts.safe.horizontal);

  @override
  void performLayout() {
    final most = math.max<double>(0, _page - 2 * CloudyToastPlaces.side);
    var child = firstChild;
    while (child != null) {
      child.layout(BoxConstraints(maxWidth: most), parentUsesSize: true);
      child = childAfter(child);
    }
  }

  // ---- what they stand over ----

  // The block, and where its upper edge was in the last picture; null before
  // the first.
  Object? _of;
  double? _stood;
  double _stoodKeyboard = 0;

  // How far off their place all of them stand since another block came under
  // them, and how fast that goes.
  double _lag = 0;
  double _speed = 0;
  Duration _when = Duration.zero;

  // What covers them, and from which height down.
  CloudyToastEdge? _edge;
  double _covers = 0;

  double _line() {
    final CloudyToastPlaces(:edges, :keyboard, :safe) = _toasts;
    final over = size.height - keyboard;
    var edge = edges.under(this);
    if (edge != null && edge.block.top >= over) edge = null;
    _edge = edge;
    _covers = edge?.block.top ?? over;
    final stands = math.min(_covers, size.height - safe.bottom);

    final now = SchedulerBinding.instance.currentFrameTimeStamp;
    final stood = _stood;
    if (stood == null || _still) {
      _lag = _speed = 0;
    } else {
      if (_lag != 0 || _speed != 0) {
        final run = SpringSimulation(CloudyMotion.travel, _lag, 0, _speed);
        final since = math.min(1 / 30, (now - _when).inMicroseconds / 1e6);
        _lag = run.x(since);
        _speed = run.dx(since);
      }
      // What moves by itself, and a keyboard, carries them.
      final rides =
          identical(edge?.of, _of) &&
          ((edge?.moves ?? true) || keyboard != _stoodKeyboard);
      if (!rides) _lag += stood - stands;
      if (_lag.abs() < 0.1 && _speed.abs() < 5) _lag = _speed = 0;
    }
    if (_lag != 0 || _speed != 0) {
      SchedulerBinding.instance.scheduleFrameCallback((_) {
        if (attached) markNeedsPaint();
      });
    }
    _when = now;
    _of = edge?.of;
    _stood = stands;
    _stoodKeyboard = keyboard;
    return stands + _lag;
  }

  bool get _still => _toasts.still || _toasts.edges.still;

  /// Whether the block under them stands elsewhere than in the last picture:
  /// something moved the page it is on.
  bool get stale {
    final edge = _toasts.edges.under(this);
    final top = edge?.block.top ?? double.infinity;
    final last = _edge?.block.top ?? double.infinity;
    return top != last && math.min(top, last) < size.height - _toasts.keyboard;
  }

  // ---- where each stands ----

  void _put() {
    final still = _still;
    final CloudyToastPlaces(:places, :safe) = _toasts;
    final middle = safe.left + (size.width - safe.horizontal) / 2;
    var foot = _line() - CloudyToastPlaces.gap;
    var top = foot;
    // Where no block is, one comes from under the lower edge of the screen.
    final deeper = math.max<double>(0, _covers - _stood!);
    var child = firstChild;
    // Those that come together come as one stack: each hangs as much lower as
    // the ones over it do.
    var hangs = 0.0;
    for (final place in places) {
      final data = child!.parentData! as _PlaceData;
      final own = still
          ? 0.0
          : place._under * (child.size.height + CloudySpace.between + deeper);
      data.under = hangs + own;
      hangs += own * place._holdsDown;
      child = childAfter(child);
    }
    child = lastChild;
    for (final place in places.reversed) {
      final data = child!.parentData! as _PlaceData;
      final tall = child.size.height;
      final slot = tall + CloudySpace.between;
      place
        .._off = (_page + child.size.width) / 2
        ..seen = true;
      final under = data.under;
      final scale = still ? 1.0 : place._scale;
      final low = foot + under - place._nod.value;
      final at = Offset(
        middle - child.size.width / 2 + place._aside.value,
        low - tall,
      );
      final strength = place._strength(still: still);
      if (at != data.offset || strength != data.strength) {
        markNeedsSemanticsUpdate();
      }
      data
        ..offset = at
        ..scale = scale
        ..strength = strength
        // The block covers what comes from behind it or goes back there. One
        // that glides over from its place over another block lies on it.
        ..behind = low > _covers && under > 0;
      place.show
        ..words = place._said(still: still)
        ..clear = data.behind
            ? (_covers - low) / scale + tall * (1 / scale - 1) / 2
            : double.infinity;
      foot -= (still ? 1 : place._room) * slot + place._nod.value;
      if (!place._leaves) top -= slot;
      child = childBefore(child);
    }
    // A third of the page stays in sight over them, whatever they say.
    if (places.length > 1 && top < safe.top + (_stood! - safe.top) / 3) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (attached) _toasts.onCrowded();
      });
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    _put();
    final sight = _sight!.value.clamp(0.0, 1.0);
    if (sight == 0) return;
    var child = firstChild;
    while (child != null) {
      final one = child;
      void draw(PaintingContext context, Offset offset) =>
          _paintOne(context, offset, one, sight);
      if (!(one.parentData! as _PlaceData).behind) {
        draw(context, offset);
      } else if (_edge case final edge?) {
        context.pushClipPath(
          needsCompositing,
          offset,
          Offset.zero & size,
          edge.over(size),
          draw,
        );
      } else {
        final over = Rect.fromLTRB(0, 0, size.width, _covers);
        context.pushClipRect(needsCompositing, offset, over, draw);
      }
      child = childAfter(one);
    }
  }

  void _paintOne(
    PaintingContext context,
    Offset offset,
    RenderBox child,
    double sight,
  ) {
    final data = child.parentData! as _PlaceData;
    void draw(PaintingContext context, Offset offset) =>
        context.paintChild(child, offset);
    cloudyPaintFaded(
      context,
      offset + data.offset,
      child,
      sight * data.strength,
      data.scale == 1
          ? draw
          : (context, offset) => context.pushTransform(
              needsCompositing,
              offset,
              _scaled(child, data.scale),
              draw,
            ),
    );
  }

  static Matrix4 _scaled(RenderBox child, double scale) {
    final Size(:width, :height) = child.size;
    return Matrix4.translationValues(
      width / 2 * (1 - scale),
      height / 2 * (1 - scale),
      0,
    )..scaleByDouble(scale, scale, 1, 1);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final data = child.parentData! as _PlaceData;
    transform
      ..translateByDouble(data.offset.dx, data.offset.dy, 0, 1)
      ..multiply(_scaled(child, data.scale));
  }

  /// How strongly the toast [child] was painted last.
  @visibleForTesting
  double seen(RenderBox child) =>
      _sight!.value.clamp(0.0, 1.0) *
      (child.parentData! as _PlaceData).strength;

  // The page keeps every touch beside a toast, and the block those on it.
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (position.dy >= _covers || _sight!.goal == 0) return false;
    var child = lastChild;
    while (child != null) {
      final one = child;
      final data = one.parentData! as _PlaceData;
      final hit =
          data.strength > 0 &&
          result.addWithPaintTransform(
            transform: Matrix4.translationValues(
              data.offset.dx,
              data.offset.dy,
              0,
            )..multiply(_scaled(one, data.scale)),
            position: position,
            hitTest: (result, at) => one.hitTest(result, position: at),
          );
      if (hit) return true;
      child = childBefore(one);
    }
    return false;
  }
}
