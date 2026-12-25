// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// What the toasts stand over and come out from behind: the tabs, a page's foot
// or a typing box, wherever the person sees one. Each says that it is there;
// the toasts read its outline as they paint, when everything has its place.
// Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/foot.dart' show CloudyFootBlock;
import 'package:cloudy_xui/src/opening.dart'
    show CloudyOpener, CloudyOpening, cloudyOpeningOf;
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/toast_hold.dart' show CloudyToastScope;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Hands the toasts the block [child] at the bottom of a page: they then stand
/// over its upper edge and come out from behind it.
///
/// It counts only while the person can see it: not under a page that covers it,
/// on a tab that is not the open one, or scrolled out of the window. While one
/// page takes the place of another, the one that will be there counts, where it
/// will stand. One around another leaves the place to the inner one.
///
/// Inside a foot, or around one, the outline is the whole foot's.
class CloudyToastClearance extends StatefulWidget {
  /// Constructs a [CloudyToastClearance].
  const CloudyToastClearance({
    required this.child,
    super.key,
    this.corners = BorderRadius.zero,
    this.moves = false,
  });

  /// The block.
  final Widget child;

  /// Its corners: a toast behind it shows beside the upper ones. A foot knows
  /// its own.
  final BorderRadius corners;

  /// Whether its edge moves by itself, picture by picture: the toasts then ride
  /// on it. Else its height changes at once, and they glide after it. A foot's
  /// moves.
  final bool moves;

  @override
  State<CloudyToastClearance> createState() => _CloudyToastClearanceState();
}

class _CloudyToastClearanceState extends State<CloudyToastClearance> {
  CloudyToastEdges? _edges;
  List<ModalRoute<Object?>> _routes = const [];
  CloudyOpening? _opening;
  bool _onstage = true;
  bool _still = false;

  // The one round this one, and how many stand in this one.
  _CloudyToastClearanceState? _round;
  int _inner = 0;

  // Whether the page it stands on is the one that stays: none came over it, and
  // it is not on its way out.
  bool get _stays => _routes.every((route) => route.isCurrent);

  void _join() {
    _round = context.findAncestorStateOfType<_CloudyToastClearanceState>();
    _round?._inner++;
  }

  @override
  void initState() {
    super.initState();
    _join();
  }

  @override
  void activate() {
    super.activate();
    _join();
    _edges?._add(this);
  }

  @override
  void deactivate() {
    _round?._inner--;
    _edges?._remove(this);
    super.deactivate();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final edges = CloudyToastScope.maybeOf(context)?.edges;
    if (edges != _edges) _edges?._remove(this);
    _edges = edges;
    // The page under one that covers it has its tickers stopped.
    _onstage = TickerMode.valuesOf(context).enabled && Visibility.of(context);
    _routes = CloudyOpener.routesAround(context);
    _opening = cloudyOpeningOf(context);
    edges?._add(this);
  }

  CloudyToastEdge? _edgeIn(RenderBox toasts) {
    final box = context.findRenderObject();
    if (!_onstage || _inner > 0 || box is! RenderBox) return null;
    if (!box.attached || !box.hasSize) return null;
    for (RenderObject at = box; at.parent != null; at = at.parent!) {
      if (!at.parent!.paintsChild(at)) return null;
    }
    final foot = _footAround(box) ?? _footIn(box);
    final outline =
        foot?.outlineFrom(box) ??
        widget.corners.toRRect(Offset.zero & box.size);
    final rect = outline.outerRect.shift(_laid(box) - _laid(toasts));
    // A foot whose only row is not there.
    if (rect.isEmpty) return null;
    return CloudyToastEdge(
      of: this,
      block: RRect.fromRectAndCorners(
        rect,
        topLeft: outline.tlRadius,
        topRight: outline.trRadius,
      ),
      moves: widget.moves || foot != null,
    );
  }

  // Where [box] will stand on the screen once its page has arrived: what a page
  // on its way is moved by is left out.
  Offset _laid(RenderBox box) {
    var at = Offset.zero;
    for (RenderObject one = box; one.parent != null; one = one.parent!) {
      final parent = one.parent!;
      // The first has no place of its own to give, only a move; the second
      // turns logical pixels into the screen's.
      if (parent is RenderProxyBox || parent is RenderView) continue;
      final moved = Matrix4.identity();
      parent.applyPaintTransform(one, moved);
      at = MatrixUtils.transformPoint(moved, at);
      if (identical(parent, _opening?.frame)) at -= _opening!.footShift();
    }
    return at;
  }

  static CloudyFootBlock? _footAround(RenderBox box) {
    for (var at = box.parent; at != null; at = at.parent) {
      if (at case final CloudyFootBlock foot) return foot;
    }
    return null;
  }

  // The foot that is all there is in the box, under whatever wraps it.
  static CloudyFootBlock? _footIn(RenderBox box) {
    RenderObject? at = box;
    while (at != null) {
      if (at case final CloudyFootBlock foot) return foot;
      if (at is! RenderBox || at.size != box.size) return null;
      RenderObject? only;
      var several = false;
      at.visitChildren((child) {
        several = only != null;
        only = child;
      });
      at = several ? null : only;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    // An app can ask for reduced motion below the stack, which cannot read it.
    _still = cloudyReduceMotion(context);
    return _Mark(edges: _edges, child: widget.child);
  }
}

/// The block the toasts stand over, as it lies on the screen.
@immutable
class CloudyToastEdge {
  /// Constructs the edge.
  const CloudyToastEdge({
    required this.of,
    required this.block,
    required this.moves,
  });

  /// What it belongs to: another one takes its place with a jump of the edge.
  final Object of;

  /// The block's outline; only the upper corners are its own.
  final RRect block;

  /// Whether it moves by itself, picture by picture.
  final bool moves;

  /// Everything in [size] that lies over the block, its two upper corners
  /// included.
  Path over(Size size) {
    final RRect(:left, :top, :right, :tlRadius, :trRadius) = block;
    return Path()
      ..lineTo(size.width, 0)
      ..lineTo(size.width, top + trRadius.y)
      ..lineTo(right, top + trRadius.y)
      ..arcToPoint(
        Offset(right - trRadius.x, top),
        radius: trRadius,
        clockwise: false,
      )
      ..lineTo(left + tlRadius.x, top)
      ..arcToPoint(
        Offset(left, top + tlRadius.y),
        radius: tlRadius,
        clockwise: false,
      )
      ..lineTo(0, top + tlRadius.y)
      ..close();
  }
}

/// Every block that has said it is there.
class CloudyToastEdges {
  final Set<_CloudyToastClearanceState> _all = {};

  /// Runs when one may have moved, came or went; set while a toast is up.
  VoidCallback? onMove;

  /// Whether a page one stands on asks for reduced motion.
  bool get still => _all.any((one) => one._still);

  /// The one under [toasts], in their place: the highest the person sees on the
  /// page that stays, or while that has none, on one that goes. Null for none.
  CloudyToastEdge? under(RenderBox toasts) =>
      _highest(toasts, _all.where((one) => one._stays)) ??
      _highest(toasts, _all);

  static CloudyToastEdge? _highest(
    RenderBox toasts,
    Iterable<_CloudyToastClearanceState> of,
  ) {
    CloudyToastEdge? highest;
    for (final one in of) {
      final edge = one._edgeIn(toasts);
      if (edge == null) continue;
      if (highest == null || edge.block.top < highest.block.top) highest = edge;
    }
    return highest;
  }

  void _add(_CloudyToastClearanceState one) {
    _all.add(one);
    onMove?.call();
  }

  void _remove(_CloudyToastClearanceState one) {
    if (_all.remove(one)) onMove?.call();
  }
}

/// Tells of every layout of the block: it has grown, or stands elsewhere.
class _Mark extends SingleChildRenderObjectWidget {
  const _Mark({required this.edges, required super.child});

  final CloudyToastEdges? edges;

  @override
  _RenderMark createRenderObject(BuildContext context) =>
      _RenderMark()..edges = edges;

  @override
  void updateRenderObject(BuildContext context, _RenderMark renderObject) =>
      renderObject.edges = edges;
}

class _RenderMark extends RenderProxyBox {
  CloudyToastEdges? edges;

  @override
  void performLayout() {
    super.performLayout();
    edges?.onMove?.call();
  }
}
