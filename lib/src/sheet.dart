// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The sheet: what holds a list or details over the page, from the foot of the
// screen. It stands on two stops, half the screen and the whole of it, and
// moves between them by a finger anywhere on it, by its handle and by the
// keyboard; a list in it takes over the finger once the sheet is full. On the
// half stop it is a card 8 off the edges, and all the way from there to the
// full one it opens into a page: the card runs out under the status bar and
// to the sides while the content keeps its width, so no text wraps anew. The
// page under it goes up with it and darkens (pushed.dart).
//
// One render object places the sheet off two numbers, how high it stands and
// how far it has opened. Between the stops only the height of what scrolls
// changes; below the half stop, and on the way in and out, nothing is laid
// out at all.
//
// On iOS 26+ it is one glass pane in Apple's own corners (top corners 38; the
// bottom ones concentric with the screen across the 8 float, 20 at least),
// going opaque toward the full stop, whose top stays under the status bar as
// Apple's does.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';
import 'dart:collection' show LinkedListEntry;
import 'dart:math' as math;

import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/haptics.dart';
import 'package:cloudy_xui/src/list_end.dart';
import 'package:cloudy_xui/src/overlay_route.dart';
import 'package:cloudy_xui/src/page_keyboard.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/pushed.dart';
import 'package:cloudy_xui/src/surface.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/gestures.dart'
    show
        DeviceGestureSettings,
        Drag,
        DragStartBehavior,
        VerticalDragGestureRecognizer;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding, SchedulerPhase;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The sheet's content: the scroll view wired to [scrollController] hands a
/// drag down to the sheet at its top.
typedef CloudySheetBuilder = Widget Function(
  BuildContext context,
  ScrollController scrollController,
);

// A sheet's height is a share of the way from the screen's foot to its full
// stop.

/// How high the card is on its half stop: Apple's medium stop is 0.5556 of its
/// large stop's height on every notch iPhone, measured on the iOS 27 simulator
/// (0.5554, 0.5558, 0.5549 on the 18 Pro, the 18 Pro Max and the 13 mini).
const double _half = 0.5556;

/// A release at this speed or faster is a fling, logical px/s: the SDK's own
/// bottom-sheet threshold, `_kMinFlingVelocity` in
/// material/bottom_sheet.dart.
const double _flingVelocity = 700;

/// The way of a sheet to a stop a person sends it to: heavy and soft, 1.10 of
/// critical damping, so it comes to rest there without a give.
const SpringDescription _landing = SpringDescription(
  mass: 1,
  stiffness: 460,
  damping: 47.18,
);

/// How much of its own way up a sheet pushes the page under it.
const double _pushed = 0.25;

/// How much darker the scrim is under a full sheet than a sheet at the foot
/// would have it.
const double _darker = 0.2;

/// Apple's sheet's own corner configuration, read in-app on the iOS 27
/// simulator: its top corners `.fixed(38)` at both stops; its floating bottom
/// corners `.fixed(displayCorner - 8)` on a notch iPhone and 20 on the SE,
/// which a concentric corner with a 20pt floor resolves to at the 8pt float,
/// and none at the large stop.
const double _iosTop = 38;
const double _iosBottomFloor = 20;

/// The glass sheet's floating bottom corner at the 8pt float until native
/// resolves Apple's concentric one, or for good when its reply is malformed.
const double _iosBottomStandIn = 26;

/// Shows the sheet [builder] fills over the page. It rises to half the screen;
/// a finger on it, its handle or a fling takes it to the whole screen and
/// back. A tap beside it, Escape, back and a drag down close it when
/// [barrierDismissible]. Resolves to the value passed to [Navigator.pop], or
/// null.
///
/// ```dart
/// final picked = await showCloudySheet<String>(
///   context: context,
///   builder: (context, scroll) => Column(
///     children: [
///       const CloudySheetHead('Send to'),
///       Expanded(child: ListView(children: computers)),
///     ],
///   ),
/// );
/// ```
///
/// A drag on a list in it moves the sheet until the sheet is full, and the
/// list from there on. That is the first vertical scroll view that is given no
/// controller; the builder's own is for an app that scrolls its list itself,
/// or whose list is not the first. The end of that list stays clear of the
/// home bar, whatever padding it has. A list with another controller has
/// neither. Several pages in one sheet are a `CloudySheetPages`.
///
/// [from] is the id of the part it is opened from (`CloudyBlockRow.id`,
/// `CloudyPressable.id`): the sheet grows out of it and closes back into it.
/// Without [from] it slides up from the screen's foot and back down there.
///
/// What it is opened over goes up with it, by a quarter of its way: a
/// `CloudyPageRoute`, a [MaterialPageRoute] (the home of a [MaterialApp] is
/// one) under this package's theme, or another sheet. A page on any other
/// route, a [PageRouteBuilder] say, stands still, and so does every page under
/// reduced motion.
///
/// With [fits] the sheet is as high as its content and no higher than half the
/// screen, for a few entries; content that needs more makes it a sheet of two
/// stops. The content then takes the height it needs: a `Column` with
/// `mainAxisSize: MainAxisSize.min`, a list in a `Flexible` with
/// `shrinkWrap: true`. The pages of a `CloudySheetPages` need neither; a list
/// there with another controller makes the sheet half the screen high.
Future<T?> showCloudySheet<T>({
  required BuildContext context,
  required Widget Function(
    BuildContext context,
    ScrollController scrollController,
  )
  builder,
  Object? from,
  bool fits = false,
  bool barrierDismissible = true,
  bool useRootNavigator = false,
  RouteSettings? routeSettings,
}) => Navigator.of(context, rootNavigator: useRootNavigator).push(
  CloudySheetRoute<T>(
    builder: builder,
    opener: context,
    from: from,
    fits: fits,
    barrierDismissible: barrierDismissible,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    settings: routeSettings,
  ),
);

/// The sheet's route: how high it stands, and what a finger does with it.
/// Internal; [showCloudySheet] pushes it.
class CloudySheetRoute<T> extends PopupRoute<T>
    with CloudyOverlayRouteMixin<T>
    implements CloudySheetDrive, CloudyPusher {
  /// Constructs the route.
  CloudySheetRoute({
    required this.builder,
    required this.opener,
    required this.barrierDismissible,
    required this.barrierLabel,
    super.settings,
    this.from,
    this.fits = false,
  });

  /// The sheet's content.
  final CloudySheetBuilder builder;

  @override
  final BuildContext opener;

  @override
  final Object? from;

  /// Whether the sheet is as high as its content.
  final bool fits;

  @override
  final bool barrierDismissible;

  @override
  final String? barrierLabel;

  @override
  SpringDescription get spring => CloudyMotion.page;

  /// How high the sheet stands, on [CloudyMotion.page] between its stops.
  late final CloudyGlide height = CloudyGlide(
    vsync: navigator!,
    value: _taken ?? _half,
    spring: CloudyMotion.page,
  );
  double? _taken;

  @override
  Listenable get alsoMoves => height;

  /// How high the sheet is on the screen, 0 at the foot and 1 at full: what the
  /// page under it and the scrim follow. It is one line from the foot to the
  /// half stop and one from there to the full one, whatever stops the sheet has
  /// by now: over a keyboard it can gain or lose one on the way.
  double get lift {
    final at = math.min<double>(1, height.value);
    if (way <= 0 || screen <= 0) return at * share;
    final half = _halfStop;
    // A keyboard moves the floor and the stops over it. One as high as its
    // content counts by its own height; any other stands on the half stop as it
    // does with none up.
    final there = fits
        ? half * way / screen
        : math.min<double>(1, _half + CloudySpace.edge / screen);
    return share * (at <= half ? at * there / half : 1 - (1 - there) * _left);
  }

  // The scrim goes with a sheet a finger drags under its first stop, and
  // darkens as the sheet rises.
  @override
  double get dim =>
      super.dim *
      (height.value >= rest ? 1 : (height.value / _dark).clamp(0.0, 1.0)) *
      (1 + _darker * lift);

  // How high it stands for the whole scrim: on the first stop, or on the one it
  // had while it is on its way to a higher one.
  double _dark = _half;

  // What pushes the route under it, this sheet among it.
  CloudyPush? _under;

  // Once it has faded in it moves nothing, whatever the setting is by then.
  late final bool _still = fades;

  /// The way from the screen's foot to the full stop with no keyboard up.
  double screen = 0;

  @override
  double get pushes {
    // It is off the screen as soon as its card is, however the route went.
    if (!(_card?.attached ?? false) || way <= 0 || _still || fades) return 0;
    return _pushed * screen * lift;
  }

  @override
  void didChangePrevious(Route<dynamic>? previousRoute) {
    super.didChangePrevious(previousRoute);
    _under?.remove(this);
    _under = previousRoute == null ? null : CloudyPush.on(previousRoute);
    _under?.add(this);
  }

  /// The first stop: half, or less when the content fits in less.
  double rest = _half;

  /// Whether there is a full stop over the first.
  bool canGrow = true;

  /// Whether it stands over its only stop with its foot where it is: it has
  /// lost its full stop, or a keyboard has gone under it, and it comes down or
  /// lies under a finger.
  bool over = false;

  // As far as a finger takes it.
  double get _most => canGrow || over ? 1 : rest;

  /// The way from the screen's foot to the full stop, from the last layout.
  double way = 0;

  /// How high the home bar is, from the last layout.
  double homeBar = 0;

  // On its way in or out it is taken where it stands open.
  @override
  double get bar => homeBar + CloudySpace.between - CloudySpace.edge * cardNess;

  /// The height added to content that lacks it at its foot.
  double foot = 0;

  // Where the half stop is, whether the sheet has one or not.
  double get _halfStop =>
      way <= 0 ? _half : math.min<double>(1, _half + CloudySpace.edge / way);

  /// Whether the card is as high as on its first stop and only moves.
  bool get moves => height.value <= rest || !(canGrow || over);

  /// 1 while it is a card, falling to 0 on the way from the half stop to the
  /// full one, where it is a page.
  double get cardNess => moves ? 1 : _left;

  // How much is left of the way from the half stop to the full one.
  double get _left {
    final at = height.value;
    final from = _halfStop;
    // Before its first layout it is a card.
    if (way <= 0 || from >= 1) return at < 1 ? 1 : 0;
    return ((1 - at) / (1 - from)).clamp(0.0, 1.0);
  }

  List<double> get _stops => [0, rest, if (canGrow) 1];

  /// Whether it stands on its full stop, or is heading there.
  bool get full => canGrow && height.goal >= 1;

  RenderCloudyCard? _card;

  @override
  bool goesOnFrom(CloudyOverlayRouteMixin<Object?> old) =>
      from != null && old is CloudySheetRoute && old.from == from;

  @override
  void takeOver(CloudyOverlayRouteMixin<Object?> old) {
    if (old is! CloudySheetRoute) return;
    _taken = old.height.value;
    _speed = old.height.speed;
  }

  double _speed = 0;

  @override
  TickerFuture didPush() {
    // Taken over from one on its way out: it goes to its own first stop.
    if (_taken != null) _go(_half, speed: _speed, quietly: true);
    return super.didPush();
  }

  @override
  void dispose() {
    _under?.remove(this);
    height.dispose();
    super.dispose();
  }

  // The finger. It is one drag whether the list hands it on or it lies on the
  // sheet itself.

  /// Whether a finger holds the sheet.
  bool held = false;

  @override
  bool get atTop => height.value >= _most;

  @override
  bool get atBottom => height.value <= 0;

  @override
  void dragBy(double pixels) {
    if (leaving || way <= 0) return;
    held = true;
    _following = false;
    if (height.value >= rest) _dark = rest;
    // Caught on its way up: from here on it is the finger's.
    final clock = controller!;
    if (!clock.isCompleted && !fades) {
      // Out of its part it is no sheet yet that a finger could hold.
      if (_card?.growing ?? false) return;
      height.hold(height.value * clock.value.clamp(0.0, 1.0));
      clock.value = 1;
    }
    height.hold((height.value + pixels / way).clamp(0.0, _most));
  }

  @override
  void release(double velocity) => unawaited(_release(velocity));

  // Its pop is still waiting for an answer.
  bool _asking = false;

  Future<void> _release(double velocity) async {
    held = false;
    if (leaving) return;
    final to = _restAfter(velocity);
    if (to > 0 || !barrierDismissible || _asking || !isCurrent) {
      final stays = to == 0;
      _go(stays ? rest : to, speed: stays ? 0 : velocity / way);
      return;
    }
    _asking = true;
    // The way down goes on at the finger's speed.
    final left = height.value * way;
    hand(left <= 0 ? 0 : (velocity / left).clamp(-_atOnce, 0.0));
    try {
      await closeWhole(down: true);
    } catch (error, stackTrace) {
      // Nobody awaits a finger: the error goes out as a gesture's own does.
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'cloudy_xui',
          context: ErrorDescription('while dismissing the sheet'),
        ),
      );
    } finally {
      _asking = false;
      if (!leaving) {
        hand(0);
        _go(rest);
      }
    }
  }

  /// Whole ways a second past which a sheet let go near the foot is gone.
  static const double _atOnce = 60;

  /// Where a release moving up at [velocity] px/s (negative moves down) comes
  /// to rest, Apple's sheet's rule as measured on the iOS 27 simulator: under
  /// the fling speed the nearest stop, dismissed included; a fling one stop on
  /// from the nearest, in its direction.
  double _restAfter(double velocity) {
    final at = height.value;
    final stops = _stops;
    var nearest = 0;
    for (final (i, stop) in stops.indexed) {
      if ((stop - at).abs() < (stops[nearest] - at).abs()) nearest = i;
    }
    if (velocity.abs() < _flingVelocity) return stops[nearest];
    final next = nearest + (velocity > 0 ? 1 : -1);
    return stops[next.clamp(0, stops.length - 1)];
  }

  @override
  void dragEnded() {
    held = false;
    if (leaving) return;
    // A scroll view swapped under the finger is no letting go: the nearest
    // stop, and never out.
    final to = _restAfter(0);
    _go(to == 0 ? rest : to);
  }

  // The stop the last tick was for.
  double _ticked = _half;

  void _go(double to, {double? speed, bool quietly = false}) {
    final context = navigator?.context;
    if (context == null) return;
    // A new stop ticks once, as the sheet heads for it.
    if (to != _ticked && !quietly) cloudyStopImpact(context);
    _ticked = to;
    // Quietly it follows something else, and nobody has sent it.
    height.go(context, to, speed: speed, spring: quietly ? null : _landing);
  }

  /// Moves it one stop [up], or down as far as the first.
  void step({required bool up}) => _go(up && canGrow ? 1 : rest);

  /// The handle is pressed: a sheet of two stops goes to the other one, one
  /// that has only one closes.
  void pressed() {
    if (canGrow) return step(up: !full);
    if (barrierDismissible) unawaited(closeWhole());
  }

  /// The content has changed its height and [rest] with it: the sheet goes to
  /// its new first stop, unless a finger holds it.
  void follow() {
    if (!leaving && !held) _go(rest, quietly: true);
  }

  // What its content told it by [stand] and [pass]; null while it has told
  // nothing and is measured instead.
  double? _wants;

  // The card's height at both ends of a pass, the one it began at as it was.
  (double, double)? _pass;
  Object? _passOf;

  // Whether it stood on its full stop when its content needed that last: it
  // goes back there with it.
  bool _tall = false;

  /// How high the card is on the half stop.
  double get halfCard => _half * way;
  double get _fullCard => way - CloudySpace.edge;

  double _cardOf(double content) {
    final card = content + CloudySpace.handle;
    return card <= halfCard ? card : (_tall ? _fullCard : halfCard);
  }

  /// Whether its content has told its height itself.
  bool get told => _wants != null;

  /// What told its height is gone: from here on the content is measured.
  void untold() {
    _wants = _pass = null;
    if (fits) _card?.markNeedsLayout();
  }

  /// Asks what told its height for it again, once it is laid out in other
  /// room; null, or an answer of null, leaves it at what it told.
  double? Function()? ask;

  void _settleStops(double card, {required bool grows}) {
    // It had two stops and stands over the lower one, or goes there.
    if (canGrow && !grows && math.max(height.value, height.goal) > rest) {
      over = true;
    }
    canGrow = grows;
    if (height.value >= rest) _dark = rest;
    rest = grows ? _halfStop : (card + CloudySpace.edge) / way;
    _dark = math.min(_dark, rest);
  }

  /// Its content is [content] high now. For content that moves by itself when
  /// it changes: the sheet goes along at once, and on its spring only where
  /// the content has jumped.
  void stand(double content) {
    final first = _wants == null;
    final passed = _pass != null;
    _wants = content;
    _pass = null;
    if (!fits || leaving || way <= 0) return;
    final was = rest;
    final wasFull = full;
    if (canGrow && !passed) _tall = wasFull;
    final grows = content + CloudySpace.handle > halfCard;
    _settleStops(_cardOf(content), grows: grows);
    _card?.markNeedsLayout();
    if (held) return;
    // One that stands on no stop of its own is on its way to one.
    if (!passed && (wasFull ? grows : height.goal != was)) return;
    final to = grows && _tall ? 1.0 : rest;
    if (first || passed || ((to - height.value) * way).abs() < _jump) {
      _ticked = to;
      height.hold(to);
    } else {
      _following = to == rest;
      _go(to, quietly: true);
    }
  }

  // A change of its content over so many px is a jump.
  static const double _jump = 24;

  /// Its content is on its way from a page [from] high to one [to] high, [t]
  /// of the way: the sheet's top moves with it, in the same frame. [of] is the
  /// page that comes or goes, where another can set out before it is there.
  void pass(double from, double to, double t, {Object? of}) {
    _wants = t < 0.5 ? from : to;
    if (!fits || leaving || way <= 0) return;
    if (_pass == null || _passOf != of) {
      if (canGrow) _tall = full;
      final now = height.value * way - CloudySpace.edge;
      final (a, b) = (_cardOf(from), _cardOf(to));
      // One that stands where its pages want it goes on with them, whatever
      // they do meanwhile.
      final along =
          of != null &&
          [
            a + (b - a) * t,
            if (t < 0.5) a else b,
          ].any((card) => (card - now).abs() < 1);
      _pass = along
          ? (-1, -1)
          : t < 0.5
          ? (now, -1)
          : (-1, now);
      _passOf = of;
    }
    final (a, b) = _pass!;
    final start = a < 0 ? _cardOf(from) : a;
    final end = b < 0 ? _cardOf(to) : b;
    final card = start + (end - start) * t.clamp(0.0, 1.0);
    _settleStops(card, grows: card > halfCard - 0.5);
    _following = false;
    if (!held) {
      final at = (card + CloudySpace.edge) / way;
      _ticked = (at - rest).abs() < precisionErrorTolerance
          ? rest
          : math.min(1, at);
      height.hold(_ticked);
    }
    _card?.markNeedsLayout();
  }

  /// Whether it is on its way after its content: the card's foot then keeps
  /// its place, and only its top moves.
  bool get following => _following && height.value != rest && moves;
  bool _following = false;

  // Closing: a back goes page by page, a drag and a tap beside it close all.

  @override
  bool get backCloses => !held && super.backCloses;

  /// Goes one page back in the sheet; null on its first page.
  VoidCallback? pageBack;

  bool _whole = false;
  bool _down = false;

  /// Closes the sheet whatever page it is on, unless the app vetoes it.
  Future<void> closeWhole({bool down = false}) async {
    _whole = true;
    _down = down;
    try {
      await navigator?.maybePop();
    } finally {
      _whole = _down = false;
    }
  }

  @override
  void closeBeside() => unawaited(closeWhole());

  @override
  RoutePopDisposition get popDisposition =>
      pageBack != null && !_whole && !willHandlePopInternally
      ? RoutePopDisposition.doNotPop
      : super.popDisposition;

  @override
  void onPopInvokedWithResult(bool didPop, T? result) {
    super.onPopInvokedWithResult(didPop, result);
    if (!didPop && !_whole) pageBack?.call();
  }

  @override
  bool didPop(T? result) {
    final popped = super.didPop(result);
    if (popped && _down) _card?.leaveDown();
    return popped;
  }

  /// The scroller a page of the sheet reads by now.
  ScrollController? reader;

  /// Told of every finger that lands on the sheet or in the margin beside it,
  /// where a swipe from the screen's edge begins; null when nothing asks.
  ValueChanged<PointerDownEvent>? landed;

  @override
  RenderBox? frame;

  /// Where in [frame] the app's content starts.
  Offset contentAt = Offset.zero;

  // A sheet over this one pushes the card alone: the scrim stays.
  @override
  Widget buildCard(BuildContext context) => CloudyPushed(
    route: this,
    child: CloudyPageKeyboard(child: _Sheet(route: this)),
  );
}

/// What the scroll position hands the sheet: the drag it does not take
/// itself, and its release. Internal.
abstract interface class CloudySheetDrive {
  /// Whether the sheet stands on its highest stop.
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

  /// The box the handle and the app's content lie in.
  RenderBox? get frame;

  /// How far over the foot of [frame] the last thing in it stands at least: by
  /// [CloudySpace.between] over the home bar.
  double get bar;
}

/// A scroll controller whose list hands a drag to the sheet. Each page of a
/// sheet has one of its own. Internal.
///
/// It is the primary one of what lies in the sheet too. Every list without a
/// controller then asks it for a position, but only one of them has the sheet:
/// two positions would leave whoever asks for the position without an answer.
class CloudySheetScrollController extends ScrollController {
  /// The controller of a list in [sheet].
  CloudySheetScrollController(this.sheet, {this.onLaid});

  /// What takes the drag the list leaves.
  final CloudySheetDrive sheet;

  /// Runs after a frame in which its list has another height or other room.
  final VoidCallback? onLaid;

  /// The page its list lies in where that can stand out under the card, and
  /// how much of the card lies [under] it; null measures from the card.
  RenderBox? body;

  /// See [body].
  double under = 0;

  /// Gives [scroll] to the lists in [child] that have no controller: on phones
  /// alone, but for one of a sheet.
  static Widget give(ScrollController scroll, Widget child) =>
      scroll is CloudySheetScrollController
      ? PrimaryScrollController(
          controller: scroll,
          automaticallyInheritForPlatforms: const {...TargetPlatform.values},
          child: child,
        )
      : PrimaryScrollController(controller: scroll, child: child);

  _SheetScrollPosition? _list;

  // Those that took it by themselves while another one had it.
  final List<_SheetScrollPosition> _waiting = [];

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) {
    // A list that took it by itself hides it from what lies in it.
    final given =
        context.storageContext
            .findAncestorWidgetOfExactType<PrimaryScrollController>()
            ?.controller !=
        null;
    if (!given &&
        (!physics.allowUserScrolling || _elsewhere(context.storageContext))) {
      return super.createScrollPosition(physics, context, oldPosition);
    }
    return _SheetScrollPosition(
      controller: this,
      given: given,
      physics: physics.applyTo(const AlwaysScrollableScrollPhysics()),
      context: context,
      oldPosition: oldPosition,
    );
  }

  /// Whether the list of [context] lies in another one, or in a panel over the
  /// sheet.
  static bool _elsewhere(BuildContext context) {
    var elsewhere = false;
    var slot = (context as Element).slot;
    context.visitAncestorElements((above) {
      elsewhere =
          above is StatefulElement &&
              switch (above.state) {
                ScrollableState(:final axisDirection) =>
                  axisDirectionToAxis(axisDirection) == Axis.vertical,
                _ => false,
              } ||
          // What an OverlayPortal shows.
          slot is LinkedListEntry;
      slot = above.slot;
      return !elsewhere && above.widget is! CloudySheetScope;
    });
    return elsewhere;
  }

  @override
  void attach(ScrollPosition position) {
    if (position is! _SheetScrollPosition) return;
    if (!position.given && hasClients) return _waiting.add(position);
    if (_list case final list? when !list.given) {
      super.detach(list);
      _waiting.insert(0, list);
    }
    _list = position;
    super.attach(position);
  }

  @override
  void detach(ScrollPosition position) {
    if (position is! _SheetScrollPosition || _waiting.remove(position)) return;
    super.detach(position);
    if (identical(position, _list)) {
      _list = positions.whereType<_SheetScrollPosition>().lastOrNull;
    }
    // A list that only changes its position is back at once.
    if (_waiting.isNotEmpty) scheduleMicrotask(_next);
  }

  void _next() {
    if (hasClients || _waiting.isEmpty) return;
    super.attach(_list = _waiting.removeAt(0));
  }

  /// How high [body] has to be to show all it holds, its end clear of a home
  /// bar that reaches [bar] up. It is laid out in a room [high].
  double wholeOf(RenderBox body, double high, double bar) {
    final list = _list;
    final free = _freeIn(body);
    // A list goes with the room only where nothing is left of that.
    final goes = list?._view != null && high - body.size.height + free < 1;
    return body.size.height -
        free +
        (goes ? list!._whole - list.viewportDimension : 0) +
        lackOf(body, bar);
  }

  /// How much [body] lacks at its foot to be clear of a home bar that reaches
  /// [bar] up.
  double lackOf(RenderBox body, double bar) {
    final list = _list;
    return list != null && list._view != null && list._over(body) < 1
        ? list._lack(body, bar)
        : math.max(0, bar - _emptyAtEnd(body));
  }
}

/// How much a column in [box] leaves free under its last child.
double _freeIn(RenderObject? box) => switch (box) {
  RenderPadding(:final child) ||
  RenderRepaintBoundary(:final child) ||
  RenderSemanticsAnnotations(:final child) => _freeIn(child),
  RenderFlex(
    direction: Axis.vertical,
    mainAxisAlignment: MainAxisAlignment.start,
    :final size,
    :final lastChild?,
  ) =>
    size.height -
        lastChild.size.height -
        (lastChild.parentData! as FlexParentData).offset.dy,
  _ => 0,
};

/// How much stands empty at the end of [last]: the padding it was given, and a
/// box with nothing in it.
double _emptyAtEnd(RenderObject? last) => switch (last) {
  RenderPadding(:final padding, :final child) =>
    padding.resolve(TextDirection.ltr).bottom + _emptyAtEnd(child),
  RenderSliverPadding(:final resolvedPadding?, :final child) =>
    resolvedPadding.bottom + _emptyAtEnd(child),
  RenderConstrainedBox(child: null, :final size) => size.height,
  RenderFlex(direction: Axis.vertical, :final lastChild) => _emptyAtEnd(
    lastChild,
  ),
  RenderRepaintBoundary(:final child) ||
  RenderIndexedSemantics(:final child) ||
  RenderSemanticsAnnotations(:final child) ||
  RenderSliverToBoxAdapter(:final child) => _emptyAtEnd(child),
  RenderSliverMultiBoxAdaptor(:final lastChild?, :final geometry?)
      // A row that has just come is not laid out yet.
      when switch (last.childScrollOffset(lastChild)) {
        final at? => at + lastChild.size.height >= geometry.scrollExtent - 0.5,
        null => false,
      } =>
    _emptyAtEnd(lastChild),
  RenderViewportBase(axis: Axis.vertical, :final lastChild) => _emptyAtEnd(
    lastChild,
  ),
  // A list that never scrolls, under what a scroll view wraps it in.
  _ => switch (_viewIn(last)) {
    final RenderViewportBase view when !identical(view, last) => _emptyAtEnd(
      view,
    ),
    _ => 0,
  },
};

/// The viewport a scroll view in [box] ends in; null where something else
/// comes first.
RenderObject? _viewIn(RenderObject? box) {
  var at = box;
  while (at != null && at is! RenderAbstractViewport) {
    if (at is RenderDecoratedBox) return null;
    final inside = <RenderObject>[];
    at.visitChildren(inside.add);
    at = inside.length == 1 ? inside.single : null;
  }
  return at;
}

/// The handoff of the SDK's DraggableScrollableSheet (its scroll position's
/// `applyUserOffset`): an unscrolled list gives the drag to the sheet until
/// the sheet stops at the end the drag pushes toward, then scrolls. The
/// release is the sheet's own: the SDK's settles at a constant speed.
///
/// It scrolls on past the end of its list by what the list lacks there to be
/// clear of the home bar, so its rows still pass under that on the way.
class _SheetScrollPosition extends ScrollPositionWithSingleContext
    with CloudyOwnList {
  _SheetScrollPosition({
    required this.controller,
    required this.given,
    required super.physics,
    required super.context,
    required ScrollPosition? oldPosition,
  }) : super(oldPosition: oldPosition) {
    if (oldPosition case final _SheetScrollPosition old) _foot = old._foot;
  }

  final CloudySheetScrollController controller;

  /// Whether the app gave its list the controller.
  final bool given;

  CloudySheetDrive get sheet => controller.sheet;

  // One that starts at its end is dragged the other way round.
  bool get _pulls =>
      given ||
      identical(controller._list, this) && axisDirection == AxisDirection.down;

  double _foot = 0;

  /// How high all it scrolls is.
  double _whole = 0;
  (double, double, double)? _laid;
  bool _asked = false;
  bool _gone = false;

  RenderObject? _seen;
  RenderObject? get _view {
    if (_seen?.attached ?? false) return _seen;
    // A list that has just gone out of the tree may still have the sheet.
    final box = (context.notificationContext as Element?)?.renderObject;
    return _seen = box?.attached ?? false ? _viewIn(box) : null;
  }

  @override
  bool applyContentDimensions(double minScrollExtent, double maxScrollExtent) {
    _whole = 0;
    _view?.visitChildren(
      (child) => _whole += switch (child) {
        RenderSliver(:final geometry?) => geometry.scrollExtent,
        RenderBox(:final size) => size.height,
        _ => 0,
      },
    );
    final laid = (viewportDimension, _whole, sheet.bar);
    if (laid != _laid && !_asked) {
      _asked = true;
      SchedulerBinding.instance.addPostFrameCallback(_look);
    }
    _laid = laid;
    return super.applyContentDimensions(
      minScrollExtent,
      maxScrollExtent + _foot,
    );
  }

  // Where the list stands in the sheet is known once the frame is laid out.
  void _look(Duration _) {
    _asked = false;
    final view = _view;
    final box = controller.body ?? sheet.frame;
    if (_gone || view == null || box == null) return;
    final foot = math.max<double>(
      0,
      _lack(box, sheet.bar - controller.under) -
          math.max(0, viewportDimension - _whole),
    );
    if ((foot - _foot).abs() > 0.01) {
      _foot = foot;
      view.markNeedsLayout();
    }
    controller.onLaid?.call();
  }

  /// How far over the foot of [box] it ends.
  double _over(RenderBox box) =>
      box.size.height -
      MatrixUtils.transformPoint(
        _view!.getTransformTo(box),
        Offset(0, viewportDimension),
      ).dy;

  /// How much it lacks at its end to be clear of what reaches [bar] up over
  /// the foot of [box].
  double _lack(RenderBox box, double bar) {
    if (axisDirection != AxisDirection.down) return 0;
    RenderObject? last;
    _view!.visitChildren((child) => last = child);
    return math.max(0, bar - _over(box) - _emptyAtEnd(last));
  }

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
    var left = delta;
    final takes =
        _pulls &&
        (!(sheet.atBottom || sheet.atTop) ||
            (sheet.atBottom && delta < 0) ||
            (sheet.atTop && delta > 0));
    if (takes && !cloudyEndsAsApple(context.storageContext)) {
      // Its top never gives under a finger: what is left of a step that comes
      // there is the sheet's, and a flick's bump goes back by the same step.
      if (_listScrolled && delta > pixels) {
        left -= pixels;
        super.applyUserOffset(pixels);
      } else if (pixels < 0) {
        final back = math.min(delta.abs(), -pixels);
        setPixels(pixels + back);
        if (delta < 0) left += back;
      }
    }
    if (!takes || _listScrolled) return super.applyUserOffset(left);
    if (left == 0) return;
    _moved = true;
    sheet.dragBy(-left);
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
    _gone = true;
    super.dispose();
  }
}

class _Sheet extends StatefulWidget {
  const _Sheet({required this.route});

  final CloudySheetRoute<Object?> route;

  @override
  State<_Sheet> createState() => _SheetState();
}

class _SheetState extends State<_Sheet> with WidgetsBindingObserver {
  late final CloudySheetScrollController _scroll = CloudySheetScrollController(
    _route,
  );
  final FocusNode _handle = FocusNode(debugLabel: 'CloudySheet handle');

  CloudySheetRoute<Object?> get _route => widget.route;

  late final Widget _inside = _SheetInside(
    route: _route,
    scroll: _scroll,
    handle: _handle,
  );

  late double _cardNess = _route.cardNess;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _route.height.addListener(_moved);
    CloudyGlassSupport.instance.addListener(_onGlass);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    CloudyGlassSupport.instance.removeListener(_onGlass);
    _route.height.removeListener(_moved);
    _scroll.dispose();
    _handle.dispose();
    super.dispose();
  }

  void _onGlass() => setState(() {});

  // While a finger holds the sheet a second one's back gesture is taken and
  // does nothing.
  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) =>
      !backEvent.isButtonEvent && _route.held && _route.isCurrent;

  // Only its corners need a build, between the stops.
  void _moved() {
    final cardNess = _route.cardNess;
    if (cardNess == _cardNess) return;
    _cardNess = cardNess;
    // A layout moves it too, as a keyboard goes.
    cloudyOutOfBuild(() {
      if (mounted) setState(() {});
    });
  }

  // The list scrolls by the keyboard wherever the focus stands, the handle
  // included; a field keeps its own keys.
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final keys = HardwareKeyboard.instance;
    if (keys.isControlPressed ||
        keys.isMetaPressed ||
        keys.isAltPressed ||
        keys.isShiftPressed) {
      return KeyEventResult.ignored;
    }
    final focus = FocusManager.instance.primaryFocus;
    if (focus?.context?.findAncestorWidgetOfExactType<EditableText>() != null) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (_handle.hasPrimaryFocus) {
      if (key == LogicalKeyboardKey.arrowUp ||
          key == LogicalKeyboardKey.arrowDown) {
        _route.step(up: key == LogicalKeyboardKey.arrowUp);
        return KeyEventResult.handled;
      }
    }
    final reader = _route.reader ?? _scroll;
    if (reader.positions.length != 1) return KeyEventResult.ignored;
    final position = reader.position;
    if (!position.hasContentDimensions) return KeyEventResult.ignored;
    final page = position.viewportDimension * 0.8;
    final to = switch (key) {
      LogicalKeyboardKey.pageDown => position.pixels + page,
      LogicalKeyboardKey.pageUp => position.pixels - page,
      LogicalKeyboardKey.home => position.minScrollExtent,
      LogicalKeyboardKey.end => position.maxScrollExtent,
      _ => null,
    };
    if (to == null) return KeyEventResult.ignored;
    unawaited(
      position.moveTo(
        to.clamp(position.minScrollExtent, position.maxScrollExtent),
        duration: CloudyMotion.toEnd,
        curve: Curves.easeInOut,
      ),
    );
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final media = MediaQuery.of(context);
    final glass = CloudyGlassSupport.instance.value;
    final corner = _cardNess * CloudyRadii.block;
    final glassBottom = _cardNess <= 0
        ? const CloudyGlassCorner.fixed(0)
        : CloudyGlassCorner.concentric(
            fallback: _iosBottomStandIn * _cardNess,
            minimum: _iosBottomFloor,
            inset: CloudySpace.edge,
            scale: _cardNess,
          );
    const glassTop = CloudyGlassCorner.fixed(_iosTop);
    return Semantics(
      key: const ValueKey('cloudySheetRoute'),
      role: SemanticsRole.dialog,
      scopesRoute: true,
      namesRoute: true,
      // The SDK's sheet route label (`ModalBottomSheetRoute`): the
      // dialog label off Apple's platforms, none on iOS and macOS.
      label: cloudyApple ? '' : MaterialLocalizations.of(context).dialogLabel,
      explicitChildNodes: true,
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        includeSemantics: false,
        onKeyEvent: _onKey,
        child: CloudyOpaqueGround(
          kind: CloudyGroundKind.surface,
          // The host fills the screen: Apple's concentric corners are resolved
          // against its bounds.
          child: CloudyGlassHost(
            child: _SheetBox(
              route: _route,
              safe: media.padding,
              keyboard: media.viewInsets.bottom,
              palette: p,
              glass: glass,
              child: CloudyPanelPane(
                key: const ValueKey('cloudySheetPane'),
                shape: CloudyGlassShape.corners(
                  topLeft: glassTop,
                  topRight: glassTop,
                  bottomLeft: glassBottom,
                  bottomRight: glassBottom,
                ),
                tonalRadius: BorderRadius.all(Radius.circular(corner)),
                veil: 1 - _cardNess,
                child: _inside,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Lets a finger on [child] move the sheet.
class _Grip extends StatelessWidget {
  const _Grip({required this.route, required this.child, this.slop});

  final CloudySheetRoute<Object?> route;

  /// After how many px a finger means the sheet, and the sheet stands at the
  /// finger from its first pixel on; null is the system's, and the sheet goes
  /// along from there.
  final double? slop;
  final Widget child;

  @override
  Widget build(BuildContext context) => RawGestureDetector(
    behavior: HitTestBehavior.opaque,
    // A screen reader has the handle, and a list its own actions.
    excludeFromSemantics: true,
    gestures: {
      VerticalDragGestureRecognizer:
          GestureRecognizerFactoryWithHandlers<VerticalDragGestureRecognizer>(
            () => VerticalDragGestureRecognizer(debugOwner: this),
            (drag) {
              drag
                ..dragStartBehavior = slop == null
                    ? DragStartBehavior.start
                    : DragStartBehavior.down
                ..gestureSettings = slop == null
                    ? MediaQuery.maybeGestureSettingsOf(context)
                    : DeviceGestureSettings(touchSlop: slop)
                ..onUpdate = ((d) => route.dragBy(-d.primaryDelta!))
                ..onEnd = ((d) => route.release(-(d.primaryVelocity ?? 0)))
                ..onCancel = (() => route.held = false);
            },
          ),
    },
    child: child,
  );
}

/// What lies on the card: the finger's reach over all of it, the handle and,
/// over the handle, the content.
class _SheetInside extends StatelessWidget {
  const _SheetInside({
    required this.route,
    required this.scroll,
    required this.handle,
  });

  final CloudySheetRoute<Object?> route;
  final CloudySheetScrollController scroll;
  final FocusNode handle;

  // On the handle and on the words of a head beside it a finger means the
  // sheet sooner than on a list.
  static const double _slop = 8;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    // Apple's sheet stops under the status bar; ours runs up behind it.
    final top = CloudyGlassSupport.instance.value
        ? 0.0
        : MediaQuery.paddingOf(context).top;
    return _Grip(
      route: route,
      child: CloudyFreshGuard(
        route: route,
        child: Material(
          type: MaterialType.transparency,
          textStyle: CloudyType.reading.copyWith(color: p.text),
          child: CloudyGround(
            tone: CloudyTone.plain,
            child: _SheetFrame(
              route: route,
              top: top,
              handle: _Grip(
                route: route,
                slop: _slop,
                child: Center(
                  child: _Handle(route: route, focusNode: handle),
                ),
              ),
              scroll: scroll,
              content: _Content(route: route, scroll: scroll),
            ),
          ),
        ),
      ),
    );
  }
}

/// The app's content, with the safe area that is left to it: the sheet itself
/// clears the status bar and the keyboard.
class _Content extends StatefulWidget {
  const _Content({required this.route, required this.scroll});

  final CloudySheetRoute<Object?> route;
  final CloudySheetScrollController scroll;

  @override
  State<_Content> createState() => _ContentState();
}

class _ContentState extends State<_Content> {
  // Held, so a keyboard that comes builds none of the app's content.
  late final Widget _built = CloudySheetScope(
    route: widget.route,
    child: RepaintBoundary(
      child: CloudySheetScrollController.give(
        widget.scroll,
        Builder(
          builder: (context) => widget.route.builder(context, widget.scroll),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    // What a cutout at the side leaves of the sheet's own margin.
    final beside =
        math.max<double>(0, media.size.width - CloudyLayout.column) / 2 +
        CloudySpace.edge;
    return MediaQuery(
      data: media.copyWith(
        padding: EdgeInsets.only(
          left: math.max(0, media.padding.left - beside),
          right: math.max(0, media.padding.right - beside),
          bottom: media.padding.bottom,
        ),
        viewInsets: media.viewInsets.copyWith(bottom: 0),
      ),
      child: _built,
    );
  }
}

/// Lets what lies in a sheet find it. Internal.
class CloudySheetScope extends InheritedWidget {
  /// Marks [child] as lying in the sheet of [route].
  const CloudySheetScope({
    required this.route,
    required super.child,
    super.key,
  });

  /// The sheet.
  final CloudySheetRoute<Object?> route;

  /// The sheet round [context]; null outside one.
  static CloudySheetRoute<Object?>? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<CloudySheetScope>()?.route;

  @override
  bool updateShouldNotify(CloudySheetScope oldWidget) => false;
}

/// The handle: a short bar at the sheet's top that takes it from stop to stop,
/// by a tap, Enter or Space, and by the arrows up and down.
class _Handle extends StatefulWidget {
  const _Handle({required this.route, required this.focusNode});

  final CloudySheetRoute<Object?> route;
  final FocusNode focusNode;

  @override
  State<_Handle> createState() => _HandleState();
}

class _HandleState extends State<_Handle> {
  // The room round the bar, up to what a finger reaches.
  static const double _above = 6;
  static const double _tall = 4;
  static const double _beside = 18;

  // Null for a sheet with one stop: there is nothing to expand.
  bool? get _now => widget.route.canGrow ? widget.route.full : null;
  late bool? _expanded = _now;

  @override
  void initState() {
    super.initState();
    widget.route.height.addListener(_moved);
  }

  @override
  void dispose() {
    widget.route.height.removeListener(_moved);
    super.dispose();
  }

  void _moved() {
    if (_now == _expanded || !mounted) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      // The layout that fits the sheet to its content sets the height.
      SchedulerBinding.instance.addPostFrameCallback((_) => _moved());
      return;
    }
    setState(() => _expanded = _now);
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return CloudyPressable(
      key: const ValueKey('cloudySheetGrabber'),
      onPressed: widget.route.pressed,
      focusNode: widget.focusNode,
      semanticLabel: 'Sheet grabber',
      expanded: _expanded,
      // A graphic, not text: 3:1 on every ground it sits on, glass included.
      fill: p.text4,
      pressedFill: p.text,
      corners: CloudyRadii.allPill,
      touchBand: const EdgeInsets.fromLTRB(
        _beside,
        _above,
        _beside,
        CloudyControls.hit - _above - _tall,
      ),
      child: SizedBox.fromSize(
        key: const ValueKey('cloudySheetGrabberPill'),
        size: CloudyControls.handle,
      ),
    );
  }
}

/// The card at its place on the screen.
class _SheetBox extends SingleChildRenderObjectWidget {
  const _SheetBox({
    required this.route,
    required this.safe,
    required this.keyboard,
    required this.palette,
    required this.glass,
    required super.child,
  });

  final CloudySheetRoute<Object?> route;
  final EdgeInsets safe;
  final double keyboard;
  final CloudyPalette palette;
  final bool glass;

  @override
  _RenderSheet createRenderObject(BuildContext context) {
    final box = _RenderSheet(route)..take(this);
    route._card = box;
    return box;
  }

  @override
  void updateRenderObject(BuildContext context, _RenderSheet renderObject) =>
      renderObject.take(this);
}

/// Marks a finger the sheet only listens to.
class _Landed extends BoxHitTestEntry {
  _Landed(_RenderSheet super.target, super.localPosition);
}

class _RenderSheet extends RenderCloudyCard {
  _RenderSheet(this._sheet) : super(_sheet);

  final CloudySheetRoute<Object?> _sheet;

  EdgeInsets _safe = EdgeInsets.zero;
  double _keyboard = 0;
  bool _glass = false;

  void take(_SheetBox box) {
    ground = box.palette.surface1;
    scrim = box.palette.backdrop;
    declared = box.palette.declared;
    grows = !box.glass;
    if (_safe == box.safe && _keyboard == box.keyboard && _glass == box.glass) {
      return;
    }
    _safe = box.safe;
    _keyboard = box.keyboard;
    _glass = box.glass;
    markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _sheet.height.addListener(_rose);
    _sheet.animation?.addListener(_push);
    _push();
  }

  @override
  void detach() {
    _sheet.height.removeListener(_rose);
    _sheet.animation?.removeListener(_push);
    super.detach();
    _push();
  }

  void _push() => _sheet._under?.moved();

  bool _placing = false;

  // Under its first stop the card only moves.
  void _rose() {
    if (_placing) return;
    final wasOnFirst = _laidOnFirst;
    if (hasSize && _sheet.moves && wasOnFirst) {
      _place();
      markNeedsPaint();
      if (!_sheet.height.moving) markNeedsSemanticsUpdate();
    } else {
      markNeedsLayout();
    }
  }

  bool _laidOnFirst = false;
  Rect _at = Rect.zero;

  double get _floor => size.height - _keyboard;

  // How high the card is on its first stop. A sheet as high as its content
  // that has just lost a row still stands higher, on its way down to it.
  double get _restHeight => _sheet.rest * _sheet.way - CloudySpace.edge;

  void _place() {
    final at = _sheet.height.value;
    final way = _sheet.way;
    final cardNess = _sheet.cardNess;
    final edge = CloudySpace.edge * cardNess;
    final column = math.min(size.width, CloudyLayout.column);
    final left = (size.width - column) / 2 + edge;
    final up = _floor - math.min(at, 1) * way;
    // On the way to the full stop the card runs ahead, up behind the status
    // bar.
    final top = up - (_glass ? 0 : _safe.top * (1 - cardNess));
    final bottom = _sheet.moves ? up + _restHeight : _floor - edge;
    if (_sheet.canGrow || at <= _sheet.rest) _sheet.over = false;
    _laidOnFirst = _sheet.moves;
    _at = Rect.fromLTRB(left, top, left + column - 2 * edge, bottom);
    placeAnew();
    _push();
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    final turned = !hasSize || size.width != constraints.maxWidth;
    size = constraints.biggest;
    final grown = _safe.bottom - _sheet.homeBar;
    _sheet.homeBar = _safe.bottom;
    final before = _sheet.way;
    final way = _sheet.way = math.max(0, _floor - _safe.top);
    _sheet.screen = way + _keyboard;
    final stood = _sheet.height.value;
    // A keyboard that goes leaves the sheet at the finger that holds it.
    final stays = _sheet.held && !_sheet.leaving && before > 0 && way > before;
    if (stays) {
      _sheet.over = true;
      _hold(1 - (1 - stood) * before / way);
    }
    // Content that needs two stops fills the half one. Where a keyboard alone
    // makes it fit, its card is no lower than before but for the home bar's
    // room: a lower one has lost content since it was measured. On a turned
    // phone that says nothing, its content is laid out in another width. True
    // puts the sheet where it stood, or on the half stop where there is less
    // room, to set out from there.
    bool sinks(double card) {
      final least = math.min(
        _sheet.halfCard,
        _half * before + math.min(0, grown),
      );
      if (turned || !_sheet.canGrow || card > least - 0.5) return false;
      _sheet.over = true;
      final height = _sheet.height;
      if (_sheet.held ||
          _sheet.fades ||
          height.moving ||
          height.goal != _sheet.rest) {
        return false;
      }
      _hold(math.min(_sheet.rest * before / way, _sheet._halfStop));
      _sheet.rest = height.value;
      return true;
    }

    // As high as its content, until that needs more than half the screen:
    // from then on it is a sheet of two stops.
    var fits = false;
    if (_sheet.fits && way > 0 && _sheet._wants != null) {
      // The content tells its height itself, and moves the sheet with it.
      void lay() {
        _place();
        child!.layout(
          BoxConstraints.tight(Size(math.max(0, _at.width), _at.height)),
        );
      }

      final asks = way != before && _sheet.ask != null;
      if (_sheet._pass != null) {
        if (!asks) return lay();
        // A page that brings the keyboard keeps its height over it, less the
        // home bar's room.
        final card =
            stood * before - CloudySpace.edge + (_sheet.canGrow ? 0 : grown);
        _sheet._settleStops(card, grows: card > _sheet.halfCard - 0.5);
        if (!stays) _hold(math.min(1, (card + CloudySpace.edge) / way));
        return lay();
      }
      if (asks) {
        // It told no more than the half stop of the room it had. In the new one
        // it is laid out on the stops it has, and tells again before they
        // change.
        final (rest, over) = (_sheet.rest, _sheet.over);
        // A keyboard takes the home bar's room from the content in this frame.
        final wants = _sheet._wants = _sheet._wants! + grown;
        _sheet.rest = _sheet.canGrow
            ? _sheet._halfStop
            : (wants + CloudySpace.handle + CloudySpace.edge) / way;
        lay();
        invokeLayoutCallback<BoxConstraints>(
          (_) => _sheet._wants = _sheet.ask?.call() ?? wants,
        );
        _sheet
          ..rest = rest
          ..over = over;
      }
      final card = _sheet._wants! + CloudySpace.handle;
      final grows = card > _half * way;
      final sunk = !grows && sinks(card);
      _stop(card, grows: grows, moved: way != before && !sunk);
      return lay();
    }
    if (_sheet.fits &&
        way > 0 &&
        (way != before || !(_seen && _sheet.canGrow))) {
      final width =
          math.min(size.width, CloudyLayout.column) - 2 * CloudySpace.edge;
      // Half the screen is for what the content asks for itself.
      final most = _half * way;
      child!.layout(
        BoxConstraints(
          minWidth: width,
          maxWidth: width,
          maxHeight: most + _sheet.bar + 1,
        ),
        parentUsesSize: true,
      );
      fits = child!.size.height - _sheet.foot <= most;
    }
    final sunk = fits && sinks(child!.size.height);
    _stop(
      fits ? child!.size.height : _sheet.halfCard,
      grows: !fits,
      moved: way != before && !sunk,
    );
    _place();
    if (fits && _sheet.moves) return;
    child!.layout(
      BoxConstraints.tight(Size(math.max(0, _at.width), _at.height)),
    );
  }

  bool _seen = false;

  // Sets the first stop, and takes a sheet that stands on it along: at once
  // where the screen has changed under it ([moved]), a keyboard that comes, or
  // before anybody has seen it; on its spring where its content has.
  void _stop(double card, {required bool grows, required bool moved}) {
    final before = _sheet.rest;
    final height = _sheet.height;
    // On its full stop it keeps that until a keyboard is all gone: the home
    // bar's room comes back last, and the content may need it.
    final stays = moved && _keyboard > 0 && _sheet.full;
    _sheet._settleStops(card, grows: grows || stays);
    final rest = _sheet.rest;
    final fresh = !_seen && _sheet._taken == null;
    _seen = true;
    if (rest == before || _sheet.held) return;
    if (height.goal != before) {
      // Its full stop is gone: it goes down to the only one.
      if (!_sheet.canGrow && height.goal > rest) {
        _placing = true;
        _sheet._go(rest, quietly: true);
        _placing = false;
      }
      return;
    }
    _sheet._ticked = rest;
    if (fresh || (moved && !height.moving)) {
      _hold(rest);
    } else {
      _sheet._following = true;
      SchedulerBinding.instance.addPostFrameCallback((_) => _sheet.follow());
    }
  }

  void _hold(double at) {
    _placing = true;
    _sheet.height.hold(at);
    _placing = false;
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (_sheet.landed != null &&
        _at.inflate(CloudySpace.edge).contains(position)) {
      // It only listens: the finger is still the content's, or the scrim's.
      result.add(_Landed(this, position));
    }
    return super.hitTest(result, position: position);
  }

  @override
  void handleEvent(PointerEvent event, BoxHitTestEntry entry) {
    if (event is PointerDownEvent && entry is _Landed) {
      _sheet.landed?.call(event);
    }
  }

  final LayerHandle<ClipRRectLayer> _clip = LayerHandle<ClipRRectLayer>();

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }

  // The content has its new height at once. Until the sheet has caught up the
  // card shows a new entry from behind its foot, and room where one has gone.
  @override
  void paint(PaintingContext context, Offset offset) {
    if (_glass ||
        !_sheet.following ||
        !(_sheet.animation?.isCompleted ?? false)) {
      _clip.layer = null;
      super.paint(context, offset);
      return _fade(context, offset);
    }
    final card = Rect.fromLTRB(
      _at.left,
      _at.top,
      _at.right,
      _floor - CloudySpace.edge,
    );
    _clip.layer = context.pushClipRRect(
      true,
      offset,
      card,
      corners.toRRect(card),
      (context, offset) {
        context.canvas.drawRect(card.shift(offset), Paint()..color = ground);
        super.paint(context, offset);
      },
      oldLayer: _clip.layer,
    );
    _fade(context, offset);
  }

  // A sheet over this one pushes the card: its top fades under the status
  // bar into its own ground.
  void _fade(PaintingContext context, Offset offset) {
    for (var up = parent; up != null; up = up.parent) {
      if (up is! RenderCloudyPushed) continue;
      if (up.far > 0 && up.inset > 0) {
        final card = cardNow;
        final at = globalToLocal(Offset.zero).dy + offset.dy;
        final canvas = context.canvas
          ..save()
          ..clipRRect(corners.toRRect(card).shift(offset));
        up.fade(canvas, card.shift(offset), at, ground);
        canvas.restore();
      }
      break;
    }
  }

  @override
  Rect standing(Rect? part) => _at;

  @override
  BorderRadius get corners {
    final round = Radius.circular(CloudyRadii.block * _sheet.cardNess);
    return _glass
        ? BorderRadius.only(
            topLeft: const Radius.circular(_iosTop),
            topRight: const Radius.circular(_iosTop),
            bottomLeft: round,
            bottomRight: round,
          )
        : BorderRadius.all(round);
  }
}

enum _Slot { handle, content }

/// The handle at the card's top and the content under it. The content keeps
/// the width of the card while the card runs out to the sides, and starts
/// under the status bar once the card has gone behind it.
class _SheetFrame
    extends SlottedMultiChildRenderObjectWidget<_Slot, RenderBox> {
  const _SheetFrame({
    required this.route,
    required this.top,
    required this.scroll,
    required this.handle,
    required this.content,
  });

  final CloudySheetRoute<Object?> route;
  final double top;
  final CloudySheetScrollController scroll;
  final Widget handle;
  final Widget content;

  @override
  Iterable<_Slot> get slots => _Slot.values;

  @override
  Widget childForSlot(_Slot slot) => switch (slot) {
    _Slot.handle => handle,
    _Slot.content => content,
  };

  @override
  _RenderSheetFrame createRenderObject(BuildContext context) =>
      _RenderSheetFrame(route, scroll)..top = top;

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSheetFrame renderObject,
  ) => renderObject.top = top;
}

class _RenderSheetFrame extends RenderBox
    with SlottedContainerRenderObjectMixin<_Slot, RenderBox> {
  _RenderSheetFrame(this._sheet, this._scroll);

  final CloudySheetRoute<Object?> _sheet;
  final CloudySheetScrollController _scroll;

  double _top = 0;
  double get top => _top;
  set top(double value) {
    if (value == _top) return;
    _top = value;
    markNeedsLayout();
  }

  RenderBox get _handle => childForSlot(_Slot.handle)!;
  RenderBox get _content => childForSlot(_Slot.content)!;

  @override
  Iterable<RenderBox> get children => [
    for (final slot in _Slot.values) ?childForSlot(slot),
  ];

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    _handle.layout(
      BoxConstraints.tightFor(
        width: constraints.maxWidth,
        height: CloudyControls.hit,
      ),
    );
    if (!constraints.hasTightHeight) {
      // As high as its content.
      _content.layout(
        constraints.deflate(const EdgeInsets.only(top: CloudySpace.handle)),
        parentUsesSize: true,
      );
      // Pages keep their own ends clear. It is read deep in the content, which
      // is laid out by now.
      _sheet.foot = 0;
      if (_sheet.reader == null) {
        invokeLayoutCallback<BoxConstraints>(
          (_) => _sheet.foot = _scroll.lackOf(_content, _sheet.bar),
        );
      }
      size = constraints.constrain(
        Size(
          constraints.maxWidth,
          CloudySpace.handle + _content.size.height + _sheet.foot,
        ),
      );
      _set(_handle, Offset.zero);
      _set(_content, const Offset(0, CloudySpace.handle));
      return;
    }
    size = constraints.biggest;
    final card = _sheet.cardNess;
    final from = top * (1 - card);
    final inside = CloudySpace.edge * (1 - card);
    _set(_handle, Offset(0, from));
    final start = from + CloudySpace.handle;
    _content.layout(
      BoxConstraints.tight(
        Size(
          math.max(0, size.width - 2 * inside),
          math.max(0, size.height - start),
        ),
      ),
    );
    _set(_content, Offset(inside, start));
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _sheet.frame = this;
  }

  void _set(RenderBox child, Offset at) {
    (child.parentData! as BoxParentData).offset = at;
    if (identical(child, _content)) _sheet.contentAt = at;
  }

  static Offset _of(RenderBox child) =>
      (child.parentData! as BoxParentData).offset;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! BoxParentData) child.parentData = BoxParentData();
  }

  // The handle over the content: pages that move over each other pass under it.
  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in [_content, _handle]) {
      context.paintChild(child, offset + _of(child));
    }
  }

  // The content lies over the handle: a head's own controls come first, and
  // what in it is only read leaves the handle its reach.
  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final child in [_content, _handle]) {
      final hit = result.addWithPaintOffset(
        offset: _of(child),
        position: position,
        hitTest: (result, at) => child.hitTest(result, position: at),
      );
      if (hit) return true;
    }
    return false;
  }
}
