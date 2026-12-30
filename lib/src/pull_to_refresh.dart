// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Pull down at the top of a list to read it anew.
//
// The finger's way comes from the scroll view itself: its physics hand every
// step of a drag to the pull first, so the list and the room over it never
// both move for one step. The room is a shift of the painted list; no row is
// laid out for it, nor for the gaps that open between them while a finger
// pulls.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/src/fade.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/haptics.dart';
import 'package:cloudy_xui/src/list_end.dart';
import 'package:cloudy_xui/src/mark_drawing.dart';
import 'package:cloudy_xui/src/native_bar.dart' show cloudyUnderBar;
import 'package:cloudy_xui/src/plain_marks.dart';
import 'package:cloudy_xui/src/press.dart' show cloudyReaderTap;
import 'package:cloudy_xui/src/reduce_motion.dart' show cloudyReduceMotion;
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Lets a finger pull the scroll view in [child] down to read it anew.
///
/// ```dart
/// CloudyPullToRefresh(
///   onRefresh: sessions.read, // true when it worked
///   child: CloudyGlideList<Session>(
///     items: sessions.all,
///     idOf: (session) => session.id,
///     builder: (context, session) => SessionRow(session),
///   ),
/// )
/// ```
///
/// The content goes down with the finger and a mark comes in the room over it,
/// Caret or an arrow; once it jumps up, letting go calls [onRefresh]. The room
/// stays until its future ends, says for a moment whether it worked, and
/// closes; a second pull in the meantime does nothing. Why it did not work is
/// the app's to say.
///
/// On iOS and Android a tick says that letting go would start it, another that
/// it no longer would, and a light impact that it has started.
///
/// It works round any scroll view that scrolls down, one that has less than a
/// screen included. A mouse and a keyboard cannot pull, so an app for them
/// has a button too; a screen reader finds one over the list.
class CloudyPullToRefresh extends StatefulWidget {
  /// Pulls [child].
  const CloudyPullToRefresh({
    required this.onRefresh,
    required this.child,
    super.key,
    this.label = 'Refresh', // PLACEHOLDER(copy)
    this.busyLabel = 'Refreshing', // PLACEHOLDER(copy)
  });

  /// Reads the content anew and answers whether it worked; the room stays open
  /// until then. An error counts as not worked and goes on to the app's own
  /// error handling.
  final Future<bool> Function() onRefresh;

  /// Holds the scroll view.
  final Widget child;

  /// What a screen reader calls the button.
  final String label;

  /// What a screen reader says while it runs.
  final String busyLabel;

  @override
  State<CloudyPullToRefresh> createState() => _CloudyPullToRefreshState();
}

class _CloudyPullToRefreshState extends State<CloudyPullToRefresh>
    with TickerProviderStateMixin {
  static double _whole() => 1;

  // How far the room over the list is open.
  late final CloudyGlide _room = CloudyGlide(vsync: this);
  late final ValueNotifier<CloudyPull> _pull = ValueNotifier(
    const CloudyPull(CloudyPullPhase.pulling, 0),
  );
  final Expando<bool> _ours = Expando();

  // How far the mark has jumped up because letting go would start it, and how
  // far it has gone over to its own size since it runs.
  late final CloudyGlide _jump = CloudyGlide(vsync: this);
  late final CloudyGlide _runs = CloudyGlide(vsync: this);
  late final Listenable _sizes = Listenable.merge([_room, _jump, _runs]);

  // Small as it comes, a little larger with every bit of the pull, and all at
  // once a good deal larger than it will be as it runs.
  static const double _least = 0.6;
  static const double _grows = 0.2;
  static const double _jumps = 0.5;

  double _size() {
    final room = _room.value;
    final pulled = _least + _grows * (room / open).clamp(0.0, 1.0);
    final size = pulled + (1 - pulled) * _runs.value + _jumps * _jump.value;
    // No larger than its room: the list's edge never cuts a piece off it.
    return math.min(size, math.max(0, room - 4) / _edge);
  }

  // The mark's own size, the text size in it.
  double _edge = _place;

  CloudyPullPhase _phase = CloudyPullPhase.pulling;
  int _fingers = 0;

  // The list a finger drags now.
  ScrollMetrics? _dragged;
  bool _shown = false;
  // Until the room closes after it has run.
  Timer? _says;

  /// The room that arms it and stays open while it runs.
  static const double open = CloudyControls.hit;

  // A finger faster than this has a direction, in px a second.
  static const double _flick = 300;

  // The drawing's place at the usual text size.
  static const double _place = 24;

  // Past that the room gives less and less.
  static const double _more = 40;

  static double _roomFor(double pulled) => pulled <= open
      ? pulled
      : open + _more * (1 - math.exp((open - pulled) / (2 * _more)));

  static double _pulledFor(double room) => room <= open
      ? room
      : open - 2 * _more * math.log(math.max(0.01, 1 - (room - open) / _more));

  bool get _busy => _phase == CloudyPullPhase.running;

  @override
  void initState() {
    super.initState();
    _room.addListener(_onRoom);
  }

  // Kept, so that a turn of the pull builds no scroll view again.
  late ScrollBehavior _behavior;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final around = CloudyListEnds.behaviorOf(context);
    _behavior = around.copyWith(
      physics: _PullPhysics(this, parent: around.getScrollPhysics(context)),
    );
  }

  // The list whose rows a pull parts, whether a finger does so now, and how
  // much farther apart they stand than its pull has them.
  CloudyEnd? _list;
  bool _parts = false;
  late final CloudyGlide _left = CloudyGlide(vsync: this)
    ..addListener(_onParted);

  double get _parted =>
      _parts && !cloudyReduceMotion(context) && cloudyRefreshParts(context)
      ? cloudyFirstGap(_room.value)
      : 0;

  void _onParted() => _list?.pulled = math.max(0, _parted + _left.value);

  // Whoever has the gaps now goes on from where they stand.
  void _part({required bool on}) {
    if (on == _parts) return;
    final stood = _list?.pulled ?? 0;
    _parts = on;
    _left
      ..hold(stood - _parted)
      ..go(context, 0);
  }

  @override
  void dispose() {
    _says?.cancel();
    _list?.pulled = 0;
    _jump.dispose();
    _runs.dispose();
    _left.dispose();
    _room.dispose();
    _pull.dispose();
    super.dispose();
  }

  void _onRoom() {
    _onParted();
    if (_phase == CloudyPullPhase.closing && _room.value <= 0) {
      _turnTo(CloudyPullPhase.pulling);
    }
    _tell();
    final shown = _room.value > 0 || _phase != CloudyPullPhase.pulling;
    if (shown != _shown) setState(() => _shown = shown);
  }

  // Only the drawing hears a frame of the finger.
  void _tell() => _pull.value = CloudyPull(_phase, _room.value / open);

  void _turnTo(CloudyPullPhase phase) {
    if (phase == _phase) return;
    setState(() => _phase = phase);
    _tell();
    switch (phase) {
      case CloudyPullPhase.armed:
        _jump.go(context, 1, spring: CloudyMotion.fingerUp);
      case CloudyPullPhase.running:
        _jump.go(context, 0);
        _runs.go(context, 1);
      case CloudyPullPhase.pulling:
        _jump.go(context, 0);
        // The room is shut, or a new pull holds what is left of the last one.
        if (_room.value <= 0) _runs.hold(0);
        _runs.go(context, 0);
      case _:
        break;
    }
  }

  /// Whether the room stands open for a refresh that runs or has just run.
  bool get _stays => switch (_phase) {
    CloudyPullPhase.running ||
    CloudyPullPhase.succeeded ||
    CloudyPullPhase.failed => true,
    _ => false,
  };

  // The scroll view of this pull: the outermost one that scrolls down, never
  // one that lies in a row of it.
  bool _isOurs(ScrollMetrics metrics) {
    if (metrics is! ScrollPosition ||
        metrics.axisDirection != AxisDirection.down) {
      return false;
    }
    return _ours[metrics] ??= identical(
      metrics.context.storageContext.findAncestorStateOfType<ScrollableState>(),
      context.findAncestorStateOfType<ScrollableState>(),
    );
  }

  /// Takes what a step of the finger does to the room, and answers what is left
  /// for the list.
  double _drag(ScrollMetrics list, double step) {
    _dragged = list;
    final end = CloudyEnd.of((list as ScrollPosition).context);
    // Another list under the same refresh leaves the last one's rows shut.
    if (end != _list) _list?.pulled = 0;
    _list = end;
    if (step > 0) {
      final over = math.min(step, math.max<double>(0, list.extentBefore));
      final pull = step - over;
      if (pull > 0) _open(pull);
      return over;
    }
    final room = _room.value;
    if (room <= 0) return step;
    final pulled = _pulledFor(room);
    final taken = math.min(pulled, -step);
    _open(-taken);
    return step + taken;
  }

  void _open(double by) {
    // A pull while the last room still closes is a new pull.
    if (_phase == CloudyPullPhase.closing && by > 0) {
      _turnTo(CloudyPullPhase.pulling);
    }
    if (by > 0 && !_stays) _part(on: true);
    final room = _roomFor(math.max(0, _pulledFor(_room.value) + by));
    _room.hold(_stays ? math.min(room, open) : room);
    if (_stays || _phase == CloudyPullPhase.closing) return;
    final armed = room >= open;
    if (armed == (_phase == CloudyPullPhase.armed)) return;
    cloudySelectionTick(context);
    _turnTo(armed ? CloudyPullPhase.armed : CloudyPullPhase.pulling);
  }

  /// Lets the room go at the [speed] the finger had, down being more.
  void _letGo(double speed) {
    _dragged = null;
    _part(on: false);
    switch (_phase) {
      case CloudyPullPhase.armed:
        cloudyStopImpact(context);
        unawaited(_start(speed));
      case CloudyPullPhase.running ||
          CloudyPullPhase.succeeded ||
          CloudyPullPhase.failed:
        final stays = speed.abs() > _flick ? speed > 0 : _room.value > open / 2;
        _room.go(context, stays ? open : 0, speed: speed);
      case CloudyPullPhase.pulling || CloudyPullPhase.closing:
        _room.go(context, 0, speed: math.min(speed, 0));
    }
  }

  Future<void> _start([double speed = 0]) async {
    if (_busy) return;
    _says?.cancel();
    _turnTo(CloudyPullPhase.running);
    _room.go(context, open, speed: speed);
    var worked = false;
    try {
      worked = await widget.onRefresh();
    } finally {
      if (mounted) {
        _turnTo(worked ? CloudyPullPhase.succeeded : CloudyPullPhase.failed);
        _says = Timer(
          worked ? CloudyMotion.worked : CloudyMotion.notWorked,
          _close,
        );
      }
    }
  }

  // What a finger holds stays under it: the room closes once it is gone.
  void _close() {
    _says?.cancel();
    _says = null;
    _turnTo(CloudyPullPhase.closing);
    if (_fingers == 0) _room.go(context, 0);
    _onRoom();
  }

  void _fingerDown() {
    _fingers++;
    if (_phase == CloudyPullPhase.failed) _close();
    if (_room.moving) _room.hold(_room.value);
  }

  void _fingerUp() {
    _fingers = math.max(0, _fingers - 1);
    if (_fingers > 0) return;
    // A drag lets go through the list, which knows its speed and hears of it in
    // this same event. A list that was taken away under the finger never says
    // so: nothing starts then.
    scheduleMicrotask(() {
      if (!mounted || _fingers > 0) return;
      _dragged = null;
      _part(on: false);
      if (_phase == CloudyPullPhase.armed) _turnTo(CloudyPullPhase.pulling);
      if (_room.value <= 0 || _room.moving) return;
      _room.go(context, _stays ? open : 0);
    });
  }

  @override
  Widget build(BuildContext context) {
    final edge = _edge = MediaQuery.textScalerOf(context)
        .clamp(maxScaleFactor: 1.6)
        .scale(_place);
    return Listener(
      onPointerDown: (_) => _fingerDown(),
      onPointerUp: (_) => _fingerUp(),
      onPointerCancel: (_) => _fingerUp(),
      child: _Room(
        pull: this,
        mark: Semantics(
          container: true,
          button: !_busy,
          liveRegion: _busy,
          label: _busy ? widget.busyLabel : widget.label,
          onTap: cloudyReaderTap(_busy ? null : _start),
          child: ExcludeSemantics(
            child: Center(
              child: !_shown
                  ? null
                  : RepaintBoundary(
                      child: CloudyFade(
                        on: _sizes,
                        shows: _whole,
                        scale: _size,
                        child: SizedBox.square(
                          dimension: edge,
                          child: CloudyDrawingCross(
                            hand: CloudyMarkDrawing.maybeOf(context)?.pull,
                            draw: (context, draws) =>
                                draws?.call(context, _pull, edge) ??
                                CloudyPlainPull(pull: _pull, size: edge),
                          ),
                        ),
                      ),
                    ),
            ),
          ),
        ),
        list: RepaintBoundary(
          child: CloudyListEnds(
            child: ScrollConfiguration(
              behavior: _behavior,
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Hands a finger's way at the top of the list to the pull.
class _PullPhysics extends ScrollPhysics {
  const _PullPhysics(this.pull, {super.parent});

  final _CloudyPullToRefreshState pull;

  @override
  _PullPhysics applyTo(ScrollPhysics? ancestor) =>
      _PullPhysics(pull, parent: buildParent(ancestor));

  // A list that has less than a screen is pulled too.
  @override
  bool shouldAcceptUserOffset(ScrollMetrics position) =>
      pull._isOurs(position) || super.shouldAcceptUserOffset(position);

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) {
    if (!pull.mounted || !pull._isOurs(position)) {
      return super.applyPhysicsToUserOffset(position, offset);
    }
    final left = pull._drag(position, offset);
    return left == 0 ? 0 : super.applyPhysicsToUserOffset(position, left);
  }

  // A drag ends in here, with the finger's speed; the list moves on by itself
  // only when no room is open.
  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    // A list also asks while it is laid out, when its content has changed.
    final laysOut =
        SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks;
    // The list hears that a finger has let go also where the refresh keeps it.
    final own = super.createBallisticSimulation(position, velocity);
    if (!pull.mounted || laysOut || !identical(pull._dragged, position)) {
      return own;
    }
    if (pull._room.value > 0) {
      final flungUp =
          velocity > _CloudyPullToRefreshState._flick &&
          pull._phase != CloudyPullPhase.armed;
      if (!flungUp) {
        pull._letGo(-velocity);
        if (!position.outOfRange) return null;
      } else {
        // The list takes the speed on, and the rest of the room closes with it.
        pull._room.go(pull.context, 0);
      }
    }
    pull._dragged = null;
    return own;
  }
}

enum _Slot { mark, list }

/// The list, moved down by the room, and the mark in that room.
class _Room extends SlottedMultiChildRenderObjectWidget<_Slot, RenderBox> {
  const _Room({required this.pull, required this.mark, required this.list});

  final _CloudyPullToRefreshState pull;
  final Widget mark;
  final Widget list;

  @override
  Iterable<_Slot> get slots => _Slot.values;

  @override
  Widget childForSlot(_Slot slot) => switch (slot) {
    _Slot.mark => mark,
    _Slot.list => list,
  };

  @override
  _RenderRoom createRenderObject(BuildContext context) => _RenderRoom(pull);
}

class _RenderRoom extends RenderBox
    with SlottedContainerRenderObjectMixin<_Slot, RenderBox> {
  _RenderRoom(this._pull);

  final _CloudyPullToRefreshState _pull;
  late final Listenable _moves = Listenable.merge([_pull._room, _pull._left]);

  RenderBox get _mark => childForSlot(_Slot.mark)!;
  RenderBox get _list => childForSlot(_Slot.list)!;

  // The button a screen reader finds comes before the list.
  @override
  Iterable<RenderBox> get children => [
    for (final slot in _Slot.values) ?childForSlot(slot),
  ];

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _moves.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _moves.removeListener(markNeedsPaint);
    super.detach();
  }

  static const double _height = _CloudyPullToRefreshState.open;

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _list.getDryLayout(constraints);

  @override
  void performLayout() {
    _list.layout(constraints, parentUsesSize: true);
    size = constraints.constrain(_list.size);
    _mark.layout(BoxConstraints.tight(Size(size.width, _height)));
  }

  double get _down => math.max(0, _pull._room.value);

  // The first row stays behind the room's edge, and the list's window with it,
  // which would cut it off there.
  double get _listAt => math.max(0, _down - (_pull._list?.lag ?? 0));

  // The mark is painted in the middle of the room; its button for a screen
  // reader stands at the list's top, where there is always something to find.
  // Both clear of a bar that lies over the list.
  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final y = identical(child, _list) ? _listAt : cloudyUnderBar(this);
    transform.translateByDouble(0, y, 0, 1);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintOffset(
        offset: Offset(0, _listAt),
        position: position,
        hitTest: (result, at) => _list.hitTest(result, position: at),
      );

  @override
  Rect? describeApproximatePaintClip(RenderObject child) =>
      _down > 0 ? Offset.zero & size : null;

  final LayerHandle<ClipRectLayer> _clip = LayerHandle<ClipRectLayer>();

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final down = _down;
    if (down == 0) {
      _clip.layer = null;
      context.paintChild(_list, offset);
      return;
    }
    final mark = cloudyUnderBar(this) + (down - _height) / 2;
    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      (context, offset) => context
        ..paintChild(_mark, offset + Offset(0, mark))
        ..paintChild(_list, offset + Offset(0, _listAt)),
      oldLayer: _clip.layer,
    );
  }
}
