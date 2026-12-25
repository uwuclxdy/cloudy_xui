// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// What stands in a CloudyListRow, laid out by one box: the mark, the name and
// the time on their line, the note and the facts under it, and the places of
// what is pressed by itself. When something in it changes, the rest glides to
// where it now belongs, and words that become others change only where they
// differ. The layout is the final one from the first frame; only the drawing
// catches up, so a change lays the row out once.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/foundations.dart';
import 'package:cloudy_xui/src/row_ask.dart' show RenderCloudyCutSeen;
import 'package:cloudy_xui/src/spring_run.dart';
import 'package:cloudy_xui/src/whole.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart' show Ticker, TickerProvider;
import 'package:flutter/widgets.dart';

/// A place in a row. Internal.
enum CloudyRowSlot {
  /// Before the name.
  mark,

  /// The name.
  title,

  /// At the end of the name's line.
  time,

  /// Under the name.
  note,

  /// The last line.
  facts,

  /// At the row's end, under the time.
  end,

  /// Under all of it.
  below,
}

/// Lays out and draws what stands in a row. Internal.
class CloudyRowContent
    extends SlottedMultiChildRenderObjectWidget<CloudyRowSlot, RenderBox> {
  /// The content made of [parts].
  const CloudyRowContent({
    required this.parts,
    required this.gone,
    required this.nameLine,
    required this.margin,
    required this.still,
    required this.direction,
    required this.vsync,
    required this.onSettled,
    super.key,
    this.whole = false,
  });

  /// What stands in it.
  final Map<CloudyRowSlot, Widget> parts;

  /// What of [parts] has left the row: it takes no room and fades where it
  /// stood.
  final Set<CloudyRowSlot> gone;

  /// The height of the name's line, which the mark is centred on.
  final double nameLine;

  /// The space over and under all of it. It is the content's, so that the lines
  /// glide too when it changes.
  final double margin;

  /// Whether nothing may travel.
  final bool still;

  /// Where a line starts.
  final TextDirection direction;

  /// Ticks its movement.
  final TickerProvider vsync;

  /// Runs once nothing is seen any more of what was there before.
  final VoidCallback onSettled;

  /// Whether what stands at the end answers the note, and so stands there only
  /// while no word of the note is cut beside it.
  final bool whole;

  @override
  Iterable<CloudyRowSlot> get slots => CloudyRowSlot.values;

  @override
  Widget? childForSlot(CloudyRowSlot slot) => parts[slot];

  @override
  RenderCloudyRowContent createRenderObject(BuildContext context) =>
      RenderCloudyRowContent(vsync)..take(this);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudyRowContent renderObject,
  ) => renderObject.take(this);
}

/// What one slot of the row does while the row changes.
class _Way {
  /// Where it belongs; null before it ever stood there.
  Offset? at;

  /// The width it may take.
  double room = 0;

  /// How far off its place it is drawn, up or down.
  final CloudyRun shift = CloudyRun(0);

  /// How much of it is there.
  final CloudyRun shows = CloudyRun(1);
  bool here = false;

  final LayerHandle<OpacityLayer> fade = LayerHandle<OpacityLayer>();
}

/// The box behind [CloudyRowContent]. Internal.
class RenderCloudyRowContent extends RenderBox
    with SlottedContainerRenderObjectMixin<CloudyRowSlot, RenderBox> {
  /// Moves on [vsync].
  RenderCloudyRowContent(TickerProvider vsync) {
    _ticker = vsync.createTicker(_tick);
  }

  late final Ticker _ticker;
  double _now = 0;
  bool _runs = false;

  final Map<CloudyRowSlot, _Way> _ways = {
    for (final slot in CloudyRowSlot.values) slot: _Way(),
  };

  Set<CloudyRowSlot> _gone = const {};
  double _nameLine = 0;
  double _margin = 0;
  bool _still = false;
  TextDirection _direction = TextDirection.ltr;
  late VoidCallback _onSettled;

  // The first look stands at once; only a change moves.
  bool _stood = false;

  /// Takes what the widget says.
  void take(CloudyRowContent content) {
    _onSettled = content.onSettled;
    _still = content.still;
    if (_whole != content.whole) {
      _whole = content.whole;
      markNeedsLayout();
    }
    if (_nameLine != content.nameLine ||
        _margin != content.margin ||
        _direction != content.direction ||
        _gone.length != content.gone.length ||
        !_gone.containsAll(content.gone)) {
      _nameLine = content.nameLine;
      _margin = content.margin;
      _direction = content.direction;
      _gone = content.gone;
      markNeedsLayout();
      markNeedsSemanticsUpdate();
    }
  }

  /// The space from the mark to the texts, between the name and what stands
  /// under it, and between the note and the facts.
  static const double _gap = 10;
  static const double _lead = 2;
  static const double _air = 4;

  @override
  void detach() {
    if (_runs) _stop();
    super.detach();
  }

  @override
  void dispose() {
    _ticker.dispose();
    for (final way in _ways.values) {
      way.fade.layer = null;
    }
    super.dispose();
  }

  // --- the clock

  void _tick(Duration elapsed) {
    _now = elapsed.inMicroseconds / 1e6;
    var runs = false;
    for (final way in _ways.values) {
      runs = way.shift.tick(_now) || runs;
      runs = way.shows.tick(_now) || runs;
    }
    markNeedsPaint();
    if (runs) return;
    _stop();
    _onSettled();
  }

  void _start() {
    if (_runs) return;
    _runs = true;
    _now = 0;
    _ticker.start();
    markNeedsCompositingBitsUpdate();
  }

  void _stop() {
    _ticker.stop();
    _runs = false;
    _now = 0;
    markNeedsCompositingBitsUpdate();
  }

  // What fades is a layer of its own, and whatever draws round it has to know.
  @override
  bool get alwaysNeedsCompositing => _runs;

  // --- layout

  bool _whole = false;

  /// Whether the end is held back, because the note is cut beside it.
  bool get held => _held;
  bool _held = false;

  bool _has(CloudyRowSlot slot) =>
      childForSlot(slot) != null &&
      !_gone.contains(slot) &&
      !(_held && slot == CloudyRowSlot.end);

  // The words the end answers: another note may still be fading beside them.
  static RenderCloudyCutSeen? _asked(RenderObject at) {
    if (at is RenderCloudyCutSeen) return at;
    RenderCloudyCutSeen? asked;
    at.visitChildren((child) => asked ??= _asked(child));
    return asked;
  }

  // Tries the note beside the end.
  void _hold() {
    final was = _held;
    _held = false;
    if (_whole && _has(CloudyRowSlot.end)) {
      _arrange(
        constraints.maxWidth,
        sizeOf: (child, room) =>
            (child..layout(room, parentUsesSize: true)).size,
        baseOf: (child, room) =>
            child.getDistanceToBaseline(TextBaseline.alphabetic),
      );
      final note = childForSlot(CloudyRowSlot.note);
      _held = (note == null ? null : _asked(note))?.cut ?? true;
    }
    if (was != _held) markNeedsSemanticsUpdate();
  }

  // One arrangement for the real layout and the dry one.
  Size _arrange(
    double width, {
    required Size Function(RenderBox child, BoxConstraints room) sizeOf,
    required double? Function(RenderBox child, BoxConstraints room) baseOf,
    void Function(CloudyRowSlot slot, Offset at, double room)? put,
  }) {
    BoxConstraints within(double room) =>
        BoxConstraints(maxWidth: math.max(0, room));
    Size size(CloudyRowSlot slot, double room) =>
        _has(slot) ? sizeOf(childForSlot(slot)!, within(room)) : Size.zero;
    double base(CloudyRowSlot slot, double room, Size size) => _has(slot)
        ? baseOf(childForSlot(slot)!, within(room)) ?? size.height
        : 0;
    void place(CloudyRowSlot slot, double x, double y, Size size, double room) {
      if (!_has(slot)) return;
      final left = _direction == TextDirection.ltr ? x : width - x - size.width;
      put?.call(slot, Offset(left, _margin + y), room);
    }

    final mark = size(CloudyRowSlot.mark, width);
    final markLine = _has(CloudyRowSlot.mark)
        ? math.max(_nameLine, mark.height)
        : 0.0;
    place(CloudyRowSlot.mark, 0, (markLine - mark.height) / 2, mark, width);
    final text = _has(CloudyRowSlot.mark) ? mark.width + _gap : 0.0;
    final room = width - text;

    final time = size(CloudyRowSlot.time, room);
    final titleRoom = _has(CloudyRowSlot.time)
        ? room - time.width - CloudySpace.inset
        : room;
    final title = size(CloudyRowSlot.title, titleRoom);
    final titleBase = base(CloudyRowSlot.title, titleRoom, title);
    final timeBase = base(CloudyRowSlot.time, room, time);
    final line = math.max(titleBase, timeBase);
    place(CloudyRowSlot.title, text, line - titleBase, title, titleRoom);
    place(CloudyRowSlot.time, width - time.width, line - timeBase, time, room);
    var y = math.max(
      line - titleBase + title.height,
      line - timeBase + time.height,
    );

    final end = size(CloudyRowSlot.end, room);
    final lines = _has(CloudyRowSlot.end)
        ? room - end.width - CloudySpace.between
        : room;
    final note = size(CloudyRowSlot.note, lines);
    final facts = size(CloudyRowSlot.facts, lines);
    final air = _has(CloudyRowSlot.note) && _has(CloudyRowSlot.facts)
        ? _air
        : 0.0;
    final high = note.height + air + facts.height;
    if (high > 0) y += _lead;
    final under = math.max(high, end.height);
    final top = y + (under - high) / 2;
    place(CloudyRowSlot.note, text, top, note, lines);
    place(CloudyRowSlot.facts, text, top + note.height + air, facts, lines);
    place(
      CloudyRowSlot.end,
      width - end.width,
      y + (under - end.height) / 2,
      end,
      room,
    );
    y += under;
    final below = size(CloudyRowSlot.below, room);
    place(CloudyRowSlot.below, text, y, below, room);
    return Size(width, math.max(markLine, y + below.height) + 2 * _margin);
  }

  @override
  void performLayout() {
    assert(
      constraints.hasBoundedWidth,
      'CloudyListRow takes the width it is given, so it needs one',
    );
    // What was there before keeps the room it had.
    for (final slot in CloudyRowSlot.values) {
      final way = _ways[slot]!;
      if (_gone.contains(slot)) _layAsItWas(slot, way);
    }
    _hold();
    size = constraints.constrain(
      _arrange(
        constraints.maxWidth,
        sizeOf: (child, room) =>
            (child..layout(room, parentUsesSize: true)).size,
        baseOf: (child, room) =>
            child.getDistanceToBaseline(TextBaseline.alphabetic),
        put: (slot, at, room) {
          final way = _ways[slot]!;
          final by = way.here && way.at != null ? way.at!.dy - at.dy : 0.0;
          way
            ..at = at
            ..room = room;
          if (_still || !way.here) {
            way.shift.stand(0);
          } else if (by.abs() >= 0.5) {
            way.shift
              ..value += by
              ..go(0, _now, grain: 0.1);
            _start();
          }
        },
      ),
    );
    for (final MapEntry(key: slot, value: way) in _ways.entries) {
      final here = _has(slot);
      if (!here && !_stood) way.shows.stand(0);
      if (way.here == here) continue;
      way.here = here;
      if (_stood) {
        // Something that has never been there has nothing to come back from.
        if (here && !_stays(slot, way)) way.shows.stand(0);
        // One that goes makes way for the lines that glide over its place.
        way.shows.go(
          here ? 1 : 0,
          _now,
          spring: here ? null : CloudyMotion.fingerDown,
        );
        _start();
      }
    }
    _stood = true;
  }

  // Whether [slot] still fades from the last time it was there.
  bool _stays(CloudyRowSlot slot, _Way way) =>
      way.shows.value > 0 && way.shows.goal == 0;

  void _layAsItWas(CloudyRowSlot slot, _Way way) =>
      childForSlot(slot)
          ?.layout(BoxConstraints(maxWidth: way.room), parentUsesSize: true);

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.constrain(
    _arrange(
      constraints.maxWidth,
      sizeOf: (child, room) => child.getDryLayout(room),
      baseOf: (child, room) =>
          child.getDryBaseline(room, TextBaseline.alphabetic),
    ),
  );

  @override
  double computeMinIntrinsicWidth(double height) =>
      _least((child) => child.getMinIntrinsicWidth(double.infinity));

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _least((child) => child.getMaxIntrinsicWidth(double.infinity));

  double _least(double Function(RenderBox child) of) {
    double width(CloudyRowSlot slot, [double beside = 0]) =>
        _has(slot) ? of(childForSlot(slot)!) + beside : 0;
    final lines = math.max(
      width(CloudyRowSlot.note),
      width(CloudyRowSlot.facts),
    );
    return width(CloudyRowSlot.mark, _gap) +
        [
          width(CloudyRowSlot.title) +
              width(CloudyRowSlot.time, CloudySpace.inset),
          lines + width(CloudyRowSlot.end, CloudySpace.between),
          width(CloudyRowSlot.below),
        ].reduce(math.max);
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      computeMaxIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      getDryLayout(BoxConstraints(maxWidth: width)).height;

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    final title = childForSlot(CloudyRowSlot.title);
    final base = title?.getDistanceToActualBaseline(baseline);
    return base == null ? null : base + _ways[CloudyRowSlot.title]!.at!.dy;
  }

  // --- what is where

  CloudyRowSlot _slotOf(RenderObject child) => CloudyRowSlot.values.firstWhere(
    (slot) => identical(childForSlot(slot), child),
  );

  Offset _placeOf(CloudyRowSlot slot) {
    final way = _ways[slot]!;
    return (way.at ?? Offset.zero) + Offset(0, way.shift.value);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final at = _placeOf(_slotOf(child));
    transform.translateByDouble(at.dx, at.dy, 0, 1);
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    for (final slot in CloudyRowSlot.values) {
      if (_has(slot) && slot.index <= CloudyRowSlot.below.index) {
        visitor(childForSlot(slot)!);
      }
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final slot in CloudyRowSlot.values) {
      if (!_has(slot)) continue;
      final hit = result.addWithPaintOffset(
        offset: _placeOf(slot),
        position: position,
        hitTest: (result, at) =>
            childForSlot(slot)!.hitTest(result, position: at),
      );
      if (hit) return true;
    }
    return false;
  }

  // --- drawing

  // What comes waits for what glides out of its place.
  static const double _hidden = 0.42;
  static double _seen(double share) =>
      ((share - _hidden) / (1 - _hidden)).clamp(0.0, 1.0);

  // How [slot] is drawn while the last line glides through its place, or it is
  // the last line and an answer comes where its end still lies: what the two
  // would share is not there. Null draws all of it.
  void Function(PaintingContext, Offset, RenderBox, PaintingContextCallback)?
  _clearOf(CloudyRowSlot slot, RenderBox child) {
    final facts = _ways[CloudyRowSlot.facts]!;
    final line = childForSlot(CloudyRowSlot.facts);
    if (line == null || facts.shows.value <= 0) return null;
    final top = _placeOf(CloudyRowSlot.facts);
    if (slot == CloudyRowSlot.note) {
      final room = top.dy - _placeOf(slot).dy - _lead;
      if (room + _lead >= child.size.height) return null;
      return (context, at, child, whole) => CloudyWholes.of(child).paint(
        context,
        at,
        child,
        whole,
        from: 0,
        to: math.max(0, room),
        slow: false,
      );
    }
    final end = _ways[CloudyRowSlot.end]!;
    final answer = childForSlot(CloudyRowSlot.end);
    if (slot != CloudyRowSlot.facts || answer == null) return null;
    final there = _seen(end.shows.value);
    if (there <= 0) return null;
    final from = _placeOf(CloudyRowSlot.end).dx - top.dx;
    return (context, at, child, whole) =>
        CloudyWholes.of(child, axis: Axis.horizontal).paint(
          context,
          at,
          child,
          whole,
          from: 0,
          to: child.size.width,
          passing: [(from: from, to: from + answer.size.width, there: there)],
        );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final slot in CloudyRowSlot.values) {
      final child = childForSlot(slot);
      final way = _ways[slot]!;
      final seen = _seen(way.shows.value);
      if (child == null || seen == 0) {
        way.fade.layer = null;
        continue;
      }
      void whole(PaintingContext context, Offset at) =>
          context.paintChild(child, at);
      final clear = _runs ? _clearOf(slot, child) : null;
      void draw(PaintingContext context, Offset at) =>
          clear == null ? whole(context, at) : clear(context, at, child, whole);

      final at = offset + _placeOf(slot);
      if (seen == 1) {
        way.fade.layer = null;
        draw(context, at);
      } else {
        way.fade.layer = context.pushOpacity(
          at,
          (seen * 255).round(),
          draw,
          oldLayer: way.fade.layer,
        );
      }
    }
  }
}
