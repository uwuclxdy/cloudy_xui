// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The files of a typing box: a row over the words that scrolls sideways, and a
// small pile in the closed box. It is one set of tiles in both: each travels
// between its place in the row and its place in the pile, so none is built or
// laid out for it. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;
import 'dart:ui' as ui show Gradient;
import 'dart:ui' show lerpDouble;

import 'package:cloudy_xui/src/attachment_tile.dart' show cloudyCardWords;
import 'package:cloudy_xui/src/composer_paint.dart';
import 'package:cloudy_xui/src/composer_way.dart' show CloudyBoxWay;
import 'package:cloudy_xui/src/flight.dart'
    show CloudyFlightHaven, cloudyFaceOf;
import 'package:cloudy_xui/src/foundations.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// The files of a typing box.
class CloudyTray extends StatefulWidget {
  /// The tray of [children], told apart by their keys.
  const CloudyTray({
    required this.children,
    required this.open,
    required this.ground,
    super.key,
  });

  /// The tiles.
  final List<Widget> children;

  /// Whether they lie in their row, where they can be used.
  final bool open;

  /// What they lie on: it parts the tiles of the pile.
  final Color ground;

  @override
  State<CloudyTray> createState() => _CloudyTrayState();
}

/// One tile, there or on its way.
class _Lot {
  _Lot(this.child, TickerProvider vsync, {required double there})
    : place = CloudyGlide(vsync: vsync, value: there),
      seen = CloudyGlide(vsync: vsync, value: there);

  Widget child;

  /// How much of its room it takes.
  final CloudyGlide place;

  /// How much of it shows.
  final CloudyGlide seen;
  bool leaving = false;

  void dispose() {
    place.dispose();
    seen.dispose();
  }
}

class _CloudyTrayState extends State<CloudyTray> with TickerProviderStateMixin {
  final ScrollController _scroll = ScrollController();
  late List<_Lot> _lots = [
    for (final child in widget.children) _Lot(child, this, there: 1),
  ];

  @override
  void didUpdateWidget(CloudyTray oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.children, widget.children)) return;
    final before = _lots;
    final old = [...before];
    final now = <_Lot>[];
    var added = false;
    for (final child in widget.children) {
      final same = old.indexWhere((lot) => Widget.canUpdate(lot.child, child));
      if (same < 0) {
        added = true;
        now.add(_Lot(child, this, there: 0));
      } else {
        now.add(old.removeAt(same)..child = child);
      }
    }
    // One that leaves keeps its place after the tile it stood behind.
    for (final lot in old) {
      final behind = before.take(before.indexOf(lot)).toList().reversed;
      final after = behind
          .map(now.indexOf)
          .firstWhere((i) => i >= 0, orElse: () => -1);
      now.insert(after + 1, lot);
    }
    _lots = now;
    for (final lot in _lots) {
      final gone = old.contains(lot);
      if (lot.leaving == gone && lot.place.goal == (gone ? 0 : 1)) continue;
      lot
        ..leaving = gone
        ..place.go(context, gone ? 0 : 1)
        ..seen.go(context, gone ? 0 : 1, moves: false);
      if (gone) lot.seen.addListener(_sweep);
    }
    if (!added) return;
    _added++;
    _toNewest
      ..hold(1)
      ..go(context, 0);
  }

  // A new tile is brought into sight as it grows into its room: how much of the
  // way there is left, and how often there was one.
  late final CloudyGlide _toNewest = CloudyGlide(vsync: this);
  int _added = 0;

  void _sweep() {
    final gone = [
      for (final lot in _lots)
        if (lot.leaving && !lot.seen.moving && !lot.place.moving) lot,
    ];
    if (gone.isEmpty) return;
    setState(() => _lots = [..._lots]..removeWhere(gone.contains));
    // A glide is still telling its listeners.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      for (final lot in gone) {
        lot.dispose();
      }
    });
  }

  @override
  void dispose() {
    for (final lot in _lots) {
      lot.dispose();
    }
    _toNewest.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scrollable(
    axisDirection: Directionality.of(context) == TextDirection.ltr
        ? AxisDirection.right
        : AxisDirection.left,
    controller: _scroll,
    physics: widget.open ? null : const NeverScrollableScrollPhysics(),
    excludeFromSemantics: !widget.open,
    // A row that stretches at its end would pull at the tiles on their way.
    scrollBehavior: ScrollConfiguration.of(context)
        .copyWith(overscroll: false, scrollbars: false),
    viewportBuilder: (context, offset) => _TrayBox(
      offset: offset,
      lots: _lots,
      toNewest: _toNewest,
      added: _added,
      ground: widget.ground,
      direction: Directionality.of(context),
      still: cloudyReduceMotion(context),
      children: [
        for (final lot in _lots)
          IgnorePointer(
            key: ObjectKey(lot),
            ignoring: lot.leaving || !widget.open,
            child: ExcludeFocus(
              excluding: lot.leaving || !widget.open,
              child: ExcludeSemantics(
                excluding: lot.leaving,
                child: CloudyFadeBy(glide: lot.seen, child: lot.child),
              ),
            ),
          ),
      ],
    ),
  );
}

class _TrayBox extends MultiChildRenderObjectWidget {
  const _TrayBox({
    required this.offset,
    required this.lots,
    required this.toNewest,
    required this.added,
    required this.ground,
    required this.direction,
    required this.still,
    required super.children,
  });

  final ViewportOffset offset;
  final List<_Lot> lots;
  final CloudyGlide toNewest;
  final int added;
  final Color ground;
  final TextDirection direction;
  final bool still;

  @override
  RenderCloudyTray createRenderObject(BuildContext context) =>
      RenderCloudyTray(offset, toNewest).._take(this);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudyTray renderObject,
  ) => renderObject
    ..offset = offset
    .._take(this);
}

class _TrayParentData extends ContainerBoxParentData<RenderBox> {
  // The start of its room in the row, before the scroll.
  double start = 0;
}

/// The row and the pile. The typing box around it says how far it is open and
/// where in the closed box the pile stands.
class RenderCloudyTray extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _TrayParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _TrayParentData>
    implements RenderAbstractViewport, CloudyFlightHaven {
  /// Constructs the tray.
  RenderCloudyTray(this._offset, this._toNewest);

  // The box round it says whether they open.
  @override
  bool get opens => true;

  /// How high it is once all its tiles are there.
  double get whole => _top + _tallest;

  /// Whether all its tiles are on their way out.
  bool get leaves => _lots.every((lot) => lot.leaving);

  @override
  Offset offOf(RenderObject child, Offset point) {
    final tiles = getChildrenAsList();
    final index = tiles.indexOf(child as RenderBox);
    var at = CloudySpace.inset;
    var start = 0.0;
    for (final (i, tile) in tiles.indexed) {
      if (i == index) start = at;
      // One that leaves is gone by then.
      if (_lots[i].place.goal == 1) at += tile.size.width + _gap;
    }
    // Open it stands scrolled to its newest one, unless a finger moved it.
    final most = math.max(0, at - _gap + CloudySpace.inset - size.width);
    start -= _follows || _open < 1 ? most : _offset.pixels;
    final pose = _poseOf(child, index);
    final stands = Offset(
      _direction == TextDirection.ltr
          ? start
          : size.width - start - child.size.width,
      _top + (_tallest - child.size.height) / 2,
    );
    return pose.at + point * pose.scale - point - stands;
  }

  // The way to a tile that is new, taken by the scroll with each layout: the
  // end moves on while the tile grows.
  final CloudyGlide _toNewest;
  int _added = 0;
  bool _follows = false;
  double _way = 0;
  double _most = 0;

  ViewportOffset _offset;

  /// The scroll of the row.
  // ignore: avoid_setters_without_getters
  set offset(ViewportOffset value) {
    if (identical(value, _offset)) return;
    if (attached) _offset.removeListener(_scrolled);
    _offset = value;
    if (attached) _offset.addListener(_scrolled);
    markNeedsLayout();
  }

  List<_Lot> _lots = const [];
  Color _ground = const Color(0x00000000);
  TextDirection _direction = TextDirection.ltr;
  bool _still = false;

  void _take(_TrayBox box) {
    if (box.added != _added) {
      _added = box.added;
      _follows = true;
      _way = _offset.hasPixels ? _most - _offset.pixels : 0;
      markNeedsLayout();
    }
    if (!identical(box.lots, _lots)) {
      if (attached) _ignore();
      _lots = box.lots;
      if (attached) _listen();
      markNeedsLayout();
    }
    if (_ground != box.ground ||
        _direction != box.direction ||
        _still != box.still) {
      _ground = box.ground;
      _direction = box.direction;
      _still = box.still;
      markNeedsPaint();
    }
  }

  void _listen() {
    for (final lot in _lots) {
      lot.place.addListener(markNeedsLayout);
    }
  }

  void _ignore() {
    for (final lot in _lots) {
      lot.place.removeListener(markNeedsLayout);
    }
  }

  void _scrolled() {
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _offset.addListener(_scrolled);
    _toNewest.addListener(markNeedsLayout);
    _listen();
  }

  @override
  void detach() {
    _offset.removeListener(_scrolled);
    _toNewest.removeListener(markNeedsLayout);
    _ignore();
    super.detach();
  }

  double _open = 1;
  double _aside = 1;
  Offset _pileAt = Offset.zero;

  /// How far the row is open, 0 for the pile, how far its tiles are spread, and
  /// the pile's corner in this box: said by the typing box in its layout. The
  /// pile rises whole before it spreads, so no tile crosses the words.
  void pose({
    required double open,
    required double aside,
    required Offset pileAt,
  }) {
    if (open == _open && aside == _aside && pileAt == _pileAt) return;
    _open = open;
    _aside = aside;
    _pileAt = pileAt;
    markNeedsPaint();
  }

  /// The room all the tiles take as they stand now; null with none.
  Rect? get spread {
    Rect? all;
    for (final (i, child) in getChildrenAsList().indexed) {
      if (_lots[i].place.value <= 0) continue;
      final room = _poseOf(child, i).room;
      all = all?.expandToInclude(room) ?? room;
    }
    return all;
  }

  /// How much there is to see: 0 for no file at all, 1 with one in its place.
  double get presence => _presence;
  double _presence = 0;

  /// The width of the pile.
  double get pileWidth => _pileWidth;
  double _pileWidth = 0;
  double _tallest = 0;

  // A pile shows three; more of them say nothing more.
  static const int _pileMost = 3;
  static const double _gap = CloudySpace.between - CloudySpace.crossOver;
  static const double _top = CloudySpace.inset - CloudySpace.crossOver;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _TrayParentData) {
      child.parentData = _TrayParentData();
    }
  }

  @override
  void performLayout() {
    var at = CloudySpace.inset;
    var tall = 0.0;
    var there = 0.0;
    var piled = 0.0;
    var i = 0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final share = _lots[i++].place.value.clamp(0.0, 1.0);
      child.layout(
        constraints.loosen().copyWith(maxWidth: double.infinity),
        parentUsesSize: true,
      );
      (child.parentData! as _TrayParentData).start = at;
      at += (child.size.width + _gap) * share;
      tall = math.max(tall, child.size.height);
      there = math.max(there, share);
      piled += share;
    }
    _presence = there;
    _tallest = tall;
    _pileWidth = there == 0
        ? 0
        : CloudyControls.pile * there +
              CloudySpace.pileStep *
                  (math.min(piled, _pileMost.toDouble()) - 1).clamp(0, 2);
    size = constraints.constrain(
      Size(constraints.maxWidth, (_top + tall) * there),
    );
    _most = math.max(0, at - _gap + CloudySpace.inset - size.width);
    _offset
      ..applyViewportDimension(size.width)
      ..applyContentDimensions(0, _most);
    if (!_follows) return;
    // A finger on the row has it to itself.
    if (_offset.userScrollDirection != ScrollDirection.idle) {
      _follows = false;
      return;
    }
    final to = (_most - _way * _toNewest.value).clamp(0.0, _most);
    _offset.correctBy(to - _offset.pixels);
    _follows = _toNewest.moving;
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    var tall = 0.0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      tall = math.max(
        tall,
        child
            .getDryLayout(
              constraints.loosen().copyWith(maxWidth: double.infinity),
            )
            .height,
      );
    }
    return constraints.constrain(
      Size(constraints.maxWidth, tall == 0 ? 0 : _top + tall),
    );
  }

  // What a pile shows of a tile: a picture whole, without its cross, and of a
  // file shown by its name the square round its icon, which holds no letter.
  Rect _pileCut(RenderBox child) {
    final tall = child.size.height - CloudySpace.crossOver;
    final wide = child.size.width - CloudySpace.crossOver;
    final ltr = _direction == TextDirection.ltr;
    if (wide <= tall * 1.2) {
      return Rect.fromLTWH(
        ltr ? 0 : CloudySpace.crossOver,
        CloudySpace.crossOver,
        tall,
        tall,
      );
    }
    const side = cloudyCardWords;
    return Rect.fromLTWH(
      ltr ? 0 : child.size.width - side,
      CloudySpace.crossOver + (tall - side) / 2,
      side,
      side,
    );
  }

  // Where a tile stands now, how large, and how much of it is cut off beside:
  // the room it is drawn in and what carries it there.
  ({Rect room, double scale, Offset at, double hidden, double aside}) _poseOf(
    RenderBox child,
    int i,
  ) {
    final lot = _lots[i];
    final data = child.parentData! as _TrayParentData;
    final ltr = _direction == TextDirection.ltr;
    final share = _still ? 1.0 : lot.place.value.clamp(0.0, 1.0);
    // As large as its room in the row is by now, so it lies over nothing beside
    // it and over no word below.
    final width = child.size.width;
    final start = data.start - _offset.pixels;
    final row =
        Offset(
          ltr ? start : size.width - start - width * share,
          _top + (_tallest * _presence - child.size.height * share) / 2,
        ) &
        child.size * share;
    if (_open >= 1) {
      return (room: row, scale: share, at: row.topLeft, hidden: 0, aside: 1);
    }
    // A tile that is still coming out of its pile spreads by its own growth:
    // the box opens faster than a tile grows, and a slide that outran the
    // growth would carry the tile's content past where it rests, and back.
    final coming = lot.place.goal == 1 && share < 1;
    final open = coming ? CloudyBoxWay.rise(share) : _open;
    final aside = coming ? CloudyBoxWay.spread(share) : _aside;
    final place = math.min(i, _pileMost - 1) * CloudySpace.pileStep;
    final piled = CloudyControls.pile * share;
    final pile =
        Offset(
          ltr ? _pileAt.dx + place : size.width - _pileAt.dx - place - piled,
          _pileAt.dy + (CloudyControls.pile - piled) / 2,
        ) &
        Size.square(piled);
    // The square a pile shows of the tile opens to all of it, and the cross
    // comes out from under its edge.
    final part = Rect.lerp(_pileCut(child), Offset.zero & child.size, aside)!;
    final wide = lerpDouble(pile.width, row.width, aside)!;
    final scale = part.width == 0 ? 0.0 : wide / part.width;
    final tall = part.height * scale;
    // Up before the words, so it is clear of them once it spreads.
    final rise = open * (2 - open);
    final room =
        Offset(
          lerpDouble(pile.left, row.left, aside)!,
          lerpDouble(pile.center.dy, row.center.dy, rise)! - tall / 2,
        ) &
        Size(wide, tall);
    return (
      room: room,
      scale: scale,
      at: room.topLeft - part.topLeft * scale,
      hidden: i < _pileMost ? 0 : 1 - aside,
      aside: aside,
    );
  }

  Matrix4 _carry(Offset at, double scale) =>
      Matrix4.translationValues(at.dx, at.dy, 0)
        ..scaleByDouble(scale, scale, 1, 1);

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final pose = _poseOf(child, getChildrenAsList().indexOf(child));
    transform.multiply(_carry(pose.at, pose.scale));
  }

  final LayerHandle<ClipRectLayer> _clip = LayerHandle<ClipRectLayer>();

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (firstChild == null || _presence == 0) return;
    // The row runs under the box's own edges; the pile lies free.
    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Rect.fromLTRB(0, -size.height * 4, size.width, size.height * 4),
      _paintTiles,
      oldLayer: _clip.layer,
    );
  }

  void _paintTiles(PaintingContext context, Offset offset) {
    final tiles = getChildrenAsList();
    // The first of the pile lies on top.
    for (var i = tiles.length - 1; i >= 0; i--) {
      final child = tiles[i];
      final (:room, :scale, :at, :hidden, :aside) = _poseOf(child, i);
      if (hidden >= 1) continue;
      if (_open >= 1 && scale == 1) {
        context.paintChild(child, offset + at);
        continue;
      }
      if (_open >= 1) {
        context.pushTransform(
          needsCompositing,
          offset,
          _carry(at, scale),
          child.paintAsTile,
        );
        continue;
      }
      final radius = Radius.circular(
        lerpDouble(_pileCorner, CloudyControls.cross / 2, aside)!,
      );
      final round = RRect.fromRectAndRadius(room, radius);
      // A ring of the ground parts it from the one behind.
      context.canvas.drawRRect(
        round.inflate(CloudySpace.cut).shift(offset),
        Paint()
          ..color = _ground.withValues(
            alpha: (1 - aside) * _lots[i].seen.value.clamp(0.0, 1.0),
          ),
      );
      // A pile shows a tile without the cross over its corner.
      final bare = aside < 1 ? cloudyFaceOf(child) : null;
      void draw(PaintingContext context, Offset offset) {
        if (bare == null) return context.paintChild(child, offset);
        bare.paint(
          context,
          offset +
              MatrixUtils.transformPoint(
                bare.getTransformTo(child),
                Offset.zero,
              ),
        );
      }

      void tile(PaintingContext context, Offset offset) =>
          context.pushClipRRect(
            needsCompositing,
            offset,
            room.inflate(1),
            round,
            (context, offset) => context.pushTransform(
              needsCompositing,
              offset,
              _carry(at, scale),
              draw,
            ),
          );
      if (hidden == 0) {
        tile(context, offset);
      } else {
        context.pushOpacity(offset, ((1 - hidden) * 255).round(), tile);
      }
    }
    _paintEnds(context.canvas, offset);
  }

  // Where the row goes on past the box's edge it sinks into the ground instead
  // of being cut off there.
  void _paintEnds(Canvas canvas, Offset offset) {
    void sink(double over, {required bool left}) {
      final share = _aside * (over / CloudySpace.inset).clamp(0.0, 1.0);
      if (share <= 0) return;
      final edge = left ? 0.0 : size.width;
      final inner = edge + (left ? CloudySpace.fade : -CloudySpace.fade);
      canvas.drawRect(
        Rect.fromPoints(
          Offset(edge, 0),
          Offset(inner, size.height),
        ).shift(offset),
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(edge, 0) + offset,
            Offset(inner, 0) + offset,
            [
              _ground.withValues(alpha: _ground.a * share),
              _ground.withValues(alpha: 0),
            ],
          ),
      );
    }

    final ltr = _direction == TextDirection.ltr;
    sink(_offset.pixels, left: ltr);
    sink(_most - _offset.pixels, left: !ltr);
  }

  // The clip round a tile in its row lets its cross stand whole; the tile has
  // corners of its own.
  static const double _pileCorner = 8;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (_open < 1 || !size.contains(position)) return false;
    result.add(BoxHitTestEntry(this, position));
    hitTestChildren(result, position: position);
    return true;
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final tiles = getChildrenAsList();
    for (var i = 0; i < tiles.length; i++) {
      final pose = _poseOf(tiles[i], i);
      final hit = result.addWithPaintTransform(
        transform: _carry(pose.at, pose.scale),
        position: position,
        hitTest: (result, at) => tiles[i].hitTest(result, position: at),
      );
      if (hit) return true;
    }
    return false;
  }

  // A tile that takes the focus, or that a screen reader steps onto, is
  // scrolled into sight.
  @override
  RevealedOffset getOffsetToReveal(
    RenderObject target,
    double alignment, {
    Rect? rect,
    Axis? axis,
  }) {
    final wanted = rect ?? target.paintBounds;
    final seen = MatrixUtils.transformRect(target.getTransformTo(this), wanted);
    final start = _direction == TextDirection.ltr
        ? seen.left
        : size.width - seen.right;
    final to =
        _offset.pixels +
        start -
        CloudySpace.inset -
        (size.width - 2 * CloudySpace.inset - seen.width) * alignment;
    return RevealedOffset(offset: to, rect: seen);
  }

  @override
  void showOnScreen({
    RenderObject? descendant,
    Rect? rect,
    Duration duration = Duration.zero,
    Curve curve = Curves.ease,
  }) {
    if (descendant == null || !_offset.allowImplicitScrolling && _open < 1) {
      return super.showOnScreen(
        descendant: descendant,
        rect: rect,
        duration: duration,
        curve: curve,
      );
    }
    final shown = RenderViewportBase.showInViewport(
      descendant: descendant,
      viewport: this,
      offset: _offset,
      rect: rect,
      duration: duration,
      curve: curve,
    );
    super.showOnScreen(rect: shown, duration: duration, curve: curve);
  }
}

extension on RenderBox {
  // A child as what a layer pushes.
  void paintAsTile(PaintingContext context, Offset offset) =>
      context.paintChild(this, offset);
}
