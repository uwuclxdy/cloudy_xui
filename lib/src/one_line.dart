// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Several values on one line that never breaks: when the room gets short they
// get narrower one after another, and then leave one after another.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/foundations.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/spring_run.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:flutter/foundation.dart'
    show precisionErrorTolerance, setEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart' show Ticker, TickerProvider;
import 'package:flutter/widgets.dart';

/// Values that share one line and never break it: an account, a folder, a
/// branch, a line of beads.
///
/// Wrap a value that may give way in a [CloudyLinePart]. When the room is
/// short, the parts get narrower in the order of their [CloudyLinePart.gives],
/// each down to its [CloudyLinePart.least]; when that is not enough they leave
/// in the same order. A plain widget keeps its width and leaves last, the end
/// of the line first, and what is left alone is cut to the room there is.
///
/// ```dart
/// CloudyOneLine(
///   parts: [
///     CloudyLinePart(gives: 2, child: Text(account)),
///     CloudyLinePart(gives: 0, child: Text(folder)),
///     CloudyLinePart(gives: 1, parted: true, child: Text(branch)),
///     CloudyLinePart.end(child: ring),
///   ],
/// )
/// ```
///
/// A text in it needs no `maxLines`: it is one line and ends in dots.
///
/// A part that comes or goes fades where it stands and the others glide. Parts
/// are told apart by their place from the start, those at the end by theirs
/// from the end; give one a key when parts before it come and go.
class CloudyOneLine extends StatefulWidget {
  /// A line of [parts], from its start to its end.
  const CloudyOneLine({
    required this.parts,
    super.key,
    this.spacing = CloudySpace.between,
  });

  /// What stands on it: [CloudyLinePart]s and plain widgets.
  final List<Widget> parts;

  /// The space between two of them.
  final double spacing;

  @override
  State<CloudyOneLine> createState() => _CloudyOneLineState();
}

class _CloudyOneLineState extends State<CloudyOneLine>
    with SingleTickerProviderStateMixin {
  // What stands on the line, and what has left it but not yet faded.
  late List<(Object, Widget)> _parts = _named(widget.parts);
  final Set<Object> _gone = {};

  static List<(Object, Widget)> _named(List<Widget> parts) {
    var end = parts.indexWhere((part) => part is CloudyLinePart && part.atEnd);
    if (end < 0) end = parts.length;
    return [
      for (final (i, part) in parts.indexed)
        (part.key ?? (i < end ? i : i - parts.length), part),
    ];
  }

  @override
  void didUpdateWidget(CloudyOneLine oldWidget) {
    super.didUpdateWidget(oldWidget);
    final now = _named(widget.parts);
    final here = {for (final (id, _) in now) id};
    _gone.removeAll(here);
    for (final (i, (id, part)) in _parts.indexed) {
      if (here.contains(id)) continue;
      // After whoever stood before it and still does.
      final before = _parts.take(i).toList().reversed;
      final at = before
          .map((had) => now.indexWhere((part) => part.$1 == had.$1))
          .firstWhere((at) => at >= 0, orElse: () => -1);
      now.insert(at + 1, (id, part));
      _gone.add(id);
    }
    _parts = now;
  }

  void _onSettled() {
    if (_gone.isEmpty) return;
    setState(() {
      _parts = _named(widget.parts);
      _gone.clear();
    });
  }

  @override
  Widget build(BuildContext context) => DefaultTextStyle(
    style: DefaultTextStyle.of(context).style,
    maxLines: 1,
    softWrap: false,
    overflow: TextOverflow.ellipsis,
    child: _Line(
      vsync: this,
      still: cloudyReduceMotion(context),
      spacing: widget.spacing,
      // A value cut to its least still shows a letter or two in large text.
      grown: MediaQuery.textScalerOf(context).scale(1),
      // Lighter than the words it parts, on every ground they stand on.
      between: CloudyTokens.of(context).palette.text4.withValues(alpha: 0.4),
      direction: Directionality.of(context),
      gone: {
        for (final (i, (id, _)) in _parts.indexed)
          if (_gone.contains(id)) i,
      },
      onSettled: _onSettled,
      children: [for (final (_, part) in _parts) part],
    ),
  );
}

/// How one value of a [CloudyOneLine] gives way.
class CloudyLinePart extends ParentDataWidget<_PartData> {
  /// A value that gives way as number [gives].
  const CloudyLinePart({
    required super.child,
    super.key,
    this.gives = 0,
    this.least = 40,
    this.parted = false,
  }) : spare = false,
       atEnd = false;

  /// A value that is good to have and no more, as a speed: it shows whole, and
  /// leaves before any other one gets narrower.
  const CloudyLinePart.spare({
    required super.child,
    super.key,
    this.parted = false,
  }) : gives = 0,
       least = double.infinity,
       spare = true,
       atEnd = false;

  /// A value at the line's end, whatever room lies before it. It keeps its
  /// width and leaves last, unless it says when it [gives].
  const CloudyLinePart.end({
    required super.child,
    super.key,
    this.gives,
    this.least = double.infinity,
    this.parted = false,
  }) : spare = false,
       atEnd = true;

  /// Its place in the order of giving way: the lowest gives first. Null gives
  /// only once no numbered one is left.
  final int? gives;

  /// How narrow it gets before it leaves, at the usual text size: it grows with
  /// the text. A value that is no wider keeps its
  /// width; [double.infinity] lets nothing narrow it, for a drawing.
  final double least;

  /// Whether a thin line parts it from the one before.
  final bool parted;

  /// Whether it leaves whole as soon as the room is short.
  final bool spare;

  /// Whether it and all after it stand at the line's end.
  final bool atEnd;

  @override
  void applyParentData(RenderObject renderObject) {
    final data = renderObject.parentData! as _PartData;
    if (data.gives == gives &&
        data.least == least &&
        data.parted == parted &&
        data.spare == spare &&
        data.atEnd == atEnd) {
      return;
    }
    data
      ..gives = gives
      ..least = least
      ..parted = parted
      ..spare = spare
      ..atEnd = atEnd;
    renderObject.parent?.markNeedsLayout();
  }

  @override
  Type get debugTypicalAncestorWidgetClass => CloudyOneLine;
}

class _PartData extends ContainerBoxParentData<RenderBox> {
  int? gives;
  double least = double.infinity;
  bool parted = false;
  bool spare = false;
  bool atEnd = false;

  /// Whether there is room for it.
  bool here = false;

  /// How much of it shows, and how far it stands off its place.
  final CloudyRun shows = CloudyRun(0);
  final CloudyRun shift = CloudyRun(0);

  final LayerHandle<OpacityLayer> fade = LayerHandle<OpacityLayer>();
}

class _Line extends MultiChildRenderObjectWidget {
  const _Line({
    required this.vsync,
    required this.still,
    required this.spacing,
    required this.grown,
    required this.between,
    required this.direction,
    required this.gone,
    required this.onSettled,
    required super.children,
  });

  final TickerProvider vsync;
  final bool still;
  final double spacing;
  final double grown;
  final Color between;
  final TextDirection direction;

  /// Which of the children have left the line.
  final Set<int> gone;

  /// Runs once nothing moves on it any more.
  final VoidCallback onSettled;

  @override
  _RenderLine createRenderObject(BuildContext context) =>
      _RenderLine(vsync)..take(this);

  @override
  void updateRenderObject(BuildContext context, _RenderLine renderObject) =>
      renderObject.take(this);
}

/// Which parts of a line stand on it, and how wide each may be.
typedef _Room = ({List<bool> here, List<double> width});

class _RenderLine extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _PartData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _PartData> {
  _RenderLine(TickerProvider vsync) {
    _ticker = vsync.createTicker(_tick);
  }

  late final Ticker _ticker;
  double _now = 0;
  bool _runs = false;

  bool _still = false;
  double _spacing = 0;
  double _grown = 1;
  Color _between = const Color(0x00000000);
  TextDirection _direction = TextDirection.ltr;
  Set<int> _gone = const {};
  late VoidCallback _onSettled;

  void take(_Line line) {
    _still = line.still;
    _onSettled = line.onSettled;
    if (!setEquals(line.gone, _gone)) {
      _gone = line.gone;
      markNeedsLayout();
      markNeedsSemanticsUpdate();
    }
    if (line.spacing != _spacing ||
        line.grown != _grown ||
        line.direction != _direction) {
      _grown = line.grown;
      _spacing = line.spacing;
      _direction = line.direction;
      markNeedsLayout();
    }
    if (line.between != _between) {
      _between = line.between;
      markNeedsPaint();
    }
  }

  static const double _line = 1;
  static const double _lineHeight = 12;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _PartData) child.parentData = _PartData();
  }

  _PartData _data(RenderBox child) => child.parentData! as _PartData;

  void _tick(Duration elapsed) {
    _now = elapsed.inMicroseconds / 1e6;
    var runs = false;
    for (final child in getChildrenAsList()) {
      final data = _data(child);
      runs = data.shows.tick(_now) || runs;
      runs = data.shift.tick(_now) || runs;
    }
    markNeedsPaint();
    if (runs) return;
    _stop();
    _onSettled();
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

  @override
  void detach() {
    if (_runs) _stop();
    super.detach();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  void dropChild(RenderObject child) {
    (child.parentData! as _PartData).fade.layer = null;
    super.dropChild(child);
  }

  // What a part takes beside its own width: the space before it, and its line.
  double _before(_PartData data, {required bool first}) {
    if (first) return 0;
    final space = _spacing - _closer;
    return space + (data.parted ? _line + space : 0);
  }

  // How much closer they stand than usual: nobody sees a pixel or two less
  // between two of them, but everybody sees a word cut for them.
  double _closer = 0;
  static const double _closest = 2;

  _Room _roomIn(List<RenderBox> parts, double room) {
    final count = parts.length;
    final data = [for (final part in parts) _data(part)];
    final natural = [
      for (final part in parts) part.getMaxIntrinsicWidth(double.infinity),
    ];
    final here = [for (var i = 0; i < count; i++) !_gone.contains(i)];
    if (!here.contains(true)) return (here: here, width: natural);
    // Who gives before whom: the numbered ones, then the plain ones from the
    // line's end.
    final order = [for (var i = 0; i < count; i++) i]
      ..sort((a, b) {
        final (first, second) = (data[a].gives, data[b].gives);
        if (first != null && second != null) {
          return first == second ? b - a : first - second;
        }
        if (first == null && second == null) return b - a;
        return first == null ? 1 : -1;
      });
    while (true) {
      final width = [...natural];
      _closer = 0;
      var used = 0.0;
      var spaces = 0;
      var first = true;
      for (var i = 0; i < count; i++) {
        if (!here[i]) continue;
        used += _before(data[i], first: first) + natural[i];
        if (!first) spaces += data[i].parted ? 2 : 1;
        first = false;
      }
      var over = used - room;
      if (over <= precisionErrorTolerance) return (here: here, width: width);
      if (over <= spaces * _closest) {
        _closer = over / spaces;
        return (here: here, width: width);
      }
      final spare = order.where((i) => here[i] && data[i].spare).firstOrNull;
      if (spare != null) {
        here[spare] = false;
        if (!here.contains(true)) return (here: here, width: width);
        continue;
      }
      for (final i in order) {
        if (!here[i] || over <= 0) continue;
        final gives = math.min(
          over,
          natural[i] - math.min(natural[i], data[i].least * _grown),
        );
        width[i] -= gives;
        over -= gives;
      }
      if (over <= precisionErrorTolerance) return (here: here, width: width);
      final left = [
        for (final i in order)
          if (here[i]) i,
      ];
      if (left.length == 1) {
        width[left.single] = math.max(0, room);
        return (here: here, width: width);
      }
      here[left.first] = false;
    }
  }

  @override
  void performLayout() {
    final parts = getChildrenAsList();
    final max = constraints.maxWidth;
    final room = _roomIn(parts, max);
    var height = 0.0;
    var used = 0.0;
    var toEnd = false;
    var first = true;
    final starts = List<double>.filled(parts.length, 0);
    int? endsFrom;
    for (final (i, part) in parts.indexed) {
      final data = _data(part);
      if (!room.here[i]) continue;
      part.layout(
        BoxConstraints(
          maxWidth: room.width[i],
          maxHeight: constraints.maxHeight,
        ),
        parentUsesSize: true,
      );
      if (data.atEnd && !toEnd) {
        toEnd = true;
        endsFrom = i;
      }
      used += _before(data, first: first);
      starts[i] = used;
      used += part.size.width;
      height = math.max(height, part.size.height);
      first = false;
    }
    final filled = toEnd && max.isFinite;
    // One that has left fades as it was.
    for (final (i, part) in parts.indexed) {
      if (room.here[i] || !part.hasSize || _data(part).shows.value == 0) {
        continue;
      }
      part.layout(
        BoxConstraints.tight(part.size).loosen(),
        parentUsesSize: true,
      );
      if (_data(part).here) height = math.max(height, part.size.height);
    }
    size = constraints.constrain(Size(filled ? max : used, height));
    if (filled) {
      for (var i = endsFrom!; i < parts.length; i++) {
        starts[i] += size.width - used;
      }
    }
    var moves = false;
    for (final (i, part) in parts.indexed) {
      final data = _data(part);
      final was = data.here;
      final here = data.here = room.here[i];
      if (here) {
        final x = _direction == TextDirection.ltr
            ? starts[i]
            : size.width - starts[i] - part.size.width;
        final to = Offset(x, (size.height - part.size.height) / 2);
        if (was && !_still) {
          final off = data.offset.dx + data.shift.value - to.dx;
          if (off.abs() >= 0.5) {
            data.shift
              ..value = off
              ..go(0, _now, grain: 0.1);
            moves = true;
          } else {
            data.shift.stand(0);
          }
        } else {
          data.shift.stand(0);
        }
        data.offset = to;
      }
      if (!_placed) {
        data.shows.stand(here ? 1 : 0);
      } else if (data.shows.goal != (here ? 1 : 0)) {
        data.shows.go(
          here ? 1 : 0,
          _now,
          spring: here ? null : CloudyMotion.fingerDown,
        );
        moves = true;
      }
    }
    _placed = true;
    if (moves && !_runs) {
      _runs = true;
      _now = 0;
      _ticker.start();
      markNeedsCompositingBitsUpdate();
    }
  }

  // The first line stands at once; only a change moves.
  bool _placed = false;

  @override
  double computeMinIntrinsicWidth(double height) => 0;

  @override
  double computeMaxIntrinsicWidth(double height) {
    var width = 0.0;
    var first = true;
    for (final part in getChildrenAsList()) {
      width +=
          _before(_data(part), first: first) +
          part.getMaxIntrinsicWidth(height);
      first = false;
    }
    return width;
  }

  double _tallest(double Function(RenderBox part) of) =>
      getChildrenAsList().fold(0, (most, part) => math.max(most, of(part)));

  @override
  double computeMinIntrinsicHeight(double width) =>
      _tallest((part) => part.getMinIntrinsicHeight(width));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _tallest((part) => part.getMaxIntrinsicHeight(width));

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final parts = getChildrenAsList();
    final room = _roomIn(parts, constraints.maxWidth);
    var width = 0.0;
    var height = 0.0;
    var first = true;
    var toEnd = false;
    for (final (i, part) in parts.indexed) {
      if (!room.here[i]) continue;
      final size = part.getDryLayout(
        BoxConstraints(
          maxWidth: room.width[i],
          maxHeight: constraints.maxHeight,
        ),
      );
      toEnd = toEnd || _data(part).atEnd;
      width += _before(_data(part), first: first) + size.width;
      height = math.max(height, size.height);
      first = false;
    }
    final filled = toEnd && constraints.maxWidth.isFinite;
    return constraints.constrain(
      Size(filled ? constraints.maxWidth : width, height),
    );
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    for (final part in getChildrenAsList()) {
      final data = _data(part);
      if (!data.here) continue;
      final at = part.getDistanceToActualBaseline(baseline);
      if (at != null) return at + data.offset.dy;
    }
    return null;
  }

  Offset _at(_PartData data) => data.offset + Offset(data.shift.value, 0);

  // What comes waits for what goes from its place: two words in one place read
  // as neither.
  static const double _hidden = 0.62;

  static double _seen(_PartData data) {
    final shows = data.shows.value.clamp(0.0, 1.0);
    return data.here
        ? ((shows - _hidden) / (1 - _hidden)).clamp(0.0, 1.0)
        : shows;
  }

  bool _drawn(RenderBox part) => part.hasSize && _data(part).shows.value > 0;

  @override
  bool paintsChild(RenderBox child) => _drawn(child);

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final at = _at(_data(child));
    transform.translateByDouble(at.dx, at.dy, 0, 1);
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    for (final part in getChildrenAsList()) {
      if (_data(part).here) visitor(part);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final part in getChildrenAsList().reversed) {
      final data = _data(part);
      if (!data.here) continue;
      final hit = result.addWithPaintOffset(
        offset: _at(data),
        position: position,
        hitTest: (result, at) => part.hitTest(result, position: at),
      );
      if (hit) return true;
    }
    return false;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    var first = true;
    for (final part in getChildrenAsList()) {
      final data = _data(part);
      if (!_drawn(part)) {
        data.fade.layer = null;
        continue;
      }
      final at = offset + _at(data);
      final shows = _seen(data);
      if (data.parted && !first) {
        final before = _direction == TextDirection.ltr
            ? at.dx - _spacing + _closer - _line
            : at.dx + part.size.width + _spacing - _closer;
        context.canvas.drawRect(
          Rect.fromLTWH(
            // On a whole pixel, or it would be two faint ones.
            before.roundToDouble(),
            offset.dy + (size.height - _lineHeight) / 2,
            _line,
            _lineHeight,
          ),
          Paint()..color = _between.withValues(alpha: _between.a * shows),
        );
      }
      if (data.here) first = false;
      if (shows <= 0) {
        data.fade.layer = null;
        continue;
      }
      if (shows >= 1) {
        data.fade.layer = null;
        context.paintChild(part, at);
        continue;
      }
      data.fade.layer = context.pushOpacity(
        at,
        (shows * 255).round(),
        (context, offset) => context.paintChild(part, offset),
        oldLayer: data.fade.layer,
      );
    }
  }
}
