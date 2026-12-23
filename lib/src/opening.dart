// The two ways something opens, on one machine: a page comes in from the side,
// or what is on the screen (a row, a button) grows into its page or menu and
// closes back into it. Both run one spring, one dimming, one corner on the way
// and one back gesture; only the rectangle they start from differs.
//
// The route's own animation says how far open it is, and everything drawn is
// read off that number while painting: the page is laid out once, at its final
// size, and a frame of the move repaints. The row is looked up by its id in
// every frame, so a row that was scrolled, half hidden or rebuilt is found
// where it is, and one that is gone sends its page out to the side.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/oklab.dart';
import 'package:cloudy_xui/src/press.dart' show cloudyKeyFiring;
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:flutter/gestures.dart'
    show
        DragEndDetails,
        DragUpdateDetails,
        HorizontalDragGestureRecognizer,
        kDoubleTapTimeout;
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart'
    show SchedulerBinding, Ticker, TickerProvider;
import 'package:material_ui/material_ui.dart';

/// A page: the one route an app pushes.
///
/// With [from] it grows out of the part that carries that id (`CloudyPart.id`,
/// `CloudyPressable.id`) and closes back into it, wherever the part is by
/// then. Without [from], or when nothing carries the id, it comes in from the
/// side and leaves the same way. Grow what the person already sees (a session
/// in a list); slide in what is new to the screen (settings).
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
/// where it stands, and the page keeps its state. Android's back gesture moves
/// it with the finger, as the edge swipe does on iOS, where a page from the
/// side is Apple's own. Under reduced motion it fades.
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
      _apple ? cloudyApplePage.delegatedTransition : _standStill;

  // The page below keeps its place under either opening.
  static Widget? _standStill(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    bool allowSnapshotting,
    Widget? child,
  ) => child;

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

/// A menu, or any small panel, that grows out of the button carrying [from]
/// and closes back into it: over its button, toward where there is room.
///
/// ```dart
/// Navigator.push(
///   context,
///   CloudyPanelRoute<void>(
///     from: 'attach',
///     semanticLabel: 'Attach',
///     builder: (context) => Column(children: [ /* CloudyPart.pressable */ ]),
///   ),
/// );
/// ```
///
/// A tap beside it, Escape and back close it. A text field keeps its keyboard
/// under a panel a finger opened; one opened from the keyboard takes focus.
class CloudyPanelRoute<T> extends PopupRoute<T> with _OpeningRoute<T> {
  /// A route to the panel [builder] builds.
  CloudyPanelRoute({
    required this.builder,
    required Object this.from,
    required this.semanticLabel,
    super.settings,
  }) : super(
         requestFocus:
             cloudyKeyFiring ||
             FocusManager.instance.highlightMode ==
                 FocusHighlightMode.traditional,
       );

  /// Builds the panel's content; the panel gives it its ground, its edge and
  /// its width, that of the widest entry.
  final WidgetBuilder builder;

  @override
  final Object? from;

  /// What a screen reader calls the panel.
  final String semanticLabel;

  @override
  bool get barrierDismissible => true;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel =>
      MaterialLocalizations.of(navigator!.context).modalBarrierDismissLabel;

  @override
  bool get _panel => true;

  @override
  Widget _content(BuildContext context) => _opening.themed(
    Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: semanticLabel,
      child: Material(
        type: MaterialType.transparency,
        child: CloudyGround(
          tone: CloudyTone.plain,
          child: IntrinsicWidth(
            child: SingleChildScrollView(
              primary: false,
              padding: const EdgeInsets.all(CloudySpace.nested),
              child: Builder(
                builder: (context) => _opening.hold(builder(context)),
              ),
            ),
          ),
        ),
      ),
    ),
  );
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
    return SpringSimulation(
      _panel ? CloudyMotion.travel : CloudyMotion.page,
      _clock.value,
      to,
      speed,
      snapToEnd: true,
      tolerance: cloudyGlideTolerance,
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

  // The back gesture: the value stands at the finger, and the spring takes
  // over at the finger's speed.
  final _FingerSpeed _finger = _FingerSpeed();

  @override
  void handleStartBackGesture({double progress = 0.0}) {
    super.handleStartBackGesture(progress: progress);
    // A page covered under the finger hears no end of the gesture.
    _finger.watch(
      navigator!,
      () => _clock.value,
      held: () => isCurrent && (navigator?.userGestureInProgress ?? false),
    );
  }

  /// Hands the finger's speed to the pop that follows.
  void _letGo() => _handed = _finger.stop();

  @override
  void handleCancelBackGesture() {
    if (!_ownMove || _reduces) return super.handleCancelBackGesture();
    final clock = _clock;
    if (isCurrent && !clock.isCompleted) {
      _letGo();
      clock.animateWith(_spring(1));
    }
    final holder = navigator;
    void release() => holder?.didStopUserGesture();

    if (!clock.isAnimating) return release();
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

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => CloudyPageBackScrub(
    route: this,
    animation: animation,
    secondaryAnimation: secondaryAnimation,
    onCommit: _letGo,
    builder: (context, animation, secondaryAnimation, child) =>
        _OpeningView(route: this, child: child),
    child: child,
  );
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

  /// Its corners at rest.
  BorderRadius get corners;

  /// Draws what lies on its fill, its box's corner at an offset: the row's own
  /// boxes, painted in the page instead of the list while the page stands for
  /// the row. Nothing in a row is ever built twice.
  void paintContent(PaintingContext context, Offset offset);

  /// The travellers in it, by tag.
  Map<Object, RenderCloudyTraveller> get travellers;

  /// Told when what stands for it may have changed.
  void awayChanged();

  /// Presses it as a finger does.
  void press();

  static final Set<CloudyOpener> _all = {};
  static CloudyOpener? _firing;

  /// Registers [opener].
  static void join(CloudyOpener opener) => _all.add(opener);

  /// Forgets [opener].
  static void leave(CloudyOpener opener) => _all.remove(opener);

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

  /// What grew out of [opener] and stands for it on the screen now, the newest
  /// of several; null when the part draws itself.
  static CloudyOpening? standIn(CloudyOpener opener) {
    if (opener.id == null) return null;
    for (final opening in CloudyOpening._live.reversed) {
      if (opening._standsFor(opener)) return opening;
    }
    return null;
  }

  /// Told by [opener] that its content changed, for the opening that draws it.
  static void contentChanged(CloudyOpener opener) {
    if (opener.id == null) return;
    for (final opening in CloudyOpening._live) {
      if (opening._hiding && identical(opening._part, opener)) {
        opening._render?.markNeedsPaint();
      }
    }
  }
}

enum _Way { grow, side, fade }

/// Where the part stands that an opening grows out of, in the opening's box.
@immutable
class _Start {
  const _Start({
    required this.box,
    required this.corner,
    required this.seen,
    required this.corners,
    required this.fill,
  });

  /// The whole part, sunk under a finger.
  final Rect box;

  /// The corner its content is drawn from, not sunk.
  final Offset corner;

  /// What of it is in sight: the rest lies under an edge.
  final Rect seen;

  final BorderRadius corners;
  final Color fill;
}

/// How an opening is drawn in one frame.
@immutable
class _Pose {
  const _Pose({
    required this.card,
    required this.corners,
    required this.dim,
    this.fill,
    this.contentAt = Offset.zero,
    this.content = 0,
    this.page = 1,
    this.whole = 1,
    this.shift = Offset.zero,
  });

  /// The rectangle the page is seen through.
  final Rect card;

  final BorderRadius corners;

  /// How much of the scrim lies over the page below.
  final double dim;

  /// The ground under the page; null when the page brings its own.
  final Color? fill;

  /// Where the part's own content lies, and how much of it is left.
  final Offset contentAt;
  final double content;

  /// How much of the page shows.
  final double page;

  /// How much of the whole card shows.
  final double whole;

  /// How far the page is moved as one piece.
  final Offset shift;
}

/// One route's opening: how far it is, which way it goes, and where the part
/// is that it grows out of. It tells its listeners about every frame.
/// Internal.
class CloudyOpening extends ChangeNotifier {
  CloudyOpening._(this.route, this.from) : _pressed = CloudyOpener._firing;

  /// The route.
  final ModalRoute<Object?> route;

  /// The id of the part it grows out of.
  final Object? from;

  // The part whose press pushed the route.
  final CloudyOpener? _pressed;

  // The part it grows out of now.
  CloudyOpener? _part;

  static final List<CloudyOpening> _live = [];

  Route<Object?>? _below;
  GlobalKey _pageKey = GlobalKey(debugLabel: 'CloudyOpening page');

  // Decided in a move's first frame and kept until the page arrives, so a
  // move that is turned round never changes what it is.
  _Way? _way;
  _Start? _start;
  Map<Object, Offset> _starts = {};
  bool _reduces = false;
  bool _hiding = false;

  _RenderOpening? _render;

  /// The page's frame, when the page is one.
  Object? frame;

  final Map<Object, RenderCloudyTraveller> _travellers = {};

  bool get _panel => route is PopupRoute<Object?>;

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
    _live.add(this);
    route.animation!
      ..addListener(_tick)
      ..addStatusListener(_onStatus);
  }

  void _end() {
    if (!_live.remove(this)) return;
    route.animation
      ?..removeListener(_tick)
      ..removeStatusListener(_onStatus);
    _tellOpeners();
    dispose();
  }

  void _onStatus(AnimationStatus status) {
    if (status.isCompleted && !route.offstage) _way = null;
    _tick();
  }

  void _tick() {
    final hiding = flying && _way != _Way.side && _way != _Way.fade;
    if (hiding != _hiding) {
      _hiding = hiding;
      _tellOpeners();
    }
    notifyListeners();
  }

  void _nameTheMiss() {
    final pressed = _pressed;
    if (from == null || pressed == null || pressed.id == from) return;
    if (CloudyOpener._all.any((o) => o.id == from)) return;
    String name(Object? id) =>
        id == null ? 'no id' : 'the id $id (${id.runtimeType})';
    debugPrint(
      '${route.runtimeType}: `from` is ${name(from)}, which no part carries. '
      'The part that was pressed has ${name(pressed.id)}. It opens '
      '${_panel ? 'in place' : 'from the side'}.',
    );
  }

  void _tellOpeners() {
    for (final opener in CloudyOpener._all) {
      if (opener.id == from) opener.awayChanged();
    }
  }

  bool _standsFor(CloudyOpener opener) =>
      from != null &&
      opener.id == from &&
      flying &&
      _wayNow == _Way.grow &&
      identical(_part, opener);

  // The parts that could be it, the likeliest first: the one it grows out of
  // already, the one that was pressed, then the newest.
  Iterable<CloudyOpener> get _candidates {
    final all = [
      for (final o in CloudyOpener._all)
        if (o.id == from) o,
    ].reversed;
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
    for (final old in _live.reversed) {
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
      _page = old._page;
      _life = old._life;
      _taken = true;
      _part = old._part;
      _way = old._way;
      _start = old._start;
      _starts = old._starts;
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
    if (_reduces) return _way = _Way.fade;
    final box = _render;
    if (box == null || !box.hasSize) return _Way.grow;
    _start = _look(box);
    if (_start != null) return _way = _Way.grow;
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
    var seen = whole;
    RenderObject child = box;
    for (var up = child.parent; up != null; child = up, up = up.parent) {
      if (!up.paintsChild(child)) return null;
      final clip = up.describeApproximatePaintClip(child);
      if (clip == null) continue;
      seen = seen.intersect(
        MatrixUtils.transformRect(up.getTransformTo(space), clip),
      );
      if (seen.width <= 0 || seen.height <= 0) return null;
    }
    _starts = {
      for (final MapEntry(:key, :value) in opener.travellers.entries)
        if (value.attached && value.hasSize)
          key: MatrixUtils.transformPoint(
            value.getTransformTo(space),
            Offset.zero,
          ),
    };
    final corners = opener.corners;
    // An edge it is cut off at has square corners.
    bool cut(double a, double b) => (a - b).abs() > 0.5;
    final top = cut(seen.top, whole.top);
    final bottom = cut(seen.bottom, whole.bottom);
    return _Start(
      box: whole,
      corner: MatrixUtils.transformPoint(toSpace, Offset.zero),
      seen: seen,
      corners: BorderRadius.only(
        topLeft: top ? Radius.zero : corners.topLeft,
        topRight: top ? Radius.zero : corners.topRight,
        bottomLeft: bottom ? Radius.zero : corners.bottomLeft,
        bottomRight: bottom ? Radius.zero : corners.bottomRight,
      ),
      fill: opener.fill,
    );
  }

  // The part's own content is gone before the page's content comes, so the two
  // never lie over each other.
  static const double _contentGone = 0.18;
  static const double _pageThere = 0.5;

  static double _ramp(double t, double from, double to) =>
      ((t - from) / (to - from)).clamp(0.0, 1.0);

  /// The pose in the frame being painted.
  _Pose _pose() {
    final space = _render!;
    final end = space.end;
    final t = _open;
    switch (_wayNow) {
      case _Way.fade:
        return _Pose(card: end, corners: space.corners, dim: t, whole: t);
      case _Way.side:
        final rtl = space.direction == TextDirection.rtl;
        final dx = (1 - t) * end.width * (rtl ? -1 : 1);
        return _Pose(
          card: end.shift(Offset(dx, 0)),
          corners: _within(CloudyRadii.allBlock, dx.abs()),
          dim: t,
          shift: Offset(dx, 0),
        );
      case _Way.grow:
        final live = _look(space);
        final start = _start = live ?? _start!;
        final card = Rect.lerp(start.seen, end, t)!;
        final way = BorderRadius.lerp(
          start.corners,
          _panel ? space.corners : CloudyRadii.allBlock,
          _ramp(t, 0, 0.12),
        )!;
        final left = [
          (card.left - end.left).abs(),
          (card.top - end.top).abs(),
          (card.right - end.right).abs(),
          (card.bottom - end.bottom).abs(),
        ].reduce(math.max);
        return _Pose(
          card: card,
          corners: _panel ? way : _within(way, left),
          dim: t,
          fill: start.fill,
          contentAt: card.topLeft + (start.corner - start.seen.topLeft),
          content: live == null ? 0 : 1 - _ramp(t, 0, _contentGone),
          page: _ramp(t, _contentGone, _pageThere),
          // The part went while its page was closing into it: the page goes
          // out where the part was.
          whole: live == null ? _ramp(t, 0, 0.3) : 1,
          // A page's content already stands on its own edges, so it only
          // moves up and down; a menu's comes out of its button.
          shift: _panel ? card.topLeft - end.topLeft : Offset(0, card.top),
        );
    }
  }

  // A page's corner goes square over its last pixels.
  static BorderRadius _within(BorderRadius corners, double left) {
    Radius cap(Radius r) => Radius.circular(math.min(r.x, left));
    return BorderRadius.only(
      topLeft: cap(corners.topLeft),
      topRight: cap(corners.topRight),
      bottomLeft: cap(corners.bottomLeft),
      bottomRight: cap(corners.bottomRight),
    );
  }

  // Set while a traveller asks for its place in the page at rest.
  bool _resting = false;

  /// Where the page's head stands off its place: at the card's top, and by
  /// [under] lower as it leaves its row.
  Offset headShift(double under) {
    if (_resting || !flying) return Offset.zero;
    final shift = _pose().shift;
    return _way == _Way.grow ? shift + Offset(0, under * (1 - _open)) : shift;
  }

  /// Where the page's foot stands off its place: at the card's bottom.
  Offset footShift() {
    if (_resting || !flying) return Offset.zero;
    final pose = _pose();
    if (_way != _Way.grow) return pose.shift;
    return Offset(0, pose.card.bottom - _render!.end.bottom);
  }

  /// Whether the page is on its way with its content already in sight.
  bool get showing => flying && _open > _contentGone;

  /// Whether a page's body can be reached: not before the page has arrived.
  bool get bodyLive => !flying;

  /// Whether the traveller [tag] is drawn by the opening now, on its way from
  /// the part to its place in the page.
  bool carries(Object tag) =>
      flying &&
      _wayNow == _Way.grow &&
      _travellers.containsKey(tag) &&
      _starts.containsKey(tag);

  void _paintTravellers(PaintingContext context, Offset offset) {
    for (final MapEntry(key: tag, value: traveller) in _travellers.entries) {
      final from = _starts[tag];
      final child = traveller.child;
      if (from == null || child == null || !traveller.hasSize) continue;
      _resting = true;
      final to = MatrixUtils.transformPoint(
        traveller.getTransformTo(_render),
        Offset.zero,
      );
      _resting = false;
      context.paintChild(child, offset + Offset.lerp(from, to, _open)!);
    }
  }

  // How far the opening draws [traveller] from where its page now has it.
  Offset _carriedBy(RenderCloudyTraveller traveller, Object tag) {
    Offset at() => MatrixUtils.transformPoint(
      traveller.getTransformTo(_render),
      Offset.zero,
    );
    final now = at();
    _resting = true;
    final rest = at();
    _resting = false;
    return Offset.lerp(_starts[tag], rest, _open)! - now;
  }

  CapturedThemes? _themes;

  /// [child] in the themes around the part it grew out of.
  Widget themed(Widget child) {
    // Never one that has left the tree since the page grew out of it.
    final opener = _candidates.firstOrNull;
    if (opener != null) {
      _themes ??= InheritedTheme.capture(
        from: opener.context,
        to: route.navigator!.context,
      );
    }
    return _themes?.wrap(child) ?? child;
  }

  bool _landedEcho = false;

  // A tap while it is on its way, at [at] in its box.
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

/// Marks what lies in the part [opener], for the travellers in it. Internal.
class CloudyOpenerScope extends InheritedWidget {
  /// Marks [child] as [opener]'s.
  const CloudyOpenerScope({
    required this.opener,
    required super.child,
    super.key,
  });

  /// The part.
  final CloudyOpener opener;

  @override
  bool updateShouldNotify(CloudyOpenerScope oldWidget) =>
      !identical(opener, oldWidget.opener);
}

/// Something a part and its page both show, the name and the mark of a
/// session: it travels from its place in the part to its place in the page at
/// its own size, never stretched and never faded.
///
/// Wrap it on both sides under one [tag], in the same style. Whatever is not a
/// traveller fades.
class CloudyTraveller extends StatelessWidget {
  /// Lets [child] travel as [tag].
  const CloudyTraveller({required this.tag, required this.child, super.key});

  /// Its name on both sides: `'name'`, `'mark'`.
  final Object tag;

  /// What travels.
  final Widget child;

  @override
  Widget build(BuildContext context) => _Traveller(
    tag: tag,
    opener: context
        .dependOnInheritedWidgetOfExactType<CloudyOpenerScope>()
        ?.opener,
    page: cloudyOpeningOf(context),
    child: child,
  );
}

class _Traveller extends SingleChildRenderObjectWidget {
  const _Traveller({
    required this.tag,
    required this.opener,
    required this.page,
    required super.child,
  });

  final Object tag;
  final CloudyOpener? opener;
  final CloudyOpening? page;

  // The part holds it, or the page.
  @override
  RenderCloudyTraveller createRenderObject(BuildContext context) =>
      RenderCloudyTraveller()..place(tag, opener, page);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudyTraveller renderObject,
  ) => renderObject.place(tag, opener, page);
}

/// The box behind [CloudyTraveller]. Internal.
class RenderCloudyTraveller extends RenderProxyBox {
  Object? _tag;
  CloudyOpener? _opener;
  CloudyOpening? _page;
  bool _carried = false;

  /// Says what it is called and what holds it.
  void place(Object tag, CloudyOpener? opener, CloudyOpening? page) {
    if (_tag == tag && identical(_opener, opener) && identical(_page, page)) {
      return;
    }
    if (attached) _leave();
    _tag = tag;
    _opener = opener;
    _page = page;
    if (attached) _join();
    markNeedsPaint();
  }

  void _join() {
    if (_opener != null) {
      _opener!.travellers[_tag!] = this;
    } else if (_page != null) {
      _page!._travellers[_tag!] = this;
      _page!.addListener(_look);
    }
  }

  void _leave() {
    if (_opener != null) {
      if (identical(_opener!.travellers[_tag], this)) {
        _opener!.travellers.remove(_tag);
      }
    } else if (_page != null) {
      if (identical(_page!._travellers[_tag], this)) {
        _page!._travellers.remove(_tag);
      }
      _page!.removeListener(_look);
    }
  }

  void _look() {
    if (_page!.flying != _carried) markNeedsPaint();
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
    // The page's traveller is the one that flies; the part's makes room.
    final part = _opener;
    final opening = part == null ? _page : CloudyOpener.standIn(part);
    _carried = opening?.flying ?? false;
    if (opening?.carries(_tag!) ?? false) return;
    super.paint(context, offset);
  }
}

/// The opening on the screen: the scrim, the card, the part's look in it and
/// the page. The route rebuilds it in every frame of a move with the same
/// page, so it lays nothing out.
class _OpeningView extends StatelessWidget {
  const _OpeningView({required this.route, required this.child});

  final _OpeningRoute<Object?> route;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final opening = route._opening.._reduces = cloudyReduceMotion(context);
    final p = CloudyTokens.of(context).palette;
    final media = MediaQuery.of(context);
    final flying = opening.flying;
    final view = GestureDetector(
      excludeFromSemantics: true,
      onTapUp: flying ? (details) => opening._tap(details.localPosition) : null,
      child: _OpeningBox(
        opening: opening,
        safe: media.padding + media.viewInsets,
        scrim: p.backdrop,
        ground: p.surface1,
        edge: p.ink,
        declared: p.declared,
        direction: Directionality.of(context),
        child: child,
      ),
    );
    if (Theme.of(context).platform != TargetPlatform.iOS || route._panel) {
      return view;
    }
    return _EdgeSwipe(route: route, child: view);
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
/// Apple's strip. The page stands at the finger, and lets go at its speed.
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
        ..onStart = ((_) => _held = true)
        ..onUpdate = _move
        ..onEnd = _end
        ..onCancel = _cancel;
  bool _held = false;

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
    widget.route._clock.value -= _share(details.primaryDelta!);
  }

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
      if (route.isActive && !clock.isCompleted) {
        clock.animateWith(route._spring(1));
      }
      return;
    }
    // Apple's rule: a flick decides by its direction, a rest by the half.
    final closes = speed.abs() >= 1 ? speed > 0 : clock.value < 0.5;
    route._handed = -speed;
    if (closes && route.popDisposition == RoutePopDisposition.pop) {
      route.navigator!.pop();
      return;
    }
    clock.animateWith(route._spring(1));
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
    required this.ground,
    required this.edge,
    required this.declared,
    required this.direction,
    required super.child,
  });

  final CloudyOpening opening;
  final EdgeInsets safe;
  final Color scrim;
  final Color ground;
  final Color edge;
  final Map<int, CloudyChannels> declared;
  final TextDirection direction;

  @override
  _RenderOpening createRenderObject(BuildContext context) =>
      _RenderOpening(opening)..take(this);

  @override
  void updateRenderObject(BuildContext context, _RenderOpening renderObject) =>
      renderObject.take(this);
}

class _RenderOpening extends RenderBox
    with RenderObjectWithChildMixin<RenderBox> {
  _RenderOpening(this._opening);

  final CloudyOpening _opening;
  EdgeInsets _safe = EdgeInsets.zero;
  Color _scrim = const Color(0x00000000);
  Color _ground = const Color(0x00000000);
  Color _edge = const Color(0x00000000);
  Map<int, CloudyChannels> _declared = const {};
  TextDirection direction = TextDirection.ltr;

  void take(_OpeningBox boxes) {
    if (_safe != boxes.safe) {
      _safe = boxes.safe;
      if (_opening._panel) markNeedsLayout();
    }
    if (_scrim != boxes.scrim ||
        _ground != boxes.ground ||
        _edge != boxes.edge ||
        direction != boxes.direction) {
      _scrim = boxes.scrim;
      _ground = boxes.ground;
      _edge = boxes.edge;
      direction = boxes.direction;
      markNeedsPaint();
    }
    _declared = boxes.declared;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _opening
      .._render = this
      ..addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _opening.removeListener(markNeedsPaint);
    if (identical(_opening._render, this)) _opening._render = null;
    super.detach();
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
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
      _end = null;
    } else {
      page.layout(BoxConstraints.tight(size));
    }
  }

  Rect? _end;

  /// Where it stands once open: a page fills its box, a menu covers its
  /// button by [CloudySpace.lap] and reaches to where there is room.
  Rect get end {
    if (!_opening._panel) return Offset.zero & size;
    final end = _end;
    if (end != null) return end;
    final panel = child!.size;
    final button =
        _opening._look(this)?.box ??
        _opening._start?.box ??
        Rect.fromCenter(center: size.center(Offset.zero), width: 0, height: 0);
    final room = _safe
        .deflateRect(Offset.zero & size)
        .deflate(CloudySpace.edge);
    final up = button.center.dy > size.height / 2;
    final fromLeft = button.center.dx <= size.width / 2;
    double keep(double at, double low, double high) =>
        at.clamp(low, math.max(low, high));
    return _end =
        Offset(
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
  // theirs once they are in sight; on the way out it answers for its card, and
  // what lies beside the card is free. The second half of a double tap it keeps
  // to itself, wherever that lands.
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!size.contains(position)) return false;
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
        hit = inside && _opening._way != _Way.fade;
      } else if (inside &&
          (_opening._panel
              ? pose.page == 1
              : _opening.frame != null && pose.page >= 0.5)) {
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
    }
    if (event is PointerUpEvent) _opening._lift(event.position);
  }

  final LayerHandle<ClipRRectLayer> _clip = LayerHandle<ClipRRectLayer>();
  final LayerHandle<OpacityLayer> _whole = LayerHandle<OpacityLayer>();
  final LayerHandle<OpacityLayer> _pageFade = LayerHandle<OpacityLayer>();
  final LayerHandle<OpacityLayer> _contentFade = LayerHandle<OpacityLayer>();

  @override
  void dispose() {
    _clip.layer = null;
    _whole.layer = null;
    _pageFade.layer = null;
    _contentFade.layer = null;
    super.dispose();
  }

  @override
  bool get alwaysNeedsCompositing => true;

  /// The width of a menu's ink edge.
  static const double _edgeWidth = 1.5;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_opening.flying && !_opening._panel) {
      _clip.layer = null;
      _whole.layer = null;
      _pageFade.layer = null;
      _contentFade.layer = null;
      context.paintChild(child!, offset);
      return;
    }
    final pose = _opening.flying
        ? _opening._pose()
        : _Pose(card: end, corners: corners, dim: _opening._panel ? 1 : 0);
    if (pose.dim > 0) {
      context.canvas.drawRect(
        offset & size,
        Paint()..color = _scrim.withValues(alpha: _scrim.a * pose.dim),
      );
    }
    _whole.layer = _faded(context, offset, pose.whole, _whole, (
      context,
      offset,
    ) {
      _paintCard(context, offset, pose);
    });
  }

  void _paintCard(PaintingContext context, Offset offset, _Pose pose) {
    final outline = pose.corners.toRRect(pose.card);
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
        _pageFade.layer = _faded(context, offset, pose.page, _pageFade, (
          context,
          offset,
        ) {
          context.paintChild(child!, offset + _pageAt);
        });
        final part = _opening._part;
        if (part != null) {
          _contentFade.layer = _faded(
            context,
            offset,
            pose.content,
            _contentFade,
            (context, offset) =>
                part.paintContent(context, offset + pose.contentAt),
          );
        }
        if (_opening.flying && _opening._way == _Way.grow) {
          _opening._paintTravellers(context, offset);
        }
      },
      oldLayer: _clip.layer,
    );
    if (_opening._panel) {
      final line = outline.shift(offset);
      final share = 1 - pose.content;
      context.canvas.drawDRRect(
        line,
        line.deflate(_edgeWidth),
        Paint()..color = _edge.withValues(alpha: _edge.a * share),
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
