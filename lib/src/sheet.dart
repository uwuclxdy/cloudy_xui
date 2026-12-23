// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// showCloudySheet: the bottom sheet, opened as a route that resolves to the
// value passed to Navigator.pop. It moves on a drag between three stops:
// dismissed, half and full. It opens at the half stop, floating 8px off the
// sides and the bottom, and a drag or the grabber takes it to the full stop,
// flush with the sides and the bottom and its top at the safe area's. A drag
// down hands off from an inner list at its top (the builder wires its scroll
// view to the controller it is given). A release settles on the nearest stop
// (below halfway to the half stop dismisses); a fling moves one stop in its
// direction from there, as Apple's sheet does; a settle runs on the
// CloudyMotion cubic for its distance, on Android the default spatial spring
// from the release's own speed. On iOS 26+ it is one glass pane in
// Apple's own corner configuration (top corners 38pt; bottom corners at the
// half stop concentric with the screen across the 8pt float, 20pt at least,
// going square on the extent at the full stop), going from glass at the half
// stop to an opaque surface-1 at the
// full stop as Apple's does; everywhere else, and under Reduce Transparency,
// the opaque surface-1 in the same geometry with --r-2 on top and --r-2 + 8
// on the floating bottom. The flat --backdrop scrim fades on its colour;
// the sheet slides up from below the screen (on Android on the default
// spring) and leaves downward at 0.6x;
// reduced motion fades it in place and settles without moving. On Android
// the sheet follows the back gesture on M3's numbers: it shrinks about its
// bottom centre, its content keeping its aspect, closes from that pose on a
// commit and springs back on a cancel.
import 'dart:math' as math;

import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/haptics.dart';
import 'package:cloudy_xui/src/modal.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/spring.dart';
import 'package:cloudy_xui/src/surface.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/gestures.dart' show Drag;
import 'package:flutter/physics.dart' show SpringSimulation;
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart' show PredictiveBackEvent;
import 'package:material_ui/material_ui.dart';

/// The sheet's content: the scroll view wired to [scrollController] hands a
/// drag down to the sheet at its top.
typedef CloudySheetBuilder = Widget Function(
  BuildContext context,
  ScrollController scrollController,
);

// The sheet's extent is its height as a share of the full stop's height.

/// The half stop: Apple's medium stop is 0.5556 of its large stop's height
/// on every notch iPhone, measured on the iOS 27 simulator (0.5554, 0.5558,
/// 0.5549 on the 18 Pro, the 18 Pro Max and the 13 mini).
const double _half = 0.5556;

/// The full stop.
const double _full = 1;

/// The stops a release settles on, the dismissed one first.
const List<double> _stops = [0, _half, _full];

/// A release at this speed or faster is a fling, logical px/s: the SDK's own
/// bottom-sheet threshold, `_kMinFlingVelocity` in
/// material/bottom_sheet.dart.
const double _flingVelocity = 700;

/// Where a release at extent [at] moving up at [velocity] logical px/s
/// (negative moves down) comes to rest, Apple's sheet's rule as measured on
/// the iOS 27 simulator: under the fling speed the nearest stop, dismissed
/// included; a fling one stop on from the nearest, in its direction.
double _restAfterRelease(double at, double velocity) {
  var nearest = 0;
  for (var i = 1; i < _stops.length; i++) {
    if ((_stops[i] - at).abs() < (_stops[nearest] - at).abs()) nearest = i;
  }
  if (velocity.abs() < _flingVelocity) return _stops[nearest];
  final next = nearest + (velocity > 0 ? 1 : -1);
  return _stops[next.clamp(0, _stops.length - 1)];
}

/// Apple's float at the half stop, measured on the iOS 27 simulator: 8pt off
/// the sides and the bottom.
const double _float = 8;

/// Apple's sheet's own corner configuration, read in-app on the iOS 27
/// simulator: its top corners `.fixed(38)` at both stops; its floating bottom
/// corners `.fixed(displayCorner - 8)` on a notch iPhone and 20 on the SE,
/// which a concentric corner with a 20pt floor resolves to at the 8pt float,
/// and none at the large stop.
const double _iosTop = 38;
const double _iosBottomFloor = 20;

/// The glass sheet's floating bottom corner at the 8pt float until native
/// resolves Apple's concentric one, or for good when its reply is malformed;
/// held apart from the tonal sheet's radius ladder.
const double _iosBottomStandIn = 26;

/// A settle shorter than this travels on --dur-near, else on --dur-far.
const double _nearTravel = 12;

/// M3's sheet under a back gesture, Compose M3 `ModalBottomSheet.android.kt`
/// at 28a145f04340ee3cab8c26c4cab0817199d0f14e
/// (https://android.googlesource.com/platform/frameworks/support/+/28a145f04340ee3cab8c26c4cab0817199d0f14e/compose/material3/material3/src/androidMain/kotlin/androidx/compose/material3/ModalBottomSheet.android.kt):
/// `PredictiveBackMaxScaleXDistance = 48.dp`, the width it gives up at the
/// gesture's end, and `PredictiveBackMaxScaleYDistance = 24.dp`, the height.
const double _backShrinkX = 48;
const double _backShrinkY = 24;

/// `PredictiveBack.transform`, Compose's `EaseOut`, cubic(0, 0, 0.58, 1):
/// Flutter's [Curves.easeOut] is the same cubic.
const Curve _backEase = Curves.easeOut;

/// What the sheet does with a back gesture it was offered.
enum _BackGesture {
  /// None under way, or one the sheet left to the route.
  none,

  /// The sheet follows it and closes on its commit.
  follow,

  /// The sheet takes it and does nothing: a drag holds it.
  swallow,
}

/// Apple's grabber, measured on the iOS 27 simulator at 3x: 172 by 11 px,
/// its top 17 px below the sheet's, at the medium stop; 180 by 11, 18 px
/// down, at the large stop.
const Size _grabberHalf = Size(172 / 3, 11 / 3);
const Size _grabberFull = Size(180 / 3, 11 / 3);
const double _grabberTopHalf = 17 / 3;
const double _grabberTopFull = 18 / 3;

/// Shows the sheet [builder] returns over the page on the --backdrop scrim,
/// at its half stop. A tap on the scrim, Escape,
/// back and a drag down close it when [barrierDismissible]. Resolves to the
/// value passed to [Navigator.pop], or null.
///
/// ```dart
/// final action = await showCloudySheet<String>(
///   context: context,
///   builder: (context, scrollController) => ListView(
///     controller: scrollController,
///     children: [
///       CloudyMenuItem(
///         label: 'Rename',
///         onPressed: () => Navigator.pop(context, 'rename'),
///       ),
///     ],
///   ),
/// );
/// ```
Future<T?> showCloudySheet<T>({
  required BuildContext context,
  required Widget Function(
    BuildContext context,
    ScrollController scrollController,
  )
  builder,
  bool barrierDismissible = true,
  bool useRootNavigator = false,
  RouteSettings? routeSettings,
}) {
  final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
  final themes = InheritedTheme.capture(from: context, to: navigator.context);
  final label = MaterialLocalizations.of(context).modalBarrierDismissLabel;
  return navigator.push(
    CloudySheetRoute<T>(
      builder: builder,
      barrierDismissible: barrierDismissible,
      barrierLabel: label,
      themes: themes,
      settings: routeSettings,
    ),
  );
}

/// The sheet's route: the --backdrop scrim as its barrier, the sheet on its
/// stops over it. Internal; [showCloudySheet] pushes it.
class CloudySheetRoute<T> extends PopupRoute<T>
    with CloudyOverlayRouteMixin<T> {
  /// Constructs the route.
  // ignore: unnecessary_type_name_in_constructor
  CloudySheetRoute({
    required this.builder,
    required this.barrierDismissible,
    required this.barrierLabel,
    required this.themes,
    super.settings,
  });

  /// The sheet's content.
  final CloudySheetBuilder builder;

  /// The opener's inherited themes, carried over the navigator's.
  final CapturedThemes themes;

  @override
  final bool barrierDismissible;

  @override
  final String? barrierLabel;

  @override
  Color? get barrierColor => null;

  /// The entrance, read once off the navigator the route is pushed on.
  late final CloudyMove _entrance = cloudyRouteEntrance(navigator!);

  @override
  Duration get transitionDuration => _entrance.duration;

  @override
  Duration get reverseTransitionDuration => CloudyMotion.outFar;

  @override
  Widget buildModalBarrier() => cloudyRouteBarrier(this);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => cloudyRoutePage(
    this,
    themes.wrap(
      CloudySheet(
        animation: animation,
        entrance: _entrance,
        dismissible: barrierDismissible,
        builder: builder,
      ),
    ),
  );
}

/// What the scroll position hands the sheet: the drag it does not take
/// itself, and its release.
abstract interface class _SheetDrive {
  /// Whether the sheet sits at its full stop.
  bool get atTop;

  /// Whether the sheet is dragged all the way down.
  bool get atBottom;

  /// Grows the sheet by [pixels] (negative shrinks it).
  void dragBy(double pixels);

  /// Lets go of the sheet moving up at [velocity] logical px/s (negative
  /// moves down).
  void release(double velocity);

  /// Ends a drag that was holding the sheet without a release (its scroll view
  /// was replaced mid-drag), settling at the nearest stop without dismissing.
  void dragEnded();
}

/// The sheet's scroll controller: its list hands a drag to the sheet.
class _SheetScrollController extends ScrollController {
  /// Constructs the controller.
  // ignore: unnecessary_type_name_in_constructor
  _SheetScrollController(this.sheet);

  final _SheetDrive sheet;

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) => _SheetScrollPosition(
    sheet: sheet,
    physics: physics.applyTo(const AlwaysScrollableScrollPhysics()),
    context: context,
    oldPosition: oldPosition,
  );
}

/// The handoff of the SDK's DraggableScrollableSheet (its scroll position's
/// `applyUserOffset`): an unscrolled list gives the drag to the sheet until
/// the sheet stops at the end the drag pushes toward, then scrolls. The
/// release is the sheet's own: the SDK's settles at a constant speed.
class _SheetScrollPosition extends ScrollPositionWithSingleContext {
  /// Constructs the position.
  // ignore: unnecessary_type_name_in_constructor
  _SheetScrollPosition({
    required this.sheet,
    required super.physics,
    required super.context,
    super.oldPosition,
  });

  final _SheetDrive sheet;

  // Whether the drag under way moved the sheet: only then is its release
  // the sheet's, never a settle the list's own layout changes ask for.
  bool _moved = false;

  bool get _listScrolled => pixels > 0;

  @override
  Drag drag(DragStartDetails details, VoidCallback dragCancelCallback) {
    _moved = false;
    return super.drag(details, dragCancelCallback);
  }

  @override
  void applyUserOffset(double delta) {
    if (!_listScrolled &&
        (!(sheet.atBottom || sheet.atTop) ||
            (sheet.atBottom && delta < 0) ||
            (sheet.atTop && delta > 0))) {
      _moved = true;
      sheet.dragBy(-delta);
    } else {
      super.applyUserOffset(delta);
    }
  }

  @override
  void goBallistic(double velocity) {
    if (!_moved) {
      super.goBallistic(velocity);
      return;
    }
    _moved = false;
    if (_listScrolled && sheet.atTop) {
      // The drag carried the sheet to its full stop and on into the list:
      // the sheet lands there at rest, the list keeps the fling.
      sheet.release(0);
      super.goBallistic(velocity);
      return;
    }
    sheet.release(velocity);
    super.goBallistic(0);
  }

  @override
  void dispose() {
    // A scroll view replaced mid-drag disposes its position without a
    // release; end the drag by settling at the nearest stop.
    if (_moved) sheet.dragEnded();
    super.dispose();
  }
}

/// The sheet over its route: the panel on its stops, the drag, the grabber,
/// the entrance and the exit. Internal; [showCloudySheet] mounts it.
@visibleForTesting
class CloudySheet extends StatefulWidget {
  /// Constructs the sheet.
  // ignore: unnecessary_type_name_in_constructor
  const CloudySheet({
    required this.animation,
    required this.entrance,
    required this.dismissible,
    required this.builder,
    super.key,
  });

  /// The route's animation: the entrance on push, the exit on pop.
  final Animation<double> animation;

  /// The curves the entrance rides over [animation]'s push.
  final CloudyMove entrance;

  /// Whether a drag down may dismiss it.
  final bool dismissible;

  /// The content.
  final CloudySheetBuilder builder;

  @override
  State<CloudySheet> createState() => _CloudySheetState();
}

class _CloudySheetState extends State<CloudySheet>
    with TickerProviderStateMixin, WidgetsBindingObserver
    implements _SheetDrive {
  // The sheet's height as a share of the full stop's.
  // The settle runs whenever the package's reduced-motion reading is off, which
  // an app can force through `MediaQuery` (Reduce Motion overrides it), so the
  // OS disable-animations flag must not cut its `animateTo` to the 5% a normal
  // controller runs under it (Android's spring, an `animateWith`, it never
  // touches).
  late final AnimationController _extent = AnimationController(
    vsync: this,
    value: _half,
    animationBehavior: AnimationBehavior.preserve,
  );
  late final _SheetScrollController _scroll = _SheetScrollController(this);
  final FocusNode _grabberFocus = FocusNode(debugLabel: 'CloudySheet grabber');

  // The stop a settle under way is heading for.
  double _settleTo = _half;

  // The stop the sheet rests on, read off the extent itself, or the one a
  // settle is heading for: a drag that leaves the sheet at a stop without a
  // settle (the list carrying it past the full stop into scrolling) still
  // reads as that stop.
  double get _stop => _extent.isAnimating ? _settleTo : _extent.value;

  // The full stop's height, from the last layout.
  double _fullHeight = 0;

  bool get _leaving => widget.animation.status == AnimationStatus.reverse;

  // The back gesture's eased progress, 0 at rest: the sheet's frame reads it
  // on top of its stop, apart from the route's entrance and exit clock.
  // Preserve, as every package clock is: its spring back runs through
  // `animateWith`, which the OS disable-animations flag never scales.
  late final AnimationController _back = AnimationController(
    vsync: this,
    animationBehavior: AnimationBehavior.preserve,
  );
  _BackGesture _gesture = _BackGesture.none;

  // Whether a drag holds the sheet, from its first move to its release.
  bool _dragging = false;

  // Whether a drag dismissal's pop is still awaiting its veto.
  bool _popInFlight = false;

  // The route animation's value where the pop interrupted the entrance: the
  // exit leaves from the pose on screen there.
  double _exitFrom = 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.animation.addStatusListener(_onRouteStatus);
  }

  @override
  void dispose() {
    widget.animation.removeStatusListener(_onRouteStatus);
    WidgetsBinding.instance.removeObserver(this);
    _back.dispose();
    _extent.dispose();
    _scroll.dispose();
    _grabberFocus.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(CloudySheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation == widget.animation) return;
    oldWidget.animation.removeStatusListener(_onRouteStatus);
    widget.animation.addStatusListener(_onRouteStatus);
    if (widget.animation.status == AnimationStatus.reverse) {
      _exitFrom = widget.animation.value;
    }
  }

  void _onRouteStatus(AnimationStatus status) {
    if (status == AnimationStatus.reverse) _exitFrom = widget.animation.value;
  }

  @override
  bool get atTop => _extent.value >= _full;

  @override
  bool get atBottom => _extent.value <= 0;

  /// The float off the sides and the bottom at extent [at]: Apple's 8 up to
  /// the half stop, none at the full stop, linear between.
  static double _floatAt(double at) =>
      at <= _half ? _float : _float * (_full - at) / (_full - _half);

  /// How far the sheet's top stands above its floor at extent [at].
  double _rise(double at) => at * _fullHeight + _floatAt(at);

  /// How fast the sheet's top rises per unit of extent at [at], going
  /// [up]: the derivative of [_rise] on the side the move heads to.
  double _riseRate(double at, {required bool up}) =>
      at < _half || (at == _half && !up)
      ? _fullHeight
      : _fullHeight - _float / (_full - _half);

  /// The extent whose top stands [rise] above the floor: the inverse of
  /// [_rise], so the sheet's top follows a finger one to one.
  double _atRise(double rise) {
    final extent = rise <= _rise(_half)
        ? (rise - _float) / _fullHeight
        : (rise - _float / (_full - _half)) /
              (_fullHeight - _float / (_full - _half));
    return extent.clamp(0, _full);
  }

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) {
    _gesture = _BackGesture.none;
    if (!mounted || backEvent.isButtonEvent || _leaving) return false;
    final route = ModalRoute.of(context);
    // A route a back would not pop (a PopScope veto, a local history entry,
    // a non-dismissible sheet) keeps the back the binding runs unclaimed, as
    // the page routes' own predictive back does.
    if (route == null || !route.isCurrent || !_popsOnBack(route)) return false;
    // Elsewhere, and under reduced motion (the shrink is a transform), the
    // route pops on the commit as it always has.
    if (Theme.of(context).platform != TargetPlatform.android ||
        cloudyReduceMotion(context)) {
      return false;
    }
    if (_dragging) {
      _gesture = _BackGesture.swallow;
      return true;
    }
    _gesture = _BackGesture.follow;
    _back
      ..stop()
      ..value = _backEase.transform(backEvent.progress);
    return true;
  }

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent backEvent) {
    if (_gesture != _BackGesture.follow) return;
    _back.value = _backEase.transform(backEvent.progress);
  }

  static bool _popsOnBack(ModalRoute<Object?> route) =>
      route.popDisposition == RoutePopDisposition.pop &&
      !route.willHandlePopInternally;

  @override
  void handleCommitBackGesture() {
    final follow = _gesture == _BackGesture.follow;
    _gesture = _BackGesture.none;
    // A sheet something else popped mid-gesture is already leaving.
    if (!follow || !mounted || _leaving) return;
    final route = ModalRoute.of(context);
    if (route != null && route.isCurrent && _popsOnBack(route)) {
      // The exit leaves from the shrunk pose: the progress holds.
      Navigator.pop(context);
      return;
    }
    // A veto or a route pushed over the sheet arrived mid-gesture: the back
    // runs as an unclaimed one would, and the sheet returns to full size.
    Navigator.maybePop(context);
    _springBack();
  }

  @override
  void handleCancelBackGesture() {
    final follow = _gesture == _BackGesture.follow;
    _gesture = _BackGesture.none;
    if (follow) _springBack();
  }

  void _springBack() {
    _back.animateWith(
      SpringSimulation(
        CloudySpring.fast.description,
        _back.value,
        0,
        0,
        snapToEnd: true,
      ),
    );
  }

  @override
  void dragBy(double pixels) {
    if (_leaving || _fullHeight <= 0) return;
    _dragging = true;
    _extent
      ..stop()
      ..value = _atRise(_rise(_extent.value) + pixels);
  }

  @override
  Future<void> release(double velocity) async {
    try {
      await _release(velocity);
    } catch (error, stackTrace) {
      // The gesture's callback discards this future: report the error through
      // the gesture's own channel, never the zone.
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'cloudy_xui',
          context: ErrorDescription('while dismissing the sheet'),
        ),
      );
    }
  }

  Future<void> _release(double velocity) async {
    _dragging = false;
    if (_leaving || !mounted) return;
    final stop = _restAfterRelease(_extent.value, velocity);
    if (stop == 0 && widget.dismissible) {
      final route = ModalRoute.of(context);
      // A drag dismissal acts only while the sheet is current: a route pushed
      // over it mid-drag is not what the drag dismisses.
      if (route == null || !route.isCurrent) {
        _settle(_half);
        return;
      }
      if (_popInFlight) {
        // A pop is already awaiting its veto: settle instead of queueing a
        // second pop.
        _settle(_half);
        return;
      }
      _popInFlight = true;
      try {
        // A dismissal by drag asks the route the same question a back does: a
        // PopScope veto keeps the sheet open (and hears the attempt), settling
        // back at the half stop; otherwise the route pops.
        await Navigator.maybePop(context);
      } finally {
        _popInFlight = false;
        if (mounted && !_leaving) _settle(_half);
      }
      return;
    }
    _settle(stop == 0 ? _half : stop, velocity: velocity);
  }

  @override
  void dragEnded() {
    _dragging = false;
    if (_leaving || !mounted) return;
    // A scroll view swapped mid-drag is not the user letting go: settle at
    // the nearest stop, never dismissing.
    final stop = _restAfterRelease(_extent.value, 0);
    _settle(stop == 0 ? _half : stop);
  }

  void _settle(double stop, {double velocity = 0}) {
    // A new stop snaps once, when the sheet heads for it.
    if (stop != _settleTo) cloudyStopImpact(context);
    _settleTo = stop;
    final travel = (_rise(stop) - _rise(_extent.value)).abs();
    if (travel == 0) return;
    if (cloudyReduceMotion(context)) {
      _extent.value = stop;
      return;
    }
    if (Theme.of(context).platform == TargetPlatform.android) {
      // The release's speed carries into the spring, in extent per second.
      final at = _extent.value;
      _extent.animateWith(
        SpringSimulation(
          CloudySpring.standard.description,
          at,
          stop,
          velocity / _riseRate(at, up: velocity > 0),
          snapToEnd: true,
        ),
      );
      return;
    }
    // Duration follows distance; an arrival decelerates.
    _extent.animateTo(
      stop,
      duration: travel < _nearTravel ? CloudyMotion.near : CloudyMotion.far,
      curve: CloudyMotion.easeOut,
    );
  }

  void _toggle() => _settle(_stop >= _full ? _half : _full);

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final reduce = cloudyReduceMotion(context);
    final content = MediaQuery(
      data: media
          .removePadding(removeTop: true)
          .removeViewInsets(removeBottom: true),
      child: Builder(builder: (context) => widget.builder(context, _scroll)),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        // The sheet stands on the keyboard when one is up.
        final floor = size.height - media.viewInsets.bottom;
        _fullHeight = math.max(0, floor - media.padding.top);
        return AnimatedBuilder(
          animation: Listenable.merge([_extent, widget.animation, _back]),
          child: content,
          builder: (context, content) => _frame(
            context,
            size: size,
            floor: floor,
            reduce: reduce,
            content: content!,
          ),
        );
      },
    );
  }

  // The exit's share of the route animation: 0 where the pop interrupted the
  // entrance, 1 where the pop ends.
  double _exitShare(Animation<double> route) =>
      cloudyExitShare(_exitFrom, route.value);

  Widget _frame(
    BuildContext context, {
    required Size size,
    required double floor,
    required bool reduce,
    required Widget content,
  }) {
    final at = _extent.value;
    // 0 at the half stop (and below it), 1 at the full stop.
    final toFull = ((at - _half) / (_full - _half)).clamp(0.0, 1.0);
    final float = _floatAt(at);
    final top = floor - _rise(at);
    // Below the half stop the pane keeps the half stop's height and moves
    // down instead of shrinking, so a drag past the bottom never lays the
    // column out short.
    final rect = Rect.fromLTRB(
      float,
      top,
      size.width - float,
      top + math.max(at * _fullHeight, _half * _fullHeight),
    );
    final tonalBottom = (CloudyRadii.r2 + _float) * float / _float;
    // Apple's floating bottom radius, as the concentric rule resolves it at
    // the 8pt float whatever the float is now, going to square at the full
    // stop on the extent: resolving at the shrinking float would swell it
    // toward the screen's own corner before it went flush.
    final glassBottom = toFull < 1
        ? CloudyGlassCorner.concentric(
            fallback: _iosBottomStandIn * float / _float,
            minimum: _iosBottomFloor,
            inset: _float,
            scale: 1 - toFull,
          )
        : const CloudyGlassCorner.fixed(0);
    const glassTop = CloudyGlassCorner.fixed(_iosTop);

    final route = widget.animation;
    final leaving = _leaving;
    // The exit clock: 0 where the pop interrupted the entrance, 1 where it
    // ends, over the full reverse duration.
    final exitClock = leaving ? _exitShare(route) : 0.0;
    var dy = 0.0;
    var opacity = 1.0;
    if (reduce) {
      // `fade-in` over --dur-near, `fade-out` across the exit.
      final share = cloudyNearShare(widget.entrance.duration);
      opacity = leaving
          ? CloudyMotion.standard.transform(
                  (_exitFrom / share).clamp(0.0, 1.0),
                ) *
                (1 - CloudyMotion.standard.transform(exitClock))
          : CloudyMotion.standard.transform(
              (route.value / share).clamp(0.0, 1.0),
            );
    } else {
      final travel = size.height - rect.top;
      if (leaving) {
        // The exit runs from the travel the entrance left on screen at
        // [_exitFrom] down to the floor.
        final start = travel * (1 - widget.entrance.move.transform(_exitFrom));
        final e = CloudyMotion.standard.transform(exitClock);
        dy = start + (travel - start) * e;
      } else {
        dy = travel * (1 - widget.entrance.move.transform(route.value));
      }
    }

    // M3's back shrink: the sheet gives up to 48 of its width and 24 of its
    // height about its bottom centre; its content scales back up in height
    // from its top, so it shrinks by the width's share on both axes.
    final back = _back.value;
    final shrinkX = 1 - math.min(_backShrinkX, rect.width) * back / rect.width;
    final shrinkY = rect.height <= 0
        ? 1.0
        : 1 - math.min(_backShrinkY, rect.height) * back / rect.height;

    final panel = Positioned.fromRect(
      rect: rect,
      child: Transform(
        key: const ValueKey('cloudySheetBack'),
        alignment: Alignment.bottomCenter,
        transform: Matrix4.diagonal3Values(shrinkX, shrinkY, 1),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onVerticalDragUpdate: (details) => dragBy(-details.primaryDelta!),
          onVerticalDragEnd: (details) => release(-details.primaryVelocity!),
          onVerticalDragCancel: () => _dragging = false,
          child: CloudyPanelPane(
            key: const ValueKey('cloudySheetPane'),
            shape: CloudyGlassShape.corners(
              topLeft: glassTop,
              topRight: glassTop,
              bottomLeft: glassBottom,
              bottomRight: glassBottom,
            ),
            tonalRadius: BorderRadius.vertical(
              top: const Radius.circular(CloudyRadii.r2),
              bottom: Radius.circular(tonalBottom),
            ),
            veil: toFull,
            child: Material(
              type: MaterialType.transparency,
              child: Transform(
                alignment: Alignment.topCenter,
                transform: Matrix4.diagonal3Values(1, shrinkX / shrinkY, 1),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Grabber(
                      focusNode: _grabberFocus,
                      full: _stop >= _full,
                      toFull: toFull,
                      onPressed: _toggle,
                    ),
                    Expanded(child: content),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return IgnorePointer(
      ignoring: leaving,
      child: Opacity(
        key: const ValueKey('cloudySheetOpacity'),
        opacity: opacity,
        child: Transform.translate(
          key: const ValueKey('cloudySheetTranslate'),
          offset: Offset(0, dy),
          child: Semantics(
            key: const ValueKey('cloudySheetRoute'),
            role: SemanticsRole.dialog,
            scopesRoute: true,
            namesRoute: true,
            // The SDK's sheet route label (`ModalBottomSheetRoute`): the
            // dialog label off Apple's platforms, none on iOS and macOS.
            label: cloudyApple
                ? ''
                : MaterialLocalizations.of(context).dialogLabel,
            explicitChildNodes: true,
            child: CloudyOpaqueGround(
              kind: CloudyGroundKind.surface,
              child: CloudyGlassHost(child: Stack(children: [panel])),
            ),
          ),
        ),
      ),
    );
  }
}

/// The grabber: Apple's measured capsule centred at the sheet's top, in a
/// 44px target that moves the sheet between its stops.
class _Grabber extends StatelessWidget {
  /// Constructs the grabber.
  // ignore: unnecessary_type_name_in_constructor
  const _Grabber({
    required this.focusNode,
    required this.full,
    required this.toFull,
    required this.onPressed,
  });

  final FocusNode focusNode;

  /// Whether the sheet rests on (or is settling to) its full stop.
  final bool full;

  /// How far the sheet stands from its half stop to its full stop, 0 to 1:
  /// the capsule takes Apple's size at each, linear between.
  final double toFull;

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final size = Size.lerp(_grabberHalf, _grabberFull, toFull)!;
    final top = _grabberTopHalf + (_grabberTopFull - _grabberTopHalf) * toFull;
    return Center(
      child: CloudyPress(
        key: const ValueKey('cloudySheetGrabber'),
        onPressed: onPressed,
        focusNode: focusNode,
        semanticLabel: 'Sheet grabber',
        squash: false,
        expanded: full,
        builder:
            (context, {required hovered, required pressed, required focused}) =>
                SizedBox(
                  width: math.max(_grabberFull.width, CloudyControls.minTarget),
                  height: CloudyControls.minTarget,
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: Padding(
                      padding: EdgeInsets.only(top: top),
                      child: cloudyFocusRing(
                        focused: focused,
                        accent: p.accent,
                        radius: size.height / 2,
                        // The web has no grabber, so nothing outranks the
                        // base `:focus-visible` keyline.
                        keyline: p.bg,
                        child: DecoratedBox(
                          key: const ValueKey('cloudySheetGrabberPill'),
                          decoration: BoxDecoration(
                            // A non-text graphic: 3:1 on every ground it
                            // sits on, glass included (the glass palette
                            // re-floors it).
                            color: p.text4,
                            borderRadius: BorderRadius.circular(
                              size.height / 2,
                            ),
                          ),
                          child: SizedBox.fromSize(size: size),
                        ),
                      ),
                    ),
                  ),
                ),
      ),
    );
  }
}
