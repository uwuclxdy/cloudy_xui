// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// What stands over a page and stops it: the sheet, the dialog and the
// question. They share one route, which runs the package's springs and goes on
// from the place and the speed of the same thing still leaving, and one card,
// which rises from the screen's foot or grows out of the part that opened it.
// A frame of a move only paints: the scrim and the card read the route's own
// animation, and nothing is built or laid out for them. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/list_end.dart';
import 'package:cloudy_xui/src/oklab.dart';
import 'package:cloudy_xui/src/opening.dart' show CloudyCover, CloudyOpener;
import 'package:cloudy_xui/src/pushed.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/toast.dart'
    show CloudyToastHold, cloudyToastHold;
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show GestureBinding, kDoubleTapTimeout;
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter/services.dart' show PredictiveBackEvent;
import 'package:material_ui/material_ui.dart';

/// Whether the OS is Apple's, where Material's dialogs and sheets carry no
/// route label of their own (`AlertDialog`, `ModalBottomSheetRoute`).
bool get cloudyApple =>
    defaultTargetPlatform == TargetPlatform.iOS ||
    defaultTargetPlatform == TargetPlatform.macOS;

/// Where a finger had a number over the last moments, for the speed the spring
/// takes over at: the system's back gesture reports none.
class CloudyFingerTrail {
  static const Duration _window = Duration(milliseconds: 80);

  final List<(DateTime, double)> _seen = [];

  static DateTime get _now => GestureBinding.instance.samplingClock.now();

  /// The finger has the number at [at] now.
  void add(double at) => _seen.add((_now, at));

  /// Forgets the last finger.
  void clear() => _seen.clear();

  /// How fast the number moved over the last moments, per second; 0 for a
  /// finger that rested.
  double get speed {
    final now = _now;
    final seen = _seen.where((m) => now.difference(m.$1) < _window).toList();
    if (seen.length < 2) return 0;
    final took = seen.last.$1.difference(seen.first.$1).inMicroseconds / 1e6;
    return took <= 0 ? 0 : (seen.last.$2 - seen.first.$2) / took;
  }
}

/// A route that stands over the page on the scrim. Back closes it only when
/// its barrier does (a local history entry still comes first), and while it is
/// on its navigator it holds the toasts.
///
/// It runs [spring] both ways, so one that is turned round goes on from where
/// it stands. The same thing opened again while it still leaves takes the
/// leaving one's place and speed. Android's back gesture holds it at the
/// finger. Under reduced motion it fades.
mixin CloudyOverlayRouteMixin<T> on PopupRoute<T> {
  /// The id of the part it was opened from, which it grows out of; null for a
  /// card that rises from the foot of the screen.
  Object? get from;

  /// The part whose press opened it, where that is what it grows out of; null
  /// looks for one by [from] alone.
  CloudyOpener? get asked => null;

  /// The parts it can grow out of when it does not have one already.
  Iterable<CloudyOpener> get openers => switch (from) {
    null => const [],
    final from => CloudyOpener.byId(from),
  };

  /// Whether [part], in the tree and on the screen, is one to grow out of now.
  bool finds(CloudyOpener part) => true;

  /// The context it was opened from: its themes are the content's.
  BuildContext get opener;

  /// The spring it opens and closes on.
  SpringDescription get spring;

  /// What its scrim follows beside [animation]; null for nothing.
  Listenable? get alsoMoves => null;

  /// Builds its card.
  Widget buildCard(BuildContext context);

  static final List<CloudyOverlayRouteMixin<Object?>> _live = [];

  // Read as it opens and again as it leaves, never half way.
  late bool _reduces = cloudyMaybeReduceMotion(navigator!.context);

  /// Whether it is closing for good.
  bool get leaving => !isActive;

  // Where a pop found the clock, and how much was there then.
  double _leftAt = 1;
  double _leftWith = 1;

  /// How much of it is there: how far it has come, 0 to 1 and past it when a
  /// finger lets go fast, or how far it has faded in under reduced motion.
  double get share {
    final at = animation!.value;
    if (!_reduces || !leaving) return at;
    final gone = (_leftAt - at) * _echo.inMicroseconds;
    final fade = CloudyMotion.outNear.inMicroseconds;
    return math.max(0, _leftWith - gone / fade);
  }

  /// Whether it fades in place instead of moving.
  bool get fades => _reduces;

  /// How much of the scrim lies over the page, 0 to 1.
  double get dim => share.clamp(0.0, 1.0);

  // The springs decide how long a move takes; the framework only asks for a
  // length to give to what flies along (a Hero).
  static const Duration _about = Duration(milliseconds: 500);

  // A double tap's second half comes within this of the first.
  static const Duration _echo = kDoubleTapTimeout;

  @override
  Color? get barrierColor => null;

  @override
  Duration get transitionDuration => _reduces ? CloudyMotion.near : _about;

  // Under reduced motion the fade is over long before: the route stays to take
  // the second half of a double tap off the page.
  @override
  Duration get reverseTransitionDuration => _reduces ? _echo : _about;

  /// Whether this one, just opened, goes on from [old], which still leaves.
  @protected
  bool goesOnFrom(CloudyOverlayRouteMixin<Object?> old) =>
      from != null && old.from == from && old.runtimeType == runtimeType;

  /// Takes over what [old] left on the screen.
  @protected
  void takeOver(CloudyOverlayRouteMixin<Object?> old) {}

  double? _handed;

  /// Hands the finger's [speed], in whole ways a second, to the next move.
  @protected
  // It is a hand-over, gone with the move that takes it, not a property.
  // ignore: use_setters_to_change_properties
  void hand(double speed) => _handed = speed;

  @override
  AnimationController createAnimationController() {
    CloudyOverlayRouteMixin<Object?>? old;
    for (final route in _live.reversed) {
      if (route.leaving &&
          identical(route.navigator, navigator) &&
          goesOnFrom(route)) {
        old = route;
        break;
      }
    }
    final clock = AnimationController(
      value: old?.animation!.value.clamp(0.0, 1.0) ?? 0,
      duration: transitionDuration,
      reverseDuration: reverseTransitionDuration,
      debugLabel: debugLabel,
      vsync: navigator!,
      animationBehavior: AnimationBehavior.preserve,
    );
    if (old case final old?) {
      _handed = old.controller!.velocity;
      takeOver(old);
      // Gone before the next frame shows both.
      scheduleMicrotask(() {
        if (old.navigator != null) old.controller!.value = 0;
      });
    }
    return clock;
  }

  Simulation _run(double to) {
    final speed = _handed ?? controller!.velocity;
    _handed = null;
    return SpringSimulation(
      spring,
      controller!.value,
      to,
      speed,
      snapToEnd: true,
      tolerance: cloudyGlideTolerance,
    );
  }

  @override
  Simulation? createSimulation({required bool forward}) =>
      _reduces ? null : _run(forward ? 1 : 0);

  CloudyToastHold? _toasts;

  // Just opened: the tap that opened it may still be half of a double tap.
  Timer? _fresh;

  @override
  void install() {
    super.install();
    _live.add(this);
    animation!.addStatusListener(_onStatus);
    _fresh = Timer(_echo, () => _fresh = null);
    _toasts = cloudyToastHold(navigator!.context, leaving: () => leaving);
  }

  void _onStatus(AnimationStatus status) {
    if (leaving && status.isDismissed) _toasts?.release();
  }

  @override
  void dispose() {
    _live.remove(this);
    _fresh?.cancel();
    _closed?.cancel();
    animation?.removeStatusListener(_onStatus);
    _toasts?.release();
    super.dispose();
  }

  // Closing.

  @override
  RoutePopDisposition get popDisposition =>
      !barrierDismissible && !willHandlePopInternally
      ? RoutePopDisposition.doNotPop
      : super.popDisposition;

  @override
  bool didPop(T? result) {
    _leftAt = animation!.value;
    _leftWith = share.clamp(0.0, 1.0);
    if (controller!.isCompleted) {
      _reduces = cloudyMaybeReduceMotion(navigator!.context);
      controller!.reverseDuration = reverseTransitionDuration;
    }
    final popped = super.didPop(result);
    if (popped) {
      final at = _lifted;
      if (at != null) {
        _closedAt = at;
        _closed = Timer(_echo, () => _closed = null);
      }
      _toasts?.changed();
    }
    return popped;
  }

  /// A tap on the scrim; not the second half of a double tap that opened it.
  @protected
  void tapBeside() {
    if (_fresh == null) closeBeside();
  }

  /// Closes the route as a tap on the scrim does.
  @protected
  void closeBeside() => navigator?.maybePop();

  // The second half of a double tap that closed it lands within a finger's
  // reach of the first, on whatever has come into sight there.
  Offset? _lifted;
  Offset _closedAt = Offset.zero;
  Timer? _closed;

  void _lift(Offset at) {
    _lifted = at;
    SchedulerBinding.instance
      ..addPostFrameCallback((_) => _lifted = null)
      ..ensureVisualUpdate();
  }

  bool _echoes(Offset at) =>
      _closed != null && (at - _closedAt).distance <= CloudyControls.hit;

  // Android's back gesture closes what the back button would: it holds the
  // route at the finger, and the spring takes over at the finger's speed.

  /// Whether a back closes the route, and nothing in it takes the back first.
  @protected
  bool get backCloses =>
      !willHandlePopInternally && popDisposition == RoutePopDisposition.pop;

  /// Closes the route as a back does.
  @protected
  void closeByBack() => navigator!.pop();

  /// Whether a back reaches this route's navigator: it goes to the root, and
  /// comes down to this one only while every route holding it is the current
  /// one and leaves the back to it.
  bool get _backReaches {
    var around = navigator;
    while (around != null) {
      final holder = ModalRoute.of(around.context);
      if (holder == null) return true;
      if (!holder.isCurrent ||
          holder.popDisposition != RoutePopDisposition.doNotPop) {
        return false;
      }
      around = holder.navigator;
    }
    return true;
  }

  bool get _closesNow => !leaving && isCurrent && backCloses && _backReaches;

  // Where the gesture found the clock; null with none under way.
  double? _caughtAt;
  final CloudyFingerTrail _trail = CloudyFingerTrail();

  bool _catch(double progress) {
    if (_reduces || !_closesNow) return false;
    _caughtAt = (controller!..stop()).value;
    _trail.clear();
    _follow(progress);
    return true;
  }

  /// How much of the way out the whole gesture goes, 0 to 1.
  @protected
  double get backReach => 1;

  void _follow(double progress) {
    final from = _caughtAt;
    if (from == null || leaving) return;
    controller!.value = from * (1 - backReach * progress.clamp(0.0, 1.0));
    _trail.add(controller!.value);
  }

  void _letGo({required bool commit}) {
    if (_caughtAt == null) return;
    _caughtAt = null;
    // Something else closed it under the finger: it goes on leaving.
    if (leaving) return;
    if (commit && _closesNow) {
      hand(_trail.speed);
      return closeByBack();
    }
    controller!.animateWith(_run(1));
    if (commit) {
      // A veto, or a route pushed over this one, came under the finger: the
      // back runs as the button's does, and this one stays.
      final own = navigator!;
      (Navigator.maybeOf(own.context, rootNavigator: true) ?? own).maybePop();
    }
  }

  // What is on the screen.

  @override
  Widget buildModalBarrier() => Stack(
    fit: StackFit.expand,
    children: [
      _Scrim(route: this),
      ModalBarrier(
        dismissible: barrierDismissible,
        onDismiss: barrierDismissible ? tapBeside : null,
        semanticsLabel: barrierLabel,
        barrierSemanticsDismissible: semanticsDismissible,
      ),
    ],
  );

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => _RouteOnScreen(
    route: this,
    child: _BackDrag(
      route: this,
      child: _OpenerThemes(
        opener: opener,
        navigator: navigator!,
        // A finger on a list that fits is the sheet's, or means nothing.
        child: CloudyListEnds.long(child: Builder(builder: buildCard)),
      ),
    ),
  );

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => _Echoes(route: this, child: child);
}

/// Claims the system's back gesture for [route] where a back would close it.
/// Only Android sends one.
class _BackDrag extends StatefulWidget {
  const _BackDrag({required this.route, required this.child});

  final CloudyOverlayRouteMixin<Object?> route;
  final Widget child;

  @override
  State<_BackDrag> createState() => _BackDragState();
}

class _BackDragState extends State<_BackDrag> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) =>
      !backEvent.isButtonEvent && widget.route._catch(backEvent.progress);

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent backEvent) =>
      widget.route._follow(backEvent.progress);

  @override
  void handleCommitBackGesture() => widget.route._letGo(commit: true);

  @override
  void handleCancelBackGesture() => widget.route._letGo(commit: false);

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Hears where a finger leaves the route, and takes the second half of a
/// double tap that closed it: it sits above the page, which hears nothing more
/// once it leaves.
class _Echoes extends SingleChildRenderObjectWidget {
  const _Echoes({required this.route, required super.child});

  final CloudyOverlayRouteMixin<Object?> route;

  @override
  _RenderEchoes createRenderObject(BuildContext context) =>
      _RenderEchoes(route);
}

class _RenderEchoes extends RenderProxyBox {
  _RenderEchoes(this.route);

  final CloudyOverlayRouteMixin<Object?> route;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    result.add(BoxHitTestEntry(this, position));
    return route._echoes(localToGlobal(position)) ||
        super.hitTest(result, position: position);
  }

  @override
  void handleEvent(PointerEvent event, BoxHitTestEntry entry) {
    if (event is PointerUpEvent) route._lift(event.position);
  }
}

/// Keeps the taps of the first moments from what lies in it, so the second
/// half of the double tap that opened a route presses nothing there.
class CloudyFreshGuard extends SingleChildRenderObjectWidget {
  /// Guards [child] on [route].
  const CloudyFreshGuard({
    required this.route,
    required super.child,
    super.key,
  });

  /// The route.
  final CloudyOverlayRouteMixin<Object?> route;

  @override
  RenderProxyBox createRenderObject(BuildContext context) =>
      _RenderFreshGuard(route);
}

class _RenderFreshGuard extends RenderProxyBox {
  _RenderFreshGuard(this.route);

  final CloudyOverlayRouteMixin<Object?> route;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      route._fresh != null
      ? size.contains(position)
      : super.hitTest(result, position: position);
}

/// The scrim over the page, as thick as the route is there.
class _Scrim extends LeafRenderObjectWidget {
  const _Scrim({required this.route});

  final CloudyOverlayRouteMixin<Object?> route;

  @override
  _RenderScrim createRenderObject(BuildContext context) =>
      _RenderScrim(route)..color = CloudyTokens.of(context).palette.backdrop;

  @override
  void updateRenderObject(BuildContext context, _RenderScrim renderObject) =>
      renderObject.color = CloudyTokens.of(context).palette.backdrop;
}

class _RenderScrim extends RenderBox {
  _RenderScrim(this.route)
    : _moves = Listenable.merge([route.animation, route.alsoMoves]);

  final CloudyOverlayRouteMixin<Object?> route;
  final Listenable _moves;

  Color _color = const Color(0x00000000);
  Color get color => _color;
  set color(Color value) {
    if (value == _color) return;
    _color = value;
    markNeedsPaint();
  }

  double _drawn = -1;

  void _moved() {
    if (route.dim != _drawn) markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _moves.addListener(_moved);
  }

  @override
  void detach() {
    _moves.removeListener(_moved);
    super.detach();
  }

  @override
  bool get sizedByParent => true;

  @override
  bool get isRepaintBoundary => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void paint(PaintingContext context, Offset offset) {
    final dim = _drawn = route.dim;
    if (dim <= 0) return;
    context.canvas.drawRect(
      offset & size,
      Paint()..color = _color.withValues(alpha: _color.a * dim),
    );
  }
}

/// Reports to [route]'s hold whether the route sits on screen, read off the
/// visibility scopes above it: an offstage tab (an `IndexedStack` child, a
/// `Visibility`) hides the surface with no route event, and its hold counts
/// nothing while hidden. It lives in the route's page, which the overlay
/// keeps mounted under an opaque page pushed over it (`maintainState`), so a
/// cover on the route's own navigator neither removes it nor reads as off
/// screen: a covered surface still holds the toasts. A subtree hidden by a raw
/// `TickerMode` with no visibility scope is the shape this misses.
class _RouteOnScreen extends StatefulWidget {
  const _RouteOnScreen({required this.route, required this.child});

  final CloudyOverlayRouteMixin<Object?> route;
  final Widget child;

  @override
  State<_RouteOnScreen> createState() => _RouteOnScreenState();
}

class _RouteOnScreenState extends State<_RouteOnScreen> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    widget.route._toasts?.onScreen(on: Visibility.of(context));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Puts [child] in the themes around [opener] that end below [navigator], and
/// keeps up with them: an app that turns dark takes what is open along. An
/// opener that has left the tree leaves its last themes.
class _OpenerThemes extends StatefulWidget {
  const _OpenerThemes({
    required this.opener,
    required this.navigator,
    required this.child,
  });

  final BuildContext opener;
  final NavigatorState navigator;
  final Widget child;

  @override
  State<_OpenerThemes> createState() => _OpenerThemesState();
}

class _OpenerThemesState extends State<_OpenerThemes> {
  List<InheritedTheme> _seen = const [];
  late CapturedThemes _themes;

  @override
  void initState() {
    super.initState();
    _seen = _around();
    _capture();
    _watch();
  }

  void _capture() => _themes = InheritedTheme.capture(
    from: widget.opener,
    to: widget.navigator.context,
  );

  // Nothing tells a route that a theme above its opener was built anew: the
  // two share no ancestor below the navigator. So it looks after every frame
  // that is drawn anyway, and asks for none.
  void _watch() => SchedulerBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    if (widget.opener.mounted) {
      final now = _around();
      if (!listEquals(now, _seen)) {
        setState(() {
          _seen = now;
          _capture();
        });
      }
    }
    _watch();
  });

  List<InheritedTheme> _around() {
    final themes = <InheritedTheme>[];
    final end = widget.navigator.context;
    if (identical(widget.opener, end)) return themes;
    widget.opener.visitAncestorElements((element) {
      if (identical(element, end)) return false;
      if (element.widget case final InheritedTheme theme) themes.add(theme);
      return true;
    });
    return themes;
  }

  @override
  Widget build(BuildContext context) => _themes.wrap(widget.child);
}

/// Where the part stands that a card grows out of, in the card's box.
@immutable
class _Part {
  const _Part({
    required this.opener,
    required this.box,
    required this.seen,
    required this.corners,
    required this.fill,
  });

  final CloudyOpener opener;

  /// The whole part at rest.
  final Rect box;

  /// What of it is in sight, sunk under a finger.
  final Rect seen;

  final BorderRadius corners;
  final Color fill;
}

/// Finds the part an id names and says where it stands.
class _PartFinder {
  _PartFinder(this.route) : _part = route.asked, _box = route.asked?.box;

  final CloudyOverlayRouteMixin<Object?> route;

  CloudyOpener? _part;

  // Its box: a part that leaves the tree lets go of it in that same frame.
  RenderBox? _box;

  // Whether a look all over the tree has found none in sight.
  bool _none = false;

  /// Looks all over the tree again the next time it has to.
  void lookAnew() => _none = false;

  /// The part in [space], where a person can see one now; else null.
  _Part? look(RenderBox space) {
    final known = _part;
    if (known != null && (_box?.attached ?? false)) {
      final place = _place(known, space);
      if (place != null) return place;
    }
    if (_none) return null;
    // Rows built anew carry the id on another state.
    for (final other in route.openers) {
      if (identical(other, known)) continue;
      final place = _place(other, space);
      if (place == null) continue;
      _part = other;
      _box = other.box;
      return place;
    }
    _none = true;
    return null;
  }

  _Part? _place(CloudyOpener part, RenderBox space) {
    if (!part.mounted) return null;
    final box = part.box;
    if (box == null || !box.attached || !box.hasSize) return null;
    if (!Visibility.of(part.context) || !route.finds(part)) return null;
    // A part under another page of its own tab is not in sight.
    final below = part.routes;
    final at = below.indexWhere((r) => identical(r.navigator, route.navigator));
    if (below.take(math.max(0, at)).any((r) => !r.isCurrent)) return null;
    final toSpace = box.getTransformTo(space);
    final whole = MatrixUtils.transformRect(toSpace, part.look);
    // What the sheet has pushed off the screen comes back as it closes.
    final shown = cloudyShownIn(box, space);
    if (shown == null) return null;
    final seen = whole.intersect(shown);
    if (seen.width <= 0 || seen.height <= 0) return null;
    final corners = part.corners;
    // An edge it is cut off at has square corners.
    final top = (seen.top - whole.top).abs() > 0.5;
    final bottom = (seen.bottom - whole.bottom).abs() > 0.5;
    return _Part(
      opener: part,
      box: MatrixUtils.transformRect(toSpace, Offset.zero & box.size),
      seen: seen,
      corners: BorderRadius.only(
        topLeft: top ? Radius.zero : corners.topLeft,
        topRight: top ? Radius.zero : corners.topRight,
        bottomLeft: bottom ? Radius.zero : corners.bottomLeft,
        bottomRight: bottom ? Radius.zero : corners.bottomRight,
      ),
      fill: part.fill,
    );
  }
}

enum _Way { rise, grow }

/// The card of an overlay route, moved by painting alone: it rises from under
/// the screen's foot, or grows out of the part that opened it and closes back
/// into it wherever the part stands by then. A subclass lays its child out and
/// says where it stands once open.
abstract class RenderCloudyCard extends RenderBox
    with RenderObjectWithChildMixin<RenderBox>
    implements CloudyCover {
  /// The card of [route].
  RenderCloudyCard(this.route)
    : _parts =
          route.from == null && route.asked == null && route.openers.isEmpty
          ? null
          : _PartFinder(route);

  /// The route.
  final CloudyOverlayRouteMixin<Object?> route;

  final _PartFinder? _parts;

  /// The box of the part it was opened from, as last seen.
  @protected
  RenderBox? get partBox => _parts?._box;

  /// Where the card stands once open; [part] is the part it was opened from,
  /// when that is in sight.
  Rect standing(Rect? part);

  /// The card's corners once open.
  BorderRadius get corners;

  /// Whether it can grow: Apple's glass cannot be cut or faded, so it rises.
  bool get grows => _grows;
  bool _grows = true;
  set grows(bool value) {
    if (value == _grows) return;
    _grows = value;
    markNeedsPaint();
  }

  /// The card's ground.
  Color get ground => _ground;
  Color _ground = const Color(0x00000000);
  set ground(Color value) {
    if (value == _ground) return;
    _ground = value;
    markNeedsPaint();
  }

  /// The scrim over the page.
  Color get scrim => _scrim;
  Color _scrim = const Color(0x00000000);
  set scrim(Color value) {
    if (value == _scrim) return;
    _scrim = value;
    markNeedsPaint();
  }

  /// The colours' declared channels, for the way from the part's tone to
  /// [ground].
  Map<int, CloudyChannels> declared = const {};

  Rect? _end;

  /// Where the card stands once open.
  Rect get end => _end ??= standing(_grows ? _parts?.look(this)?.box : null);

  /// Forgets [end]: the card's size or its place has changed.
  @protected
  void placeAnew() => _end = null;

  bool get _flying {
    final animation = route.animation;
    if (animation == null || route.offstage) return false;
    return !animation.isCompleted;
  }

  // Decided in a move's first frame and kept until the card has arrived, so a
  // move that is turned round never changes what it is.
  _Way? _way;
  _Part? _part;

  /// Sends the card down to the screen's foot on its next way out: a finger
  /// has dragged it there.
  void leaveDown() => _way = _Way.rise;

  /// The part it grows out of; null once that is out of sight.
  @protected
  CloudyOpener? get part => _there ? _part?.opener : null;

  /// Whether it is on its way out of its part, or back into it.
  bool get growing => _flying && !route.fades && _way == _Way.grow;

  _Way get _wayNow {
    if (_way case final way?) return way;
    _part = _grows ? _parts?.look(this) : null;
    _there = _part != null;
    return _way = _there || _grows && setsOut != null ? _Way.grow : _Way.rise;
  }

  /// Where it grows out of with no part in sight; null rises from the foot.
  @protected
  Rect? get setsOut => null;

  // As the words go out on the card, the part has them again.
  @override
  double leaves(CloudyOpener part) {
    final own =
        (part.id == route.from || identical(part, _parts?._part)) &&
        _flying &&
        !route.fades &&
        _wayNow == _Way.grow &&
        _there &&
        identical(_part?.opener, part);
    return own ? _ramp(route.share, _partGone, 2 * _partGone) : 1;
  }

  @override
  bool get takesGround => false;

  @override
  void contentChanged(CloudyOpener part) {
    if (_near && identical(_part?.opener, part)) markNeedsPaint();
  }

  // Whether the part may leave something out: while the card is near it.
  bool _near = false;

  void _tellPart() {
    final near = _flying && !route.fades && route.share < 2 * _partGone;
    if (near || _near) _callPart();
    _near = near;
  }

  void _callPart() {
    final known = _parts?._part;
    for (final part in {
      if (known != null && CloudyOpener.stands(known)) known,
      ...route.openers,
    }) {
      part.awayChanged();
    }
  }

  void _moved() {
    markNeedsPaint();
    _tellPart();
    if (_flying) return;
    if (route.animation?.isCompleted ?? false) {
      _way = null;
      _parts?.lookAnew();
    }
    markNeedsSemanticsUpdate();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    route.animation?.addListener(_moved);
    CloudyOpener.cover(this);
  }

  @override
  void detach() {
    route.animation?.removeListener(_moved);
    CloudyOpener.uncover(this);
    if (_near) _callPart();
    _near = false;
    super.detach();
  }

  // The part's look is gone before the card's content comes, so the two never
  // lie over each other.
  static const double _partGone = 0.18;
  static const double _contentThere = 0.5;

  /// By when the card has its own tone.
  @protected
  double get groundThere => _contentThere;

  // A card whose part has left the page goes out where the part was.
  static const double _goneOver = 0.3;

  static double _ramp(double t, double from, double to) =>
      ((t - from) / (to - from)).clamp(0.0, 1.0);

  /// How far the child stands off [end] now.
  Offset get _shift {
    if (!_flying || route.fades) return Offset.zero;
    final t = route.share;
    if (_wayNow == _Way.rise) {
      return Offset(0, (1 - t) * (size.height - end.top));
    }
    return contentOnWay(_cardAt(t)) - end.topLeft;
  }

  /// Where the corner of the content lies while the card stands at [card].
  @protected
  Offset contentOnWay(Rect card) => card.topLeft;

  // Whether the part is in sight in the frame being painted.
  bool _there = false;

  // The content hangs from the card's top. As it comes into sight the card's
  // foot runs ahead, so what lies at its end has its room by then.
  Rect _cardAt(double t) {
    final live = _parts?.look(this);
    _there = live != null;
    _part = live ?? _part;
    return cardOnWay(_part?.seen ?? setsOut ?? end, t);
  }

  /// The card [t] of the way from [seen], what of the part is in sight, to
  /// [end].
  @protected
  Rect cardOnWay(Rect seen, double t) {
    final card = Rect.lerp(seen, end, t)!;
    final ahead = Curves.easeInOut.transform(_ramp(t, 0.1, 0.6));
    final foot = 1 - (1 - math.min(t, 1)) * (1 - ahead);
    return Rect.fromLTRB(
      card.left,
      card.top,
      card.right,
      seen.bottom + (end.bottom - seen.bottom) * foot,
    );
  }

  // How far over its foot the card's ground comes up through the content while
  // some of that still lies past it: a line goes out there, never cut in half.
  static const double _soft = 48;

  Offset get _childAt => end.topLeft + _shift;

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final at = _childAt;
    transform.translateByDouble(at.dx, at.dy, 0, 1);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    if (_flying && !route.fades && _wayNow == _Way.grow) {
      if (route.share < _contentThere) return false;
      if (!_cardAt(route.share).contains(position)) return false;
    }
    return result.addWithPaintOffset(
      offset: _childAt,
      position: position,
      hitTest: (result, at) => child!.hitTest(result, position: at),
    );
  }

  @override
  bool get alwaysNeedsCompositing => true;

  final LayerHandle<OpacityLayer> _whole = LayerHandle<OpacityLayer>();
  final LayerHandle<OpacityLayer> _content = LayerHandle<OpacityLayer>();
  final LayerHandle<OpacityLayer> _words = LayerHandle<OpacityLayer>();
  final LayerHandle<ClipRRectLayer> _clip = LayerHandle<ClipRRectLayer>();

  @override
  void dispose() {
    _whole.layer = null;
    _content.layer = null;
    _words.layer = null;
    _clip.layer = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    void page(PaintingContext context, Offset offset) =>
        context.paintChild(child!, offset + _childAt);

    final t = route.share;
    if (_flying && route.fades) {
      if (paintStill(context, offset, t)) {
        _whole.layer = null;
        return;
      }
      _whole.layer = _faded(context, offset, t, _whole, page);
      return;
    }
    if (!_flying || _wayNow == _Way.rise) {
      _whole.layer = null;
      _content.layer = null;
      _words.layer = null;
      final off = _shift.dy;
      final round = _cornersAt(off);
      if (!_grows || off <= 0 || round == corners) {
        _clip.layer = null;
        return page(context, offset);
      }
      final card = end.translate(0, off);
      _clip.layer = context.pushClipRRect(
        true,
        offset,
        card,
        round.toRRect(card),
        page,
        oldLayer: _clip.layer,
      );
      return;
    }
    final card = _cardAt(t);
    final part = _part;
    final outline = BorderRadius.lerp(
      part?.corners ?? corners,
      _cornersAt(
        [
          (card.left - end.left).abs(),
          (card.top - end.top).abs(),
          (card.right - end.right).abs(),
          (card.bottom - end.bottom).abs(),
        ].reduce(math.max),
      ),
      _ramp(t, 0, 0.12),
    )!.toRRect(card);
    final fill = cloudyOklabLerp(
      fillAtFirst(part?.fill ?? _ground),
      _ground,
      _ramp(t, 0, groundThere),
      declared,
    );
    // The card takes the part's words along and brings them back.
    final words =
        part != null &&
            _there &&
            showsPart &&
            identical(CloudyOpener.coverOf(part.opener), this)
        ? 1 - _ramp(t, 0, _partGone)
        : 0.0;
    final whole = _there || !route.leaving && setsOut != null
        ? 1.0
        : _ramp(t, 0, _goneOver);
    _whole.layer = _faded(context, offset, whole, _whole, (context, offset) {
      _clip.layer = context.pushClipRRect(true, offset, card, outline, (
        context,
        offset,
      ) {
        context.canvas.drawRect(card.shift(offset), Paint()..color = fill);
        paintOnWay(context, offset, card, fill, t);
        _words.layer = _faded(
          context,
          offset,
          words,
          _words,
          (context, offset) => part!.opener.paintContent(
            context,
            offset + partOnWay(card, part.box, part.seen),
          ),
        );
      }, oldLayer: _clip.layer);
    });
  }

  /// Paints the card where it stands, [t] of it faded in; false leaves it to
  /// fade as a whole.
  @protected
  bool paintStill(PaintingContext context, Offset offset, double t) => false;

  /// Paints the content on [card], [t] of the way out of the part, on its
  /// [ground] there.
  @protected
  void paintOnWay(
    PaintingContext context,
    Offset offset,
    Rect card,
    Color ground,
    double t,
  ) {
    _content.layer = _faded(
      context,
      offset,
      _ramp(t, _partGone, _contentThere),
      _content,
      (context, offset) => context.paintChild(child!, offset + _childAt),
    );
    _soften(context.canvas, card.shift(offset), ground);
  }

  /// Where the card stands now.
  @protected
  Rect get cardNow {
    if (!_flying || route.fades) return end;
    return _wayNow == _Way.grow ? _cardAt(route.share) : end.shift(_shift);
  }

  /// Whether the card shows the words of its part as it leaves it.
  @protected
  bool get showsPart => true;

  /// The tone the card sets out in from a part with the fill [own].
  @protected
  Color fillAtFirst(Color own) => own;

  /// Where the corner of the part lies while the card stands at [card]; null
  /// with none in sight.
  @protected
  Offset? partAt(Rect card) => switch (_part) {
    final part? when _there => partOnWay(card, part.box, part.seen),
    _ => null,
  };

  /// Where the corner of the part lies on [card], whose [box] is in sight as
  /// far as [seen].
  @protected
  Offset partOnWay(Rect card, Rect box, Rect seen) =>
      card.topLeft + (box.topLeft - seen.topLeft);

  // A card that stands square over the whole screen is a round one as soon as
  // it is [left] px off its place.
  BorderRadius _cornersAt(double left) {
    final round = Radius.circular(math.min(CloudyRadii.block, left));
    Radius most(Radius own) => own.x >= round.x ? own : round;
    final own = corners;
    return BorderRadius.only(
      topLeft: most(own.topLeft),
      topRight: most(own.topRight),
      bottomLeft: most(own.bottomLeft),
      bottomRight: most(own.bottomRight),
    );
  }

  void _soften(Canvas canvas, Rect card, Color fill) {
    final past = end.height - card.height;
    if (past < 0.5) return;
    final band = Rect.fromLTRB(
      card.left,
      math.max(card.top, card.bottom - math.min(_soft, past)),
      card.right,
      card.bottom,
    );
    canvas.drawRect(
      band,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [fill.withValues(alpha: 0), fill],
        ).createShader(band),
    );
  }

  static OpacityLayer? _faded(
    PaintingContext context,
    Offset offset,
    double opacity,
    LayerHandle<OpacityLayer> old,
    PaintingContextCallback painter,
  ) {
    if (opacity <= 0) return null;
    if (opacity >= 1) {
      painter(context, offset);
      return null;
    }
    return context.pushOpacity(
      offset,
      (opacity * 255).round(),
      painter,
      oldLayer: old.layer,
    );
  }
}
