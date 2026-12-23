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
    show DragEndDetails, DragUpdateDetails, HorizontalDragGestureRecognizer;
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart' show Ticker, TickerProvider;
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
    child: builder(context),
  );

  // Read once, at the push: Apple's transition cannot take over a move ours
  // began.
  late final bool _apple =
      Theme.of(navigator!.context).platform == TargetPlatform.iOS &&
      !cloudyMaybeReduceMotion(navigator!.context) &&
      _opening.opener == null;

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
      ? cloudyApplePage.buildTransitions<T>(
          this,
          context,
          animation,
          secondaryAnimation,
          child,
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
              child: Builder(builder: builder),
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
    if (_ownMove) _opening._begin();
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
    return super.didPop(result);
  }

  // The back gesture: the value stands at the finger, and the spring takes
  // over at the finger's speed.
  final _FingerSpeed _finger = _FingerSpeed();
  FocusNode? _focused;

  @override
  void handleStartBackGesture({double progress = 0.0}) {
    final focus = FocusManager.instance.primaryFocus;
    final inside = focus?.context == null
        ? null
        : ModalRoute.of(focus!.context!);
    _focused = identical(inside, this) ? focus : null;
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
    void release() {
      holder?.didStopUserGesture();
      _giveFocusBack();
    }

    if (!clock.isAnimating) return release();
    late final AnimationStatusListener once;
    once = (_) {
      clock.removeStatusListener(once);
      release();
    };
    clock.addStatusListener(once);
  }

  // The framework takes focus off a page while a gesture holds it. A page that
  // stays after all has its field, and its keyboard, back.
  void _giveFocusBack() {
    final node = _focused;
    _focused = null;
    if (node == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (isCurrent && node.context != null) node.requestFocus();
    });
  }

  @override
  void dispose() {
    _finger.stop();
    _opening._end();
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

  /// What lies on its fill.
  Widget get picture;

  /// The travellers in it, by tag.
  Map<Object, RenderCloudyTraveller> get travellers;

  /// Told when [away] may have changed for it.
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

  /// Runs [press] as [opener]'s, so a route pushed in it knows what opened it.
  static void pressing(CloudyOpener opener, VoidCallback press) {
    final outer = _firing;
    _firing = opener;
    try {
      press();
    } finally {
      _firing = outer;
    }
  }

  /// Whether what grew out of [opener] stands for it on the screen now.
  static bool away(CloudyOpener opener) =>
      opener.id != null && CloudyOpening._live.any((o) => o._standsFor(opener));
}

enum _Way { grow, side, fade }

/// Where the part stands that an opening grows out of, in the opening's box.
@immutable
class _Start {
  const _Start({
    required this.box,
    required this.seen,
    required this.corners,
    required this.fill,
  });

  /// The whole part.
  final Rect box;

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
    this.pictureAt = Offset.zero,
    this.picture = 0,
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

  /// Where the part's own look lies, and how much of it is left.
  final Offset pictureAt;
  final double picture;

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

  void _begin() {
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
      opener.routes.contains(_below);

  /// The part itself: the newest one in sight that carries the id, or for a
  /// page with none the part that was pressed.
  CloudyOpener? get opener {
    if (from == null) return null;
    CloudyOpener? found;
    for (final o in CloudyOpener._all) {
      if (o.id != from || !o.mounted) continue;
      if (_below != null && !o.routes.contains(_below)) continue;
      final box = o.box;
      if (box == null || !box.attached || !box.hasSize) continue;
      found = o;
    }
    return found;
  }

  // The same page, still leaving: the new route takes its place, its speed
  // and its state, and the old one is gone before the next frame.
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
      final clock = (old.route as _OpeningRoute<Object?>)._clock;
      (route as _OpeningRoute<Object?>)._handed = clock.velocity;
      _pageKey = old._pageKey;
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

  _Start? _look(RenderBox space) {
    final opener = this.opener;
    if (opener == null) return null;
    final box = opener.box!;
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

  // The part's own look is gone before the page's content comes, so the two
  // never lie over each other.
  static const double _pictureGone = 0.18;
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
          pictureAt: card.topLeft + (start.box.topLeft - start.seen.topLeft),
          picture: 1 - _ramp(t, 0, _pictureGone),
          page: _ramp(t, _pictureGone, _pageThere),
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
  bool get showing => flying && _open > _pictureGone;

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

  // The part's look, built once per flight and again only when the part is.
  Widget? _picture;
  Widget? _pictureOf;
  Size _pictureSize = Size.zero;

  Widget? _pictureNow() {
    if (!flying || _way == _Way.side || _way == _Way.fade) {
      _pictureOf = null;
      return _picture = null;
    }
    final opener = this.opener;
    if (opener == null) return _picture;
    _pictureSize = opener.box!.size;
    if (identical(_pictureOf, opener.picture)) return _picture;
    _pictureOf = opener.picture;
    return _picture = _PictureScope(
      opening: this,
      child: ExcludeSemantics(
        child: ExcludeFocus(
          child: HeroMode(enabled: false, child: _like(opener, opener.picture)),
        ),
      ),
    );
  }

  Widget _like(CloudyOpener opener, Widget child) => MediaQuery(
    data: MediaQuery.of(opener.context),
    child: Directionality(
      textDirection: Directionality.of(opener.context),
      child: InheritedTheme.capture(
        from: opener.context,
        to: route.navigator!.context,
      ).wrap(child),
    ),
  );

  CapturedThemes? _themes;

  /// [child] in the themes around the part it grew out of.
  Widget themed(Widget child) {
    final opener = this.opener;
    if (opener != null) {
      _themes ??= InheritedTheme.capture(
        from: opener.context,
        to: route.navigator!.context,
      );
    }
    return _themes?.wrap(child) ?? child;
  }

  // A tap while it is on its way, at [at] in its box.
  void _tap(Offset at) {
    if (!flying || (route.navigator?.userGestureInProgress ?? true)) return;
    final inside = _pose().card.contains(at);
    if (_leaving) {
      final opener = this.opener ?? _pressed;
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

class _PictureScope extends InheritedWidget {
  const _PictureScope({required this.opening, required super.child});

  final CloudyOpening opening;

  @override
  bool updateShouldNotify(_PictureScope oldWidget) =>
      !identical(opening, oldWidget.opening);
}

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
    picture: context
        .dependOnInheritedWidgetOfExactType<_PictureScope>()
        ?.opening,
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
    required this.picture,
    required this.opener,
    required this.page,
    required super.child,
  });

  final Object tag;
  final CloudyOpening? picture;
  final CloudyOpener? opener;
  final CloudyOpening? page;

  // One of the three holds it: the look a page carries of its part, the part,
  // or the page.
  @override
  RenderCloudyTraveller createRenderObject(BuildContext context) =>
      RenderCloudyTraveller()..place(tag, picture, opener, page);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudyTraveller renderObject,
  ) => renderObject.place(tag, picture, opener, page);
}

/// The box behind [CloudyTraveller]. Internal.
class RenderCloudyTraveller extends RenderProxyBox {
  Object? _tag;
  CloudyOpening? _picture;
  CloudyOpener? _opener;
  CloudyOpening? _page;
  bool _carried = false;

  /// Says what it is called and what holds it.
  void place(
    Object tag,
    CloudyOpening? picture,
    CloudyOpener? opener,
    CloudyOpening? page,
  ) {
    if (_tag == tag &&
        identical(_picture, picture) &&
        identical(_opener, opener) &&
        identical(_page, page)) {
      return;
    }
    if (attached) _leave();
    _tag = tag;
    _picture = picture;
    _opener = opener;
    _page = page;
    if (attached) _join();
    markNeedsPaint();
  }

  void _join() {
    if (_picture != null) return;
    if (_opener != null) {
      _opener!.travellers[_tag!] = this;
    } else if (_page != null) {
      _page!._travellers[_tag!] = this;
      _page!.addListener(_look);
    }
  }

  void _leave() {
    if (_picture != null) return;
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
    final page = _picture == null && _opener == null ? _page : null;
    if (page == null || page._resting || !page.carries(_tag!)) return;
    final by = page._carriedBy(this, _tag!);
    transform.translateByDouble(by.dx, by.dy, 0, 1);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final opening = _picture ?? (_opener == null ? _page : null);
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
    final picture = opening._pictureNow();
    final view = GestureDetector(
      excludeFromSemantics: true,
      onTapUp: flying ? (details) => opening._tap(details.localPosition) : null,
      child: _OpeningBoxes(
        opening: opening,
        pictureSize: opening._pictureSize,
        safe: media.padding + media.viewInsets,
        scrim: p.backdrop,
        ground: p.surface1,
        edge: p.ink,
        declared: p.declared,
        direction: Directionality.of(context),
        picture: picture,
        page: child,
      ),
    );
    if (Theme.of(context).platform != TargetPlatform.iOS || route._panel) {
      return view;
    }
    return _EdgeSwipe(route: route, child: view);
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

enum _Slot { page, picture }

class _OpeningBoxes
    extends SlottedMultiChildRenderObjectWidget<_Slot, RenderBox> {
  const _OpeningBoxes({
    required this.opening,
    required this.pictureSize,
    required this.safe,
    required this.scrim,
    required this.ground,
    required this.edge,
    required this.declared,
    required this.direction,
    required this.picture,
    required this.page,
  });

  final CloudyOpening opening;
  final Size pictureSize;
  final EdgeInsets safe;
  final Color scrim;
  final Color ground;
  final Color edge;
  final Map<int, CloudyChannels> declared;
  final TextDirection direction;
  final Widget? picture;
  final Widget page;

  @override
  Iterable<_Slot> get slots => _Slot.values;

  @override
  Widget? childForSlot(_Slot slot) => switch (slot) {
    _Slot.page => page,
    _Slot.picture => picture,
  };

  @override
  _RenderOpening createRenderObject(BuildContext context) =>
      _RenderOpening(opening)..take(this);

  @override
  void updateRenderObject(BuildContext context, _RenderOpening renderObject) =>
      renderObject.take(this);
}

class _RenderOpening extends RenderBox
    with SlottedContainerRenderObjectMixin<_Slot, RenderBox> {
  _RenderOpening(this._opening);

  final CloudyOpening _opening;
  Size _pictureSize = Size.zero;
  EdgeInsets _safe = EdgeInsets.zero;
  Color _scrim = const Color(0x00000000);
  Color _ground = const Color(0x00000000);
  Color _edge = const Color(0x00000000);
  Map<int, CloudyChannels> _declared = const {};
  TextDirection direction = TextDirection.ltr;

  void take(_OpeningBoxes boxes) {
    if (_pictureSize != boxes.pictureSize) {
      _pictureSize = boxes.pictureSize;
      if (_picture != null) markNeedsLayout();
    }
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

  RenderBox? get _page => childForSlot(_Slot.page);
  RenderBox? get _picture => childForSlot(_Slot.picture);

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
  Iterable<RenderBox> get children => [?_page, ?_picture];

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    size = constraints.biggest;
    final page = _page!;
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
    _picture?.layout(BoxConstraints.tight(_pictureSize));
  }

  Rect? _end;

  /// Where it stands once open: a page fills its box, a menu covers its
  /// button by [CloudySpace.lap] and reaches to where there is room.
  Rect get end {
    if (!_opening._panel) return Offset.zero & size;
    final end = _end;
    if (end != null) return end;
    final panel = _page!.size;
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
    final at = identical(child, _page) ? _pageAt : _opening._pose().pictureAt;
    transform.translateByDouble(at.dx, at.dy, 0, 1);
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (_page case final page?) visitor(page);
  }

  // At rest the page alone answers. On the way in the opening keeps every tap
  // from what lies below, and lets the page's head and a menu's entries have
  // theirs once they are in sight; on the way out it answers for its card, and
  // what lies beside the card is free.
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!size.contains(position)) return false;
    if (!_opening.flying) {
      return result.addWithPaintOffset(
        offset: _pageAt,
        position: position,
        hitTest: (result, at) => _page!.hitTest(result, position: at),
      );
    }
    final pose = _opening._pose();
    final inside = pose.card.contains(position);
    if (_opening._leaving) {
      if (!inside || _opening._way == _Way.fade) return false;
    } else if (inside &&
        (_opening._panel
            ? pose.page == 1
            : _opening.frame != null && pose.page >= 0.5)) {
      result.addWithPaintOffset(
        offset: _pageAt,
        position: position,
        hitTest: (result, at) => _page!.hitTest(result, position: at),
      );
    }
    result.add(BoxHitTestEntry(this, position));
    return true;
  }

  final LayerHandle<ClipRRectLayer> _clip = LayerHandle<ClipRRectLayer>();
  final LayerHandle<OpacityLayer> _whole = LayerHandle<OpacityLayer>();
  final LayerHandle<OpacityLayer> _pageFade = LayerHandle<OpacityLayer>();
  final LayerHandle<OpacityLayer> _pictureFade = LayerHandle<OpacityLayer>();

  @override
  void dispose() {
    _clip.layer = null;
    _whole.layer = null;
    _pageFade.layer = null;
    _pictureFade.layer = null;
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
      _pictureFade.layer = null;
      context.paintChild(_page!, offset);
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
                1 - pose.picture,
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
          context.paintChild(_page!, offset + _pageAt);
        });
        final picture = _picture;
        if (picture != null) {
          _pictureFade.layer = _faded(
            context,
            offset,
            pose.picture,
            _pictureFade,
            (context, offset) =>
                context.paintChild(picture, offset + pose.pictureAt),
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
      final share = 1 - pose.picture;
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
