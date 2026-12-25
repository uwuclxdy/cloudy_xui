// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// What an app adds to a row of tabs, a menu or a group, or takes out of it,
// opens and folds away where it stands, and the others make room. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/fold.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/moving.dart' show cloudyPaintSoft;
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// One of several, and what tells it from the others: null for one that nobody
/// can tell, which comes and goes at once.
typedef CloudyComing = ({Object? id, Widget child});

/// Lays [entries] out by [builder]. One that was not there a moment ago opens
/// in its place, and one that is gone folds away where it stood: it takes no
/// touch, no focus and is not read out. One that takes the place of another
/// does so at once, as does anything in another order.
class CloudyComings extends StatefulWidget {
  /// Lets [entries] come and go.
  const CloudyComings({
    required this.entries,
    required this.builder,
    super.key,
    this.axis = Axis.vertical,
    this.around,
  });

  /// What there is now, first to last.
  final List<CloudyComing> entries;

  /// Puts the entries, and those on their way out, under or beside each other.
  final Widget Function(List<Widget> children) builder;

  /// The way they stand in a line.
  final Axis axis;

  /// Puts something round the place of number i of n, those on their way out
  /// counted, whatever of the entry is there.
  final Widget Function(int i, int n, Widget child)? around;

  @override
  State<CloudyComings> createState() => _CloudyComingsState();
}

class _Entry {
  _Entry(this.id, this.child, {this.moves = false});

  final Object? id;

  // The entry keeps its state as it goes into the fold and out of it.
  final GlobalKey key = GlobalKey(debugLabel: 'CloudyComings entry');
  final Key place = UniqueKey();
  Widget child;
  bool here = true;

  /// Whether it comes or goes, or has: from then on it stands in a fold.
  bool moves;
}

class _CloudyComingsState extends State<CloudyComings> {
  late List<_Entry> _entries = [
    for (final (id, child) in _named(widget.entries)) _Entry(id, child),
  ];

  // Two with the same id are told apart by their number.
  static List<(Object?, Widget)> _named(List<CloudyComing> entries) {
    final seen = <Object, int>{};
    return [
      for (final (:id, :child) in entries)
        if (id == null)
          (null, child)
        else
          ((id, seen.update(id, (n) => n + 1, ifAbsent: () => 0)), child),
    ];
  }

  @override
  void didUpdateWidget(CloudyComings oldWidget) {
    super.didUpdateWidget(oldWidget);
    final named = _named(widget.entries);
    final had = [
      for (final entry in _entries)
        if (entry.here) entry,
    ];
    // One that comes back while it leaves turns round.
    final known = {for (final entry in _entries) ?entry.id: entry};
    final ids = {for (final (id, _) in named) ?id};
    bool stood(int i) => i < had.length && !ids.contains(had[i].id);
    // As many as before: whoever is new took the place of whoever is gone.
    final swaps = named.length == had.length;
    final now = <_Entry>[
      for (final (i, (id, child)) in named.indexed)
        if (known[id] case final entry? when id != null)
          entry
            ..child = child
            ..moves = entry.moves || !entry.here
            ..here = true
        else if (id == null && i < had.length && had[i].id == null)
          had[i]..child = child
        else
          _Entry(id, child, moves: id != null && !(swaps && stood(i))),
    ];
    for (final (i, entry) in _entries.indexed) {
      if (now.contains(entry) || entry.id == null) continue;
      if (entry.here && swaps && !now[had.indexOf(entry)].moves) continue;
      entry
        ..here = false
        ..moves = true;
      // After whoever stood before it and still does.
      final before = _entries
          .take(i)
          .toList()
          .reversed
          .map(now.indexOf)
          .firstWhere((at) => at >= 0, orElse: () => -1);
      now.insert(before + 1, entry);
    }
    _entries = now;
  }

  void _gone(_Entry entry) {
    cloudyOutOfBuild(() {
      if (mounted && !entry.here) setState(() => _entries.remove(entry));
    });
  }

  @override
  Widget build(BuildContext context) => widget.builder([
    for (final (i, entry) in _entries.indexed)
      KeyedSubtree(
        key: entry.place,
        child: switch (_place(entry)) {
          final place when widget.around == null => place,
          final place => widget.around!(i, _entries.length, place),
        },
      ),
  ]);

  Widget _place(_Entry entry) {
    final child = KeyedSubtree(key: entry.key, child: entry.child);
    if (!entry.moves) return child;
    if (widget.axis == Axis.vertical) {
      return CloudyFold(
        open: entry.here,
        arrives: true,
        onShut: () => _gone(entry),
        child: child,
      );
    }
    return _Narrowing(
      open: entry.here,
      onShut: () => _gone(entry),
      child: child,
    );
  }
}

/// As [CloudyFold], for one that stands beside others: its width opens and
/// shuts.
class _Narrowing extends StatefulWidget {
  const _Narrowing({
    required this.open,
    required this.onShut,
    required this.child,
  });

  final bool open;
  final VoidCallback onShut;
  final Widget child;

  @override
  State<_Narrowing> createState() => _NarrowingState();
}

class _NarrowingState extends State<_Narrowing>
    with SingleTickerProviderStateMixin {
  late final CloudyGlide _share = CloudyGlide(
    vsync: this,
    value: widget.open ? 0 : 1,
  )..addListener(_moved);
  bool _begun = false;

  void _moved() {
    if (!widget.open && _share.value == 0 && !_share.moving) widget.onShut();
  }

  void _go() => _share.go(context, widget.open ? 1 : 0, moves: false);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_begun) return;
    _begun = true;
    _go();
  }

  @override
  void didUpdateWidget(_Narrowing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.open != widget.open) _go();
  }

  @override
  void dispose() {
    _share.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Narrow(
    share: _share,
    still: cloudyReduceMotion(context),
    direction: Directionality.of(context),
    child: IgnorePointer(
      ignoring: !widget.open,
      child: ExcludeSemantics(
        excluding: !widget.open,
        child: ExcludeFocus(excluding: !widget.open, child: widget.child),
      ),
    ),
  );
}

class _Narrow extends SingleChildRenderObjectWidget {
  const _Narrow({
    required this.share,
    required this.still,
    required this.direction,
    required super.child,
  });

  final CloudyGlide share;
  final bool still;
  final TextDirection direction;

  @override
  _RenderNarrow createRenderObject(BuildContext context) => _RenderNarrow(this);

  @override
  void updateRenderObject(BuildContext context, _RenderNarrow renderObject) =>
      renderObject.take(this);
}

class _RenderNarrow extends RenderProxyBox {
  _RenderNarrow(this._look);

  _Narrow _look;

  void take(_Narrow look) {
    final old = _look;
    _look = look;
    if (old.still != look.still) markNeedsLayout();
    if (old.direction != look.direction) markNeedsPaint();
  }

  double get _at => _look.share.value.clamp(0.0, 1.0);

  // Where nothing travels the room is there at once, and until it is gone.
  double get _room => _look.still ? (_at > 0 ? 1 : 0) : _at;

  // The words come once there is room for them, and leave before it is gone.
  double get _seen => _look.still ? _at : ((_at - 0.25) / 0.6).clamp(0.0, 1.0);

  double _laid = -1;

  void _moved() {
    if (_room != _laid) markNeedsLayout();
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _look.share.addListener(_moved);
  }

  @override
  void detach() {
    _look.share.removeListener(_moved);
    super.detach();
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      super.computeMinIntrinsicWidth(height) * _room;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      super.computeMaxIntrinsicWidth(height) * _room;

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final whole = child!.getDryLayout(constraints.copyWith(minWidth: 0));
    return constraints.constrain(Size(whole.width * _room, whole.height));
  }

  @override
  void performLayout() {
    final child = this.child!
      ..layout(constraints.copyWith(minWidth: 0), parentUsesSize: true);
    _laid = _room;
    size = constraints.constrain(
      Size(child.size.width * _laid, child.size.height),
    );
  }

  // Under text that runs from the right its first word stands at the right.
  double get _lift =>
      _look.direction == TextDirection.rtl ? size.width - child!.size.width : 0;

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.translateByDouble(_lift, 0, 0, 1);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintOffset(
        offset: Offset(_lift, 0),
        position: position,
        hitTest: (result, at) => super.hitTestChildren(result, position: at),
      );

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_laid == 1 && _seen == 1) return super.paint(context, offset);
    cloudyPaintSoft(
      context,
      offset,
      this,
      Offset.zero & size,
      soft: math.min(12, child!.size.width - size.width),
      side: _look.direction == TextDirection.rtl
          ? AxisDirection.left
          : AxisDirection.right,
      opacity: _seen,
      painter: (context, offset) =>
          super.paint(context, offset + Offset(_lift, 0)),
    );
  }
}
