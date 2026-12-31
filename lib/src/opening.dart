// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The two ways something opens, on one machine: a page comes in from the side,
// or what is on the screen (a row, a button) grows into its page or menu and
// closes back into it. Both run one spring, one dimming and one corner on the
// way; only the rectangle they start from differs. A finger on the way back
// only loosens what has grown (held_page.dart), and the way home is its own.
//
// The route's own animation says how far open it is, and everything drawn is
// read off that number while painting: the page is laid out once, at its final
// size, and a frame of the move repaints. The row is looked up by its id in
// every frame, so a row that was scrolled, half hidden or rebuilt is found
// where it is, and one that is gone sends its page out to the side.
//
// What lies under a closing page is free: a finger scrolls the list the page
// closes into, and the card goes along with its row. Where the row does not
// travel but is suddenly somewhere else, or nowhere, the card glides: a place
// is only ever changed by a share of the way that is left.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/src/foot.dart' show CloudyKeyboardOver;
import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/grown.dart'
    show
        CloudyReshape,
        cloudyLying,
        cloudyPaintInkEdge,
        cloudyPaintUnfolded,
        cloudyUnfolded;
import 'package:cloudy_xui/src/held_page.dart';
import 'package:cloudy_xui/src/list_end.dart';
import 'package:cloudy_xui/src/oklab.dart';
import 'package:cloudy_xui/src/panel_rows.dart' show CloudyPanelRows;
import 'package:cloudy_xui/src/press.dart'
    show cloudyKeyFiring, cloudyTakenPointer;
import 'package:cloudy_xui/src/pushed.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/surface.dart' show CloudyPanelSurface;
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:cloudy_xui/src/whole.dart';
import 'package:flutter/gestures.dart'
    show
        DeviceGestureSettings,
        DragEndDetails,
        DragUpdateDetails,
        HorizontalDragGestureRecognizer,
        TapGestureRecognizer,
        kDoubleTapTimeout;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart'
    show SchedulerBinding, Ticker, TickerProvider;
import 'package:flutter/services.dart' show PredictiveBackEvent, SwipeEdge;
import 'package:material_ui/material_ui.dart';

/// A page: the one route an app pushes.
///
/// With [from] it grows out of the part that carries that id
/// (`CloudyBlockRow.id`, `CloudyPressable.id`) and closes back into it,
/// wherever the part is by then. Without [from], or when nothing carries the
/// id, it comes in from the side and leaves the same way. Grow what the person
/// already sees (a session in a list); slide in what is new to the screen
/// (settings).
///
/// ```dart
/// Navigator.push(
///   context,
///   CloudyPageRoute<void>(
///     from: session.id,
///     builder: (context) => ChatPage(session),
///   ),
/// );
/// ```
///
/// A back, a tap beside the page and a second tap on the part turn it round
/// where it stands, and the page keeps its state. Under Android's back gesture,
/// and the edge swipe on iOS, a page that grew comes loose and gives a little
/// after the finger, whole all the while; it goes home when that lets go. One
/// from the side stands at the finger, and on iOS is Apple's own. While a page
/// closes the one below is in use again: it scrolls under the finger, and
/// another row opens. Under reduced motion it fades.
///
/// The builder's page is best a `CloudyScreen`: its head and its foot then
/// travel with the page's edges.
class CloudyPageRoute<T> extends PageRoute<T> with _OpeningRoute<T> {
  /// A route to the page [builder] builds.
  CloudyPageRoute({required this.builder, this.from, super.settings})
    : super(allowSnapshotting: false);

  /// Builds the page.
  final WidgetBuilder builder;

  @override
  final Object? from;

  @override
  bool get maintainState => true;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  Widget _content(BuildContext context) => Semantics(
    scopesRoute: true,
    explicitChildNodes: true,
    child: _opening.hold(builder(context)),
  );

  // Read once, at the push: Apple's transition cannot take over a move ours
  // began.
  late final bool _apple =
      Theme.of(navigator!.context).platform == TargetPlatform.iOS &&
      !cloudyMaybeReduceMotion(navigator!.context) &&
      _opening._look(null) == null;

  @override
  bool get _ownMove => !_apple;

  @override
  Duration get transitionDuration =>
      _apple ? cloudyApplePage.transitionDuration : super.transitionDuration;

  @override
  Duration get reverseTransitionDuration => _apple
      ? cloudyApplePage.reverseTransitionDuration
      : super.reverseTransitionDuration;

  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      _apple ? cloudyApplePage.delegatedTransition : null;

  // The page below keeps its place under either opening of ours; told of no
  // move, it builds nothing in one.
  @override
  bool canTransitionFrom(TransitionRoute<dynamic> previousRoute) =>
      _apple && super.canTransitionFrom(previousRoute);

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => _apple
      ? _Echoes(
          opening: _opening,
          child: cloudyApplePage.buildTransitions<T>(
            this,
            context,
            animation,
            secondaryAnimation,
            child,
          ),
        )
      : super.buildTransitions(context, animation, secondaryAnimation, child);
}

/// What a part opens with its `panel`: see `CloudyButton.panel`. It grows out
/// of what [from] names, a [CloudyPanelHook] or an id, and closes back into it:
/// over it, toward where there is room. On iOS 26+ it is one pane of Apple's
/// glass, which comes and goes in its place. Internal.
class CloudyPanelRoute<T> extends PopupRoute<T> with _OpeningRoute<T> {
  /// A route to the panel [builder] builds. It takes the focus with
  /// [takesFocus], and by itself when a key opens it.
  CloudyPanelRoute({
    required WidgetBuilder builder,
    required Object this.from,
    required String? semanticLabel,
    bool takesFocus = false,
    super.settings,
  }) : _shown = ValueNotifier(_Shown(builder, semanticLabel)),
       super(
         requestFocus:
             takesFocus ||
             cloudyKeyFiring ||
             FocusManager.instance.highlightMode ==
                 FocusHighlightMode.traditional,
       );

  final ValueNotifier<_Shown> _shown;

  @override
  final Object? from;

  /// Shows what [builder] builds now, under the name [semanticLabel].
  void show(WidgetBuilder builder, String? semanticLabel) =>
      _shown.value = _Shown(builder, semanticLabel);

  // One that closes stays as it was: what built it may be gone.
  bool _closes = false;
  Widget? _last;

  Widget _built(BuildContext context) {
    if (_last case final last? when _closes) return last;
    final content = _shown.value.builder(context);
    // A few words and nothing else have the room of a row's.
    return _last = content is Text
        ? Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: CloudySpace.inset,
              vertical: CloudySpace.edge,
            ),
            child: content,
          )
        : content;
  }

  @override
  bool didPop(T? result) => _closes = super.didPop(result);

  @override
  void dispose() {
    _shown.dispose();
    super.dispose();
  }

  /// Its card on the screen; null before it is drawn.
  CloudyHung? get card {
    final space = _opening._render;
    if (space == null || !space.attached || !space.hasSize) return null;
    return CloudyHung.card(_opening._pose().card, space);
  }

  @override
  bool get barrierDismissible => true;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel =>
      MaterialLocalizations.of(navigator!.context).modalBarrierDismissLabel;

  // Flutter's own pops whatever is on top by the time the finger lifts: the
  // page, when the panel has closed under it.
  @override
  Widget buildModalBarrier() => ModalBarrier(
    semanticsLabel: barrierLabel,
    barrierSemanticsDismissible: semanticsDismissible,
    onDismiss: () {
      if (isCurrent) navigator!.maybePop();
    },
  );

  @override
  bool get _panel => true;

  @override
  Widget _content(BuildContext context) => _opening.themed(
    ListenableBuilder(
      listenable: Listenable.merge([_shown, CloudyGlassSupport.instance]),
      builder: (context, _) {
        final card = Material(
          key: _opening._cardKey,
          type: MaterialType.transparency,
          child: CloudyGround(
            tone: CloudyTone.plain,
            child: _PanelWidth(
              child: CloudyListEnds.long(
                child: SingleChildScrollView(
                  primary: false,
                  padding: const EdgeInsets.all(CloudySpace.nested),
                  child: CloudyPanelRows(
                    child: Builder(
                      builder: (context) => _opening.hold(_built(context)),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        return Semantics(
          scopesRoute: true,
          namesRoute: true,
          explicitChildNodes: true,
          label: _shown.value.label,
          child: !_opening._glass
              ? card
              // One piece that grows a little and is solid half way.
              : ScaleTransition(
                  alignment: _opening._corner(context),
                  scale: Tween<double>(
                    begin: cloudyReduceMotion(context) ? 1 : 0.96,
                    end: 1,
                  ).animate(animation!),
                  child: FadeTransition(
                    opacity: CurveTween(curve: const Interval(0, 0.5))
                        .animate(animation!),
                    child: CloudyPanelSurface(
                      shape: const CloudyGlassShape.radius(CloudyRadii.menu),
                      tonalRadius: CloudyRadii.allMenu,
                      child: card,
                    ),
                  ),
                ),
        );
      },
    ),
  );
}

/// As wide as the widest thing in [child]. A field, a slider, a drawing and the
/// like take whatever width they are given and ask for none: with one of them
/// in it, it is wide enough for that.
class _PanelWidth extends IntrinsicWidth {
  const _PanelWidth({required super.child});

  @override
  RenderIntrinsicWidth createRenderObject(BuildContext context) =>
      _RenderPanelWidth();
}

class _RenderPanelWidth extends RenderIntrinsicWidth {
  static const double _enough = 260 + 2 * CloudySpace.nested;

  @override
  void performLayout() {
    super.performLayout();
    if (size.width >= math.min(_enough, constraints.maxWidth)) return;
    var given = false;
    // It is read deep in the child, which is laid out by now.
    invokeLayoutCallback<BoxConstraints>((_) => given = _isGiven(child!));
    if (!given) return;
    child!.layout(
      constraints.tighten(width: math.min(_enough, constraints.maxWidth)),
      parentUsesSize: true,
    );
    size = child!.size;
  }

  // Whether something in [box] is only as wide as it is made. A line that
  // parts two things does as well in any width.
  static bool _isGiven(RenderBox box) {
    if (box is RenderEditable) return true;
    if (box is RenderConstrainedBox &&
        box.additionalConstraints.hasBoundedWidth) {
      return false;
    }
    final inside = <RenderObject>[];
    box.visitChildren(inside.add);
    if (inside.isEmpty) {
      // An empty box is a gap, or stands for a view that is not there yet.
      return (box is! RenderConstrainedBox ||
              box.additionalConstraints == const BoxConstraints.expand()) &&
          box.size.height > CloudySpace.cut &&
          box.getMaxIntrinsicWidth(double.infinity) == 0;
    }
    return inside.any(
      (child) =>
          child is RenderBox &&
          child.hasSize &&
          !(child.parentData is StackParentData &&
              (child.parentData! as StackParentData).isPositioned) &&
          _isGiven(child),
    );
  }
}

/// What a panel holds, and what a screen reader calls it. None equals another:
/// a builder that is a method of the app's state equals itself whatever that
/// state has become.
class _Shown {
  _Shown(this.builder, this.label);

  final WidgetBuilder builder;
  final String? label;
}

/// What both routes share: the springs, the hand-over from the same page still
/// leaving, and the finger on the back gesture.
mixin _OpeningRoute<T> on ModalRoute<T> {
  late final CloudyOpening _opening = CloudyOpening._(this, from);

  /// The id of the part it grows out of.
  Object? get from;

  Widget _content(BuildContext context);

  bool get _panel => false;

  /// Whether the package's own machine moves it.
  bool get _ownMove => true;

  bool get _reduces => cloudyMaybeReduceMotion(navigator!.context);

  AnimationController get _clock => controller!;

  // The springs decide how long a move takes; the framework only asks for a
  // length to give to what flies along (a Hero).
  static const Duration _about = Duration(milliseconds: 500);

  @override
  Duration get transitionDuration => _reduces ? CloudyMotion.near : _about;

  @override
  Duration get reverseTransitionDuration =>
      _reduces ? CloudyMotion.outNear : _about;

  @override
  AnimationController createAnimationController() {
    final leaving = _ownMove ? _opening._takeOver() : null;
    return AnimationController(
      value: leaving?.value ?? 0,
      duration: transitionDuration,
      reverseDuration: reverseTransitionDuration,
      debugLabel: debugLabel,
      vsync: navigator!,
      animationBehavior: AnimationBehavior.preserve,
    );
  }

  @override
  void install() {
    super.install();
    animation!.addStatusListener(_opening._onTurn);
    _gestures.addListener(_onUserGesture);
    if (_ownMove) _opening._begin();
  }

  @override
  TickerFuture didPush() {
    _opening._listenForEcho();
    final pushed = super.didPush();
    _giveFocusBack();
    return pushed;
  }

  @override
  void didChangePrevious(Route<Object?>? previousRoute) {
    super.didChangePrevious(previousRoute);
    _opening._below = previousRoute;
  }

  // The speed the next spring starts with, when a finger or a page that was
  // still leaving hands one over.
  double? _handed;

  Simulation _spring(double to) {
    final speed = _handed ?? _clock.velocity;
    _handed = null;
    return CloudySpringRun(
      _panel ? CloudyMotion.travel : CloudyMotion.page,
      _clock.value,
      to,
      speed,
    );
  }

  @override
  Simulation? createSimulation({required bool forward}) =>
      _ownMove && !_reduces ? _spring(forward ? 1 : 0) : null;

  @override
  bool didPop(T? result) {
    _clock.reverseDuration = reverseTransitionDuration;
    _keepFocus();
    return super.didPop(result);
  }

  // The back gesture. A page that grew out of a part comes loose under the
  // finger and stays a whole page there; its way home begins when the finger
  // lets go, at the finger's speed. A page from the side stands at the finger,
  // and a menu, or a page whose finger goes the other way, only gives.
  final _FingerSpeed _finger = _FingerSpeed();

  bool get _holds => _ownMove && !_panel && from != null;

  // Where a held page stands: just not arrived, so what is under it is there.
  static const double _taken = 0.9999;

  // How much of its way a menu gives, and a page from the side whose finger
  // comes from the edge it leaves by.
  static const double _menuGives = 0.25;
  static const double _pageGives = 0.3;

  // How far the finger is, 0 to 1; whether it came from the left edge; how high
  // it stands and set out, in shares of the screen.
  double _along = 0;
  bool _fromLeft = true;
  double? _setOut;
  double _high = 0;

  // Whether a page the finger gave back is on its way to its place.
  bool _givenBack = false;

  // A page on its way back to its place can be taken hold of again.
  @override
  bool get popGestureEnabled => _givenBack
      ? isCurrent &&
            !isFirst &&
            !willHandlePopInternally &&
            popDisposition == RoutePopDisposition.pop
      : super.popGestureEnabled;

  void _onFinger(PredictiveBackEvent event) {
    _fromLeft = event.swipeEdge == SwipeEdge.left;
    final at = event.touchOffset;
    if (at == null) return;
    final view = View.of(navigator!.context);
    _high = at.dy / math.max(1, view.physicalSize.height);
    _setOut ??= _high;
  }

  double _standsAt(double progress) {
    if (!_ownMove) return progress;
    final gives = 1 - progress * progress * progress;
    if (_panel) return 1 - _menuGives * gives;
    final rtl = Directionality.of(navigator!.context) == TextDirection.rtl;
    return _fromLeft == rtl ? 1 - _pageGives * gives : progress;
  }

  void _follow({required double along, required double down}) {
    _along = along;
    _givenBack = false;
    if (!_clock.isAnimating) _clock.value = _taken;
    _opening._hold().follow(side: _fromLeft ? 1 : -1, along: along, down: down);
  }

  @override
  void handleStartBackGesture({double progress = 0.0}) {
    super.handleStartBackGesture(
      progress: _holds ? _taken : _standsAt(progress),
    );
    if (_holds) _follow(along: 1 - progress, down: 0);
    // A page covered under the finger hears no end of the gesture.
    _finger.watch(
      navigator!,
      () => _holds ? -_along : _clock.value,
      held: () => isCurrent && (navigator?.userGestureInProgress ?? false),
    );
  }

  @override
  void handleUpdateBackGestureProgress({required double progress}) {
    if (!_holds) {
      return super.handleUpdateBackGestureProgress(
        progress: _standsAt(progress),
      );
    }
    if (!isCurrent) return;
    _follow(along: 1 - progress, down: _high - (_setOut ?? _high));
  }

  /// Hands the finger's speed to the pop that follows. A finger that was on
  /// its way back when it let go hands over none.
  void _letGo() => _sendHome(_finger.stop());

  void _sendHome(double speed) {
    _handed = math.min(0, speed);
    if (!_holds) return;
    _handed = math.max(_handed! * _pushes, -_pushesMost);
    _opening._held?.letGo();
  }

  // What the way home of a held page takes of the finger's speed, and the most
  // of it, in ways a second: a flick is felt in it and still seen all the way.
  static const double _pushes = 0.4;
  static const double _pushesMost = 1.6;

  // The finger gave the page back: once it lies in its place it has arrived.
  void _giveBack() {
    _givenBack = true;
    _setOut = null;
    _opening._held?.goBack();
    _arriveHeld();
  }

  void _arriveHeld() {
    if (!_givenBack || !(_opening._held?.rests ?? true)) return;
    _givenBack = false;
    if (isActive && !_clock.isAnimating) _clock.value = 1;
  }

  @override
  void handleCancelBackGesture() {
    if (!_ownMove || _reduces) return super.handleCancelBackGesture();
    final clock = _clock;
    if (isCurrent && !clock.isCompleted) {
      final speed = _finger.stop();
      if (_holds) {
        _giveBack();
      } else {
        _handed = speed;
        clock.animateWith(_spring(1));
      }
    }
    final holder = navigator;
    void release() => holder?.didStopUserGesture();

    if (!clock.isAnimating && !_givenBack) return release();
    late final AnimationStatusListener once;
    once = (_) {
      clock.removeStatusListener(once);
      release();
    };
    clock.addStatusListener(once);
  }

  // The framework takes focus off a page while a gesture holds it, and off a
  // page that leaves. A page that stays after all, or comes back, has its field
  // and its keyboard again.
  FocusNode? _kept;

  void _keepFocus() {
    final node = FocusManager.instance.primaryFocus;
    final context = node?.context;
    if (context == null || node is FocusScopeNode) return;
    if (CloudyOpener.routesAround(context).contains(this)) _kept = node;
  }

  void _giveFocusBack() {
    final node = _kept;
    _kept = null;
    if (node == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (isCurrent && node.context != null) node.requestFocus();
    });
  }

  // The notifier outlives the route's place in the navigator.
  late final ValueNotifier<bool> _gestures =
      navigator!.userGestureInProgressNotifier;

  void _onUserGesture() {
    if (_gestures.value) return _keepFocus();
    _setOut = null;
    // Covered under the finger: it goes back to its place under the cover.
    if (isActive && !_givenBack && !(_opening._held?.rests ?? true)) {
      _giveBack();
    }
    if (isCurrent) _giveFocusBack();
  }

  @override
  void dispose() {
    _finger.stop();
    _gestures.removeListener(_onUserGesture);
    _opening
      .._echo?.cancel()
      .._end();
    super.dispose();
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => KeyedSubtree(
    key: _opening._pageKey,
    child: _OpeningScope(
      opening: _ownMove ? _opening : null,
      child: Builder(builder: _content),
    ),
  );

  Widget? _view;
  Widget? _inView;
  AnimationStatus? _viewAt;

  // Flutter asks for this in every frame of a move, each time with a new
  // wrapping round the same page. What moves is painted, so the same view again
  // saves every build on the way; the wrapping looks at the status, and the
  // view at whether the page is on its way.
  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final page = child is ListenableBuilder ? child.child : child;
    final last = _view;
    if (last != null &&
        page != null &&
        identical(page, _inView) &&
        animation.status == _viewAt) {
      return last;
    }
    _inView = page;
    _viewAt = animation.status;
    return _view = CloudyPageBackScrub(
      route: this,
      animation: animation,
      secondaryAnimation: secondaryAnimation,
      onFinger: _onFinger,
      onCommit: _letGo,
      builder: (context, animation, secondaryAnimation, child) =>
          _OpeningView(route: this, child: child),
      child: child,
    );
  }
}

/// The speed of a finger the system reports as a progress with no speed: what
/// the page did over the last few frames. It ticks while the finger holds the
/// page, so a finger that rests reads as none.
class _FingerSpeed {
  static const Duration _window = Duration(milliseconds: 80);

  Ticker? _ticker;
  final List<(Duration, double)> _seen = [];

  /// Watches [value] until [stop], or until [held] no longer is.
  void watch(
    TickerProvider vsync,
    double Function() value, {
    required bool Function() held,
  }) {
    stop();
    _ticker = vsync.createTicker((now) {
      if (!held()) return _ticker!.stop();
      if (_seen.isNotEmpty && _seen.last.$1 == now) _seen.removeLast();
      _seen
        ..add((now, value()))
        ..removeWhere((s) => now - s.$1 > _window);
    })..start();
  }

  /// Ends the watch and answers the speed, per second.
  double stop() {
    _ticker?.dispose();
    _ticker = null;
    final seen = [..._seen];
    _seen.clear();
    if (seen.length < 2) return 0;
    final (from, a) = seen.first;
    final (to, b) = seen.last;
    return (b - a) / ((to - from).inMicroseconds / 1e6);
  }
}

/// What draws a part's content in the part's stead: a page or a menu on its
/// way, the card of a sheet. What a part draws on a layer of its own, a turning
/// mark, can only be in one place, so the part leaves out what this draws.
/// Internal: [CloudyOpener.cover] makes one known.
abstract interface class CloudyCover {
  /// How much of its content [part] draws itself: none while this draws it,
  /// all of it when this has nothing to do with [part]. Asked while painting.
  /// Whenever the answer changes, this calls [CloudyOpener.awayChanged].
  double leaves(CloudyOpener part);

  /// Whether the part's ground is gone with its content.
  bool get takesGround;

  /// Told that something in [part] is drawn anew.
  void contentChanged(CloudyOpener part);
}

/// What a panel hangs on whose part has no name of the app's: looked up again
/// each time, as an id is. Internal.
abstract interface class CloudyPanelHook {
  /// The part, where it is one of the package's presses.
  CloudyOpener? get press;

  /// Its context; null once it has left the tree.
  BuildContext? get context;

  /// Where it stands in [space], whatever it is; null while it is not drawn.
  Rect? placeIn(RenderObject space);
}

/// A part a page or a menu can grow out of: the state of a `CloudyPressable`.
/// The openings find it by its [id]. Internal.
abstract interface class CloudyOpener {
  /// Its name for the openings; null when nothing grows out of it.
  Object? get id;

  /// Its context.
  BuildContext get context;

  /// Whether it is in the tree.
  bool get mounted;

  /// Every route it sits in, the innermost first.
  List<ModalRoute<Object?>> get routes;

  /// Its box; null before its first layout.
  RenderBox? get box;

  /// The rectangle it draws in [box] now.
  Rect get look;

  /// Its fill as drawn now.
  Color get fill;

  /// Its corners as drawn now.
  BorderRadius get corners;

  /// Draws what lies on its fill, its box's corner at an offset: the row's own
  /// boxes, painted in the page instead of the list while the page stands for
  /// the row. Nothing in a row is ever built twice.
  void paintContent(PaintingContext context, Offset offset);

  /// The heroes in it, by tag.
  Map<Object, RenderCloudyHero> get heroes;

  /// Told when what stands for it may have changed.
  void awayChanged();

  /// Presses it as a finger does.
  void press();

  static final Set<CloudyOpener> _all = {};
  static CloudyOpener? _firing;

  /// The part whose press runs now; null outside one.
  static CloudyOpener? get firing => _firing;

  /// Registers [opener].
  static void join(CloudyOpener opener) => _all.add(opener);

  /// Forgets [opener].
  static void leave(CloudyOpener opener) => _all.remove(opener);

  /// Whether [opener] is in the tree and stays there.
  static bool stands(CloudyOpener opener) => _all.contains(opener);

  /// The parts in the tree that carry [id], or the one that is meant by it.
  static Iterable<CloudyOpener> byId(Object id) =>
      id is CloudyPanelHook ? [?id.press] : _all.where((o) => o.id == id);

  /// The routes around [context], the innermost first: a tab's own navigator,
  /// then the page that holds the tabs.
  static List<ModalRoute<Object?>> routesAround(BuildContext context) {
    final routes = <ModalRoute<Object?>>[];
    BuildContext? at = context;
    while (at != null) {
      final route = ModalRoute.of(at);
      if (route == null) break;
      routes.add(route);
      at = route.navigator?.context;
    }
    return routes;
  }

  // Where the part pressed last stands on the screen, as far as a finger
  // reaches; null from the next frame on, and after a key.
  static Rect? _pressedAt;

  static Rect? _placeOf(CloudyOpener opener) {
    final box = opener.box;
    if (box == null || !box.attached || !box.hasSize) return null;
    final at = MatrixUtils.transformRect(
      box.getTransformTo(null),
      Offset.zero & box.size,
    );
    return Rect.fromCenter(
      center: at.center,
      width: math.max(at.width, CloudyControls.hit),
      height: math.max(at.height, CloudyControls.hit),
    );
  }

  static final List<CloudyCover> _covers = [];

  /// Makes [cover] known: it is asked about every part from now on.
  static void cover(CloudyCover cover) => _covers.add(cover);

  /// Forgets [cover].
  static void uncover(CloudyCover cover) => _covers.remove(cover);

  /// What draws [part]'s content now, wholly or in part, the newest of several;
  /// null when the part does. Only this one paints it.
  static CloudyCover? coverOf(CloudyOpener part) {
    for (final cover in _covers.reversed) {
      if (cover.leaves(part) < 1) return cover;
    }
    return null;
  }

  /// Runs [press] as [opener]'s, so a route pushed in it knows what opened it.
  static void pressing(CloudyOpener opener, VoidCallback press) {
    final outer = _firing;
    _firing = opener;
    if (!cloudyKeyFiring) _pressedAt = _placeOf(opener);
    SchedulerBinding.instance.addPostFrameCallback((_) => _pressedAt = null);
    try {
      press();
    } finally {
      _firing = outer;
    }
  }

  /// The page or menu that stands for [opener] on the screen now, its ground
  /// included; null when none does.
  static CloudyOpening? standIn(CloudyOpener opener) =>
      switch (coverOf(opener)) {
        final CloudyOpening opening => opening,
        _ => null,
      };

  /// Told by [opener] that its content changed, for what draws it.
  static void contentChanged(CloudyOpener opener) {
    for (final cover in _covers) {
      cover.contentChanged(opener);
    }
  }
}

/// What is left of [corners] when an edge cuts [top] and [bottom] off what has
/// them: the arc meets the edge where it does on the thing itself, and is gone
/// with its height. Internal.
BorderRadius cloudyCutCorners(
  BorderRadius corners, {
  required double top,
  required double bottom,
}) {
  Radius cut(Radius corner, double by) {
    if (by <= 0 || corner.y <= 0) return corner;
    if (by >= corner.y) return Radius.zero;
    final left = 1 - by / corner.y;
    return Radius.elliptical(
      corner.x * (1 - math.sqrt(1 - left * left)),
      corner.y * left,
    );
  }

  return BorderRadius.only(
    topLeft: cut(corners.topLeft, top),
    topRight: cut(corners.topRight, top),
    bottomLeft: cut(corners.bottomLeft, bottom),
    bottomRight: cut(corners.bottomRight, bottom),
  );
}

enum _Way { grow, side, fade }

/// Where the part stands that an opening grows out of, in the opening's box.
@immutable
class _Start {
  const _Start({
    required this.box,
    required this.corner,
    required this.seen,
    required this.shown,
    required this.corners,
    required this.fill,
    required this.ground,
    required this.heroes,
    required this.scrolled,
    required this.rides,
  });

  /// The whole part, sunk under a finger.
  final Rect box;

  /// The corner its content is drawn from, not sunk.
  final Offset corner;

  /// What of it is in sight, for a page: the rest lies under an edge. A menu
  /// takes the whole button.
  final Rect seen;

  /// What the lists round it show: past that it is out of sight.
  final Rect shown;

  final BorderRadius corners;
  final Color fill;

  /// What it lies on.
  final Color ground;

  /// Where the heroes in it stand.
  final Map<Object, Offset> heroes;

  /// How far the lists round it are scrolled, all together.
  final Offset scrolled;

  /// Whether it stands at the foot of a page and goes with the keyboard: as far
  /// as that goes in a frame, and never to another place.
  final bool rides;

  /// The same part with the edges of [seen] moved by [by], and all of it along
  /// with its upper left corner.
  _Start moved(EdgeInsets by) {
    final along = Offset(by.left, by.top);
    return _Start(
      box: box.shift(along),
      corner: corner + along,
      seen: Rect.fromLTRB(
        seen.left + by.left,
        seen.top + by.top,
        seen.right + by.right,
        seen.bottom + by.bottom,
      ),
      shown: shown,
      corners: corners,
      fill: fill,
      ground: ground,
      heroes: {
        for (final MapEntry(:key, :value) in heroes.entries) key: value + along,
      },
      scrolled: scrolled,
      rides: rides,
    );
  }
}

/// How an opening is drawn in one frame.
@immutable
class _Pose {
  const _Pose({
    required this.card,
    required this.corners,
    required this.dim,
    this.fill,
    this.cut,
    this.cutWide = 0,
    this.within,
    this.contentAt = Offset.zero,
    this.content = 0,
    this.contentEnd = 0,
    this.part,
    this.heroes = const {},
    this.page = 1,
    this.head = 1,
    this.whole = 1,
    this.words = 1,
    this.shift = Offset.zero,
    this.lying,
  });

  /// The rectangle the page is seen through.
  final Rect card;

  final BorderRadius corners;

  /// How much of the scrim lies over the page below.
  final double dim;

  /// The ground under the page; null when the page brings its own.
  final Color? fill;

  /// What parts the card from the rows it lies over, as the cut of a block
  /// does; null for nothing.
  final Color? cut;

  /// How wide that is.
  final double cutWide;

  /// What the card is seen through besides, near a button that lies half out of
  /// sight; null for the whole screen.
  final Rect? within;

  /// Where the part's own content lies, and how much of it is left.
  final Offset contentAt;
  final double content;

  /// How far under [contentAt] the part ends.
  final double contentEnd;

  /// The part itself; null when it is gone, and its content is what it was.
  final CloudyOpener? part;

  /// Where what travels set out.
  final Map<Object, Offset> heroes;

  /// How much of the page shows, and how much of its head: never more, and none
  /// while the part's content still stands there.
  final double page;
  final double head;

  /// How much of the whole card shows.
  final double whole;

  /// How much of everything on its ground.
  final double words;

  /// How far the page is moved as one piece.
  final Offset shift;

  /// How a menu lies on its card, where no page is.
  final Offset? lying;
}

/// One route's opening: how far it is, which way it goes, and where the part
/// is that it grows out of. It tells its listeners about every frame.
/// Internal.
class CloudyOpening extends ChangeNotifier implements CloudyCover {
  CloudyOpening._(this.route, this.from) : _pressed = CloudyOpener._firing;

  /// The route.
  final ModalRoute<Object?> route;

  /// The id of the part it grows out of.
  final Object? from;

  // The part whose press pushed the route.
  final CloudyOpener? _pressed;

  // The part it grows out of now.
  CloudyOpener? _part;

  Route<Object?>? _below;
  GlobalKey _pageKey = GlobalKey(debugLabel: 'CloudyOpening page');
  // A panel keeps its state as glass comes under it or goes.
  GlobalKey _cardKey = GlobalKey(debugLabel: 'CloudyOpening card');

  // Decided in a move's first frame and kept until the page arrives, so a
  // move that is turned round never changes what it is.
  _Way? _way;
  _Trail _trail = _Trail();
  bool _reduces = false;
  bool _hiding = false;

  _RenderOpening? _render;

  // The part's content as it is drawn in the card, and where it was drawn.
  final LayerHandle<OpacityLayer> _content = LayerHandle<OpacityLayer>();
  Offset _contentAt = Offset.zero;

  /// The page's frame, when the page is one.
  Object? frame;

  final Map<Object, RenderCloudyHero> _heroes = {};

  // How a finger on the way back holds the page; null before the first.
  CloudyHeld? _held;

  CloudyHeld _hold() =>
      _held ??= CloudyHeld(route.navigator!)..addListener(_onHeld);

  void _onHeld() {
    _tick();
    (route as _OpeningRoute<Object?>)._arriveHeld();
  }

  // The page lies as the finger left it less and less, and in its row not at
  // all.
  double get _heldShare => _way == _Way.side ? _open : _place;

  Matrix4? _heldAt() {
    final box = _render;
    return box == null || !box.hasSize || !flying
        ? null
        : _held?.lies(box.size, _heldShare);
  }

  bool get _panel => route is PopupRoute<Object?>;

  /// Whether it is one of Apple's panes, which draw their own ground and edge,
  /// take no clip but theirs and dim nothing.
  bool get _glass => _panel && CloudyGlassSupport.instance.value;

  // Where what a panel hangs on stands in [space]; null when it is gone.
  Rect? _hangsOn(RenderObject space) =>
      _look(space)?.box ??
      switch (from) {
        final CloudyPanelHook hook => hook.placeIn(space),
        _ => null,
      };

  // The box of that.
  RenderObject? get _hook =>
      _part?.box ??
      switch (from) {
        final CloudyPanelHook hook => hook.context?.findRenderObject(),
        _ => null,
      };

  // The corner of a panel that lies on what it hangs on, [at] so far into the
  // [screen]: it reaches from there to where there is room, and from one in the
  // middle the way words run.
  static Alignment _cornerAt(Offset at, Size screen, TextDirection direction) {
    final off = at.dx - screen.width / 2;
    final right = off.abs() < 0.5 ? direction == TextDirection.rtl : off > 0;
    return Alignment(right ? 1 : -1, at.dy > screen.height / 2 ? 1 : -1);
  }

  Alignment _corner(BuildContext context) {
    final screen = route.navigator!.context.findRenderObject()! as RenderBox;
    return _cornerAt(
      _hangsOn(screen)?.center ?? Offset.zero,
      screen.size,
      Directionality.of(context),
    );
  }

  double get _open => route.animation!.value;

  /// Whether it is on its way, a finger holding it included.
  bool get flying {
    final animation = route.animation;
    if (animation == null || route.offstage) return false;
    return !animation.isCompleted && (route.isActive || !animation.isDismissed);
  }

  /// Whether it is closing for good.
  bool get _leaving => !route.isActive;

  // A double tap's second half comes within Flutter's double tap time of the
  // tap that opened or closed a page, however fast the page stands or is gone.
  Timer? _echo;

  void _listenForEcho() {
    _echo?.cancel();
    _echo = Timer(kDoubleTapTimeout, () => _echo = null);
  }

  // Where a finger last left the page, until the next frame, and where the
  // second half of a double tap that closed it would land.
  Offset? _lifted;
  Rect? _closedAt;

  void _lift(Offset at) {
    _lifted = at;
    SchedulerBinding.instance
      ..addPostFrameCallback((_) => _lifted = null)
      ..ensureVisualUpdate();
  }

  void _onTurn(AnimationStatus status) {
    if (status != AnimationStatus.reverse) return;
    final lifted = _lifted;
    final place = _closedAt = lifted == null ? null : _echoPlace(lifted);
    if (place == null) {
      _echo?.cancel();
      _echo = null;
      return;
    }
    _listenForEcho();
    // The page can be gone before the echo comes: what lies under it knows.
    for (final page in _pages) {
      page(place);
    }
  }

  // A second tap hits the same thing, not far from the first: within a finger's
  // reach of it on a part of ours, half of that round a tap on anything else.
  static Rect _echoPlace(Offset lifted) {
    final part = CloudyOpener._pressedAt;
    return part == null
        ? Rect.fromCircle(center: lifted, radius: CloudyControls.hit / 2)
        : part.intersect(
            Rect.fromCircle(center: lifted, radius: CloudyControls.hit),
          );
  }

  /// The pages in the tree, told where a finger closed something over them.
  /// Internal: a page's frame joins them.
  static final Set<void Function(Rect place)> _pages = {};

  /// Adds [page] to those told.
  static void joinPage(void Function(Rect place) page) => _pages.add(page);

  /// Takes [page] out again.
  static void leavePage(void Function(Rect place) page) => _pages.remove(page);

  /// Whether a tap at [at] on the screen is a double tap's second half: any on
  /// a page or menu that has just begun to come, and while one goes the tap
  /// that lands on the thing that closed it.
  bool echoes(Offset at) {
    if (_echo == null) return false;
    return !_leaving || (_closedAt?.contains(at) ?? false);
  }

  void _begin() {
    assert(() {
      _nameTheMiss();
      return true;
    }(), 'names an id nothing carries, in debug builds only');
    CloudyOpener.cover(this);
    route.animation!
      ..addListener(_tick)
      ..addStatusListener(_onStatus);
  }

  void _end() {
    if (!CloudyOpener._covers.remove(this)) return;
    route.animation
      ?..removeListener(_tick)
      ..removeStatusListener(_onStatus);
    _tellOpeners();
    _content.layer = null;
    _held?.dispose();
    _held = null;
    dispose();
  }

  void _onStatus(AnimationStatus status) {
    if (status.isCompleted && !route.offstage) {
      if (!(_held?.rests ?? true)) _held!.put();
      _way = null;
      _trail = _Trail();
    }
    _tick();
  }

  void _tick() {
    _drawn = null;
    if (!_leaving) _handedBack = false;
    final hiding =
        flying && !_handedBack && _way != _Way.side && _way != _Way.fade;
    if (hiding != _hiding) {
      _hiding = hiding;
      _tellOpeners();
    }
    notifyListeners();
  }

  // Whether the part went out of sight near the end of the way. The card fades
  // where it is; a part that comes back meanwhile draws itself.
  bool _handedBack = false;

  void _handBack() {
    if (_handedBack) return;
    _handedBack = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (CloudyOpener._covers.contains(this)) _tick();
    });
  }

  void _nameTheMiss() {
    final pressed = _pressed;
    if (from == null || pressed == null || pressed.id == from) return;
    if (from is CloudyPanelHook || CloudyOpener.byId(from!).isNotEmpty) return;
    String name(Object? id) =>
        id == null ? 'no id' : 'the id $id (${id.runtimeType})';
    debugPrint(
      '${route.runtimeType}: `from` is ${name(from)}, which no part carries. '
      'The part that was pressed has ${name(pressed.id)}. It opens '
      '${_panel ? 'in place' : 'from the side'}.',
    );
  }

  void _tellOpeners() {
    if (from case final from?) {
      for (final opener in CloudyOpener.byId(from)) {
        opener.awayChanged();
      }
    }
  }

  @override
  double leaves(CloudyOpener part) =>
      (part.id == from || from is CloudyPanelHook) &&
          from != null &&
          flying &&
          !_handedBack &&
          _wayNow == _Way.grow &&
          identical(_part, part)
      ? 0
      : 1;

  @override
  bool get takesGround => true;

  @override
  void contentChanged(CloudyOpener part) {
    if (_hiding && identical(_part, part)) _render?.markNeedsPaint();
  }

  // The parts that could be it, the likeliest first: the one it grows out of
  // already, the one that was pressed, then the newest.
  Iterable<CloudyOpener> get _candidates {
    final all = [if (from case final from?) ...CloudyOpener.byId(from)]
        .reversed;
    return {
      for (final o in [?_part, ?_pressed])
        if (all.contains(o)) o,
      ...all,
    };
  }

  // The page the builder made, and what its state hangs on.
  Widget? _page;
  Key _life = UniqueKey();
  bool _taken = false;

  /// Holds [page], the builder's. A route that took the place of one still
  /// leaving takes its state too, but only for the same thing: the id it grows
  /// out of names the thing, and from the side the page has to be the very
  /// same widget (a `const` one) or carry the same key.
  Widget hold(Widget page) {
    final old = _page;
    if (_taken) {
      _taken = false;
      final same =
          from != null ||
          identical(page, old) ||
          (page.key != null && old != null && Widget.canUpdate(old, page));
      if (!same) _life = UniqueKey();
    }
    _page = page;
    return KeyedSubtree(key: _life, child: page);
  }

  // The same page, still leaving: the new route takes its place and its speed,
  // and the old one is gone before the next frame.
  AnimationController? _takeOver() {
    for (final old in CloudyOpener._covers.reversed) {
      if (old is! CloudyOpening) continue;
      if (!old._leaving || old._panel != _panel) continue;
      if (!identical(old.route.navigator, route.navigator)) continue;
      final same = from != null
          ? old.from == from
          : old.from == null &&
                _pressed != null &&
                identical(old._pressed, _pressed);
      if (!same) continue;
      final leaving = old.route as _OpeningRoute<Object?>;
      final clock = leaving._clock;
      (route as _OpeningRoute<Object?>)
        .._handed = clock.velocity
        .._kept = leaving._kept;
      _pageKey = old._pageKey;
      _cardKey = old._cardKey;
      _page = old._page;
      _life = old._life;
      _taken = true;
      _part = old._part;
      _way = old._way;
      _trail = old._trail;
      _content.layer = old._content.layer;
      _contentAt = old._contentAt;
      if (old._held case final held?) {
        held
          ..removeListener(old._onHeld)
          ..addListener(_onHeld)
          ..goBack();
        _held = held;
      }
      old
        .._held = null
        .._trail = _Trail()
        .._content.layer = null;
      scheduleMicrotask(() {
        if (old.route.navigator != null) clock.value = 0;
      });
      return clock;
    }
    return null;
  }

  // Each way is decided while painting, when every box of the frame has its
  // place, by whoever asks first.
  _Way get _wayNow {
    final way = _way;
    if (way != null) return way;
    if (_reduces || _glass) return _way = _Way.fade;
    final box = _render;
    if (box == null || !box.hasSize) return _Way.grow;
    final start = _look(box);
    if (start != null) {
      _trail.begin(start, _part);
      return _way = _Way.grow;
    }
    return _way = _panel ? _Way.fade : _Way.side;
  }

  // Where the first candidate a person can see stands in [space], the whole
  // screen when null.
  _Start? _look(RenderObject? space) {
    if (from == null) return null;
    for (final candidate in _candidates) {
      final start = _seen(candidate, space);
      if (start != null) {
        _part = candidate;
        return start;
      }
    }
    return null;
  }

  // Whether a hero [tag] of [part] is the same thing as the page's: both
  // carry it, and where both say words they say the same.
  bool _alike(Object tag, CloudyOpener part) {
    final page = _heroes[tag];
    final there = part.heroes[tag];
    if (page == null || there == null) return false;
    final (a, b) = (page.words, there.words);
    return a == null || b == null || a == b;
  }

  // A part under another page of its own tab, in a tab that is not shown, or
  // outside what its list shows, is not in sight.
  _Start? _seen(CloudyOpener opener, RenderObject? space) {
    final box = opener.box;
    if (!opener.mounted || box == null || !box.attached || !box.hasSize) {
      return null;
    }
    if (_below case final below?) {
      final routes = opener.routes;
      final at = routes.indexWhere((r) => identical(r, below));
      if (at < 0 || routes.take(at).any((r) => !r.isCurrent)) return null;
    }
    if (!Visibility.of(opener.context)) return null;
    final toSpace = box.getTransformTo(space);
    final whole = MatrixUtils.transformRect(toSpace, opener.look);
    // What a leaving sheet has pushed off the screen is on its way back.
    final shown = cloudyShownIn(box, space);
    if (shown == null) return null;
    // A menu on its way goes with its button, out of sight too.
    if (!shown.overlaps(whole) && !(_panel && _way == _Way.grow)) return null;
    final seen = _panel ? whole : whole.intersect(shown);
    final corners = opener.corners;
    final top = seen.top - whole.top;
    final bottom = whole.bottom - seen.bottom;
    return _Start(
      box: whole,
      corner: MatrixUtils.transformPoint(toSpace, Offset.zero),
      seen: seen,
      shown: shown,
      corners: cloudyCutCorners(corners, top: top, bottom: bottom),
      fill: opener.fill,
      ground: CloudyGround.under(
        opener.context,
        CloudyTokens.of(opener.context).palette,
      ),
      heroes: {
        for (final MapEntry(:key, :value) in opener.heroes.entries)
          if (value.attached && value.hasSize && _alike(key, opener))
            key: MatrixUtils.transformPoint(
              value.getTransformTo(space),
              Offset.zero,
            ),
      },
      scrolled: _scrolledRound(opener),
      rides:
          opener.context.getInheritedWidgetOfExactType<CloudyKeyboardOver>() !=
          null,
    );
  }

  // The lists round the part, looked up once for each part.
  CloudyOpener? _scrolls;
  List<ScrollableState> _lists = const [];

  Offset _scrolledRound(CloudyOpener opener) {
    if (!identical(_scrolls, opener)) {
      _scrolls = opener;
      _lists = [];
      opener.context.visitAncestorElements((above) {
        if (above case StatefulElement(:final ScrollableState state)) {
          _lists.add(state);
        }
        return true;
      });
    }
    var by = Offset.zero;
    for (final list in _lists) {
      if (!list.mounted || !list.position.hasPixels) continue;
      final at = list.position.pixels;
      by += switch (list.axisDirection) {
        AxisDirection.down => Offset(0, at),
        AxisDirection.up => Offset(0, -at),
        AxisDirection.right => Offset(at, 0),
        AxisDirection.left => Offset(-at, 0),
      };
    }
    return by;
  }

  // Whether a finger that goes sideways on the closing card belongs to a list
  // under it. In one that goes up and down it would move a row nobody sees.
  bool get _sidewaysBelow =>
      _lists.isNotEmpty &&
      axisDirectionToAxis(_lists.first.axisDirection) == Axis.horizontal;

  _Shares get _shares =>
      _panel ? _Shares.panel : _trail.shares(_open, leaving: _leaving);

  // The share of the way at which a page on its way back stands in its row: a
  // spring's last pixels take as long as half its way, and nobody is to see
  // them.
  static const double _landed = 0.12;

  // How far from its row the page stands, 0 to 1.
  double get _place {
    final t = _open;
    if (_panel) return t;
    final left = _ramp(t, _landed, 1);
    return _mix(t, left * left * (2 - left), _trail.lands(t));
  }

  static double _mix(double a, double b, double t) => a + (b - a) * t;

  static double _ramp(double t, double from, double to) =>
      ((t - from) / (to - from)).clamp(0.0, 1.0);

  _Pose? _drawn;

  /// The pose in this frame, the same for everything that asks.
  _Pose _pose() => _drawn ??= _posed();

  _Pose _posed() {
    final space = _render!;
    final end = space.end;
    final t = _open;
    switch (_wayNow) {
      case _Way.fade:
        // A page's ground comes before its words, or two pages would be read
        // through each other.
        return _panel
            ? _Pose(card: end, corners: space.corners, dim: t, whole: t)
            : _Pose(
                card: end,
                corners: space.corners,
                dim: t,
                fill: space._ground,
                whole: _ramp(t, 0, 0.45),
                words: _ramp(t, 0.4, 1),
              );
      case _Way.side:
        final rtl = space.direction == TextDirection.rtl;
        final dx = (1 - t) * end.width * (rtl ? -1 : 1);
        final gap = _gap(space.size);
        return _Pose(
          card: end.shift(Offset(dx, 0)),
          corners: _within(
            _loosened(CloudyRadii.allBlock, gap),
            dx.abs() + gap,
          ),
          dim: t * _lit,
          shift: Offset(dx, 0),
        );
      case _Way.grow:
        final live = _handedBack ? null : _look(space);
        final start = _trail.follow(live, _part, t);
        final there = _trail.there(t);
        final shares = _shares;
        if (_leaving && live == null && t < shares.partGone) _handBack();
        final near = _panel ? _ahead.clamp(0.0, 1.0) : t;
        final body = _ramp(near, shares.bodyComes, shares.bodyThere);
        // On the way back the card has landed, as high as its row, before the
        // spring comes to rest.
        final place = _place;
        final lands = _panel ? 0.0 : _trail.lands(t);
        final landed = _landed * lands;
        var card = _panel
            ? cloudyUnfolded(start.seen, end, near)
            : Rect.lerp(start.seen, end, place)!;
        if (!_panel) {
          // On the way in its foot goes behind its head, so it lies on no other
          // row before it leaves its own.
          final down = _ramp(t, _landed, 1);
          final late = Rect.lerp(
            start.seen,
            end,
            _mix(down * down * (3 - 2 * down), place, lands),
          )!;
          final sides = start.rides ? late : card;
          card = Rect.fromLTRB(sides.left, card.top, sides.right, late.bottom);
        }
        // What stands at the foot of a page is a part of the block there: near
        // its place the page is as wide as that block, wears its shade, and no
        // cut parts the two.
        final apart = start.rides
            ? _ramp(t, math.max(0.06, landed), 0.24 + landed / 2)
            : 1.0;
        final gap = _gap(space.size);
        final way = BorderRadius.lerp(
          start.corners,
          _panel ? space.corners : _loosened(CloudyRadii.allBlock, gap),
          _ramp(t, landed, 0.12 + landed),
        )!;
        final left = [
          (card.left - end.left).abs(),
          (card.top - end.top).abs(),
          (card.right - end.right).abs(),
          (card.bottom - end.bottom).abs(),
        ].reduce(math.max);
        return _Pose(
          card: card,
          corners: _panel ? way : _within(way, left + gap),
          dim: place * _lit,
          // From the tone the finger left on the row it goes straight over into
          // the page's: half way between a warm tone and the page's lies a grey
          // that belongs to neither.
          fill: _panel
              ? start.fill
              : Color.alphaBlend(
                  space._shade(place * (1 - apart)),
                  cloudyOklabLerp(
                    start.fill,
                    space._ground,
                    _ramp(t, 0.14, 0.4),
                    space._declared,
                  ),
                ),
          cut: _panel ? null : (start.rides ? space._ground : start.ground),
          cutWide: CloudySpace.cut * apart,
          within: _panel
              ? _listEdge(start, Offset.zero & space.size, card, t)
              : null,
          // A button stays where it is while its menu grows round it; a row
          // goes with its page.
          contentAt: _panel
              ? start.corner + _kept(start.seen, card)
              : card.topLeft + (start.corner - start.seen.topLeft),
          content:
              1 - _ramp(_panel ? _ahead : t, shares.partWhole, shares.partGone),
          contentEnd: start.box.bottom - start.corner.dy,
          part: live == null ? null : _part,
          heroes: start.heroes,
          page: body,
          head: math.min(body, _ramp(near, shares.headComes, shares.headThere)),
          // The words go before their ground lets the rows below through: two
          // lines of text never lie over each other.
          whole: _ramp(there, 0, 0.5),
          words: _ramp(there, 0.5, 1),
          // A page's content already stands on its own edges, so it only
          // moves up and down; a menu's grows with its card.
          shift: _panel ? Offset.zero : Offset(0, card.top),
          lying: _panel ? cloudyLying(end, card, space.direction) : null,
        );
    }
  }

  // How round a finger makes the page: its corners are there soon after it has
  // come loose. In pixels, as what is left of the way counts for a corner.
  double _gap(Size screen) =>
      math.max(0, 3 * (_held?.gap(screen) ?? 0) * _heldShare);

  // A whole page wears a wider corner than the block it goes back into.
  static BorderRadius _loosened(BorderRadius corners, double gap) =>
      BorderRadius.lerp(
        corners,
        const BorderRadius.all(Radius.circular(CloudyRadii.dock)),
        _ramp(gap, 0, CloudyRadii.dock),
      )!;

  // What the finger lets through of the scrim: a page that comes loose shows
  // where it goes back to.
  double get _lit =>
      1 - _clearer * (_held?.loose ?? 0).clamp(0.0, 1.0) * _heldShare;
  static const double _clearer = 0.35;

  // A page's corner goes square over its last pixels.
  static BorderRadius _within(BorderRadius corners, double left) {
    Radius cap(Radius r) =>
        Radius.elliptical(math.min(r.x, left), math.min(r.y, left));
    return BorderRadius.only(
      topLeft: cap(corners.topLeft),
      topRight: cap(corners.topRight),
      bottomLeft: cap(corners.bottomLeft),
      bottomRight: cap(corners.bottomRight),
    );
  }

  // A spring comes to rest slowly: the button a closing menu gives way to comes
  // by where the menu will be in a moment, or the card would stand empty.
  double get _ahead {
    final speed = (route as _OpeningRoute<Object?>)._clock.velocity;
    return _open + math.min(speed, 0) * _moment;
  }

  // In seconds.
  static const double _moment = 0.042;

  // From here on a menu lies over the page, and no longer in the list of its
  // button.
  static const double _free = 0.3;

  // Where [content] stands to stay where it is, or inside [card] once that has
  // left the place.
  static Offset _kept(Rect content, Rect card) {
    double keep(double at, double length, double low, double high) =>
        at.clamp(low, math.max(low, high - length)) - at;
    return Offset(
      keep(content.left, content.width, card.left, card.right),
      keep(content.top, content.height, card.top, card.bottom),
    );
  }

  // The screen without what the lists round the button cover, while the menu is
  // near it.
  static Rect? _listEdge(_Start start, Rect screen, Rect card, double t) {
    final list = start.shown.intersect(screen);
    final within = Rect.lerp(
      list.isEmpty ? Rect.zero : list,
      screen,
      _ramp(t, 0, _free),
    )!;
    return within.expandToInclude(card) == within ? null : within;
  }

  // Set while a hero asks for its place in the page at rest.
  bool _resting = false;

  // The page's head, once its frame has asked where that stands.
  RenderBox? _head;

  /// Where the page's [head] stands off its place: at the card's top, and by
  /// [under] lower as it leaves its row.
  Offset headShift(RenderBox head, double under) {
    if (_resting || !flying) return Offset.zero;
    final pose = _pose();
    if (_way != _Way.grow) return pose.shift;
    _head = head;
    // The whole page goes with the lowest thing that travels into its head: the
    // rest of that line stands on it, and the body stays clear of the row's
    // last line.
    if (_lowestIn(head, pose) case final lowest? when !_panel) {
      return Offset(0, _wayOf(lowest, pose).dy - _restOf(lowest).dy);
    }
    return pose.shift + Offset(0, under * (1 - _place));
  }

  Object? _lowestIn(RenderBox head, _Pose pose) {
    Object? lowest;
    var low = double.negativeInfinity;
    for (final MapEntry(key: tag, value: hero) in _heroes.entries) {
      if (!pose.heroes.containsKey(tag) || !hero.hasSize) continue;
      if (!_lies(hero, head)) continue;
      final at = _restOf(tag).dy;
      if (at > low) (lowest, low) = (tag, at);
    }
    return lowest;
  }

  // Down to here the page waits for the part's content to go: its head, and
  // whatever would lie under that content.
  double _coveredTo(_Pose pose) {
    final part = pose.contentAt.dy + pose.contentEnd - CloudySpace.inset;
    final head = _head;
    if (head == null || !head.attached || !head.hasSize) return part;
    final bottom = MatrixUtils.transformPoint(
      head.getTransformTo(_render),
      Offset(0, head.size.height),
    ).dy;
    return math.max(part, bottom);
  }

  static bool _lies(RenderObject inner, RenderObject outer) {
    for (RenderObject? up = inner; up != null; up = up.parent) {
      if (identical(up, outer)) return true;
    }
    return false;
  }

  /// Where the page's foot stands off its place: at the card's bottom, and
  /// under it for as much as it does not show, so the body has that room.
  Offset footShift() {
    if (_resting || !flying) return Offset.zero;
    final pose = _pose();
    if (_way != _Way.grow) return pose.shift;
    final bottom = _render!.end.bottom;
    final short = bottom - pose.card.bottom;
    if (_footBelow case final start?) {
      // From where that stood to its own place, which is over the keyboard.
      final way = bottom - start.seen.bottom;
      final under = CloudySpace.edge + _render!._safe.bottom;
      return Offset(0, way <= 0 ? 0 : short * (under / way - 1));
    }
    return Offset(0, (1 - footShows) * _footHeight - short);
  }

  // What stood at the foot of the page below, when the page grows out of that:
  // its own foot takes the place, and comes as soon as it is empty.
  _Start? get _footBelow => switch (_trail.last) {
    final start? when start.rides => start,
    _ => null,
  };

  /// What [read] says of places in the page as it stands once it is open.
  T atRest<T>(T Function() read) {
    _resting = true;
    try {
      return read();
    } finally {
      _resting = false;
    }
  }

  /// How high [body], a page's own, is between the head and the foot as they
  /// stand now: on the way the card has less room for it. Asked while painting.
  double roomFor(RenderBox body) {
    if (!flying || _panel || _wayNow != _Way.grow) return body.size.height;
    double top() => MatrixUtils.transformPoint(
      body.getTransformTo(_render),
      Offset.zero,
    ).dy;
    final now = top();
    final rest = atRest(top);
    return math.max(0, body.size.height + footShift().dy - (now - rest));
  }

  // The foot is the last piece a page's frame lists.
  double get _footHeight {
    RenderObject? foot;
    if (frame case final RenderObject frame) {
      frame.visitChildren((piece) => foot = piece);
    }
    return switch (foot) {
      final RenderBox foot when foot.hasSize => foot.size.height,
      _ => 0,
    };
  }

  /// How much of the page's foot shows: a box to type in comes once the card
  /// has room for it under the page's words.
  double get footShows => !flying || _panel || _wayNow != _Way.grow
      ? 1
      : _footBelow != null
      ? _ramp(_open, 0.2, 0.45)
      : _ramp(_open, 0.5, 0.85);

  /// How much of the page's content shows, for what is drawn over the page and
  /// belongs to it. Asked while painting.
  double get pageShows {
    if (!flying) return 1;
    final pose = _pose();
    return pose.page * pose.words * pose.whole;
  }

  /// Whether the page is on its way with its content already in sight.
  bool get showing => flying && _open > _shares.bodyComes;

  /// Whether a page's body can be reached: not before the page has arrived.
  bool get bodyLive => !flying;

  /// Whether the hero [tag] is drawn by the opening now, on its way from
  /// the part to its place in the page.
  bool carries(Object tag) =>
      flying &&
      _wayNow == _Way.grow &&
      _heroes.containsKey(tag) &&
      _pose().heroes.containsKey(tag);

  /// How much a sign at [box] in a page's head shows while the page's words
  /// are on their way: nothing under the topmost word, and in as the word
  /// clears it by [CloudySpace.inset].
  double headSignShows(RenderBox box) {
    final space = _render;
    if (space == null || !flying || _wayNow != _Way.grow) return 1;
    final pose = _pose();
    final tag = _leaderOf(pose);
    final end = tag == null ? null : _endsOf(tag, pose);
    final page = end?.page;
    final mate = end?.mate;
    if (tag == null || page == null || mate == null) return 1;
    final share = _place.clamp(0.0, 1.0);
    final size = mate.size + (page.size - mate.size) * share;
    final (pa, ma) = _sides(page, mate, share);
    final at = _wayOf(tag, pose, words: true);
    final sign = MatrixUtils.transformRect(
      box.getTransformTo(space),
      Offset.zero & box.size,
    );
    var gap = double.infinity;
    for (final (i, (w, room)) in [
      (page, _heroes[tag]!.child!.size),
      (mate, _part!.heroes[tag]!.child!.size),
    ].indexed) {
      if ((i == 0 ? pa : ma) <= 0) continue;
      final k = size / w.size;
      final box = Rect.fromLTRB(
        at.dx - k * w.at.dx,
        at.dy - k * w.at.dy,
        at.dx + k * (room.width - w.at.dx),
        at.dy + k * (room.height - w.at.dy),
      );
      if (box.bottom <= sign.top || box.top >= sign.bottom) continue;
      final by = math.max(sign.left - box.right, box.left - sign.right);
      if (by < gap) gap = math.max(0, by);
    }
    return gap.isInfinite ? 1 : (gap / CloudySpace.inset).clamp(0.0, 1.0);
  }

  // How much of each side shows at [share] of the way. One stays whole until
  // the other is, as two that are half there make nothing whole. Words cut or
  // wrapped differently are not one word, so only the side nearer its place
  // shows, and they swap half way.
  static (double, double) _sides(_Words? page, _Words? mate, double share) =>
      page != null &&
          mate != null &&
          (page.cut || mate.cut || page.lines != mate.lines)
      ? (share >= 0.5 ? (1, 0) : (0, 1))
      : (math.min(1, 2 * share), math.min(1, 2 * (1 - share)));

  void _paintHeroes(PaintingContext context, Offset offset, _Pose pose) {
    final share = _place.clamp(0.0, 1.0);
    for (final MapEntry(key: tag, value: hero) in _heroes.entries) {
      final child = hero.child;
      final end = _endsOf(tag, pose);
      if (child == null || !hero.hasSize || end == null) continue;
      final at = offset + _wayOf(tag, pose, words: true);
      final mate = _part?.heroes[tag]?.child;
      if (mate == null || !mate.hasSize) {
        context.paintChild(child, at);
        continue;
      }
      // What the page shows goes over into what its part shows now as it
      // comes back, and the part's goes over into the page's on the way in.
      final page = end.page;
      final other = end.mate;
      final both = page != null && other != null;
      final size = both ? other.size + (page.size - other.size) * share : null;
      final (pa, ma) = _sides(page, other, share);
      for (final (i, (box, word)) in [(child, page), (mate, other)].indexed) {
        final a = ((i == 0 ? pa : ma) * 255).round();
        if (a <= 0) continue;
        context.pushOpacity(at, a, (context, offset) {
          if (word == null || size == null) {
            context.paintChild(box, offset);
            return;
          }
          final scale = size / word.size;
          context.pushTransform(
            true,
            offset,
            Matrix4.diagonal3Values(scale, scale, 1)
              ..translateByDouble(-word.at.dx, -word.at.dy, 0, 1),
            (context, offset) => context.paintChild(box, offset),
          );
        });
      }
    }
  }

  // The words [box] draws: their letters' size, where the first line starts
  // and stands in its box, whether they are cut, and how many lines they take.
  static _Words? _wordsIn(RenderBox? box) {
    if (box == null || !box.attached || !box.hasSize) return null;
    RenderParagraph? text;
    void look(RenderObject one) {
      if (text != null) return;
      if (one is RenderParagraph) {
        text = one;
      } else {
        one.visitChildren(look);
      }
    }

    look(box);
    final p = text;
    if (p == null) return null;
    final size = p.textScaler.scale(p.text.style?.fontSize ?? 0);
    if (size <= 0) return null;
    const first = TextPosition(offset: 0);
    final line = p.getFullHeightForCaret(first);
    final at = p.getOffsetForCaret(first, Rect.zero) + Offset(0, line / 2);
    return (
      size: size,
      at: MatrixUtils.transformPoint(p.getTransformTo(box), at),
      cut: p.didExceedMaxLines,
      lines: line <= 0 ? 1 : (p.size.height / line).round(),
    );
  }

  // Where [tag]'s two sides stand on the screen, and the words each shows.
  _Ends? _endsOf(Object tag, _Pose pose) {
    final from = pose.heroes[tag];
    if (from == null) return null;
    return (
      from: from,
      rest: _restOf(tag),
      page: _wordsIn(_heroes[tag]?.child),
      mate: _wordsIn(_part?.heroes[tag]?.child),
    );
  }

  // Where [tag] stands in the page at rest.
  Offset _restOf(Object tag) {
    _resting = true;
    final rest = MatrixUtils.transformPoint(
      _heroes[tag]!.getTransformTo(_render),
      Offset.zero,
    );
    _resting = false;
    return rest;
  }

  // The topmost one of what travels; null where nothing does.
  Object? _leaderOf(_Pose pose) {
    Object? leader;
    for (final MapEntry(key: tag, value: hero) in _heroes.entries) {
      final from = pose.heroes[tag];
      if (from == null || !hero.hasSize) continue;
      if (leader == null || from.dy < pose.heroes[leader]!.dy) leader = tag;
    }
    return leader;
  }

  // Where [tag] is drawn on its way. The leader, the name, goes straight; the
  // others close up to it over nearly the whole way, and slowly near the row,
  // where a line of the row's can stand between them.
  static const double _apart = 0.15;

  Offset _wayOf(Object tag, _Pose pose, {bool words = false}) {
    final end = _endsOf(tag, pose)!;
    final (from, rest) = _ends(end, words);
    final leader = _leaderOf(pose);
    final place = _place;
    if (_panel || leader == null || leader == tag) {
      return Offset.lerp(from, rest, place)!;
    }
    final (lead, leadRest) = _ends(_endsOf(leader, pose)!, words);
    final closes = _ramp(place, _apart, 1);
    return Offset.lerp(lead, leadRest, place)! +
        Offset.lerp(
          from - lead,
          rest - leadRest,
          closes * closes * (3 - 2 * closes),
        )!;
  }

  // Where a side's words start and rest: off its box, or where both say
  // words, off the first line of those words.
  static (Offset, Offset) _ends(_Ends end, bool words) {
    final (page, mate) = (end.page, end.mate);
    return words && page != null && mate != null
        ? (end.from + mate.at, end.rest + page.at)
        : (end.from, end.rest);
  }

  // How far the opening draws [hero] from where its page now has it.
  Offset _carriedBy(RenderCloudyHero hero, Object tag) =>
      _wayOf(tag, _pose()) -
      MatrixUtils.transformPoint(hero.getTransformTo(_render), Offset.zero);

  CapturedThemes? _themes;

  /// [child] in the themes around the part it grew out of.
  Widget themed(Widget child) {
    // Never one that has left the tree since the page grew out of it.
    final part = switch (from) {
      final CloudyPanelHook hook => hook.context,
      _ => _candidates.firstOrNull?.context,
    };
    if (part != null) {
      _themes ??= InheritedTheme.capture(
        from: part,
        to: route.navigator!.context,
      );
    }
    return _themes?.wrap(child) ?? child;
  }

  bool _landedEcho = false;

  // A tap at [at] in its box, while it is on its way.
  void _tap(Offset at) {
    if (!flying || _landedEcho) return;
    if (route.navigator?.userGestureInProgress ?? true) return;
    final inside = _pose().card.contains(at);
    if (_leaving) {
      final opener = _candidates.firstOrNull ?? _pressed;
      if (inside && opener != null && opener.mounted) {
        CloudyOpener.pressing(opener, opener.press);
      }
    } else if (!inside) {
      route.navigator!.maybePop();
    }
  }
}

// The words a hero shows: their letters' size, where the first line starts
// and stands in the hero child's box, whether they are cut, and their lines.
typedef _Words = ({double size, Offset at, bool cut, int lines});

// Where a hero's two sides start and rest on the screen, and their words.
typedef _Ends = ({Offset from, Offset rest, _Words? page, _Words? mate});

/// Between which shares of the way a part's content goes and its page's comes.
/// On both ways one is gone before the other comes: words that lie over each
/// other read as neither.
@immutable
class _Shares {
  const _Shares({
    required this.partWhole,
    required this.partGone,
    required this.headComes,
    required this.headThere,
    required this.bodyComes,
    required this.bodyThere,
  });

  /// Those of the way in at 0, those of the way back at 1.
  factory _Shares.between(double closing) {
    double at(double Function(_Shares) of) {
      final from = of(_opens);
      return from + (of(_closes) - from) * closing;
    }

    return _Shares(
      partWhole: at((s) => s.partWhole),
      partGone: at((s) => s.partGone),
      headComes: at((s) => s.headComes),
      headThere: at((s) => s.headThere),
      bodyComes: at((s) => s.bodyComes),
      bodyThere: at((s) => s.bodyThere),
    );
  }

  final double partWhole;
  final double partGone;
  final double headComes;
  final double headThere;
  final double bodyComes;
  final double bodyThere;

  /// A menu has no head, and all of it lies over its button.
  static const _Shares panel = _Shares(
    partWhole: 0.02,
    partGone: 0.13,
    headComes: 0.08,
    headThere: 0.2,
    bodyComes: 0.08,
    bodyThere: 0.2,
  );

  // The way in is fast where a row ends: the card stands empty for no more than
  // a picture, and its page is there early.
  static const _Shares _opens = _Shares(
    partWhole: 0,
    partGone: 0.18,
    headComes: 0.18,
    headThere: 0.42,
    bodyComes: 0.18,
    bodyThere: 0.42,
  );

  // The way back is slow there, a spring's last pixels take long: a row that is
  // nearly back is to look like one. Its words come when the last of the page's
  // are gone: the card is as high as both only for a moment.
  static const _Shares _closes = _Shares(
    partWhole: 0.16,
    partGone: 0.38,
    headComes: 0.38,
    headThere: 0.62,
    bodyComes: 0.38,
    bodyThere: 0.62,
  );

  /// From here on both ways show the whole page and nothing of the row.
  static final double settled = math.max(_opens.settles, _closes.settles);

  double get settles => math.max(headThere, bodyThere);
}

/// Where the part has been seen in a move, and what of that the card still
/// carries: a row that is suddenly elsewhere, gone or back again never moves
/// the card at once, and a page that turns round never changes what it shows at
/// once.
class _Trail {
  /// Where the part was last seen.
  _Start? last;

  CloudyOpener? _part;
  bool _gone = false;

  // How far what is drawn stands off the part, and the share of the way at
  // which that began. It is gone at either end of the way.
  EdgeInsets _off = EdgeInsets.zero;
  double _offAt = 0;

  // How much of the card showed when the part went or came back, and when that
  // was.
  double _showed = 1;
  double _showedAt = 1;

  // How far the part moved in the last frame by itself, its lists aside.
  Offset _step = Offset.zero;

  // A frame's step that differs this much (24px) from the one before is no
  // movement: the rows have changed places.
  static const double _leap = 24;

  // 1 at [at], 0 at either end of the way.
  static double _share(double t, double at) =>
      t <= at ? (at == 0 ? 0 : t / at) : (at == 1 ? 0 : (1 - t) / (1 - at));

  // Whether the page is on its way back, how much its shares were those of the
  // way back when it turned, and where that was.
  bool _back = false;
  double _closing = 0;
  double _turnedAt = 0;

  double _closingAt(double t) => _turned(_closing, _share(t, _turnedAt));

  // What was [then] when the page turned, with [left] of that still there.
  double _turned(double then, double left) {
    final end = _back ? 1.0 : 0.0;
    return end + (then - end) * left;
  }

  // As [_closing], for where the card stands.
  double _landing = 0;

  /// How much the card goes ahead of the way to land in its row, with [t] of
  /// the way done. It is seen all the way: it begins at nothing, so a card that
  /// is turned round keeps its speed too.
  double lands(double t) {
    const landed = CloudyOpening._landed;
    final left = _back && _turnedAt > landed
        ? CloudyOpening._ramp(t, landed, _turnedAt)
        : _share(t, _turnedAt);
    return _turned(_landing, left * (2 - left));
  }

  /// The shares with [t] of the way done.
  _Shares shares(double t, {required bool leaving}) {
    if (leaving != _back) {
      final closing = _closingAt(t);
      _landing = t < 1 ? lands(t) : (leaving ? 1 : 0);
      _back = leaving;
      _turnedAt = t;
      // While the page alone shows, nobody sees them change.
      _closing = t < _Shares.settled ? closing : (leaving ? 1 : 0);
    }
    return _Shares.between(_closingAt(t));
  }

  static EdgeInsets _between(Rect a, Rect b) => EdgeInsets.fromLTRB(
    a.left - b.left,
    a.top - b.top,
    a.right - b.right,
    a.bottom - b.bottom,
  );

  /// Sets out from [start], where [part] is.
  void begin(_Start start, CloudyOpener? part) {
    last = start;
    _part = part;
  }

  /// Where the card sets out from with [t] of the way done: at [live], the
  /// place [part] is seen at now, null when it is not.
  _Start follow(_Start? live, CloudyOpener? part, double t) {
    final last = this.last;
    if ((live == null) != _gone) {
      _showed = there(t);
      _showedAt = t;
    }
    if (live != null && last != null) {
      final by = live.corner - last.corner;
      final own = by + (live.scrolled - last.scrolled);
      final other = _gone || !identical(part, _part);
      final leaps =
          other ||
          !live.rides &&
              (math.min(by.distance, (own - _step).distance) > _leap ||
                  (live.box.height - last.box.height).abs() > _leap);
      if (leaps) {
        final along = other ? Offset.zero : by - own;
        _off = _between(
          last.moved(_off * _share(t, _offAt)).seen.shift(along),
          live.seen,
        );
        _offAt = t;
      }
      if (leaps) {
        _step = Offset.zero;
      } else if (own != Offset.zero) {
        _step = own;
      }
    }
    _gone = live == null;
    _part = part;
    final now = this.last = live ?? last!;
    return _off == EdgeInsets.zero ? now : now.moved(_off * _share(t, _offAt));
  }

  /// How much of the card is there with [t] of the way done: all of it, or,
  /// once the part is gone, less toward the part's end of the way.
  double there(double t) {
    if (_showed == 1) {
      if (!_gone) return 1;
      return CloudyOpening._ramp(t, 0, _showedAt.clamp(0.001, 0.3));
    }
    if (t >= _showedAt) {
      return _showed + (1 - _showed) * CloudyOpening._ramp(t, _showedAt, 1);
    }
    final end = _gone ? 0.0 : 1.0;
    return end + (_showed - end) * t / _showedAt;
  }
}

class _OpeningScope extends InheritedWidget {
  const _OpeningScope({required this.opening, required super.child});

  final CloudyOpening? opening;

  @override
  bool updateShouldNotify(_OpeningScope oldWidget) =>
      !identical(opening, oldWidget.opening);
}

/// The opening of the page at [context]; null on a page no opening of ours
/// moves. Internal: a page's frame reads it.
CloudyOpening? cloudyOpeningOf(BuildContext context) =>
    context.dependOnInheritedWidgetOfExactType<_OpeningScope>()?.opening;

/// Marks what lies in the part [opener], for the heroes in it. Null hands
/// them to the page: a head that is pressed as one is still where they arrive.
/// Internal.
class CloudyOpenerScope extends InheritedWidget {
  /// Marks [child] as [opener]'s.
  const CloudyOpenerScope({
    required this.opener,
    required super.child,
    super.key,
  });

  /// The part.
  final CloudyOpener? opener;

  @override
  bool updateShouldNotify(CloudyOpenerScope oldWidget) =>
      !identical(opener, oldWidget.opener);
}

/// Something a part and its page both show, the name and the mark of a
/// session: it travels from its place in the part to its place in the page at
/// its own size, never stretched and never faded.
///
/// Wrap it on both sides under one [tag], in the same style. Two heroes of one
/// tag travel only when both give the same [words], or one gives none; what
/// one shows goes over into what the other shows as it travels, the part's
/// into the page's on the way in, the page's into the part's on the way home.
/// Whatever is not a hero fades.
class CloudyHero extends StatelessWidget {
  /// Lets [child] travel as [tag].
  const CloudyHero({
    required this.tag,
    required this.child,
    this.words,
    super.key,
  });

  /// Its name on both sides: `'name'`, `'mark'`.
  final Object tag;

  /// The words it shows, where it is words: two heroes of one tag travel only
  /// when both say the same; null travels with any.
  final String? words;

  /// What travels.
  final Widget child;

  @override
  Widget build(BuildContext context) => _Hero(
    tag: tag,
    opener: context
        .dependOnInheritedWidgetOfExactType<CloudyOpenerScope>()
        ?.opener,
    page: cloudyOpeningOf(context),
    words: words,
    child: child,
  );
}

class _Hero extends SingleChildRenderObjectWidget {
  const _Hero({
    required this.tag,
    required this.opener,
    required this.page,
    required this.words,
    required super.child,
  });

  final Object tag;
  final CloudyOpener? opener;
  final CloudyOpening? page;
  final String? words;

  // The part holds it, or the page.
  @override
  RenderCloudyHero createRenderObject(BuildContext context) =>
      RenderCloudyHero()..place(tag, opener, page, words);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudyHero renderObject,
  ) => renderObject.place(tag, opener, page, words);
}

/// The box behind [CloudyHero]. Internal.
class RenderCloudyHero extends RenderProxyBox {
  Object? _tag;
  CloudyOpener? _opener;
  CloudyOpening? _page;
  String? _words;
  bool _carried = false;

  /// What it says, where it is words; null when it says nothing.
  String? get words => _words;

  /// Says what it is called and what holds it.
  void place(
    Object tag,
    CloudyOpener? opener,
    CloudyOpening? page,
    String? words,
  ) {
    if (_tag == tag &&
        identical(_opener, opener) &&
        identical(_page, page) &&
        _words == words) {
      return;
    }
    if (attached) _leave();
    _tag = tag;
    _opener = opener;
    _page = page;
    _words = words;
    if (attached) _join();
    markNeedsPaint();
  }

  void _join() {
    if (_opener != null) {
      _opener!.heroes[_tag!] = this;
    } else if (_page != null) {
      _page!._heroes[_tag!] = this;
      _page!.addListener(_look);
    }
  }

  void _leave() {
    if (_opener != null) {
      if (identical(_opener!.heroes[_tag], this)) {
        _opener!.heroes.remove(_tag);
      }
    } else if (_page != null) {
      if (identical(_page!._heroes[_tag], this)) {
        _page!._heroes.remove(_tag);
      }
      _page!.removeListener(_look);
    }
  }

  void _look() {
    if (_page!.flying == _carried) return;
    markNeedsPaint();
    if (_carried) markNeedsSemanticsUpdate();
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

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final page = _opener == null ? _page : null;
    if (page == null || page._resting || !page.carries(_tag!)) return;
    final by = page._carriedBy(this, _tag!);
    transform.translateByDouble(by.dx, by.dy, 0, 1);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    // The page's hero is the one that flies; the part's makes room.
    final part = _opener;
    final opening = part == null ? _page : CloudyOpener.standIn(part);
    _carried = opening?.flying ?? false;
    if (opening?.carries(_tag!) ?? false) return;
    super.paint(context, offset);
  }
}

/// The opening on the screen: the scrim, the card, the part's look in it and
/// the page.
class _OpeningView extends StatelessWidget {
  const _OpeningView({required this.route, required this.child});

  final _OpeningRoute<Object?> route;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final opening = route._opening.._reduces = cloudyReduceMotion(context);
    final p = CloudyTokens.of(context).palette;
    final media = MediaQuery.of(context);
    final view = _OpeningBox(
      opening: opening,
      safe: media.padding + media.viewInsets,
      scrim: p.backdrop,
      ground: route._panel ? p.surface1 : p.bg,
      edge: p.ink,
      declared: p.declared,
      direction: Directionality.of(context),
      gestures: media.gestureSettings,
      child: route._panel
          ? child
          : CloudyPushed(route: route, ground: p.bg, child: child),
    );
    if (route._panel) return view;
    final held = CloudyHeldBox(
      moves: opening,
      lies: opening._heldAt,
      child: view,
    );
    if (Theme.of(context).platform != TargetPlatform.iOS) return held;
    return _EdgeSwipe(route: route, child: held);
  }
}

/// Takes the second half of a double tap round a page Apple's transition
/// moves, as the opening does round ours.
class _Echoes extends SingleChildRenderObjectWidget {
  const _Echoes({required this.opening, required super.child});

  final CloudyOpening opening;

  @override
  _RenderEchoes createRenderObject(BuildContext context) =>
      _RenderEchoes(opening);
}

class _RenderEchoes extends RenderProxyBox {
  _RenderEchoes(this.opening);

  final CloudyOpening opening;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    final hit =
        opening.echoes(localToGlobal(position)) ||
        super.hitTest(result, position: position);
    if (hit) result.add(BoxHitTestEntry(this, position));
    return hit;
  }

  @override
  void handleEvent(PointerEvent event, BoxHitTestEntry entry) {
    if (event is PointerUpEvent) opening._lift(event.position);
  }
}

/// The edge swipe of a page the package moves on iOS: Apple's gesture on
/// Apple's strip. The page comes loose under the finger and goes home, or back
/// to its place, when that lets go.
class _EdgeSwipe extends StatefulWidget {
  const _EdgeSwipe({required this.route, required this.child});

  final _OpeningRoute<Object?> route;
  final Widget child;

  @override
  State<_EdgeSwipe> createState() => _EdgeSwipeState();
}

class _EdgeSwipeState extends State<_EdgeSwipe> {
  // Apple's strip, as the framework's own detector has it.
  static const double _strip = 20;

  late final HorizontalDragGestureRecognizer _drag =
      HorizontalDragGestureRecognizer(debugOwner: this)
        ..onStart = _start
        ..onUpdate = _move
        ..onEnd = _end
        ..onCancel = _cancel;
  bool _held = false;

  // How far the finger went, in shares of the page.
  Offset _by = Offset.zero;

  void _start(DragStartDetails details) {
    _held = true;
    _by = Offset.zero;
    _from = null;
    widget.route._fromLeft = Directionality.of(context) == TextDirection.ltr;
  }

  @override
  void dispose() {
    _drag.dispose();
    super.dispose();
  }

  void _down(PointerDownEvent event) {
    if (widget.route.popGestureEnabled && !cloudyReduceMotion(context)) {
      _drag.addPointer(event);
    }
  }

  double _share(double dx) {
    final width = context.size!.width;
    return Directionality.of(context) == TextDirection.rtl
        ? -dx / width
        : dx / width;
  }

  // The app can close or cover the page under the finger; the drag then ends.
  bool get _live => _held && widget.route.isCurrent;

  void _move(DragUpdateDetails details) {
    if (!_live) return;
    // The recognizer reports the way along its own axis alone.
    _by = Offset(
      _by.dx + _share(details.primaryDelta!),
      details.localPosition.dy / context.size!.height,
    );
    widget.route._follow(
      along: math.max(0, _by.dx),
      down: _by.dy - (_from ??= _by.dy),
    );
  }

  // How high the finger set out.
  double? _from;

  void _end(DragEndDetails details) => _letGo(_share(details.primaryVelocity!));

  void _cancel() => _letGo(0);

  void _letGo(double speed) {
    if (!_held) return;
    final live = _live;
    _held = false;
    final route = widget.route;
    final clock = route._clock;
    if (!live) {
      // Covered mid-swipe: it goes back to its place under the cover.
      if (route.isActive && !clock.isCompleted) route._giveBack();
      return;
    }
    // Apple's rule: a flick decides by its direction, a rest by the half.
    final closes = speed.abs() >= 1 ? speed > 0 : _by.dx > 0.5;
    if (closes && route.popDisposition == RoutePopDisposition.pop) {
      route
        .._sendHome(-speed)
        ..navigator!.pop();
      return;
    }
    route._giveBack();
    if (closes) route.navigator!.maybePop();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.passthrough,
    children: [
      widget.child,
      PositionedDirectional(
        start: 0,
        top: 0,
        bottom: 0,
        width: math.max(_strip, MediaQuery.paddingOf(context).left),
        child: Listener(
          onPointerDown: _down,
          behavior: HitTestBehavior.translucent,
        ),
      ),
    ],
  );
}

class _OpeningBox extends SingleChildRenderObjectWidget {
  const _OpeningBox({
    required this.opening,
    required this.safe,
    required this.scrim,
    required this.edge,
    required this.ground,
    required this.declared,
    required this.direction,
    required this.gestures,
    required super.child,
  });

  final CloudyOpening opening;
  final EdgeInsets safe;
  final Color scrim;
  final Color edge;
  final Color ground;
  final Map<int, CloudyChannels> declared;
  final TextDirection direction;
  final DeviceGestureSettings gestures;

  @override
  _RenderOpening createRenderObject(BuildContext context) =>
      _RenderOpening(opening)..take(this);

  @override
  void updateRenderObject(BuildContext context, _RenderOpening renderObject) =>
      renderObject.take(this);
}

class _RenderOpening extends RenderBox
    with RenderObjectWithChildMixin<RenderBox>
    implements CloudyHangs {
  _RenderOpening(this._opening);

  final CloudyOpening _opening;
  EdgeInsets _safe = EdgeInsets.zero;
  Color _edge = const Color(0x00000000);
  Color _scrim = const Color(0x00000000);
  Color _ground = const Color(0x00000000);
  Map<int, CloudyChannels> _declared = const {};
  TextDirection direction = TextDirection.ltr;

  void take(_OpeningBox boxes) {
    if (_safe != boxes.safe) {
      _safe = boxes.safe;
      if (_opening._panel) {
        _end = null;
        markNeedsLayout();
      }
    }
    if (_scrim != boxes.scrim ||
        _ground != boxes.ground ||
        _edge != boxes.edge ||
        direction != boxes.direction) {
      _edge = boxes.edge;
      _scrim = boxes.scrim;
      _ground = boxes.ground;
      direction = boxes.direction;
      markNeedsPaint();
    }
    _declared = boxes.declared;
    _again.gestureSettings = _sideways.gestureSettings = boxes.gestures;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _opening
      .._render = this
      ..addListener(_moved);
    if (_opening._panel) CloudyPush.moves.addListener(_pushed);
    CloudyGlassSupport.instance.addListener(_moved);
  }

  @override
  void detach() {
    if (_opening._panel) CloudyPush.moves.removeListener(_pushed);
    CloudyGlassSupport.instance.removeListener(_moved);
    _opening.removeListener(_moved);
    if (identical(_opening._render, this)) _opening._render = null;
    super.detach();
  }

  // The page its part stands in moves: the panel goes along.
  void _pushed() {
    _end = null;
    markNeedsPaint();
  }

  // A screen reader is not told of every frame on the way; once everything
  // stands, it hears where.
  void _moved() {
    markNeedsPaint();
    if (_opening.flying || _reshape.moving) return;
    markNeedsSemanticsUpdate();
    if (_opening.frame case final RenderObject frame) {
      frame.markNeedsSemanticsUpdate();
    }
  }

  @override
  void markNeedsPaint() {
    _opening._drawn = null;
    super.markNeedsPaint();
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    _wholes = null;
    size = constraints.biggest;
    final page = child!;
    if (_opening._panel) {
      final room = _safe.deflateRect(Offset.zero & size);
      page.layout(
        BoxConstraints(
          maxWidth: math.min(
            math.max(0, room.width - 2 * CloudySpace.edge),
            CloudyLayout.column,
          ),
          maxHeight: math.max(0, room.height - 2 * CloudySpace.edge),
        ),
        parentUsesSize: true,
      );
      final was = _end;
      if (was != null &&
          was.size != page.size &&
          !_opening._reduces &&
          !_opening._glass &&
          !_opening.flying) {
        _before = was;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _before = null;
          final navigator = _opening.route.navigator;
          if (!attached || navigator == null) return;
          _reshape.shove(navigator, navigator.context, was, _place);
        });
      }
      _end = null;
      _asks = true;
    } else {
      page.layout(BoxConstraints.tight(size));
    }
  }

  Rect? _end;
  // Where what it hangs on stood last, asked once a layout.
  CloudyHung? _hung;
  bool _asks = true;
  Rect? _before;
  late final _reshape = CloudyReshape(_moved);

  /// Where it stands once open: a page fills its box, a menu covers its
  /// button by [CloudySpace.lap] and reaches to where there is room.
  Rect get end {
    if (!_opening._panel) return Offset.zero & size;
    return _reshape.at(_before ?? _place);
  }

  Rect get _place => _end ??= _placed(hung!.now);

  @override
  CloudyHung? get hung {
    if (!_opening._panel) return null;
    if (_asks) {
      _asks = false;
      final at = _opening._hangsOn(this) ?? _opening._trail.last?.box;
      if (at != null || _hung == null) {
        _hung = CloudyHung(
          at ?? size.center(Offset.zero) & Size.zero,
          _opening._hook,
          this,
        );
      }
    }
    return _hung;
  }

  @override
  double get lower =>
      _opening._panel ? _placed(hung!.rest).top - _place.top : 0;

  Rect _placed(Rect button) {
    final panel = child!.size;
    final room = _safe
        .deflateRect(Offset.zero & size)
        .deflate(CloudySpace.edge);
    // By where that rests, or the panel would turn over as it is pushed.
    final corner = CloudyOpening._cornerAt(hung!.rest.center, size, direction);
    final up = corner.y > 0;
    final fromLeft = corner.x < 0;
    double keep(double at, double low, double high) =>
        at.clamp(low, math.max(low, high));
    return Offset(
          keep(
            fromLeft
                ? button.left - CloudySpace.lap
                : button.right + CloudySpace.lap - panel.width,
            room.left,
            room.right - panel.width,
          ),
          keep(
            up
                ? button.bottom + CloudySpace.lap - panel.height
                : button.top - CloudySpace.lap,
            room.top,
            room.bottom - panel.height,
          ),
        ) &
        panel;
  }

  /// The corners once open.
  BorderRadius get corners =>
      _opening._panel ? CloudyRadii.allMenu : BorderRadius.zero;

  // A page's frame moves its own pieces; any other page moves as one.
  Offset get _pageAt {
    final rest = end.topLeft;
    if (!_opening.flying || _opening._resting || _opening.frame != null) {
      return rest;
    }
    return rest + _opening._pose().shift;
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final at = _pageAt;
    transform.translateByDouble(at.dx, at.dy, 0, 1);
  }

  // At rest the page alone answers. On the way in the opening keeps every tap
  // from what lies below, and lets the page's head and a menu's entries have
  // theirs once they are in sight. On the way out it takes a tap on its card
  // and leaves everything else to what lies below. The second half of a double
  // tap it keeps to itself, wherever that lands.
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!size.contains(position)) {
      // Beside a page a finger holds.
      if (!_opening.flying || _opening._leaving) return false;
      result.add(BoxHitTestEntry(this, position));
      return true;
    }
    bool page() => result.addWithPaintOffset(
      offset: _pageAt,
      position: position,
      hitTest: (result, at) => child!.hitTest(result, position: at),
    );
    var hit = true;
    if (_opening.echoes(localToGlobal(position))) {
      // Kept.
    } else if (!_opening.flying) {
      hit = page();
    } else {
      final pose = _opening._pose();
      final inside = pose.card.contains(position);
      if (_opening._leaving) {
        if (inside && _opening._way != _Way.fade) {
          result.add(BoxHitTestEntry(this, position));
        }
        return false;
      } else if (inside &&
          (_opening._panel
              ? pose.page == 1
              : _opening.frame != null && pose.head >= 0.5)) {
        page();
      }
    }
    if (hit) result.add(BoxHitTestEntry(this, position));
    return hit;
  }

  @override
  void handleEvent(PointerEvent event, BoxHitTestEntry entry) {
    if (event is PointerDownEvent) {
      _opening._landedEcho = _opening.echoes(event.position);
      if (_opening.flying) {
        _again.addPointer(event);
        if (_opening._leaving) {
          cloudyTakenPointer = event.pointer;
          if (!_opening._sidewaysBelow) _sideways.addPointer(event);
        }
      }
    }
    if (event is PointerUpEvent) _opening._lift(event.position);
    if (event is PointerUpEvent || event is PointerCancelEvent) {
      cloudyTakenPointer = null;
    }
  }

  // A tap on the closing card opens it again, one beside an arriving page
  // closes it. The card hears the finger first, so the tap is its own and not
  // the row's under it; a list that scrolls wins the finger from both.
  late final TapGestureRecognizer _again =
      TapGestureRecognizer(debugOwner: this)
        ..onTapUp = (details) =>
            _opening._tap(globalToLocal(details.globalPosition));

  // Takes a finger that goes sideways on the card, and does nothing with it.
  late final HorizontalDragGestureRecognizer _sideways =
      HorizontalDragGestureRecognizer(debugOwner: this)..onStart = (_) {};

  final LayerHandle<ClipRRectLayer> _clip = LayerHandle<ClipRRectLayer>();
  final LayerHandle<ClipRectLayer> _listCut = LayerHandle<ClipRectLayer>();
  final LayerHandle<OpacityLayer> _whole = LayerHandle<OpacityLayer>();
  final LayerHandle<OpacityLayer> _words = LayerHandle<OpacityLayer>();
  final LayerHandle<OpacityLayer> _pageFade = LayerHandle<OpacityLayer>();

  @override
  void dispose() {
    _reshape.dispose();
    _again.dispose();
    _sideways.dispose();
    _clip.layer = null;
    _listCut.layer = null;
    _whole.layer = null;
    _words.layer = null;
    _pageFade.layer = null;
    super.dispose();
  }

  @override
  bool get alwaysNeedsCompositing => true;

  // The scrim at [share] of its strength.
  Color _shade(double share) => _scrim.withValues(alpha: _scrim.a * share);

  // The screen as a page a finger holds has it; null in its place.
  Rect? get _screenHeld => switch (_opening._heldAt()) {
    final lies? => MatrixUtils.inverseTransformRect(
      lies,
      Offset.zero & size,
    ).inflate(1),
    _ => null,
  };

  // The lines of a menu, looked up once for a way.
  CloudyWholes? _wholes;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_opening.flying && !_opening._panel || _opening._glass) {
      _clip.layer = null;
      _whole.layer = null;
      _words.layer = null;
      _pageFade.layer = null;
      _opening._content.layer = null;
      context.paintChild(child!, offset + end.topLeft);
      return;
    }
    final pose = _opening.flying
        ? _opening._pose()
        : _Pose(card: end, corners: corners, dim: _opening._panel ? 1 : 0);
    if (pose.dim > 0) {
      // It covers the screen, not only as much of it as a held page does.
      final screen = _screenHeld ?? (Offset.zero & size);
      context.canvas.drawRect(
        screen.shift(offset),
        Paint()..color = _shade(pose.dim),
      );
    }
    _whole.layer = _faded(context, offset, pose.whole, _whole, (
      context,
      offset,
    ) {
      final within = pose.within;
      if (within == null) {
        _listCut.layer = null;
        return _paintCard(context, offset, pose);
      }
      _listCut.layer = context.pushClipRect(
        needsCompositing,
        offset,
        within,
        (context, offset) => _paintCard(context, offset, pose),
        oldLayer: _listCut.layer,
      );
    });
  }

  void _paintCard(PaintingContext context, Offset offset, _Pose pose) {
    final outline = pose.corners.toRRect(pose.card);
    if (pose.cut case final cut? when pose.cutWide > 0) {
      // The scrim lies over the cut as over everything the card stands on.
      context.canvas.drawRRect(
        outline.shift(offset).inflate(pose.cutWide),
        Paint()..color = Color.alphaBlend(_shade(pose.dim), cut),
      );
    }
    _clip.layer = context.pushClipRRect(
      needsCompositing,
      offset,
      pose.card,
      outline,
      (context, offset) {
        final fill = _opening._panel
            ? cloudyOklabLerp(
                pose.fill ?? _ground,
                _ground,
                1 - pose.content,
                _declared,
              )
            : pose.fill;
        if (fill != null) {
          context.canvas.drawRect(
            pose.card.shift(offset),
            Paint()..color = fill,
          );
        }
        _words.layer = _faded(context, offset, pose.words, _words, (
          context,
          offset,
        ) {
          _pageFade.layer = _faded(context, offset, pose.page, _pageFade, (
            context,
            offset,
          ) {
            final lying = pose.lying;
            if (lying == null) {
              return context.paintChild(child!, offset + _pageAt);
            }
            cloudyPaintUnfolded(
              context,
              offset,
              child!,
              at: lying,
              ground: fill ?? _ground,
              card: pose.card,
              wholes: () => _wholes ??= CloudyWholes.of(child!),
            );
          });
          if (pose.head < pose.page) _coverHead(context.canvas, offset, pose);
          _paintContent(context, offset + pose.contentAt, pose);
          if (_opening.flying && _opening._way == _Way.grow) {
            _opening._paintHeroes(context, offset, pose);
          }
        });
      },
      oldLayer: _clip.layer,
    );
    if (_opening._panel) {
      cloudyPaintInkEdge(
        context.canvas,
        outline.shift(offset),
        _edge,
        pose.lying == null ? 1 : _opening._ahead,
      );
    }
  }

  // Takes back what of the page's head shows too much: the card's own ground
  // over it, as the page's lies on it by now.
  void _coverHead(Canvas canvas, Offset offset, _Pose pose) {
    final ground = Color.alphaBlend(
      _ground.withValues(alpha: _ground.a * pose.page),
      pose.fill ?? _ground,
    );
    final cover = ground.withValues(alpha: 1 - pose.head / pose.page);
    final to = _opening._coveredTo(pose);
    final card = pose.card;
    final edge = Rect.fromLTRB(
      card.left,
      to,
      card.right,
      to + CloudySpace.edge,
    ).shift(offset);
    canvas
      ..drawRect(
        Rect.fromLTRB(card.left, card.top, card.right, to).shift(offset),
        Paint()..color = cover,
      )
      ..drawRect(
        edge,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [cover, cover.withValues(alpha: 0)],
          ).createShader(edge),
      );
  }

  // The part's own boxes, in a layer of their own: what they drew last stays
  // when the part goes.
  void _paintContent(PaintingContext context, Offset at, _Pose pose) {
    final kept = _opening._content;
    final alpha = (pose.content * 255).round();
    final part = pose.part;
    if (alpha == 0 ||
        part != null && !identical(CloudyOpener.coverOf(part), _opening)) {
      kept.layer = null;
    } else if (part != null) {
      _opening._contentAt = at;
      kept.layer = context.pushOpacity(
        Offset.zero,
        alpha,
        (context, _) => part.paintContent(context, at),
        oldLayer: kept.layer,
      );
    } else if (kept.layer case final layer?) {
      context.addLayer(
        layer
          ..offset = at - _opening._contentAt
          ..alpha = alpha,
      );
    }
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
