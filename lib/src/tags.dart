// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyTags: pills in as many lines as they need. One that comes fades in at
// its place, one that goes fades out where it stood, the others glide to their
// new places, and what lies under them follows.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/fold.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/moving.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/tag.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Pills beside each other, in as many lines as they need.
///
/// Hand it the ones there are now, none included: one that comes or goes moves
/// by itself, and with the last one the room closes, [margin] included.
///
/// ```dart
/// CloudyTags(
///   margin: const EdgeInsets.only(bottom: CloudySpace.between),
///   tags: [
///     for (final filter in filters)
///       CloudyTag(
///         filter.name,
///         onRemove: () => setState(() => filters.remove(filter)),
///         removeLabel: 'Remove ${filter.name} filter',
///       ),
///   ],
/// )
/// ```
///
/// A pill is known by its key, or without one by its label: give a key to one
/// whose words change.
class CloudyTags extends StatefulWidget {
  /// Constructs the lines of [tags].
  CloudyTags({required this.tags, super.key, this.margin = EdgeInsets.zero})
    : assert(
        {for (final tag in tags) _Entry.idOf(tag)}.length == tags.length,
        'CloudyTags: two pills of one label need keys of their own',
      );

  /// The pills there are now.
  final List<CloudyTag> tags;

  /// The room round them, which comes and goes with them.
  final EdgeInsets margin;

  @override
  State<CloudyTags> createState() => _CloudyTagsState();
}

/// One pill on its way in, standing or on its way out.
class _Entry {
  _Entry(this.tag) : id = idOf(tag);

  static Object idOf(CloudyTag tag) => tag.key ?? tag.label;

  final Object id;
  CloudyTag tag;
  bool leaving = false;

  /// How much of it is there; null while it never came or went.
  CloudyGlide? share;
}

class _CloudyTagsState extends State<CloudyTags> with TickerProviderStateMixin {
  late List<_Entry> _entries = [for (final tag in widget.tags) _Entry(tag)];

  Iterable<_Entry> get _standing => _entries.where((entry) => !entry.leaving);

  @override
  void didUpdateWidget(CloudyTags oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = {for (final entry in _entries) entry.id: entry};
    final next = <_Entry>[];
    for (final tag in widget.tags) {
      final entry = old.remove(_Entry.idOf(tag));
      if (entry == null) {
        final come = _Entry(tag);
        _share(come, 0).go(context, 1, moves: false);
        next.add(come);
        continue;
      }
      entry.tag = tag;
      if (entry.leaving) {
        entry.leaving = false;
        entry.share!.go(context, 1, moves: false);
      }
      next.add(entry);
    }
    for (final entry in old.values) {
      if (!entry.leaving) {
        entry.leaving = true;
        _share(entry, 1).go(context, 0, moves: false);
      }
      next.add(entry);
    }
    _entries = next;
  }

  CloudyGlide _share(_Entry entry, double at) =>
      entry.share ??= CloudyGlide(vsync: this, value: at)
        ..addListener(() => _watch(entry));

  void _watch(_Entry entry) {
    if (!entry.leaving || entry.share!.value > 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !entry.leaving) return;
      setState(() => _entries.remove(entry));
      WidgetsBinding.instance.addPostFrameCallback((_) => _drop(entry));
    }, debugLabel: 'CloudyTags.gone');
  }

  void _drop(_Entry entry) {
    entry.share?.dispose();
    entry.share = null;
  }

  @override
  void dispose() {
    _entries.forEach(_drop);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final standing = [for (final entry in _standing) entry.id];
    return CloudyFold(
      open: standing.isNotEmpty,
      keeps: false,
      child: CloudySwap(
        room: CloudySwapRoom.glides,
        child: Padding(
          padding: widget.margin,
          child: _Lines(
            vsync: this,
            said: _Said(standing),
            still: cloudyReduceMotion(context),
            textDirection: Directionality.of(context),
            children: [
              for (final entry in _entries)
                _Place(
                  key: ValueKey(entry.id),
                  leaving: entry.leaving,
                  share: entry.share,
                  // The lines keep touch and a screen reader off one that goes.
                  child: ExcludeFocus(
                    excluding: entry.leaving,
                    child: entry.tag,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Which pills there are, in their order.
@immutable
class _Said {
  const _Said(this.ids);

  final List<Object> ids;

  @override
  bool operator ==(Object other) =>
      other is _Said && listEquals(other.ids, ids);

  @override
  int get hashCode => Object.hashAll(ids);
}

class _Place extends ParentDataWidget<_PillData> {
  const _Place({
    required this.leaving,
    required this.share,
    required super.child,
    super.key,
  });

  final bool leaving;
  final CloudyGlide? share;

  @override
  void applyParentData(RenderObject renderObject) {
    final data = renderObject.parentData! as _PillData;
    if (data.leaving == leaving && data.share == share) return;
    final lines = renderObject.parent! as _RenderLines;
    if (lines.attached) {
      data.share?.removeListener(lines.markNeedsPaint);
      share?.addListener(lines.markNeedsPaint);
    }
    data
      ..leaving = leaving
      ..share = share;
    lines
      ..markNeedsLayout()
      ..markNeedsSemanticsUpdate();
  }

  @override
  Type get debugTypicalAncestorWidgetClass => _Lines;
}

class _Lines extends MultiChildRenderObjectWidget {
  const _Lines({
    required this.vsync,
    required this.said,
    required this.still,
    required this.textDirection,
    required super.children,
  });

  final TickerProvider vsync;
  final _Said said;
  final bool still;
  final TextDirection textDirection;

  @override
  _RenderLines createRenderObject(BuildContext context) =>
      _RenderLines(vsync)..take(context, this);

  @override
  void updateRenderObject(BuildContext context, _RenderLines renderObject) =>
      renderObject.take(context, this);
}

class _PillData extends ContainerBoxParentData<RenderBox> {
  bool leaving = false;
  CloudyGlide? share;

  /// Whether it has a place yet.
  bool placed = false;

  /// How far from its place it is drawn; null while it never moved.
  CloudyGlide? dx;
  CloudyGlide? dy;

  /// The room it had while it stood.
  BoxConstraints? kept;

  Offset get drawn => offset + Offset(dx?.value ?? 0, dy?.value ?? 0);

  void drop() {
    dx?.dispose();
    dy?.dispose();
    dx = dy = null;
  }
}

class _RenderLines extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _PillData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _PillData> {
  _RenderLines(this._vsync);

  final TickerProvider _vsync;
  late BuildContext _context;
  _Said _said = const _Said([]);
  bool _still = false;
  TextDirection _direction = TextDirection.ltr;

  // Whether the places the next layout gives are gone over into: what comes
  // and goes moves the others, a new width does not.
  bool _glides = false;

  static const double _gap = CloudySpace.between;

  void take(BuildContext context, _Lines lines) {
    _context = context;
    _still = lines.still;
    if (_said != lines.said) {
      _said = lines.said;
      _glides = hasSize;
      markNeedsLayout();
    }
    if (_direction == lines.textDirection) return;
    _direction = lines.textDirection;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _PillData) child.parentData = _PillData();
  }

  Iterable<RenderBox> get _pills sync* {
    for (var child = firstChild; child != null; child = childAfter(child)) {
      yield child;
    }
  }

  static _PillData _of(RenderBox child) => child.parentData! as _PillData;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    for (final child in _pills) {
      _of(child).share?.addListener(markNeedsPaint);
    }
  }

  @override
  void detach() {
    for (final child in _pills) {
      _of(child).share?.removeListener(markNeedsPaint);
    }
    super.detach();
  }

  @override
  void dropChild(RenderObject child) {
    final data = child.parentData! as _PillData
      ..share?.removeListener(markNeedsPaint)
      ..drop();
    super.dropChild(child);
    data.share = null;
  }

  @override
  void dispose() {
    for (final child in _pills) {
      _of(child).drop();
    }
    super.dispose();
  }

  // Where each pill that stands has its place, and how high they all are.
  (Size, Map<RenderBox, Offset>) _lay(
    BoxConstraints constraints,
    ChildLayouter layoutChild,
  ) {
    final room = BoxConstraints(maxWidth: constraints.maxWidth);
    final places = <RenderBox, Offset>{};
    var line = <(RenderBox, Size)>[];
    var x = 0.0;
    var y = 0.0;
    var widest = 0.0;
    void close() {
      if (line.isEmpty) return;
      final height = line.fold<double>(
        0,
        (h, pill) => math.max(h, pill.$2.height),
      );
      var left = 0.0;
      for (final (child, size) in line) {
        places[child] = Offset(left, y + (height - size.height) / 2);
        left += size.width + _gap;
      }
      widest = math.max(widest, left - _gap);
      y += height + _gap;
      x = 0;
      line = [];
    }

    for (final child in _pills) {
      if (_of(child).leaving) continue;
      final size = layoutChild(child, room);
      if (line.isNotEmpty && x + size.width > constraints.maxWidth) close();
      line.add((child, size));
      x += size.width + _gap;
    }
    close();
    return (constraints.constrain(Size(widest, math.max(0, y - _gap))), places);
  }

  @override
  void performLayout() {
    final wasWidth = hasSize ? size.width : null;
    final (laid, places) = _lay(constraints, ChildLayoutHelper.layoutChild);
    size = laid;
    // A line read from the right is held by its right edge, so a place laid
    // out in the last width stands off its new one by the width it changed.
    final moved = _direction == TextDirection.rtl && wasWidth != null
        ? size.width - wasWidth
        : 0.0;
    final glides = _glides;
    _glides = false;
    for (final child in _pills) {
      final data = _of(child);
      if (data.leaving) {
        child.layout(data.kept ?? constraints.loosen(), parentUsesSize: true);
        if (moved != 0 && data.placed) {
          data.offset = data.offset + Offset(moved, 0);
        }
        continue;
      }
      data.kept = BoxConstraints(maxWidth: constraints.maxWidth);
      final at = places[child]!;
      final to = _direction == TextDirection.ltr
          ? at
          : Offset(size.width - at.dx - child.size.width, at.dy);
      if (glides && data.placed && to != data.offset) {
        final from = data.drawn + Offset(moved, 0) - to;
        data
          ..dx = _send(data.dx, from.dx)
          ..dy = _send(data.dy, from.dy);
      }
      data
        ..offset = to
        ..placed = true;
    }
  }

  // Lets a pill come home from [away], at the speed it has.
  CloudyGlide? _send(CloudyGlide? glide, double away) {
    if (glide == null && away == 0) return null;
    final run = glide ?? (CloudyGlide(vsync: _vsync)..addListener(_moved));
    final speed = run.speed;
    return run
      ..hold(away)
      ..go(_context, 0, speed: speed);
  }

  void _moved() => markNeedsPaint();

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      _lay(constraints, ChildLayoutHelper.dryLayoutChild).$1;

  @override
  double computeMinIntrinsicWidth(double height) => _pills.fold(
    0,
    (width, child) => math.max(width, child.getMinIntrinsicWidth(height)),
  );

  @override
  double computeMaxIntrinsicWidth(double height) =>
      computeDryLayout(const BoxConstraints()).width;

  @override
  double computeMinIntrinsicHeight(double width) =>
      computeDryLayout(BoxConstraints(maxWidth: width)).height;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      defaultComputeDistanceToFirstActualBaseline(baseline);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (var child = lastChild; child != null; child = childBefore(child)) {
      final pill = child;
      if (_of(pill).leaving) continue;
      final hit = result.addWithPaintOffset(
        offset: _of(pill).drawn,
        position: position,
        hitTest: (result, position) => pill.hitTest(result, position: position),
      );
      if (hit) return true;
    }
    return false;
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    for (final child in _pills) {
      if (!_of(child).leaving) visitor(child);
    }
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final Offset(:dx, :dy) = _of(child).drawn;
    transform.translateByDouble(dx, dy, 0, 1);
  }

  static const double _least = 0.85;

  @override
  void paint(PaintingContext context, Offset offset) {
    // The ones that go lie under the ones that take their place.
    for (final leaving in [true, false]) {
      for (final child in _pills) {
        final data = _of(child);
        if (data.leaving != leaving) continue;
        final share = (data.share?.value ?? 1).clamp(0.0, 1.0);
        cloudyPaintFaded(context, offset + data.drawn, child, share, (
          context,
          offset,
        ) {
          if (_still || share == 1) return context.paintChild(child, offset);
          final centre = child.size.center(Offset.zero);
          final scale = _least + (1 - _least) * share;
          context.pushTransform(
            needsCompositing,
            offset,
            Matrix4.translationValues(centre.dx, centre.dy, 0)
              ..scaleByDouble(scale, scale, 1, 1)
              ..translateByDouble(-centre.dx, -centre.dy, 0, 1),
            (context, offset) => context.paintChild(child, offset),
          );
        });
      }
    }
  }
}
