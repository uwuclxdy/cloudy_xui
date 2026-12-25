// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A height that follows its content with a movement. Inside a list the
// movement keeps to the list: what a finger holds stays under it, and a list
// at rest whose reader is past the moving part does not shift. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;
import 'dart:ui' as ui show Gradient;

import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/keeper.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// The length of one box, on the package's movement: its height, or in a line
/// its width. The box asks for one in its layout: [land] puts it there, [send]
/// lets it travel.
class CloudyGrowth {
  /// A length that ticks on [vsync]; [context] is that of the state holding it.
  CloudyGrowth({
    required this.context,
    required TickerProvider vsync,
    this.axis = Axis.vertical,
  }) : _glide = CloudyGlide(vsync: vsync) {
    _glide.addListener(_tick);
  }

  /// The way it grows. A width owes the list round it nothing.
  final Axis axis;

  /// Where the box lives: its reduced motion and its list are read here.
  final BuildContext context;

  final CloudyGlide _glide;

  // The glide counts in lines of text, so it rests within a thousandth of a
  // line instead of running on for a thousandth of a pixel.
  static final double _line =
      CloudyType.reading.fontSize! * CloudyType.reading.height!;

  /// The length now.
  double get extent => _glide.value * _line;

  /// The length it heads for.
  double get goal => _glide.goal * _line;

  /// Whether it travels now.
  bool get moving => _glide.moving;

  late final CloudyKeeper _keeper = CloudyKeeper(() => context);
  RenderBox? _box;

  // The length as it was last seen, and at the last layout: what a frame
  // changes is measured from that.
  double _last = 0;
  double _laid = 0;
  bool _setting = false;

  /// [box] takes this length until it [leave]s.
  void join(RenderBox box) {
    if (axis == Axis.vertical) _keeper.watch();
    _box = box;
  }

  /// [box] no longer does.
  void leave(RenderBox box) {
    if (!identical(_box, box)) return;
    _box = null;
    _keeper.rest();
  }

  /// Stands at [to] in this layout.
  void land(double to) {
    _setting = true;
    _glide.hold(to / _line);
    _setting = false;
    _last = extent;
  }

  /// Travels [to] from where it stands, at the speed it has.
  void send(double to) {
    if (!moving) _frame = null;
    _setting = true;
    _glide.go(context, to / _line);
    _setting = false;
    _last = extent;
  }

  /// What it is the length of has grown [by] so much by itself: it stands that
  /// much further and goes on as it was.
  void carry(double by) {
    final to = goal + by;
    if (!moving) return land(to);
    final speed = _glide.speed;
    _setting = true;
    _glide
      ..hold((extent + by) / _line)
      ..go(context, to / _line, speed: speed);
    _setting = false;
    _last = extent;
  }

  ScrollPosition? get _list => _keeper.find();

  /// Whether a finger drags the list around the box, or has flung it.
  bool get held => _list != null && _keeper.held;

  /// Whether the box stands in a vertical list.
  bool get inList => _list != null;

  Duration? _ticked;

  void _tick() {
    if (_setting) return;
    final box = _box;
    if (box == null) return;
    final now = SchedulerBinding.instance.currentFrameTimeStamp;
    if (now != _ticked) {
      _ticked = now;
      _laid = _last;
    }
    _last = extent;
    box.markNeedsLayout();
    if (axis == Axis.vertical) _keeper.grow(box, extent - _laid);
  }

  // How fast the list closes in on what has to show while the box grows, in
  // seconds: short enough that the padding round it hides the way left.
  static const double _closing = 0.04;
  static const Duration _step = Duration(milliseconds: 16);
  static const Duration _whole = Duration(milliseconds: 100);
  Duration? _frame;

  /// Brings [rect] of the box closer into the list's sight by one frame's
  /// share, or with [whole] all the way. A list something else scrolls is left
  /// alone.
  void reveal(Rect rect, {required bool whole}) {
    final box = _box;
    final list = box == null || !box.attached ? null : _list;
    if (box == null || list == null) return;
    if (list.isScrollingNotifier.value || !list.hasContentDimensions) return;
    final viewport = RenderAbstractViewport.maybeOf(box);
    if (viewport == null) return;
    final to = RevealedOffset.clampOffset(
      leadingEdgeOffset: viewport.getOffsetToReveal(box, 0, rect: rect),
      trailingEdgeOffset: viewport.getOffsetToReveal(box, 1, rect: rect),
      currentOffset: list.pixels,
    );
    if (to == null) return;
    final goal = clampDouble(
      to.offset,
      list.minScrollExtent,
      list.maxScrollExtent,
    );
    final way = goal - list.pixels;
    if (way.abs() < 0.1) return;
    if (whole) {
      list.animateTo(goal, duration: _whole, curve: Curves.easeOut);
      return;
    }
    final now = SchedulerBinding.instance.currentFrameTimeStamp;
    final before = _frame;
    _frame = now;
    final since = before == null ? _step : now - before;
    final seconds = math.min<double>(since.inMicroseconds / 1e6, 0.1);
    list.jumpTo(list.pixels + way * (1 - math.exp(-seconds / _closing)));
  }

  /// Frees its ticker.
  void dispose() {
    _keeper.rest();
    _glide.dispose();
  }
}

/// Takes away the [start] and the [end] of what is painted on [area], in
/// logical pixels, as the shader of a [BlendMode.dstIn] mask; null when there
/// is nothing to take.
ui.Gradient? cloudyEdgeRamp(
  Size area,
  double start,
  double end, {
  bool sideways = false,
}) {
  if (start < 0.5 && end < 0.5) return null;
  final length = sideways ? area.width : area.height;
  const clear = Color(0x00000000);
  const solid = Color(0xFF000000);
  return ui.Gradient.linear(
    Offset.zero,
    sideways ? Offset(length, 0) : Offset(0, length),
    [
      if (start < 0.5) solid else clear,
      solid,
      solid,
      if (end < 0.5) solid else clear,
    ],
    [0, start / length, 1 - end / length, 1],
  );
}
