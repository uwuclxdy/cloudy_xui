// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// What shows of a part in a room that is lower than the part: whole lines and
// whole things, never a piece of one. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/hit_area.dart' show RenderCloudyHitArea;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A stretch of a part along the way its room opens.
typedef _Band = ({double from, double to, bool free});

/// A stretch as it is painted: how much of it shows, and where it ends.
typedef _Shown = ({double from, double to, double seen});

/// Something that passes over a part, from where to where on it, and how much
/// of it is there. Internal.
typedef CloudyPassing = ({double from, double to, double there});

/// The things in a part, as stretches along the way its room opens: a line of
/// text, a drawing, a button. Internal.
class CloudyWholes {
  /// Reads the things in [part], which is laid out.
  factory CloudyWholes.of(RenderBox part, {Axis axis = Axis.vertical}) {
    final look = _Look(axis, part.size.width * 0.8)
      ..at(part, Matrix4.identity(), null);
    return CloudyWholes._(
      axis,
      axis == Axis.vertical ? part.size.height : part.size.width,
      look.bands,
      look.grounds,
    );
  }

  CloudyWholes._(this.axis, this._full, this._bands, this._grounds);

  /// The way the room opens.
  final Axis axis;

  final double _full;
  final List<_Band> _bands;
  final List<({RRect box, Color colour})> _grounds;

  /// Whether nothing was seen in the part when it was read, as in one that has
  /// yet to come in.
  bool get isEmpty => _bands.isEmpty;

  // The way over which a thing comes in, past the point where there is room for
  // it. One that ends where the part ends has no room beyond: it begins that
  // much before, uncut, over the space of what follows.
  static const double _way = 12;

  static double _seen(
    double edge,
    double from,
    double to,
    double full, [
    double way = _way,
  ]) {
    if (edge >= full) return 1;
    final all = math.min(full, to + way);
    final none = math.min(to, all - ((to - from) / 4).clamp(6.0, 14.0));
    return ((edge - none) / (all - none)).clamp(0.0, 1.0);
  }

  // Rings and drawings stand out of their part by this much at the most.
  static const double _over = 40;

  /// How much shows of the first thing, with [to] of the part in the room: a
  /// ground that comes with it is never seen without it.
  double firstSeen(double to) {
    final band = _bands.firstOrNull;
    if (to >= _full - 0.01) return 1;
    if (band == null) return (to / (2 * _way)).clamp(0.0, 1.0);
    return _seen(to, band.from, band.free ? band.from + _way : band.to, _full);
  }

  // From this far off, something that passes takes a thing away before it
  // reaches it.
  static const double _near = 8;

  static double _beside(_Band band, List<CloudyPassing> passing) {
    var seen = 1.0;
    for (final (:from, :to, :there) in passing) {
      final off = math.max(from - band.to, band.from - to);
      final share = (off / _near).clamp(0.0, 1.0);
      seen = math.min(seen, 1 - (1 - share) * there);
    }
    return seen;
  }

  // How much of [band] shows with [from] to [to] of the part in the room.
  double _between(_Band band, double from, double to, double way) => band.free
      ? 1
      : math.min(
          _seen(to, band.from, band.to, _full, way),
          _seen(_full - from, _full - band.to, _full - band.from, _full, way),
        );

  // How much of each thing shows with [from] to [to] of the part in the room.
  List<_Shown> _show(
    double from,
    double to,
    List<CloudyPassing> passing,
    double way,
  ) {
    final starts = from <= 0.01 ? -_over : from;
    final ends = to >= _full - 0.01 ? _full + _over : to;
    if (_bands.isEmpty) return [(from: starts, to: ends, seen: 1)];
    final shown = <_Shown>[];
    for (final (i, band) in _bands.indexed) {
      final before = i == 0
          ? double.negativeInfinity
          : (_bands[i - 1].to + band.from) / 2;
      final after = i == _bands.length - 1
          ? double.infinity
          : (band.to + _bands[i + 1].from) / 2;
      final double seen;
      final double first;
      final double last;
      if (band.free) {
        seen = 1;
        first = math.max(before, starts);
        last = math.min(after, ends);
      } else {
        seen = _beside(band, passing) * _between(band, from, to, way);
        first = math.max(before, math.min(starts, band.from));
        last = math.min(after, math.max(ends, band.to));
      }
      if (last <= first) continue;
      // Beside each other at one strength they are one stretch: a long text
      // has thousands of lines.
      if (shown.lastOrNull case final above?
          when above.seen == seen && above.to >= first - 0.01) {
        shown.last = (from: above.from, to: last, seen: seen);
      } else {
        shown.add((from: first, to: last, seen: seen));
      }
    }
    while (shown.isNotEmpty && shown.last.seen <= 0) {
      shown.removeLast();
    }
    return shown.skipWhile((band) => band.seen <= 0).toList();
  }

  Rect _stretch(double from, double to, Size size) => axis == Axis.vertical
      ? Rect.fromLTRB(-_over, from, size.width + _over, to)
      : Rect.fromLTRB(from, -_over, to, size.height + _over);

  /// Paints the part of [box] with [painter] at [offset], where it would stand
  /// whole; only [from] to [to] of it is in the room. A thing with no room for
  /// all of it is not there, and one that has it comes in as a whole; nor is
  /// one that something [passing] would cover a piece of. With [slow] off a
  /// thing is there as soon as it has its room, for a part that brings it in by
  /// itself.
  void paint(
    PaintingContext context,
    Offset offset,
    RenderBox box,
    PaintingContextCallback painter, {
    required double from,
    required double to,
    List<CloudyPassing> passing = const [],
    bool slow = true,
    double opacity = 1,
  }) {
    if (opacity <= 0 || to <= from) return;
    final size = axis == Axis.vertical
        ? Size(box.size.width, _full)
        : Size(_full, box.size.height);
    final way = slow ? _way : 0.0;
    final shown = _show(from, to, passing, way);
    if (shown.isEmpty) return;
    _paintGrounds(
      context.canvas,
      offset,
      from,
      to,
      opacity,
      (band) => _between(band, from, to, way),
    );
    final window = _stretch(shown.first.from, shown.last.to, size);
    void clipped(PaintingContext context, Offset offset) =>
        context.pushClipRect(box.needsCompositing, offset, window, painter);
    if (opacity >= 1 && shown.every((band) => band.seen >= 1)) {
      return clipped(context, offset);
    }
    final place = window.shift(offset);
    final long = shown.last.to - shown.first.from;
    // Each thing at one strength: the steps lie in the space between two.
    final mask = LinearGradient(
      begin: axis == Axis.vertical ? Alignment.topCenter : Alignment.centerLeft,
      end: axis == Axis.vertical
          ? Alignment.bottomCenter
          : Alignment.centerRight,
      colors: [
        for (final band in shown)
          for (var end = 0; end < 2; end++)
            Color.fromRGBO(0, 0, 0, band.seen * opacity.clamp(0.0, 1.0)),
      ],
      stops: [
        for (final band in shown) ...[
          ((band.from - shown.first.from) / long).clamp(0.0, 1.0),
          ((band.to - shown.first.from) / long).clamp(0.0, 1.0),
        ],
      ],
    );
    if (box.needsCompositing) {
      context.pushLayer(
        ShaderMaskLayer(
          // The layer sets its shader from the corner of the mask.
          shader: mask.createShader(Offset.zero & place.size),
          maskRect: place,
          blendMode: BlendMode.dstIn,
        ),
        clipped,
        offset,
      );
      return;
    }
    final canvas = context.canvas..saveLayer(place, Paint());
    clipped(context, offset);
    canvas
      ..drawRect(
        place,
        Paint()
          ..shader = mask.createShader(place)
          ..blendMode = BlendMode.dstIn,
      )
      ..restore();
  }

  // A ground with several things on it is as long as the room it has, round at
  // its end from the first picture on. It is there as far as something on it
  // is: with nothing left it would be a strip that gets thinner.
  void _paintGrounds(
    Canvas canvas,
    Offset offset,
    double from,
    double to,
    double opacity,
    double Function(_Band band) seen,
  ) {
    if (opacity < 1) return;
    for (final (:box, :colour) in _grounds) {
      final whole = box.outerRect;
      final (start, end) = axis == Axis.vertical
          ? (whole.top, whole.bottom)
          : (whole.left, whole.right);
      double? strong;
      for (final band in _bands) {
        if (band.to > end + 1) break;
        if (band.from < start - 1) continue;
        strong = math.max(strong ?? 0, seen(band));
        if (strong == 1) break;
      }
      if (strong == 0) continue;
      final room = whole.intersect(
        axis == Axis.vertical
            ? Rect.fromLTRB(whole.left, from, whole.right, to)
            : Rect.fromLTRB(from, whole.top, to, whole.bottom),
      );
      if (room.isEmpty || room == whole) continue;
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          room,
          topLeft: box.tlRadius,
          topRight: box.trRadius,
          bottomLeft: box.blRadius,
          bottomRight: box.brRadius,
        ).shift(offset),
        Paint()..color = colour.withValues(alpha: colour.a * (strong ?? 1)),
      );
    }
  }
}

/// Says that [child] is one thing with a ground of its own, however wide: a
/// room that opens never shows a piece of it. Internal.
class CloudyOneThing extends SingleChildRenderObjectWidget {
  /// Marks [child].
  const CloudyOneThing({required super.child, super.key});

  @override
  RenderProxyBox createRenderObject(BuildContext context) => _RenderOneThing();
}

class _RenderOneThing extends RenderProxyBox;

class _Look {
  _Look(this.axis, this.widest);

  final Axis axis;

  // What is pressed and wider than this is a row: its lines are the things in
  // it, unless it says that it is one.
  final double widest;
  final List<_Band> _things = [];
  final List<_Band> _free = [];
  final List<({RRect box, Color colour})> grounds = [];

  // What is taller is no one thing: a card of many lines, a picture.
  static const double _tallest = 72;

  double _start(Rect box) => axis == Axis.vertical ? box.top : box.left;
  double _end(Rect box) => axis == Axis.vertical ? box.bottom : box.right;
  double _long(Rect box) => _end(box) - _start(box);

  void _add(Rect box, Rect? cut, {double trim = 0}) {
    if (box.isEmpty) return;
    // What something inside hides or cuts is its own to answer for.
    if (cut != null && !cut.inflate(1).contains(box.center)) return;
    final band = (
      from: _start(box) + trim,
      to: _end(box) - trim / 2,
      free: _long(box) > _tallest,
    );
    (band.free ? _free : _things).add(band);
  }

  void at(RenderBox box, Matrix4 to, Rect? cut) {
    if (!box.hasSize || box.size.isEmpty) return;
    Rect placed(Rect own) => MatrixUtils.transformRect(to, own);
    final whole = placed(Offset.zero & box.size);
    final small = _long(whole) <= _tallest;
    if (box is _RenderOneThing ||
        box is RenderCloudyHitArea && small && whole.width <= widest) {
      return _add(whole, cut);
    }
    if (box is RenderDecoratedBox) {
      if (box.decoration
          case BoxDecoration(
            :final color?,
            :final borderRadius,
            shape: BoxShape.rectangle,
          )
          when color.a > 0) {
        if (small) return _add(whole, cut);
        if (color.a == 1) {
          final corners = (borderRadius ?? BorderRadius.zero).resolve(
            box.configuration.textDirection ?? TextDirection.ltr,
          );
          // Where something inside cuts it, it ends there and square.
          final seen = cut == null ? whole : whole.intersect(cut);
          Radius round(Radius corner, {required bool whole}) =>
              whole ? corner : Radius.zero;
          final (left, top) = (seen.left == whole.left, seen.top == whole.top);
          final right = seen.right == whole.right;
          final bottom = seen.bottom == whole.bottom;
          if (!seen.isEmpty) {
            grounds.add((
              box: RRect.fromRectAndCorners(
                seen,
                topLeft: round(corners.topLeft, whole: left && top),
                topRight: round(corners.topRight, whole: right && top),
                bottomLeft: round(corners.bottomLeft, whole: left && bottom),
                bottomRight: round(corners.bottomRight, whole: right && bottom),
              ),
              colour: color,
            ));
          }
        }
      }
    }
    var leaf = true;
    if (box is RenderParagraph) {
      leaf = false;
      final lines = box.getBoxesForSelection(
        TextSelection(
          baseOffset: 0,
          extentOffset: box.text.toPlainText().length,
        ),
      );
      for (final line in lines) {
        // The letters stand in the middle of their line.
        _add(placed(line.toRect()), cut, trim: 2);
      }
    }
    box.visitChildren((child) {
      leaf = false;
      if (child is! RenderBox) return _add(whole, cut);
      if (!box.paintsChild(child)) return;
      final clip = box.describeApproximatePaintClip(child);
      final seen = clip == null ? null : placed(clip);
      final into = to.clone();
      box.applyPaintTransform(child, into);
      at(
        child,
        into,
        seen == null || cut == null ? seen ?? cut : seen.intersect(cut),
      );
    });
    if (leaf && _draws(box)) _add(whole, cut);
  }

  static bool _draws(RenderBox box) => switch (box) {
    RenderCustomPaint(:final painter, :final foregroundPainter) =>
      painter != null || foregroundPainter != null,
    RenderProxyBox() || RenderShiftedBox() => false,
    _ => true,
  };

  /// What stands beside each other is one stretch.
  List<_Band> get bands {
    final bands = <_Band>[];
    void merge(List<_Band> things) {
      things.sort((a, b) => a.from.compareTo(b.from));
      for (final thing in things) {
        final last = bands.lastOrNull;
        if (last == null || thing.from >= last.to - 1) {
          bands.add(thing);
        } else if (thing.to > last.to) {
          bands.last = (from: last.from, to: thing.to, free: last.free);
        }
      }
    }

    merge(_things);
    // A tall thing beside a line comes with it.
    final alone = [
      for (final tall in _free)
        if (bands.every((band) => band.to <= tall.from || band.from >= tall.to))
          tall,
    ];
    if (alone.isEmpty) return bands;
    final all = [...bands, ...alone];
    bands.clear();
    merge(all);
    return bands;
  }
}
