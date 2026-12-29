// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// design system theme: maps tokens onto ThemeData and neutralizes Material
// defaults (ink splash, tonal-elevation overlay, drop shadow).
import 'dart:async';

import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/mascot.dart';
import 'package:cloudy_xui/src/pointer_trail.dart';
import 'package:cloudy_xui/src/pushed.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/services.dart' show PredictiveBackEvent;
import 'package:material_ui/material_ui.dart';

/// Carries palette tokens Material's ColorScheme cannot express. Read via
/// CloudyTokens.of(context). Only the palette varies by brightness, so only it
/// lerps on a theme switch; sizes/radii/motion stay const (foundations.dart).
@immutable
class CloudyTokens extends ThemeExtension<CloudyTokens> {
  // The ThemeExtension contract is `const X(this.field)`; a primary constructor
  // cannot express the const constructor an extension needs.
  /// Constructs a [CloudyTokens] carrying [palette].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyTokens(this.palette);

  /// The palette this extension carries.
  final CloudyPalette palette;

  /// Reads the [CloudyTokens] extension off [context].
  static CloudyTokens of(BuildContext context) =>
      Theme.of(context).extension<CloudyTokens>()!;

  @override
  CloudyTokens copyWith({CloudyPalette? palette}) =>
      CloudyTokens(palette ?? this.palette);

  @override
  CloudyTokens lerp(covariant ThemeExtension<CloudyTokens>? other, double t) {
    if (other is! CloudyTokens) return this;
    return CloudyTokens(CloudyPalette.lerp(palette, other.palette, t));
  }

  // ThemeData compares its extensions by ==; identity here would make every
  // rebuilt theme new, and AnimatedTheme would lerp it.
  @override
  bool operator ==(Object other) =>
      other is CloudyTokens && other.palette == palette;

  @override
  int get hashCode => palette.hashCode;
}

/// Build the theme for one brightness. Dark (Mocha) is the intended default.
///
/// [hue] is the opt-in dynamic colour switch: when set, the wallpaper's oklch
/// hue takes the accent role, each accent tier re-derived at that hue with the
/// web's own oklch lightness and chroma (keeps the sapphire ladder's contrast).
/// When null, the const sapphire palette applies.
ThemeData buildCloudyTheme({
  Brightness brightness = Brightness.dark,
  double? hue,
}) {
  final base = brightness == Brightness.dark ? cloudyMocha : cloudyLatte;
  final p = hue == null ? base : _accentFromHue(base, hue, brightness);

  return ThemeData(
    brightness: brightness,
    colorScheme: _scheme(p, brightness),
    extensions: <ThemeExtension<dynamic>>[CloudyTokens(p)],
    textTheme: _textTheme(p),
    fontFamily: CloudyType.sansFamily,
    scaffoldBackgroundColor: p.bg,
    canvasColor: p.bg,
    dividerColor: p.line,
    // Kill Material ink. Custom widgets carry their own pressed/hover state.
    splashFactory: NoSplash.splashFactory,
    splashColor: Colors.transparent,
    highlightColor: Colors.transparent,
    hoverColor: Colors.transparent,
    // Focus is the ring (cloudyFocusRing), never an ink fill.
    focusColor: Colors.transparent,
    // The web's `.icon` base, so a bare CloudyIcon draws at 16.
    iconTheme: IconThemeData(color: p.text3, size: 16),
    textSelectionTheme: _selection(p),
    // A bare TextField has the family's words, corners and tones; it cannot
    // tell what it lies on, as a CloudyInput does.
    inputDecorationTheme: _inputDecoration(p),
    // A raw SnackBar has a block's tone and corners; CloudyToast is the toast.
    snackBarTheme: _snackBar(p),
    // Dialogs and sheets: raised tone, block corners, no Material shadow.
    dialogTheme: _dialog(p),
    bottomSheetTheme: _bottomSheet(p),
    // Material's list tile: the package's row label over its note.
    listTileTheme: _listTile(p),
    pageTransitionsTheme: _pageTransitions,
  );
}

/// Each platform's page route transition, named so the package owns it:
/// material_ui 1.6.0's own map, Android's entry aside. Android plays
/// [FadeForwardsPageTransitionsBuilder]'s slide and fade on every push and
/// pop, and its predictive back drag scrubs that same pop
/// ([_PageBackScrubBuilder]); iOS and macOS take Apple's slide, read off
/// material_ui's map, whose builder lives in cupertino_ui, a package this one
/// does not depend on. A sheet pushes the pages of all of them up.
final PageTransitionsTheme _pageTransitions = PageTransitionsTheme(
  builders: {
    TargetPlatform.android: const CloudyPushedPages(
      _PageBackScrubBuilder(),
      pictured: true,
    ),
    TargetPlatform.iOS: cloudyApplePage,
    TargetPlatform.macOS: _materialDefault(TargetPlatform.macOS),
    TargetPlatform.windows: const CloudyPushedPages(
      ZoomPageTransitionsBuilder(),
      pictured: true,
    ),
    TargetPlatform.linux: const CloudyPushedPages(
      ZoomPageTransitionsBuilder(),
      pictured: true,
    ),
  },
);

PageTransitionsBuilder _materialDefault(TargetPlatform platform) =>
    CloudyPushedPages(const PageTransitionsTheme().builders[platform]!);

/// Apple's own page move and edge swipe, for a page route that is not
/// material_ui's. Internal.
final PageTransitionsBuilder cloudyApplePage = _materialDefault(
  TargetPlatform.iOS,
);

/// material_ui's [PredictiveBackPageTransitionsBuilder] without its
/// shared-element shrink: the back drag moves the route's own value, and
/// [FadeForwardsPageTransitionsBuilder], the transition that builder plays
/// for every push and pop, draws each value, so the drag, its commit and its
/// cancel all wear the back button's pop at the value on screen.
class _PageBackScrubBuilder extends PageTransitionsBuilder {
  /// Constructs the builder.
  // ignore: unnecessary_type_name_in_constructor
  const _PageBackScrubBuilder();

  @override
  Duration get transitionDuration => const Duration(
    milliseconds: FadeForwardsPageTransitionsBuilder.kTransitionMilliseconds,
  );

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => CloudyPageBackScrub(
    route: route,
    animation: animation,
    secondaryAnimation: secondaryAnimation,
    builder: (context, animation, secondaryAnimation, child) =>
        const FadeForwardsPageTransitionsBuilder().buildTransitions(
          route,
          context,
          animation,
          secondaryAnimation,
          child,
        ),
    child: child,
  );
}

/// The start of the last back gesture a page's drag claimed. The binding
/// builds one event per gesture and hands that same object to every observer
/// (Flutter 3.47 `widgets/binding.dart`, `_handleStartBackGesture`), so
/// another claimer of a gesture learns whether a page's drag holds it too by
/// identity, at any point of the gesture and in any observer order.
PredictiveBackEvent? _claimedStart;

/// Whether a page's predictive back drag claimed the gesture that began with
/// [start], and so pops the page at its commit. Internal.
bool cloudyPageDragClaimed(PredictiveBackEvent start) =>
    identical(_claimedStart, start);

/// Claims the OS back gesture for [route] where material_ui's detector would,
/// moves and cancels the route through its own `handle*BackGesture`, commits
/// by popping it, and hands [builder] both animations as [_PopPose]s.
/// Internal.
class CloudyPageBackScrub extends StatefulWidget {
  /// Constructs the scrub for [route]'s transition.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyPageBackScrub({
    required this.route,
    required this.animation,
    required this.secondaryAnimation,
    required this.builder,
    required this.child,
    super.key,
    this.onFinger,
    this.onCommit,
  });

  /// The route the gesture moves.
  final ModalRoute<Object?> route;

  /// The route's animation.
  final Animation<double> animation;

  /// The animation of the route over it.
  final Animation<double> secondaryAnimation;

  /// Draws the transition.
  final Widget Function(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  )
  builder;

  /// Told where the finger is, before the route's own `handle*BackGesture`
  /// hears of it: which edge it came from and how high it stands.
  final ValueChanged<PredictiveBackEvent>? onFinger;

  /// Runs as the finger lets go for good, before the route pops.
  final VoidCallback? onCommit;

  /// The page.
  final Widget child;

  @override
  State<CloudyPageBackScrub> createState() => _PageBackScrubState();
}

class _PageBackScrubState extends State<CloudyPageBackScrub>
    with WidgetsBindingObserver {
  late _PopPose _animation = _PopPose(widget.animation);
  late _PopPose _secondary = _PopPose(widget.secondaryAnimation);

  /// The navigator this page's claimed gesture counts on, from the claim to
  /// its release: a route popped or removed mid-drag has none of its own.
  NavigatorState? _held;

  /// The navigator whose gesture the route's own cancel releases, at its
  /// value's first status change after the cancel; null once released.
  NavigatorState? _cancelling;

  /// Whether the route's cancel run is still followed, to drop the claim when
  /// it settles.
  bool _cancelRuns = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The dependency makes the route turning current call this again.
    if (ModalRoute.isCurrentOf(context) ?? false) scheduleMicrotask(_restore);
  }

  @override
  void didUpdateWidget(CloudyPageBackScrub oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation != widget.animation) {
      _animation = _PopPose(widget.animation);
      if (_cancelRuns) {
        oldWidget.animation.removeStatusListener(_onCancelRun);
        widget.animation.addStatusListener(_onCancelRun);
      }
    }
    if (oldWidget.secondaryAnimation != widget.secondaryAnimation) {
      _secondary = _PopPose(widget.secondaryAnimation);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.animation.removeStatusListener(_onCancelRun);
    _PopPose.release(widget.animation);
    // A route removed while its cancel ran changes no status again, so the
    // route never releases that gesture itself. Unmounting runs in the
    // frame's locked tree, where the navigator's gesture flag cannot notify,
    // so both releases wait for the frame to end.
    final unreleased = [
      if (_cancelling case final cancelling? when !widget.route.isActive)
        cancelling,
      ?_held,
    ];
    // Removing the observer drops it from the gesture's claimers, so the
    // gesture it held no longer counts as a page drag's.
    if (_held != null) _claimedStart = null;
    _cancelling = null;
    _held = null;
    if (unreleased.isNotEmpty) {
      scheduleMicrotask(() => unreleased.forEach(_stop));
    }
    super.dispose();
  }

  /// Whether the back button would pop this page: material_ui's own test
  /// (not the first page, no local history entry, no PopScope veto, not
  /// moving), and the default back dispatch reaching its navigator.
  ///
  /// The button's back goes to the root navigator's current page. A page in
  /// a nested navigator is reached only when every page around it is current
  /// and vetoes its own pop with [RoutePopDisposition.doNotPop], the shape
  /// a `NavigatorPopHandler` leaves while its navigator can pop; otherwise the
  /// outermost page takes the drag, as the button pops it, and the nested one
  /// declines, so one commit never pops both. On a home page holding a
  /// nested navigator that holds no veto, the drag closes the app as the
  /// button does; a `NavigatorPopHandler` around that navigator is the app's
  /// fix, for the button and the drag alike.
  ///
  /// Where drag and button still part, as on material_ui's own builder:
  /// - a holder vetoing its pop for its own reason (a `PopScope` guarding
  ///   unsaved input) reads as a pop handler, so the drag pops the nested
  ///   page the button leaves, and the holder's `onPopInvoked` never runs;
  /// - a holder that is not one of these pages (a `PageRouteBuilder`) is not
  ///   walked, so the drag pops the nested page and the button the holder;
  /// - unmeasured: an app whose Router hands the back to the innermost
  ///   navigator with no such veto gets the drag on the outer page while its
  ///   button pops the inner one.
  bool get _takesBack {
    final route = widget.route;
    if (!route.isCurrent || !route.popGestureEnabled) return false;
    for (
      var around = _around(context);
      around != null;
      around = _around(around.context)
    ) {
      final holder = around.widget.route;
      if (!holder.isCurrent ||
          holder.popDisposition != RoutePopDisposition.doNotPop) {
        return false;
      }
    }
    return true;
  }

  static _PageBackScrubState? _around(BuildContext context) =>
      context.findAncestorStateOfType<_PageBackScrubState>();

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) {
    // Under reduced motion no drag moves the page, as the sheet's back drag
    // declines; the commit then runs the back the binding runs.
    if (backEvent.isButtonEvent || !_takesBack || cloudyReduceMotion(context)) {
      return false;
    }
    final route = widget.route;
    _held = route.navigator;
    _claimedStart = backEvent;
    // Claimed before the value moves, so the first move reads as the pop.
    _PopPose.claim(widget.animation);
    widget.onFinger?.call(backEvent);
    route.handleStartBackGesture(progress: 1 - backEvent.progress);
    return true;
  }

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent backEvent) {
    if (_held == null) return;
    widget.onFinger?.call(backEvent);
    widget.route.handleUpdateBackGestureProgress(
      progress: 1 - backEvent.progress,
    );
  }

  @override
  void handleCancelBackGesture() {
    final navigator = _held;
    if (navigator == null) return;
    if (!widget.route.isCurrent) {
      _release();
      return;
    }
    // The route's own cancel runs its value forward from where the drag left
    // it, and releases the gesture itself: at once when the value does not
    // run, else at the run's first status change.
    _held = null;
    widget.route.handleCancelBackGesture();
    if (widget.animation.isAnimating) {
      _cancelling = navigator;
      _cancelRuns = true;
      widget.animation.addStatusListener(_onCancelRun);
    } else {
      _PopPose.release(widget.animation);
    }
  }

  void _onCancelRun(AnimationStatus status) {
    _cancelling = null;
    if (status.isAnimating) return;
    _cancelRuns = false;
    widget.animation.removeStatusListener(_onCancelRun);
    _PopPose.release(widget.animation);
  }

  // The route's own commit pops, then restarts the reverse from the upper
  // bound (a scrubbed page jumps back to the rest pose first, measured
  // 2026-11-11), and holds the gesture until that run settles. Here the pop's
  // reverse runs on from the dragged value and the gesture is released at
  // once: the claim, not the navigator's gesture flag, keeps the pop's pose.
  // A commit on a page the app covered mid-drag pops nothing, as the SDK's
  // does: the binding counts the gesture as claimed, so that back never
  // reaches the cover (a dialog opened mid-drag stays open). A page whose
  // State the cover unmounted (`maintainState: false`) left the binding's
  // claimers, so there the commit runs as the plain back and pops the cover.
  @override
  void handleCommitBackGesture() {
    final navigator = _held;
    if (navigator == null) return;
    if (widget.route.isCurrent) {
      widget.onCommit?.call();
      navigator.pop();
    }
    _release();
  }

  void _release() {
    _PopPose.release(widget.animation);
    final navigator = _held;
    _held = null;
    if (navigator != null) _stop(navigator);
  }

  static void _stop(NavigatorState navigator) {
    if (navigator.mounted) navigator.didStopUserGesture();
  }

  /// Brings back a current page a drag left between its values with nothing
  /// running it: the app covered it mid-drag (a page, a dialog, a modal, a
  /// sheet, a fullscreen dialog) and the gesture ended under the cover. Read
  /// off the route, not a flag, so a page whose State the cover unmounted
  /// (`maintainState: false`) comes back too.
  ///
  /// It replays the drag's cancel: the route's own cancel runs the value
  /// forward from the pose on screen on the route's clock, while the cover
  /// leaves, so nothing jumps (a jump to rest would show through a dialog's
  /// barrier).
  void _restore() {
    final route = widget.route;
    final animation = widget.animation;
    // The controller's own ticker, not the status: a drag's value keeps the
    // push's forward status with nothing running it.
    final clock = _PopPose._source(animation);
    if (!mounted ||
        _held != null ||
        _cancelRuns ||
        !route.isCurrent ||
        (clock is AnimationController && clock.isAnimating) ||
        animation.value == 1) {
      return;
    }
    final navigator = route.navigator;
    if (navigator == null) return;
    _held = navigator..didStartUserGesture();
    _PopPose.claim(animation);
    handleCancelBackGesture();
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _animation, _secondary, widget.child);
}

/// [parent], read as a pop while a page's claimed back drag drives it.
///
/// The drag and its cancel move the route's controller with its direction
/// left forward from the push, and [FadeForwardsPageTransitionsBuilder]
/// picks its pose by status: forward draws the push run backwards, a
/// different slide and fade from the back button's pop. So a forward status
/// of a claimed controller reads as reverse, the status the back button's pop
/// runs on, on the dragged page's own animation and on the secondary
/// animation of the page under it alike. Every other status and every other
/// controller, a route the app pushes mid-drag included, passes through.
class _PopPose extends Animation<double>
    with AnimationLazyListenerMixin, AnimationLocalStatusListenersMixin {
  /// Constructs the pose of [parent].
  // ignore: unnecessary_type_name_in_constructor
  _PopPose(this.parent);

  final Animation<double> parent;

  /// The controllers a claimed back drag drives.
  static final Set<Animation<double>> _claimed = {};

  static void claim(Animation<double> animation) =>
      _claimed.add(_source(animation));

  static void release(Animation<double> animation) =>
      _claimed.remove(_source(animation));

  /// The controller under [animation]: a route hands its page its animation,
  /// and the page under it the same controller as its secondary animation,
  /// through proxies and train hops.
  static Animation<double> _source(Animation<double> animation) {
    var at = animation;
    while (true) {
      switch (at) {
        case ProxyAnimation(:final parent?):
          at = parent;
        case TrainHoppingAnimation(:final currentTrain?):
          at = currentTrain;
        default:
          return at;
      }
    }
  }

  @override
  double get value => parent.value;

  @override
  AnimationStatus get status => _pose(parent.status);

  AnimationStatus _pose(AnimationStatus status) =>
      status == AnimationStatus.forward && _claimed.contains(_source(parent))
      ? AnimationStatus.reverse
      : status;

  void _onStatus(AnimationStatus status) =>
      notifyStatusListeners(_pose(status));

  @override
  void addListener(VoidCallback listener) {
    didRegisterListener();
    parent.addListener(listener);
  }

  @override
  void removeListener(VoidCallback listener) {
    parent.removeListener(listener);
    didUnregisterListener();
  }

  @override
  void didStartListening() => parent.addStatusListener(_onStatus);

  @override
  void didStopListening() => parent.removeStatusListener(_onStatus);
}

/// [ambient] with every colour [buildCloudyTheme] takes from the palette
/// re-derived from [p], so a subtree on another palette (a glass surface's
/// re-floor) keeps the rest of the app's theme: its platform, its own
/// extensions, its density.
ThemeData cloudyThemeWithPalette(ThemeData ambient, CloudyPalette p) =>
    ambient.copyWith(
      colorScheme: _scheme(p, ambient.brightness),
      // Keyed by type, the later CloudyTokens replaces the ambient one.
      extensions: ambient.extensions.values.followedBy([CloudyTokens(p)]),
      textTheme: ambient.textTheme.merge(_textTheme(p)),
      scaffoldBackgroundColor: p.bg,
      canvasColor: p.bg,
      dividerColor: p.line,
      iconTheme: ambient.iconTheme.copyWith(color: p.text3),
      textSelectionTheme: _selection(p),
      inputDecorationTheme: _inputDecoration(p),
      snackBarTheme: _snackBar(p),
      dialogTheme: _dialog(p),
      bottomSheetTheme: _bottomSheet(p),
      listTileTheme: _listTile(p),
    );

/// The subtree of a family that paints an opaque ground: its tints mix onto
/// that ground, not onto the glass tone around it (the web's
/// `--tint-ground: transparent` on every rule that paints an opaque
/// background). Off glass the tint ground is already transparent and nothing
/// changes; the Theme stays in the tree either way, so a Reduce Transparency
/// flip keeps the subtree's state. The ground also says what [kind] it is,
/// which decides whether its content is inside a card ([CloudyCardGround]).
class CloudyOpaqueGround extends StatelessWidget {
  /// Constructs a [CloudyOpaqueGround].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyOpaqueGround({
    required this.child,
    super.key,
    this.kind = CloudyGroundKind.inline,
  });

  /// The content painted on the opaque ground.
  final Widget child;

  /// What the ground is: an inline ground inside its container, a card's, a
  /// table row's cell, or a new surface.
  final CloudyGroundKind kind;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = CloudyTokens.of(context).palette;
    return Theme(
      data: p.tintGround.a == 0
          ? theme
          : cloudyThemeWithPalette(
              theme,
              p.copyWith(tintGround: const Color(0x00000000)),
            ),
      // A Theme re-provides its own icon theme; keep the ambient one.
      child: IconTheme(
        data: IconTheme.of(context),
        child: switch (kind) {
          // The first ground in a cell is the one that fills it; a ground
          // inside that one stays inside the card and fills nothing.
          CloudyGroundKind.inline when CloudyCardGround.fillsCell(context) =>
            CloudyCardGround._(inside: true, child: child),
          CloudyGroundKind.inline => child,
          CloudyGroundKind.card => CloudyCardGround._(
            inside: true,
            child: child,
          ),
          CloudyGroundKind.cell => CloudyCardGround._(
            inside: true,
            cell: true,
            child: child,
          ),
          CloudyGroundKind.surface => CloudyCardGround._(
            inside: false,
            child: child,
          ),
        },
      ),
    );
  }
}

/// What a [CloudyOpaqueGround] is, for the web's in-card rule: a descendant
/// of `:is(.card, .tier, .page-state-card, .accordion)`, however many inline
/// grounds lie between, until a new surface starts.
enum CloudyGroundKind {
  /// A ground inside its container (an input, a code block, a table and its
  /// cells, a callout, the sky): its content stays wherever the container is.
  inline,

  /// A card's ground: its content is inside the card.
  card,

  /// A full-width table row's cell (the web's `tr.table-empty td`, padding
  /// 0), inside the wrap's card line: its content is inside the card, and
  /// the first ground in it fills the cell edge to edge, so it wears no line
  /// and no corner of its own.
  cell,

  /// A new surface (a panel, a sheet, a page): its content is off any card
  /// it opened over or sits in.
  surface,
}

/// Whether the content sits inside a card: set by a card's or a table row
/// cell's [CloudyOpaqueGround], cleared by a new surface's, passed through by
/// every inline ground and by content that paints no ground of its own (a
/// bare page on a navigator inside the card, an overlay child with no
/// surface). A cell's marker also says its first ground fills it, which the
/// next ground down clears.
class CloudyCardGround extends InheritedWidget {
  /// Constructs the marker; only [CloudyOpaqueGround] places one.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyCardGround._({
    required this.inside,
    required super.child,
    this.cell = false,
  });

  /// Whether the subtree sits inside a card.
  final bool inside;

  /// Whether the subtree fills a [CloudyGroundKind.cell] edge to edge, up to
  /// the first ground in it.
  final bool cell;

  /// Whether [context] sits inside a card; false with no card above.
  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CloudyCardGround>()?.inside ??
      false;

  /// Whether a ground built at [context] fills a table row's cell edge to
  /// edge; false outside one, and inside any ground the cell holds.
  static bool fillsCell(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CloudyCardGround>()?.cell ??
      false;

  @override
  bool updateShouldNotify(CloudyCardGround oldWidget) =>
      inside != oldWidget.inside || cell != oldWidget.cell;
}

// The words picked in a field stand on the accent laid thinly over whatever
// the field lies on: measured over every ground of both themes, the words keep
// 4.9:1 or more and the ground 1.5:1 or more against it.
TextSelectionThemeData _selection(CloudyPalette p) => TextSelectionThemeData(
  cursorColor: p.accent,
  selectionColor: p.accent.withValues(alpha: 0.3),
  selectionHandleColor: p.accent,
);

// No line round it: its ground, a groove darker than the page and its blocks,
// holds it together, and turns to the danger tone when what is in it is wrong.
InputDecorationTheme _inputDecoration(CloudyPalette p) {
  const box = OutlineInputBorder(
    borderRadius: CloudyRadii.allNested,
    borderSide: BorderSide.none,
  );
  return InputDecorationTheme(
    filled: true,
    fillColor: WidgetStateColor.resolveWith(
      (states) => states.contains(WidgetState.error) ? p.dangerQuiet : p.well,
    ),
    hintStyle: CloudyType.reading.copyWith(color: p.textPlaceholder),
    contentPadding: const EdgeInsets.all(CloudySpace.inset),
    border: box,
    enabledBorder: box,
    focusedBorder: box,
    disabledBorder: box,
    errorBorder: box,
    focusedErrorBorder: box,
  );
}

SnackBarThemeData _snackBar(CloudyPalette p) => SnackBarThemeData(
  behavior: SnackBarBehavior.floating,
  backgroundColor: p.surface1,
  elevation: 0,
  contentTextStyle: CloudyType.reading.copyWith(color: p.text),
  shape: const RoundedRectangleBorder(borderRadius: CloudyRadii.allBlock),
);

DialogThemeData _dialog(CloudyPalette p) => DialogThemeData(
  backgroundColor: p.surface1,
  surfaceTintColor: Colors.transparent,
  elevation: 0,
  shape: const RoundedRectangleBorder(borderRadius: CloudyRadii.allBlock),
);

BottomSheetThemeData _bottomSheet(CloudyPalette p) => BottomSheetThemeData(
  backgroundColor: p.surface1,
  surfaceTintColor: Colors.transparent,
  elevation: 0,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(
      top: Radius.circular(CloudyRadii.block),
    ),
  ),
);

ListTileThemeData _listTile(CloudyPalette p) => ListTileThemeData(
  titleTextStyle: CloudyType.row.copyWith(color: p.text),
  subtitleTextStyle: CloudyType.note.copyWith(color: p.text3),
);

/// Re-derives the accent role at [hue] (an oklch hue in degrees) with the
/// web's own oklch chroma per tier, through the generator's clip conversion.
/// Lightness is the free variable: each tier starts at the web's sapphire
/// lightness and steps away from its surfaces (darker in light, lighter in
/// dark) in 0.005 steps, only as far as needed, until it clears its floor, so
/// every wallpaper hue keeps the sapphire ladder's contrast. The glass accent
/// text (4.5:1) and accent (3:1) start at the web's glass re-floor and clear
/// on the worst glass plates. The focus ring is the web's own pick of the
/// tiers, the accent dark and the accent text light. `onAccent` stays
/// the const neutral: it is the on-colour, not the wallpaper hue. Each opaque
/// tier joins the palette's declared channels at its own oklch, so a mix
/// reads it as the web's `color-mix()` would, never as painted. The quiet fill
/// is the web's own such mix, the new accent into the raised tone.
CloudyPalette _accentFromHue(
  CloudyPalette base,
  double hue,
  Brightness brightness,
) {
  final dark = brightness == Brightness.dark;
  final t = dark ? cloudyAccentDark : cloudyAccentLight;
  final declared = {...base.declared};
  Color tier(double l, double c) {
    final colour = cloudyOklchToColor(l, c, hue);
    declared[colour.toARGB32()] = CloudyChannels.oklch(l, c, hue);
    return colour;
  }

  bool fill(Color c) => _clears(c, base, false);
  bool text(Color c) => _clears(c, base, true);
  // The glass tiers clear on the worst plates a glass surface can show: the
  // bar and panel tints over pure white and pure black, as painted.
  final plates = [
    for (final tint in [base.glassTint, base.glassBarTint])
      for (final under in const [Color(0xFFFFFFFF), Color(0xFF000000)])
        Color(Color.alphaBlend(tint, under).toARGB32()),
  ];
  bool glassText(Color c) => plates.every((s) => _contrast(c, s) >= 4.5);
  bool glassGraphic(Color c) => plates.every((s) => _contrast(c, s) >= 3);
  final accentL = _tierL(t.accentL, t.accentC, hue, dark, fill);
  final hoverL = _tierL(t.hoverL, t.hoverC, hue, dark, fill);
  final pressL = _tierL(t.pressL, t.pressC, hue, dark, fill);
  final textL = _tierL(t.textL, t.textC, hue, dark, text);
  final glassTextL = _tierL(t.glassTextL, t.glassTextC, hue, dark, glassText);
  final glassAccentL = _tierL(
    t.glassAccentL,
    t.glassAccentC,
    hue,
    dark,
    glassGraphic,
  );
  final accent = tier(accentL, t.accentC);
  final accentHover = tier(hoverL, t.hoverC);
  final accentPress = tier(pressL, t.pressC);
  final accentText = tier(textL, t.textC);
  final hued = base.copyWith(
    accent: accent,
    accentHover: accentHover,
    accentPress: accentPress,
    accentText: accentText,
    focusRing: dark ? accent : accentText,
    glassAccent: tier(glassAccentL, t.glassAccentC),
    glassAccentText: tier(glassTextL, t.glassTextC),
    accentLine: accent.withValues(alpha: dark ? 0.38 : 0.34),
    accentGlow: BoxShadow(
      color: accent.withValues(alpha: dark ? 0.55 : 0.30),
      blurRadius: 10,
    ),
    declared: declared,
  );
  return hued.copyWith(accentQuiet: CloudyMix.glassQuiet(hued, base.surface1));
}

/// Steps [l] away from the theme's surfaces in 0.005 increments until the tier
/// [clears] its floor (see [_clears] for the page tiers). Sapphire's page
/// tiers already clear, so the sapphire lightness comes back unchanged.
double _tierL(
  double l,
  double c,
  double hue,
  bool dark,
  bool Function(Color) clears,
) {
  final step = dark ? 0.005 : -0.005;
  var cur = l;
  while (!clears(cloudyOklchToColor(cur, c, hue))) {
    cur += step;
    if (cur <= 0.0 || cur >= 1.0) break;
  }
  return cur;
}

/// Whether [color] clears its floor. A text tier clears 4.5:1 on the seven
/// surfaces it sits on (the pressed `surface3` is a fill state, not a text
/// ground); a fill tier clears when [CloudyPalette.onAccent] reads 4.5:1 on it.
bool _clears(Color color, CloudyPalette base, bool isText) {
  if (!isText) return _contrast(base.onAccent, color) >= 4.5;
  final surfaces = [
    base.bg,
    base.surface1,
    base.surface2,
    base.well,
    base.skyPeak,
    base.skyMid,
    base.bandAccent,
  ];
  return surfaces.every((s) => _contrast(color, s) >= 4.5);
}

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

ColorScheme _scheme(CloudyPalette p, Brightness brightness) => ColorScheme(
  brightness: brightness,
  primary: p.accent,
  onPrimary: p.onAccent,
  primaryContainer: p.accentQuiet,
  onPrimaryContainer: CloudyMix.accentLabel(p),
  // Orange is annotation-only (never a fill), so the web ships no on-colour
  // for it; onSecondary reuses the neutral onAccent, which nothing paints.
  secondary: p.accent2,
  onSecondary: p.onAccent,
  // A container's label sits on a tint of its own hue, so it takes the web
  // tag's mix toward the text.
  secondaryContainer: CloudyMix.tint(p.accent2, 0.14, p.tintGround, p),
  onSecondaryContainer: CloudyMix.tagText(p.accent2, p),
  tertiary: p.accent, // info folds into the accent
  onTertiary: p.onAccent,
  error: p.danger,
  onError: p.onDanger,
  errorContainer: CloudyMix.tint(p.danger, 0.14, p.tintGround, p),
  onErrorContainer: CloudyMix.tagText(p.danger, p),
  surface: p.bg,
  onSurface: p.text,
  onSurfaceVariant: p.text3,
  surfaceDim: p.well,
  surfaceBright: p.surface2,
  surfaceContainerLowest: p.well,
  surfaceContainerLow: p.bg,
  surfaceContainer: p.surface1,
  surfaceContainerHigh: p.surface2,
  surfaceContainerHighest: p.surface3,
  outline: p.line,
  outlineVariant: p.lineSoft,
  shadow: const Color(0xFF000000),
  // Transparent surfaceTint removes the M3 tonal-elevation overlay globally
  // (AppBar scroll tint, Card, Drawer, sheets). Elevation stays tone plus
  // the measured coats.
  surfaceTint: Colors.transparent,
);

// Material's time picker reads its dial digits and colon off displayLarge and
// its typed digits off displayMedium; these two keep the clock's sizes.
const TextStyle _clockDial = TextStyle(
  fontFamily: CloudyType.sansFamily,
  fontSize: 64,
  height: 1,
  fontWeight: CloudyType.w600,
  letterSpacing: -2.88,
);

const TextStyle _clockTyped = TextStyle(
  fontFamily: CloudyType.sansFamily,
  fontSize: 46,
  height: 1.1,
  fontWeight: CloudyType.w600,
  letterSpacing: -1.38,
);

TextTheme _textTheme(CloudyPalette p) {
  TextStyle t(TextStyle s, [Color? color]) =>
      s.copyWith(color: color ?? p.text);
  return TextTheme(
    displayLarge: t(_clockDial),
    displayMedium: t(_clockTyped),
    displaySmall: t(CloudyType.title),
    headlineLarge: t(CloudyType.title),
    headlineMedium: t(CloudyType.title),
    headlineSmall: t(CloudyType.title),
    titleLarge: t(CloudyType.title),
    titleMedium: t(CloudyType.chapter),
    titleSmall: t(CloudyType.name),
    bodyLarge: t(CloudyType.reading),
    bodyMedium: t(CloudyType.reading),
    bodySmall: t(CloudyType.note, p.text3),
    labelLarge: t(CloudyType.row),
    // Material paints it on navigation destinations in sentence case.
    labelMedium: t(CloudyType.note, p.text3),
    labelSmall: t(CloudyType.note, p.text3),
  );
}

/// The one way to the theme, and the one dynamic-colour switch. Builds the
/// app's [ThemeData] and installs what every app needs round it: the
/// [CloudyHitAreaRouter] that makes every control's touch ring real (48dp on
/// Android, and 44pt on iOS for the small controls), the [CloudyPointerTrail]
/// that draws the comet and halo behind a mouse, and a [CloudyMascot] whose
/// small head is on; an app's own further down wins.
///
/// An app hands the theme it builds to `MaterialApp.theme` and needs neither
/// `darkTheme` nor `themeMode`; the builder is the whole wiring:
///
/// ```dart
/// CloudyThemeBuilder(
///   builder: (context, theme) => MaterialApp(
///     theme: theme,
///     builder: (context, child) => CloudyToastStack(child: child!),
///     home: const HomePage(),
///   ),
/// )
/// ```
///
/// With [brightness] null, the theme follows the system's light or dark from
/// the first frame and turns with it while the app runs; a [MediaQuery] above
/// the builder that names another brightness is followed instead. Given a
/// brightness, the theme keeps it whatever the system says. An app's own
/// setting hands in [Brightness.dark], [Brightness.light] or null.
///
/// Only on Android, with [useDynamicColor] on and a wallpaper palette present,
/// does the wallpaper's hue take the accent role (each tier re-derived at that
/// hue with the sapphire ladder's lightness and chroma). Everywhere else —
/// switch off, a non-Android platform, or no palette — the accent stays
/// sapphire.
///
/// In a widget test, set the platform with `debugDefaultTargetPlatformOverride`
/// or a `TargetPlatformVariant`; the theme follows it.
class CloudyThemeBuilder extends StatefulWidget {
  /// Constructs a [CloudyThemeBuilder].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyThemeBuilder({
    required this.builder,
    super.key,
    this.useDynamicColor = false,
    this.brightness,
  });

  /// Whether the Android wallpaper hue takes the accent role.
  final bool useDynamicColor;

  /// The brightness of the built theme; null follows the system's light or
  /// dark, and turns with it while the app runs.
  final Brightness? brightness;

  /// Builds the child from the theme.
  final Widget Function(BuildContext context, ThemeData theme) builder;

  @override
  State<CloudyThemeBuilder> createState() => _CloudyThemeBuilderState();
}

class _CloudyThemeBuilderState extends State<CloudyThemeBuilder>
    with WidgetsBindingObserver {
  double? _hue;
  Brightness _platform = Brightness.dark;

  @override
  void initState() {
    super.initState();
    _platform = WidgetsBinding.instance.platformDispatcher.platformBrightness;
    WidgetsBinding.instance.addObserver(this);
    unawaited(_init());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() {
    final brightness =
        WidgetsBinding.instance.platformDispatcher.platformBrightness;
    if (brightness != _platform) setState(() => _platform = brightness);
  }

  Future<void> _init() async {
    if (!widget.useDynamicColor) return;
    if (defaultTargetPlatform != TargetPlatform.android) return;
    // The wallpaper hue is only reachable through dynamic_color's CorePalette
    // (deprecated type): DynamicColorBuilder yields only an already-derived
    // ColorScheme, and seeding from that derives the hue a second time. We read
    // the primary colour at tone 50 and take its oklch hue with the generator's
    // inverse.
    final palette = await DynamicColorPlugin.getCorePalette();
    if (!mounted) return;
    if (palette == null) return;
    final argb = palette.primary.get(50);
    setState(() => _hue = cloudyColorHue(Color(argb)));
  }

  @override
  Widget build(BuildContext context) {
    final brightness =
        widget.brightness ??
        MediaQuery.maybePlatformBrightnessOf(context) ??
        _platform;
    final theme = buildCloudyTheme(brightness: brightness, hue: _hue);
    return CloudyHitAreaRouter(
      // The trail sits above the app the builder returns, so it reads its
      // brightness from this theme rather than the app's own.
      child: Theme(
        data: theme,
        child: CloudyPointerTrail(
          child: CloudyMascot(child: widget.builder(context, theme)),
        ),
      ),
    );
  }
}
