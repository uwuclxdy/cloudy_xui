// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// What a glide can change with no rebuild and no layout: a turn, a fade, a
// colour, a tile under the picked one of several. Each only repaints.
// Internal: the families of rows and menus wear them.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/oklab.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/way.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Repaints on a glide while it is in the tree. Internal.
abstract class RenderCloudyMoving extends RenderProxyBox {
  /// Repaints on [glide].
  RenderCloudyMoving(this.glide);

  /// Where the move stands; one for the life of the widget that runs it.
  final ValueListenable<double> glide;

  /// Runs in every frame of the move.
  @protected
  void moved() => markNeedsPaint();

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    glide.addListener(moved);
  }

  @override
  void detach() {
    glide.removeListener(moved);
    super.detach();
  }
}

/// An arrow that turns half round while [turned], on the package's spring.
/// Under reduced motion it fades out and back in the other way round.
class CloudyTurning extends StatefulWidget {
  /// Turns [child].
  const CloudyTurning({required this.turned, required this.child, super.key});

  /// Whether it stands on its head.
  final bool turned;

  /// What turns, about its centre.
  final Widget child;

  @override
  State<CloudyTurning> createState() => _CloudyTurningState();
}

class _CloudyTurningState extends State<CloudyTurning>
    with TickerProviderStateMixin {
  late final CloudyWay _way = CloudyWay(vsync: this, at: widget.turned ? 1 : 0);

  @override
  void didUpdateWidget(CloudyTurning oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.turned != widget.turned) {
      _way.go(context, widget.turned ? 1 : 0);
    }
  }

  @override
  void dispose() {
    _way.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Turn(_way, child: widget.child);
}

class _Turn extends SingleChildRenderObjectWidget {
  const _Turn(this.way, {required super.child});

  final CloudyWay way;

  @override
  _RenderTurn createRenderObject(BuildContext context) => _RenderTurn(way);
}

class _RenderTurn extends RenderProxyBox {
  _RenderTurn(this._way);

  final CloudyWay _way;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _way.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _way.removeListener(markNeedsPaint);
    super.detach();
  }

  Matrix4 get _turned {
    final centre = size.center(Offset.zero);
    return Matrix4.translationValues(centre.dx, centre.dy, 0)
      ..rotateZ(_way.at * math.pi)
      ..translateByDouble(-centre.dx, -centre.dy, 0, 1);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.multiply(_turned);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintTransform(
        transform: _turned,
        position: position,
        hitTest: (result, at) => super.hitTestChildren(result, position: at),
      );

  @override
  void paint(PaintingContext context, Offset offset) =>
      cloudyPaintFaded(context, offset, this, _way.light, (context, offset) {
        if (_way.at == 0) return super.paint(context, offset);
        context.pushTransform(needsCompositing, offset, _turned, super.paint);
      });
}

/// Paints [box] through [painter] at [opacity], on the canvas at hand where
/// nothing in it brings a layer.
void cloudyPaintFaded(
  PaintingContext context,
  Offset offset,
  RenderBox box,
  double opacity,
  PaintingContextCallback painter,
) {
  final alpha = (opacity.clamp(0.0, 1.0) * 255).round();
  if (alpha == 0) return;
  if (alpha == 255) return painter(context, offset);
  if (box.needsCompositing) {
    context.pushOpacity(offset, alpha, painter);
    return;
  }
  context.canvas.saveLayer(
    offset & box.size,
    Paint()..color = Color.fromARGB(alpha, 0, 0, 0),
  );
  painter(context, offset);
  context.canvas.restore();
}

/// Paints [painter] no further than [room], as strongly as [opacity] says. The
/// last [soft] px toward [side] go out little by little: what is cut there, a
/// line of text or a word, never shows a hard edge.
void cloudyPaintSoft(
  PaintingContext context,
  Offset offset,
  RenderBox box,
  Rect room, {
  required double soft,
  required AxisDirection side,
  required PaintingContextCallback painter,
  double opacity = 1,
}) {
  final strength = opacity.clamp(0.0, 1.0);
  final long = axisDirectionToAxis(side) == Axis.vertical
      ? room.height
      : room.width;
  if (strength == 0 || room.isEmpty) return;
  void clipped(PaintingContext context, Offset offset) =>
      context.pushClipRect(box.needsCompositing, offset, room, painter);
  if (soft <= 0) {
    return cloudyPaintFaded(context, offset, box, strength, clipped);
  }
  final whole = Color.fromRGBO(0, 0, 0, strength);
  final place = room.shift(offset);
  // The mask reaches past the edge: where it covered half a pixel only, the
  // other half would show what it hides at full strength.
  final reach = place.inflate(1);
  final (from, to) = switch (side) {
    AxisDirection.down => (Alignment.topCenter, Alignment.bottomCenter),
    AxisDirection.up => (Alignment.bottomCenter, Alignment.topCenter),
    AxisDirection.right => (Alignment.centerLeft, Alignment.centerRight),
    AxisDirection.left => (Alignment.centerRight, Alignment.centerLeft),
  };
  final mask = LinearGradient(
    begin: from,
    end: to,
    colors: [whole, whole, const Color(0x00000000)],
    stops: [0, math.max(0, 1 - soft / long), 1],
  );
  if (box.needsCompositing) {
    context.pushLayer(
      ShaderMaskLayer(
        // The layer sets its shader from the corner of the mask.
        shader: mask.createShader(place.shift(-reach.topLeft)),
        maskRect: reach,
        blendMode: BlendMode.dstIn,
      ),
      clipped,
      offset,
    );
    return;
  }
  final canvas = context.canvas..saveLayer(reach, Paint());
  clipped(context, offset);
  canvas
    ..drawRect(
      reach,
      Paint()
        ..shader = mask.createShader(place)
        ..blendMode = BlendMode.dstIn,
    )
    ..restore();
}

/// Text or a drawing in one [colour]. When that changes, the child is built
/// once, in the new colour, and painted in the ones between; a new theme lands
/// at once, with everything round it, and a change on its way then goes on.
class CloudyTinted extends SingleChildRenderObjectWidget {
  /// Glides [child] to [colour].
  const CloudyTinted({
    required this.vsync,
    required this.colour,
    required super.child,
    super.key,
    this.groundTurns = false,
  });

  /// Whose clock it runs on, while it runs.
  final TickerProvider vsync;

  /// The colour [child] is built in.
  final Color colour;

  /// Whether what it lies on changes its colour with it. A light ink that
  /// becomes a dark one then turns at once in the middle: on the way it would
  /// pass the tone of the ground.
  final bool groundTurns;

  @override
  RenderCloudyTinted createRenderObject(BuildContext context) =>
      RenderCloudyTinted(vsync, groundTurns: groundTurns)
        ..tint.take(context, colour);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudyTinted renderObject,
  ) => renderObject.tint.take(context, colour);
}

/// The render object of a [CloudyTinted]. Internal.
class RenderCloudyTinted extends RenderProxyBox {
  /// Runs on the clock of [vsync].
  RenderCloudyTinted(this.vsync, {this.groundTurns = false});

  /// See [CloudyTinted.groundTurns].
  final bool groundTurns;

  /// See [CloudyTinted.vsync].
  final TickerProvider vsync;

  /// The colour's run.
  late final CloudyTintRun tint = CloudyTintRun(vsync, markNeedsPaint);

  @override
  void dispose() {
    tint.dispose();
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) => tint.paint(
    context,
    (offset & size).inflate(_over),
    () => super.paint(context, offset),
    groundTurns: groundTurns,
  );

  // A letter can stand out of its line's box by a little.
  static const double _over = 2;
}

/// The run of one colour into the next, for a box that paints it. Internal.
class CloudyTintRun {
  /// Runs on [vsync] and tells [changed] of every frame.
  CloudyTintRun(this.vsync, this.changed);

  /// Whose clock it runs on.
  final TickerProvider vsync;

  /// Hears that the colour is another one now.
  final VoidCallback changed;

  // Made at the first change: most of what is tinted never changes.
  CloudyGlide? _over;
  late Color _from;
  late Color _to;
  CloudyPalette? _palette;

  double get _share => (_over?.value ?? 1).clamp(0.0, 1.0);

  /// The colour now.
  Color get now => _share == 1
      ? _to
      : cloudyOklabLerp(_from, _to, _share, _palette!.declared);

  static bool _far(Color a, Color b) {
    final x = a.computeLuminance() + 0.05;
    final y = b.computeLuminance() + 0.05;
    return math.max(x, y) / math.min(x, y) > 3;
  }

  /// Heads for [colour], in which things are built from now on; [at] once
  /// where another thing took the place.
  void take(BuildContext context, Color colour, {bool at = false}) {
    final palette = CloudyTokens.of(context).palette;
    if (at) _over?.hold(1);
    if (!at && identical(palette, _palette) && colour != _to) {
      _from = now;
      (_over ??= CloudyGlide(vsync: vsync)..addListener(changed))
        ..hold(0)
        ..go(context, 1, moves: false);
    }
    _palette = palette;
    _to = colour;
    changed();
  }

  /// Runs [paint], what it paints inside [inked] in the colour of now; see
  /// [CloudyTinted.groundTurns].
  void paint(
    PaintingContext context,
    Rect inked,
    VoidCallback paint, {
    bool groundTurns = false,
  }) {
    if (_share == 1) return paint();
    final turns = groundTurns && _far(_from, _to);
    if (turns && _share >= 0.5) return paint();
    context.canvas.saveLayer(
      inked,
      Paint()
        ..colorFilter = ColorFilter.mode(turns ? _from : now, BlendMode.srcIn),
    );
    paint();
    context.canvas.restore();
  }

  /// Frees its clock.
  void dispose() => _over?.dispose();
}

/// Lays a tile under the picked one of several: a tab, an entry of a side
/// menu. The tile glides from one to the next and goes on from where it stands
/// when another is picked on the way; it comes up under the first one picked
/// and goes when none is. Each of them is a [CloudyTileSpot] anywhere under it.
class CloudyTileTrack extends StatefulWidget {
  /// Tracks the spots under [child].
  const CloudyTileTrack({
    required this.picked,
    required this.fill,
    required this.corners,
    required this.child,
    super.key,
    this.ids,
    this.moved,
  });

  /// The spot the tile lies under; null lays none.
  final int? picked;

  /// What each spot stands for, first to last, where spots come and go: the
  /// tile then stays under the one it lies under as that takes another place.
  final List<Object>? ids;

  /// The tile's colour.
  final Color fill;

  /// The tile's corners.
  final BorderRadius corners;

  /// Hears the tile's box in this widget, in every frame it moves.
  final ValueChanged<Rect>? moved;

  /// Holds the spots.
  final Widget child;

  @override
  State<CloudyTileTrack> createState() => _CloudyTileTrackState();
}

class _CloudyTileTrackState extends State<CloudyTileTrack>
    with TickerProviderStateMixin {
  late final CloudyGlide _at = CloudyGlide(
    vsync: this,
    value: (widget.picked ?? 0).toDouble(),
  );
  late final CloudyGlide _there = CloudyGlide(
    vsync: this,
    value: widget.picked == null ? 0 : 1,
  );

  @override
  void initState() {
    super.initState();
    // Both stand where the first build has them, before anything changes.
    _at.value;
    _there.value;
  }

  @override
  void didUpdateWidget(CloudyTileTrack oldWidget) {
    super.didUpdateWidget(oldWidget);
    final along = _along(oldWidget.ids, widget.ids);
    if (along != 0) {
      final CloudyGlide(:value, :speed, :goal) = _at;
      _at
        ..hold(value + along)
        ..go(context, goal + along, speed: speed);
    }
    final picked = widget.picked;
    if (picked == oldWidget.picked && along == 0) return;
    if (picked == null || oldWidget.picked == null) {
      _there.go(context, picked == null ? 0 : 1, moves: false);
    }
    if (picked == null) return;
    // A tile that is not there travels nowhere: it comes up in its place.
    if (oldWidget.picked == null && _there.value == 0) {
      _at.hold(picked.toDouble());
    } else {
      _at.go(context, picked.toDouble());
    }
  }

  // How many places the spot under the tile has moved on.
  int _along(List<Object>? before, List<Object>? now) {
    if (before == null || now == null || before.isEmpty) return 0;
    final under = _at.value.round().clamp(0, before.length - 1);
    final to = now.indexOf(before[under]);
    return to < 0 ? 0 : to - under;
  }

  @override
  void dispose() {
    _at.dispose();
    _there.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Track(
    glide: _at,
    there: _there,
    fill: widget.fill,
    corners: widget.corners,
    moved: widget.moved,
    child: widget.child,
  );
}

class _Track extends SingleChildRenderObjectWidget {
  const _Track({
    required this.glide,
    required this.there,
    required this.fill,
    required this.corners,
    required this.moved,
    required super.child,
  });

  final ValueListenable<double> glide;
  final ValueListenable<double> there;
  final Color fill;
  final BorderRadius corners;
  final ValueChanged<Rect>? moved;

  @override
  RenderCloudyTileTrack createRenderObject(BuildContext context) =>
      RenderCloudyTileTrack(glide, there).._take(this);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudyTileTrack renderObject,
  ) => renderObject._take(this);
}

/// The render object of a [CloudyTileTrack]. Internal.
class RenderCloudyTileTrack extends RenderCloudyMoving {
  /// Paints the tile where its glide stands.
  RenderCloudyTileTrack(super.glide, this._there);

  final ValueListenable<double> _there;
  final Map<int, _RenderSpot> _spots = {};
  Color _fill = const Color(0x00000000);
  BorderRadius _corners = BorderRadius.zero;
  ValueChanged<Rect>? _heard;

  void _take(_Track look) {
    _fill = look.fill;
    _corners = look.corners;
    _heard = look.moved;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _there.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _there.removeListener(markNeedsPaint);
    super.detach();
  }

  /// The tile's box as it stands now; null while there is none.
  Rect? get tile {
    if (_there.value <= 0 || _spots.isEmpty) return null;
    final last = _spots.keys.reduce(math.max);
    final at = glide.value.clamp(0.0, last.toDouble());
    final low = at.floor().clamp(0, math.max(0, last - 1));
    final from = _spots[low];
    final to = _spots[math.min(low + 1, last)];
    if (from == null || to == null) return null;
    return Rect.lerp(_boxOf(from), _boxOf(to), last == 0 ? 0 : at - low);
  }

  Rect _boxOf(_RenderSpot spot) => MatrixUtils.transformRect(
    spot.getTransformTo(this),
    spot.inset.deflateRect(Offset.zero & spot.size),
  );

  @override
  void moved() {
    super.moved();
    final heard = _heard;
    if (heard == null || !hasSize) return;
    if (tile case final tile?) heard(tile);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (tile case final tile?) {
      context.canvas.drawRRect(
        _corners.toRRect(tile.shift(offset)),
        Paint()
          ..color = _fill.withValues(
            alpha: _fill.a * _there.value.clamp(0.0, 1.0),
          ),
      );
    }
    super.paint(context, offset);
  }
}

/// One of the places a [CloudyTileTrack] above lays its tile under.
class CloudyTileSpot extends SingleChildRenderObjectWidget {
  /// Marks [child] as the spot [index].
  const CloudyTileSpot({
    required this.index,
    required super.child,
    super.key,
    this.inset = EdgeInsets.zero,
  });

  /// Its place among the spots, from 0.
  final int index;

  /// How far inside [child] the tile lies.
  final EdgeInsets inset;

  @override
  RenderProxyBox createRenderObject(BuildContext context) =>
      _RenderSpot(index, inset);

  @override
  void updateRenderObject(BuildContext context, RenderProxyBox renderObject) =>
      (renderObject as _RenderSpot)
        ..index = index
        ..inset = inset;
}

class _RenderSpot extends RenderProxyBox {
  _RenderSpot(this._index, this._inset);

  EdgeInsets _inset;
  EdgeInsets get inset => _inset;
  set inset(EdgeInsets value) {
    if (value == _inset) return;
    _inset = value;
    _track?.markNeedsPaint();
  }

  int _index;
  int get index => _index;
  set index(int value) {
    if (value == _index) return;
    _leave();
    _index = value;
    _join();
  }

  RenderCloudyTileTrack? _track;

  void _join() {
    var above = parent;
    while (above != null && above is! RenderCloudyTileTrack) {
      above = above.parent;
    }
    _track = above as RenderCloudyTileTrack?;
    _track?._spots[_index] = this;
    _track?.markNeedsPaint();
  }

  // Another spot may hold the place by now.
  void _leave() {
    final spots = _track?._spots;
    if (identical(spots?[_index], this)) spots!.remove(_index);
    _track = null;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _join();
  }

  @override
  void detach() {
    _leave();
    super.detach();
  }
}
