// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Whose a finger is that goes sideways over something that scrolls up and
// down: a row with actions, pages, a side menu or a knob in a list. The first
// few px say it soon enough for a quick push, but a thumb that sets out to
// scroll may slip as far. So the drag begins on them and is looked at once
// more: if the finger has gone up or down since, it is given to the list.
// Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// A sideways drag that lets go of a finger that means to scroll. Internal.
mixin CloudySideways on HorizontalDragGestureRecognizer {
  int? _pointer;
  Offset _down = Offset.zero;

  // How far the finger had gone one move before.
  Offset _was = Offset.zero;

  // How far it had gone where the drag began; null while there is none and
  // once it is sure.
  Offset? _begun;

  // Where the finger was and when, until it is known whose it is: a list that
  // is given a quick one late reads its speed off all of its way.
  final List<(Duration, Offset)> _path = [];

  // So far it goes on before the second look, and so far up or down counts as
  // a scroll where it lifts sooner.
  static const double _look = 12;
  static const double _short = 4;

  /// Where the finger landed, before the drag met the threshold.
  Offset get down => _down;

  /// How far the finger has gone.
  Offset get way => _way;
  Offset _way = Offset.zero;

  /// Whether the finger was taken away: by the system, or because it means to
  /// scroll. Nothing may come of the drag then.
  bool cancelled = false;

  /// Whether the finger has gone on sideways after its first px.
  bool get isSure => _begun == null;

  /// Runs once a drag that has begun is sure.
  VoidCallback? onSure;

  /// The list that a finger at [place] scrolls.
  ScrollPosition? listAt(Offset place);

  /// Whether the motion is mostly sideways.
  bool get sideways => globalDistanceMoved.abs() > _way.dy.abs();

  /// Hands [takes] on, which says whether the drag begins now.
  bool begins(PointerDeviceKind kind, {required bool takes}) {
    if (takes) {
      final (from, to) = (_was.dx.abs(), _way.dx.abs());
      final at = computeHitSlop(kind, gestureSettings).clamp(0.0, to);
      _begun = at <= from
          ? _was
          : Offset.lerp(_was, _way, (at - from) / (to - from));
    }
    return takes;
  }

  @override
  void addAllowedPointer(PointerDownEvent event) {
    if (_pointer != null) return;
    _pointer = event.pointer;
    _down = event.position;
    _way = _was = Offset.zero;
    _path
      ..clear()
      ..add((event.timeStamp, event.position));
    _begun = null;
    cancelled = false;
    super.addAllowedPointer(event);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent) {
      _was = _way;
      _way = event.position - _down;
      if (_path.isNotEmpty) _path.add((event.timeStamp, event.position));
    }
    if (event is PointerCancelEvent ||
        event is PointerUpEvent && _scrolled(event, after: _short) != null) {
      cancelled = true;
    }
    super.handleEvent(event);
    if (event is PointerMoveEvent) _lookAgain(event);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    _pointer = null;
    _begun = null;
    super.didStopTrackingLastPointer(pointer);
  }

  Offset get _since => _way - (_begun ?? _way);

  // The list that the finger means to scroll; null where it means the drag, or
  // there is none that such a pointer scrolls.
  ScrollPosition? _scrolled(PointerEvent event, {required double after}) {
    if (_since.distance < after || _since.dy.abs() <= _since.dx.abs()) {
      return null;
    }
    final list = listAt(_down);
    if (list == null) return null;
    final behavior = ScrollConfiguration.of(list.context.storageContext);
    return behavior.dragDevices.contains(event.kind) ? list : null;
  }

  void _lookAgain(PointerMoveEvent event) {
    if (_begun == null || _since.distance < _look) return;
    final list = _scrolled(event, after: _look);
    final path = [..._path];
    _path.clear();
    _begun = null;
    if (list == null) return onSure?.call();
    cancelled = true;
    rejectGesture(event.pointer);
    _Handover(list).begin(event, path);
  }
}

/// Scrolls a list with a finger that something else had until now.
class _Handover {
  _Handover(this.list);

  final ScrollPosition list;
  late final VelocityTracker _speed;
  Drag? _drag;

  void begin(PointerMoveEvent event, List<(Duration, Offset)> path) {
    // One with nothing to scroll does not move, as under any finger.
    if (!list.physics.shouldAcceptUserOffset(list)) return;
    final context = list.context.storageContext;
    _speed = ScrollConfiguration.of(context)
        .velocityTrackerBuilder(context)(event);
    for (final (at, place) in path) {
      _speed.addPosition(at, place);
    }
    _drag = list.drag(
      DragStartDetails(
        sourceTimeStamp: event.timeStamp,
        globalPosition: event.position,
        kind: event.kind,
      ),
      () => _drag = null,
    );
    GestureBinding.instance.pointerRouter.addRoute(event.pointer, _hear);
  }

  void _hear(PointerEvent event) {
    if (event is PointerMoveEvent) {
      _speed.addPosition(event.timeStamp, event.position);
      final by = event.delta.dy;
      if (by == 0) return;
      return _drag?.update(
        DragUpdateDetails(
          sourceTimeStamp: event.timeStamp,
          delta: Offset(0, by),
          primaryDelta: by,
          globalPosition: event.position,
          kind: event.kind,
        ),
      );
    }
    if (event is! PointerUpEvent && event is! PointerCancelEvent) return;
    GestureBinding.instance.pointerRouter.removeRoute(event.pointer, _hear);
    if (event is PointerCancelEvent) return _drag?.cancel();
    final speed = _speed.getVelocity().pixelsPerSecond.dy;
    final most = list.physics.maxFlingVelocity;
    final thrown = speed.abs() < list.physics.minFlingVelocity
        ? 0.0
        : speed.clamp(-most, most);
    _drag?.end(
      DragEndDetails(
        velocity: Velocity(pixelsPerSecond: Offset(0, thrown)),
        primaryVelocity: thrown,
      ),
    );
  }
}

/// The list that a finger at [place] on the screen scrolls up and down: the
/// innermost one in what [context] built or round it that has something to
/// scroll, or else the innermost of all. Internal.
ScrollPosition? cloudyListAt(BuildContext context, Offset place) {
  final hit = HitTestResult();
  WidgetsBinding.instance.hitTestInView(hit, place, View.of(context).viewId);
  final under = {for (final entry in hit.path) entry.target};
  // From the outside in.
  final lists = <ScrollPosition>[];
  void add(ScrollableState list, {bool outside = false}) {
    if (axisDirectionToAxis(list.axisDirection) != Axis.vertical) return;
    outside ? lists.insert(0, list.position) : lists.add(list.position);
  }

  void look(Element at) {
    if (at case StatefulElement(:final ScrollableState state)
        when under.contains(at.findRenderObject())) {
      add(state);
    }
    at.visitChildElements(look);
  }

  context.visitChildElements(look);
  var round = context.findAncestorStateOfType<ScrollableState>();
  while (round != null) {
    add(round, outside: true);
    round = round.context.findAncestorStateOfType<ScrollableState>();
  }
  return lists.reversed
          .where((list) => list.physics.shouldAcceptUserOffset(list))
          .firstOrNull ??
      lists.lastOrNull;
}
