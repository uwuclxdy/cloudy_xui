// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A guard for a control whose place can change under a finger: a tap counts
// only once the control has stood still in sight for a while.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/src/hit_area.dart' show RenderCloudyHitAreaRouter;
import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Takes no tap for its [child] until that has stood still, in sight, for
/// [after]. Internal: an app's own press that no finger may make unseen takes
/// the seen family, all three pieces: a `CloudySeenScope` round it, a
/// `CloudySeenTarget` round what the press decides about, and a
/// `CloudySeenGate` round the control.
///
/// ```dart
/// CloudyTapGuard(
///   key: ValueKey(request.id),
///   child: AllowButton(onPressed: () => allow(request)),
/// )
/// ```
///
/// Its place is what a person sees of it on the screen. Whatever changes that
/// starts the wait again: its own way, a list that scrolls, a page or a menu
/// that lay over it, the app coming back to the front. A tap in the meantime
/// does nothing, not on the control and not on what lies under it, while a
/// drag that starts there still scrolls. Nothing about its look changes.
///
/// Give it a key with the id of what the control acts on, so that another
/// request in the same place starts the wait again too.
///
/// It guards the finger and the mouse. A key press and a screen reader act on
/// what has the focus, wherever that stands, and are not held back; a control
/// that must not take those either asks [stands] first.
class CloudyTapGuard extends StatefulWidget {
  /// Guards [child].
  const CloudyTapGuard({
    required this.child,
    super.key,
    this.holds = false,
    this.after = const Duration(milliseconds: 500),
  }) : _words = null,
       _onEarly = null;

  @internal
  /// Guards [child], which answers `words`: it takes no tap until all of those
  /// have been in sight as long as it has. `onEarly` hears true on a tap that
  /// came too early, and false once one goes through. Internal.
  const CloudyTapGuard.telling({
    required this.child,
    required ValueChanged<bool> this._onEarly,
    super.key,
    this._words,
    this.holds = false,
  }) : after = const Duration(milliseconds: 500);

  final CloudyTapGuardWords? _words;
  final ValueChanged<bool>? _onEarly;

  /// The control, or several that stand together.
  final Widget child;

  /// Whether it takes no tap for now, however still it stands. The wait begins
  /// once that is over.
  final bool holds;

  /// How long it has to have stood still.
  final Duration after;

  /// Whether the one around [context] takes a tap now.
  static bool stands(BuildContext context) {
    final guard = context.findAncestorStateOfType<_CloudyTapGuardState>();
    if (guard == null) return true;
    guard._look();
    return guard._own.stood;
  }

  @internal
  /// Whether the one around [context] takes a press now that no finger made:
  /// its words have to have been in sight for it as long as for a finger. One
  /// that comes too early is heard as a finger's is. Internal.
  static bool takes(BuildContext context) {
    final guard = context.findAncestorStateOfType<_CloudyTapGuardState>();
    if (guard == null) return true;
    guard._look();
    if (guard._takes()) return true;
    guard._tooEarly();
    return false;
  }

  @override
  State<CloudyTapGuard> createState() => _CloudyTapGuardState();
}

/// The words a control answers, wherever on the screen they are drawn.
/// Internal.
class CloudyTapGuardWords {
  RenderBox? _box;

  /// Theirs is [box] from now on.
  // The other half of [leave], not a property.
  // ignore: use_setters_to_change_properties
  void enter(RenderBox box) => _box = box;

  /// [box] draws them no more.
  void leave(RenderBox box) {
    if (identical(box, _box)) _box = null;
  }

  /// Whether all of them are on the screen, uncut.
  bool get inSight => !_seen.isEmpty;

  // Where they are; empty while some of them is cut.
  Rect get _seen {
    final box = _box;
    if (box == null) return Rect.zero;
    final all = _sightOf(box, cut: false);
    var seen = _sightOf(box);
    // The screen's edge and the keyboard cut them too.
    if (box.owner?.rootNode case RenderView(:final flutterView)) {
      final Size(:width, :height) = flutterView.physicalSize;
      seen = seen.intersect(
        Rect.fromLTRB(0, 0, width, height - flutterView.viewInsets.bottom),
      );
    }
    return _same(all, seen) ? all : Rect.zero;
  }

  // The place something lay over last, which is asked first: while it lies
  // there still, that is all there is to ask.
  int _last = 0;

  /// Whether something that takes a touch lies over some of them. A list that
  /// is dragged keeps the touches from all that stands in it. That is a cover
  /// too, but not with [page], the box of the page they stand on.
  bool covered(int view, {RenderObject? page}) {
    final box = _box;
    if (box == null || !box.attached || !box.hasSize) return true;
    final across = math.max(1, (box.size.width / 48).ceil());
    final down = math.max(1, (box.size.height / 12).ceil());
    for (var i = 0; i < across * down; i++) {
      final at = (_last + i) % (across * down);
      final hits = _hitsAt(
        box.localToGlobal(
          Offset(
            (at % across + 0.5) / across * box.size.width,
            (at ~/ across + 0.5) / down * box.size.height,
          ),
        ),
        view,
      );
      if (hits.any((target) => _within(target, box))) continue;
      final top = page == null
          ? null
          : hits.where((target) => _within(target, page)).firstOrNull;
      if (top != null && _within(box, top)) continue;
      _last = at;
      return true;
    }
    return false;
  }

  /// Whether a finger at [place] comes to [box] or to something in it.
  static bool reaches(RenderObject box, Offset place, int view) =>
      _hitsAt(place, view).any((target) => _within(target, box));

  static List<HitTestTarget> _hitsAt(Offset place, int view) {
    final hit = HitTestResult();
    // One of these may run inside another.
    final looked = RenderCloudyHitAreaRouter.looksOnly;
    RenderCloudyHitAreaRouter.looksOnly = true;
    try {
      WidgetsBinding.instance.hitTestInView(hit, place, view);
    } finally {
      RenderCloudyHitAreaRouter.looksOnly = looked;
    }
    return [for (final entry in hit.path) entry.target];
  }

  static bool _within(Object target, Object box) {
    Object? at = target;
    while (at is RenderObject && !identical(at, box)) {
      at = at.parent;
    }
    return identical(at, box);
  }
}

/// How long a place on the screen has been the same.
class _Stand {
  _Stand(this._onStood);

  final VoidCallback _onStood;

  // Where it was when the wait began.
  Rect? _seen;
  Timer? _wait;

  /// Whether that is long enough.
  bool stood = false;

  /// Whether it is in sight, for however long.
  bool get stands => _seen != null;

  void unsettle() {
    _wait?.cancel();
    _wait = null;
    _seen = null;
    stood = false;
  }

  /// It is at [seen] now, out of sight when that is empty.
  void look(Rect seen, Duration after) {
    if (seen.isEmpty) return unsettle();
    final before = _seen;
    if (before != null && _same(before, seen)) return;
    unsettle();
    _seen = seen;
    _wait = Timer(after, () {
      stood = true;
      _onStood();
    });
  }
}

// Half a pixel, against the tail of a spring that no eye sees.
bool _same(Rect a, Rect b) =>
    (a.left - b.left).abs() < 0.5 &&
    (a.top - b.top).abs() < 0.5 &&
    (a.right - b.right).abs() < 0.5 &&
    (a.bottom - b.bottom).abs() < 0.5;

/// What a person sees of [box], on the screen; empty when that is nothing. With
/// [cut] off, where all of it would lie.
Rect _sightOf(RenderBox box, {bool cut = true}) {
  if (!box.attached || !box.hasSize) return Rect.zero;
  var rect = Offset.zero & box.size;
  RenderObject child = box;
  for (var up = child.parent; up != null; child = up, up = up.parent) {
    if (!up.paintsChild(child)) return Rect.zero;
    final way = Matrix4.identity();
    up.applyPaintTransform(child, way);
    rect = MatrixUtils.transformRect(way, rect);
    final clip = cut ? up.describeApproximatePaintClip(child) : null;
    if (clip != null) rect = rect.intersect(clip);
    if (rect.width <= 0 || rect.height <= 0) return Rect.zero;
  }
  return rect;
}

class _CloudyTapGuardState extends State<CloudyTapGuard> {
  final GlobalKey _guard = GlobalKey(debugLabel: 'CloudyTapGuard');
  late final AppLifecycleListener _app;

  late final _Stand _own = _Stand(_calm);
  late final _Stand _read = _Stand(_calm);
  // Whether something lies over the words, once somebody has asked since the
  // last frame.
  bool? _covered;
  bool _current = true;
  bool _shown = true;

  @override
  void initState() {
    super.initState();
    _app = AppLifecycleListener(onHide: _unsettle, onShow: _unsettle);
    _watch();
  }

  @override
  void didUpdateWidget(CloudyTapGuard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.after != widget.after) _unsettle();
  }

  @override
  void dispose() {
    _app.dispose();
    _unsettle();
    _said?.cancel();
    super.dispose();
  }

  bool get _stood => _own.stood && (widget._words == null || _read.stood);

  // Whether a finger that lands now presses the control.
  bool _takes() {
    if (!_stood) return false;
    final words = widget._words;
    if (words == null) return true;
    if (_covered case final covered?) return !covered;
    // Until that is known, for a look that comes back here.
    _covered = true;
    return !(_covered = words.covered(View.of(context).viewId));
  }

  // Since when it has been said that a tap came too early.
  Timer? _said;
  bool _tells = false;
  static const Duration _least = Duration(milliseconds: 300);

  void _tooEarly() {
    final tell = widget._onEarly;
    if (tell == null) return;
    // What lay over the words has to leave them in sight for a while.
    if (_stood && !_takes()) _read.unsettle();
    _said?.cancel();
    _said = Timer(_least, _calm);
    _tells = true;
    tell(true);
  }

  void _calm() {
    if (!_tells || !_stood || (_said?.isActive ?? false)) return;
    _tells = false;
    widget._onEarly?.call(false);
  }

  // Nothing moves on the screen without a frame, so a look after each one that
  // is drawn anyway misses no change and asks for none.
  void _watch() {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _look();
      _watch();
    });
  }

  void _unsettle() {
    _own.unsettle();
    _read.unsettle();
    _over?.cancel();
    _over = null;
  }

  void _look() {
    _covered = null;
    final render = _guard.currentContext?.findRenderObject();
    if (render is! RenderBox || widget.holds || !_current || !_shown) {
      return _unsettle();
    }
    _own.look(_sightOf(render), widget.after);
    final words = widget._words;
    if (words == null) return;
    final seen = words._seen;
    // What lies over them hides them as an edge does, so no wait begins there.
    if (seen.isEmpty || !_read.stands && _liesUnder(words)) {
      return _read.unsettle();
    }
    _read.look(seen, widget.after);
    _over ??= Timer(_often, () {
      _over = null;
      if (_liesUnder(words)) _read.unsettle();
    });
  }

  // Runs after a frame, which may have brought something over the words. Asked
  // in every frame, ten requests in a list cost ten times the rest of an empty
  // one (3.7 ms against 0.35 in debug, measured 2026-12-25), and what lies
  // there for less than this takes nobody's reading away.
  Timer? _over;
  static const Duration _often = Duration(milliseconds: 100);

  bool _liesUnder(CloudyTapGuardWords words) => words.covered(
    View.of(context).viewId,
    page: ModalRoute.of(context)?.subtreeContext?.findRenderObject(),
  );

  @override
  Widget build(BuildContext context) {
    // Read by the look after this frame.
    _current = ModalRoute.isCurrentOf(context) ?? true;
    _shown = Visibility.of(context);
    return _Guard(
      key: _guard,
      takes: _takes,
      onEarly: _tooEarly,
      child: widget.child,
    );
  }
}

class _Guard extends SingleChildRenderObjectWidget {
  const _Guard({
    required this.takes,
    required this.onEarly,
    required super.child,
    super.key,
  });

  final bool Function() takes;
  final VoidCallback onEarly;

  // The two are the state's own, which the box never outlives.
  @override
  _RenderGuard createRenderObject(BuildContext context) =>
      _RenderGuard(takes, onEarly);
}

class _RenderGuard extends RenderProxyBox {
  _RenderGuard(this._takes, this._onEarly);

  final bool Function() _takes;
  final VoidCallback _onEarly;

  // Wins a tap that comes too early, so no row under it takes it either.
  late final TapGestureRecognizer _early = TapGestureRecognizer(
    debugOwner: this,
  );

  @override
  void dispose() {
    _early.dispose();
    super.dispose();
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!size.contains(position)) return false;
    if (_takes()) return super.hitTest(result, position: position);
    result.add(_EarlyEntry(this, position));
    return true;
  }

  @override
  void handleEvent(PointerEvent event, BoxHitTestEntry entry) {
    if (event is! PointerDownEvent) return;
    // It also takes the tap on a control that is off.
    _early
      ..onTap = entry is _EarlyEntry ? _onEarly : () {}
      ..addPointer(event);
  }
}

class _EarlyEntry extends BoxHitTestEntry {
  _EarlyEntry(super.target, super.localPosition);
}
