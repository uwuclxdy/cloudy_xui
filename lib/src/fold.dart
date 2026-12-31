// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The fold: a room that opens and shuts in the place it stands in. In a list
// its height is the list's, so what it does to the list is its own to answer
// for: whatever a finger holds stays under it, what lies out of sight above
// moves nothing in sight, and a fling is never cut short by a list that got
// shorter.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/src/block.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/keeper.dart';
import 'package:cloudy_xui/src/moving.dart'
    show CloudyTintRun, cloudyPaintFaded;
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/whole.dart';
import 'package:flutter/foundation.dart' show internal, precisionErrorTolerance;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A room in a column or a list that opens and shuts with [open]: the rest of
/// a row, a reason under a notice, rows that are seldom needed.
///
/// ```dart
/// CloudyFold(open: _details, child: DetailRows(job))
/// ```
///
/// The app says when: a tap on a row of its own, or a state that changes. A
/// heading that opens its own room is a `CloudyDisclosure`. Among the rows of a
/// `CloudyGroup` it is a row that comes and goes, its cut with it.
///
/// Turned round half way it goes on from where it stands. It can be scrolled
/// all the while: what a finger holds stays under the finger, and a fling runs
/// its way. Under reduced motion the room is there at once and what is in it
/// fades.
///
/// Its child is built when it first opens and keeps its state from then on.
/// Shut, it takes no room, no tap, no focus and is not read out. What an app
/// adds to a column opens as it [arrives], and what it takes out leaves the
/// tree in [onShut].
class CloudyFold extends StatefulWidget {
  /// A room for [child].
  const CloudyFold({
    required this.open,
    required this.child,
    super.key,
    this.arrives = false,
    this.onShut,
    this.corners,
    this.ground,
    this.keeps = true,
    this.upward = false,
  }) : _part = _all,
       _middle = false;

  /// One of several rooms under each other that open as one: this one takes
  /// the `part` of the whole way that is its own, and the edge that moves goes
  /// through them one after the other. It is read as [open] changes. Internal.
  @internal
  const CloudyFold.inTurn({
    required this.open,
    required this.child,
    required (double, double)? part,
    super.key,
    this._middle = false,
    this.arrives = false,
    this.onShut,
    this.corners,
    this.ground,
    this.keeps = true,
  }) : _part = part ?? _all,
       upward = false;

  /// Whether a room on its way shows the middle of its child: a line of words
  /// then stands in it as soon as the room is as high as the words are.
  final bool _middle;

  static const (double, double) _all = (0, 1);
  final (double, double) _part;

  /// Whether the room is open; the first build stands there.
  final bool open;

  /// Whether its first build stands the other way round and goes from there:
  /// one that is open opens then, one that is shut shuts.
  final bool arrives;

  /// Runs once the room is gone.
  final VoidCallback? onShut;

  /// The corners the moving edge cuts [child] to, for a child with a ground of
  /// its own; with a [ground] they are that one's. Without them each line shows
  /// once there is room for all of it.
  final BorderRadius? corners;

  /// What [child] lies on, as large as the room there is now, in [corners]: it
  /// is whole from the first pixel to the last. Another colour is gone over
  /// into.
  final Color? ground;

  /// Whether [child] keeps its state while the room is shut; false takes it
  /// out of the tree, so a press that is still down when the room is gone runs
  /// nothing.
  final bool keeps;

  /// Whether what is in the room comes out from under its lower edge.
  final bool upward;

  /// What is in the room, as wide as the room and as tall as it likes.
  final Widget child;

  @override
  State<CloudyFold> createState() => _CloudyFoldState();
}

class _CloudyFoldState extends State<CloudyFold> with TickerProviderStateMixin {
  final GlobalKey _room = GlobalKey(debugLabel: 'CloudyFold room');
  late final CloudyGlide _glide;

  // The part of the way this room opens in, for as long as it is on its way.
  late (double, double) _part = widget._part;
  late bool _middle = widget._middle;

  double get _share {
    final (from, to) = _part;
    return ((_glide.value - from) / (to - from)).clamp(0.0, 1.0);
  }

  // Room the fold still holds in px although it should be gone: a list has
  // only so far to give before what a finger holds would leave the finger.
  late final CloudyGlide _owed;

  // Where the first build stands.
  late final bool _open = widget.open != widget.arrives;

  late bool _built = widget.open || widget.arrives;

  // Whether what is in the room is seen: what turns or runs in there goes on
  // until the room is gone.
  late bool _lives = _built;
  bool _still = false;
  late final CloudyKeeper _keeper = CloudyKeeper(
    () => context,
    headed: true,
    onHand: _handMoved,
  );
  ScrollPosition? _list;
  bool _begun = false;
  bool _toldShut = false;

  @override
  void initState() {
    super.initState();
    _glide = CloudyGlide(vsync: this, value: _open ? 1 : 0)..addListener(_soon);
    _owed = CloudyGlide(vsync: this)..addListener(_soon);
    _toldShut = !widget.open && !widget.arrives;
    _keeper.watch();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = cloudyReduceMotion(context);
    if (!_begun) {
      _begun = true;
      if (widget.arrives) _glide.go(context, widget.open ? 1 : 0, moves: false);
    }
    // To hear when it stands in another one.
    Scrollable.maybeOf(context, axis: Axis.vertical);
    final list = _keeper.find();
    if (identical(list, _list)) return;
    _hear(false);
    _list = list;
    _hear(true);
  }

  @override
  void didUpdateWidget(CloudyFold oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.open == widget.open) return;
    if (!_glide.moving) {
      _part = widget._part;
      _middle = widget._middle;
    }
    _built = true;
    _lives = true;
    if (widget.open) _toldShut = false;
    if (_alone) {
      _alone = false;
      if (_render case final room? when room.hasSize) {
        _owed.hold(math.max(0, room.held - room.full * _share));
      }
    }
    // Under reduced motion the number is only the strength of what is in the
    // room, and keeps its run.
    _glide.go(context, widget.open ? 1 : 0, moves: false);
    _settle();
  }

  @override
  void dispose() {
    _hear(false);
    _keeper.rest();
    _glide.dispose();
    _owed.dispose();
    super.dispose();
  }

  void _hear(bool on) {
    final list = _list;
    if (list == null) return;
    if (on) {
      list
        ..addListener(_scrolled)
        ..isScrollingNotifier.addListener(_scrolled);
    } else {
      list
        ..removeListener(_scrolled)
        ..isScrollingNotifier.removeListener(_scrolled);
    }
  }

  void _scrolled() {
    if (_waits) _soon();
  }

  void _handMoved() {
    _freed = _waits;
    _waits = false;
    _soon();
  }

  // The room is settled once a frame, after every clock of the frame has run
  // and before anything is laid out: the list reads its place then, and a
  // place put right before its own clock ran would be overwritten.
  bool _waiting = false;

  void _soon() {
    if (_waiting) return;
    _waiting = true;
    scheduleMicrotask(() {
      _waiting = false;
      if (mounted) _settle();
    });
  }

  _RenderRoom? get _render =>
      _room.currentContext?.findRenderObject() as _RenderRoom?;

  void _tellShut() {
    if (_toldShut || widget.open || _glide.value > 0 || _glide.moving) return;
    if (_owed.value != 0) return;
    _toldShut = true;
    if (!widget.keeps) setState(() {});
    final onShut = widget.onShut;
    if (onShut == null) return;
    scheduleMicrotask(() {
      if (mounted && !widget.open) onShut();
    });
  }

  void _settle() {
    final room = _render;
    if (room == null || !room.attached) return;
    _tellShut();
    final share = _still
        ? (widget.open || _glide.value > 0 ? 1.0 : 0.0)
        : _share;
    final strength = _still ? _glide.value.clamp(0.0, 1.0) : 1.0;
    if (_lives && !widget.open && _glide.value <= 0 && !_glide.moving) {
      setState(() => _lives = false);
    }
    if (!room.hasSize) {
      room.stand(share: share, owed: 0, strength: strength);
      return;
    }
    final shows = room.full * share;
    final wanted = _alone ? 0.0 : shows;
    final before = room.held;
    final list = _list;
    final view = list == null ? null : _keeper.windowOf(room);
    if (list == null || view == null) {
      if (_owed.value != 0) _owed.hold(0);
      room.stand(share: share, owed: 0, strength: strength);
      return;
    }
    final keepsUnder = _keeper.keepsUnder(room, view);
    final busy = _keeper.inHand || list.isScrollingNotifier.value;
    // In a fold that is on its way itself the list feels a share of it.
    final felt = CloudyKeeper.shareOf(room, view);
    if (!busy && _waits) {
      _waits = false;
      _freed = true;
    }
    if (_freed) {
      _freed = false;
      if (!busy && !widget.open && before > 0) {
        // What it shows has gone on while the room stood still: from here the
        // room goes the rest of its way alone, from a standstill.
        _alone = true;
        _owed
          ..hold(before)
          ..go(context, 0);
        return;
      }
    }
    // A room that waited takes all the list gives, which is just how far it
    // was scrolled since: what stands over the room stands still.
    var change = wanted + (_waits ? 0 : _owed.value) - before;
    var stuck = false;
    if (change < 0 && busy && felt > 0) {
      final got =
          _Spare.take(list, -change * felt, keepsUnder: keepsUnder) / felt;
      stuck = got < -change - precisionErrorTolerance;
      change = -got;
    }
    final owed = math.max<double>(0, before + change - wanted);
    if (keepsUnder && change != 0) {
      final to = busy
          ? list.pixels + change * felt
          : (list.pixels + change * felt).clamp(
              list.minScrollExtent,
              math.max(
                list.minScrollExtent,
                list.maxScrollExtent + change * felt,
              ),
            );
      if (to != list.pixels) list.correctBy(to - list.pixels);
    }
    room.stand(
      share: share,
      owed: math.max(0, wanted + owed - shows),
      strength: strength,
    );
    // What is owed is given back on the spring as soon as the list has room
    // for it, and waits without a clock while it has none.
    if (stuck) {
      _waits = true;
      // Holding tells every listener, this one included.
      if (_owed.moving || _owed.value != owed) _owed.hold(owed);
    } else if (_waits) {
      _waits = false;
      _owed.hold(0);
    } else if (owed > 0 && !_owed.moving) {
      _owed.go(context, 0);
    }
  }

  // Whether the rest of the way waits for the list to be scrolled or the
  // finger to let go.
  bool _waits = false;

  // Whether it waited until just now.
  bool _freed = false;

  // Whether a shutting room that was held closes on a number of its own, all
  // of its height owed.
  bool _alone = false;

  @override
  Widget build(BuildContext context) {
    final slot = CloudySlot.maybeOf(context);
    // All of a row's place, it hands the place on to what is in it: shut, no
    // room of a row is left.
    final row = CloudyPlace.filledBy(context) && widget.ground == null;
    return _Room(
      key: _room,
      open: widget.open,
      seen: widget.open || _lives,
      share: _still ? _glide.value : _share,
      vsync: this,
      // The rows in it bring a ground of their own, and while they come up this
      // one keeps the block whole.
      ground: slot?.share(CloudyTokens.of(context).palette),
      solid: widget.ground,
      corners: widget.corners,
      from: widget.upward
          ? 1
          : _middle
          ? 0.5
          : 0,
      child: !_built || !widget.keeps && _toldShut
          ? null
          : ExcludeSemantics(
              excluding: !widget.open,
              child: ExcludeFocus(
                excluding: !widget.open,
                child: IgnorePointer(
                  ignoring: !widget.open,
                  child: TickerMode(
                    enabled: _lives,
                    child: row
                        ? slot!.holding(CloudyPlace(child: widget.child))
                        : widget.child,
                  ),
                ),
              ),
            ),
    );
  }
}

/// How much shorter a list may get before what is over the shutting room, or
/// what is under it, could no longer stand where it stands.
abstract final class _Spare {
  // The place of a list is put right at once, but its length is measured only
  // when it is laid out: what rooms have taken off since is kept here.
  static final Expando<({double end, double taken})> _off = Expando();

  static double take(
    ScrollPosition list,
    double wish, {
    required bool keepsUnder,
  }) {
    final end = list.maxScrollExtent;
    final last = _off[list];
    final taken = last != null && last.end == end ? last.taken : 0.0;
    final spare = keepsUnder
        ? list.pixels - list.minScrollExtent
        : end - taken - list.pixels;
    final got = wish.clamp(0.0, math.max<double>(0, spare));
    _off[list] = (end: end, taken: taken + got);
    return got;
  }
}

class _Room extends SingleChildRenderObjectWidget {
  const _Room({
    required this.open,
    required this.seen,
    required this.share,
    required this.vsync,
    required this.ground,
    required this.solid,
    required this.corners,
    required this.from,
    required super.child,
    super.key,
  });

  /// See [CloudyFold.open].
  final bool open;

  /// Whether anything of what is in it is to be seen.
  final bool seen;

  /// Where a new room stands; from then on it is told.
  final double share;
  final TickerProvider vsync;
  final CloudyShare? ground;
  final Color? solid;
  final BorderRadius? corners;
  final double from;

  @override
  _RenderRoom createRenderObject(BuildContext context) =>
      _RenderRoom(share, vsync)
        ..open = open
        ..ground = ground
        ..lie(context, solid)
        ..corners = corners
        ..from = from;

  @override
  void updateRenderObject(BuildContext context, _RenderRoom renderObject) =>
      renderObject
        ..open = open
        ..ground = ground
        ..lie(context, solid)
        ..corners = corners
        ..from = from;

  @override
  SingleChildRenderObjectElement createElement() => _RoomElement(this);
}

class _RoomElement extends SingleChildRenderObjectElement {
  _RoomElement(_Room super.widget);

  // What is in a shut room is kept, not shown.
  @override
  void debugVisitOnstageChildren(ElementVisitor visitor) {
    if ((widget as _Room).seen) super.debugVisitOnstageChildren(visitor);
  }
}

class _RenderRoom extends RenderProxyBox implements CloudyShares {
  _RenderRoom(this._share, this._vsync) : _strength = _share;

  final TickerProvider _vsync;

  // The solid ground's colour; null with none.
  CloudyTintRun? _solid;

  /// Lies on [colour] from now on.
  void lie(BuildContext context, Color? colour) {
    if (colour == null) {
      _solid?.dispose();
      _solid = null;
      return;
    }
    (_solid ??= CloudyTintRun(_vsync, markNeedsPaint)).take(context, colour);
  }

  @override
  void dispose() {
    _solid?.dispose();
    super.dispose();
  }

  double _share;
  double _owed = 0;
  double _strength;

  CloudyShare? _ground;
  CloudyShare? get ground => _ground;
  set ground(CloudyShare? value) {
    if (value == _ground) return;
    _ground = value;
    if (_share > 0) markNeedsPaint();
  }

  BorderRadius? _corners;
  BorderRadius? get corners => _corners;
  set corners(BorderRadius? value) {
    if (value == _corners) return;
    _corners = value;
    if (_share > 0 && _share < 1) markNeedsPaint();
  }

  /// What of the child the room shows first: 0 its top, 1 its lower end, a half
  /// its middle.
  double get from => _from;
  double _from = 0;
  set from(double value) {
    if (value == _from) return;
    _from = value;
    if (_share > 0 && _share < 1) markNeedsPaint();
  }

  @override
  double shareOf(RenderObject child) => _share;

  /// Whether it opens, or shuts.
  bool open = false;

  @override
  double restsAt(double Function(RenderBox child) of) => switch (child) {
    final child? when open => of(child),
    _ => 0,
  };

  // How far what is in the room is drawn over its place.
  double get _lift {
    // A single row of a block shows its middle first: its words are there
    // before the room is as high as the row.
    final row = _from == 0 && _ground != null && full <= _oneRow;
    final from = row ? 0.5 : _from;
    return from == 0 ? 0 : full * (_share - 1) * from;
  }

  static const double _oneRow = 72;

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (_lift != 0) transform.translateByDouble(0, _lift, 0, 1);
  }

  /// The height of what is in the room.
  double full = 0;

  /// The room as it was last asked for.
  double get held => full * _share + _owed;

  // What opens or fades shows through a mask of its own, which the canvas at
  // hand cannot hold once something in it brings a layer.
  @override
  bool get alwaysNeedsCompositing =>
      _share > 0 && (_share < 1 || _strength < 1);

  void stand({
    required double share,
    required double owed,
    required double strength,
  }) {
    final took = alwaysNeedsCompositing;
    if (share != _share || owed != _owed) {
      _share = share;
      _owed = owed;
      markNeedsLayout();
    }
    if (strength != _strength) {
      _strength = strength;
      markNeedsPaint();
    }
    if (took != alwaysNeedsCompositing) markNeedsCompositingBitsUpdate();
  }

  Size _sized(BoxConstraints constraints, Size child) =>
      constraints.constrain(Size(child.width, child.height * _share + _owed));

  BoxConstraints _inner(BoxConstraints constraints) => BoxConstraints(
    minWidth: constraints.minWidth,
    maxWidth: constraints.maxWidth,
  );

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.constrain(Size(constraints.minWidth, 0));
      return;
    }
    child.layout(_inner(constraints), parentUsesSize: true);
    // Its lines are looked up once for a way.
    if (_share == 0 || _share == 1 || _had != child.size) _wholes = null;
    _had = child.size;
    full = child.size.height;
    size = _sized(constraints, child.size);
  }

  Size? _had;

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) => _sized(
    constraints,
    child?.getDryLayout(_inner(constraints)) ?? Size(constraints.minWidth, 0),
  );

  @override
  double computeMinIntrinsicHeight(double width) =>
      super.computeMinIntrinsicHeight(width) * _share + _owed;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      super.computeMaxIntrinsicHeight(width) * _share + _owed;

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      _share == 0 ? null : super.computeDistanceToActualBaseline(baseline);

  // What is in the room shows line by line and thing by thing, each once there
  // is room for all of it.
  CloudyWholes? _wholes;

  void _paintWholes(PaintingContext context, Offset offset, double room) =>
      (_wholes ??= CloudyWholes.of(child!)).paint(
        context,
        offset + Offset(0, _lift),
        this,
        super.paint,
        from: -_lift,
        to: room - _lift,
        // A row that opens to both sides is there as soon as its words fit.
        slow: _lift == 0 || _from == 1,
      );

  // How much of it all shows where nothing travels.
  double get _shown =>
      Curves.easeInOut.transform(((_strength - 0.1) / 0.7).clamp(0.0, 1.0));

  @override
  bool paintsChild(RenderBox child) => _share > 0;

  @override
  Rect? describeApproximatePaintClip(RenderObject child) =>
      _share < 1 ? Offset.zero & size : null;

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      _share > 0 &&
      result.addWithPaintOffset(
        offset: Offset(0, _lift),
        position: position,
        hitTest: (result, at) => super.hitTestChildren(result, position: at),
      );

  // The ground gives way to the rows' own near the end, and the cuts between
  // them come up as it does.
  double get _under => 1 - math.pow(_share, 8).toDouble();

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_share == 0) return;
    if (_solid case final solid?) return _paintSolid(context, offset, solid);
    final room = Rect.fromLTWH(
      0,
      0,
      size.width,
      _share == 1 ? size.height : math.min(size.height, full * _share),
    );
    if (_ground case final ground? when _share < 1 || _shown < 1) {
      final under = _share < 1 ? _under : 1 - _shown;
      context.canvas.drawRRect(
        ground.corners.toRRect(room.shift(offset)),
        Paint()..color = ground.fill.withValues(alpha: ground.fill.a * under),
      );
    }
    if (_share == 1) {
      return cloudyPaintFaded(context, offset, this, _shown, super.paint);
    }
    if (_corners case final corners?) {
      context.pushClipRRect(
        needsCompositing,
        offset,
        room,
        corners.toRRect(room),
        (context, offset) => super.paint(context, offset + Offset(0, _lift)),
      );
      return;
    }
    _paintWholes(context, offset, room.height);
  }

  // The ground is as large as the room, whatever of the child has room in it.
  // Where nothing travels, both fade.
  void _paintSolid(
    PaintingContext context,
    Offset offset,
    CloudyTintRun ground,
  ) {
    final room = Offset.zero & size;
    if (room.isEmpty) return;
    cloudyPaintFaded(context, offset, this, _share == 1 ? _strength : 1, (
      context,
      offset,
    ) {
      final shown = math.min(size.height, full * _share);
      // It comes with the first words on it, or it would be an empty bar. One
      // of several that open as one follows the ground over it at once.
      final seen = _share == 1 || _from != 0
          ? 1.0
          : (_wholes ??= CloudyWholes.of(child!)).firstSeen(shown);
      context.canvas.drawRRect(
        (_corners ?? BorderRadius.zero).toRRect(room.shift(offset)),
        Paint()..color = ground.now.withValues(alpha: ground.now.a * seen),
      );
      if (_share == 1) return super.paint(context, offset);
      _paintWholes(context, offset, shown);
    });
  }
}
