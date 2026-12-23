// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyPopover: the floating-panel surface (components.css `.popover`,
// overlays.md §Popover / menu). As the web's, it has no position and no open
// state, and it owns its motion: popover-in on every mount, popover-out when
// the CloudyPopoverController that shows it hides it (the web's shell, which
// marks `.closing` and pulls the node at the exit's end). The consumer places
// it, in an OverlayPortal as every floating panel mounts. On iOS 26+ it is
// one static glass pane at --r-2 on its own glass host, Apple's rim standing
// in for --glass-edge; everywhere else, and under Reduce Transparency, the
// opaque surface-1 on --r-2 with --elev-float and its --lit-2 edge. The
// content clips to --r-2 (the web's `overflow: hidden`): the native pane
// rounds its own material but never the Flutter content above it.
import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/panel_back.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/spring.dart';
import 'package:cloudy_xui/src/surface.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// The floating-panel surface: a tip, a detail panel, anything an app hangs
/// off a trigger; the menu and the command palette wear it too.
///
/// It enters on the web's popover-in whenever it mounts. It leaves on
/// popover-out only when its [OverlayPortal] runs on a
/// [CloudyPopoverController]: that controller's
/// [CloudyPopoverController.hide] plays the exit and hides the portal at its
/// end. A plain [OverlayPortalController.hide] unmounts the popover in the
/// frame it hides, so nothing plays an exit; in debug that reports a
/// [FlutterError] naming the fix.
///
/// On Android an open animated popover claims back like the drawn panels do
/// (the menu, the select's panel, the command palette): a system back, a
/// committed predictive back or an Escape's maybePop closes it with its exit
/// and keeps the page, and the next back pops the page. A route pushed over
/// the page takes the claim off until the page is on top again.
///
/// ```dart
/// final popover = CloudyPopoverController();
/// final group = Object();
///
/// OverlayPortal(
///   controller: popover,
///   overlayChildBuilder: (context) => Positioned(
///     left: 16,
///     top: 64,
///     width: 240,
///     child: TapRegion(
///       groupId: group,
///       onTapOutside: (_) => popover.hide(),
///       child: CloudyPopover(child: rows),
///     ),
///   ),
///   child: TapRegion(
///     groupId: group,
///     child: CloudyButton(label: 'Build', onPressed: popover.toggle),
///   ),
/// )
/// ```
///
/// The trigger and the popover share one [TapRegion] group, so a tap on the
/// trigger is inside the popover's region and the tap toggles once instead
/// of closing and reopening.
///
/// Mount it through an [OverlayPortal]: glass never nests, so a popover
/// painted inside another glass surface reports a [FlutterError] naming
/// that fix and paints its tonal surface instead.
class CloudyPopover extends StatefulWidget {
  /// Constructs a [CloudyPopover].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyPopover({
    required this.child,
    super.key,
    this.origin = AlignmentDirectional.topStart,
  }) : _animated = true;

  @internal
  /// The bare surface, with no clock of its own, for a family that runs
  /// [cloudyPanelMotion] around it (the menu, the command palette).
  /// Internal.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyPopover.still({required this.child, super.key})
    : origin = AlignmentDirectional.topStart,
      _animated = false;

  /// The panel's content, clipped to the panel's corners.
  final Widget child;

  /// The point the entrance and the exit scale about: the corner nearest the
  /// trigger, the web's per-side `transform-origin`. The default suits a
  /// panel hanging under its trigger's start edge; one hanging from the end
  /// edge takes [AlignmentDirectional.topEnd].
  final AlignmentGeometry origin;

  final bool _animated;

  @override
  State<CloudyPopover> createState() => _CloudyPopoverState();
}

/// The [OverlayPortalController] for a portal holding a [CloudyPopover]:
/// [hide] plays the popover's exit from the pose on screen and hides the
/// portal at the exit's end, so the overlay child stays mounted for those
/// 108ms. [isShowing] reads false from [hide] on, and [show] or [toggle]
/// during the exit carries the popover back in from where it stands.
///
/// A portal whose overlay child holds no [CloudyPopover] hides at once, as
/// a plain controller does.
class CloudyPopoverController extends OverlayPortalController {
  /// Constructs a [CloudyPopoverController].
  // ignore: unnecessary_type_name_in_constructor
  CloudyPopoverController({super.debugLabel});

  _CloudyPopoverState? _popover;
  bool _leaving = false;

  @override
  bool get isShowing => super.isShowing && !_leaving;

  @override
  void show() {
    _leaving = false;
    super.show();
    _popover?._reopen();
  }

  @override
  void hide() {
    final popover = _popover;
    if (popover == null || !super.isShowing) {
      _leaving = false;
      super.hide();
      return;
    }
    if (_leaving) return;
    _leaving = true;
    popover._leave();
  }

  // The exit ended, or its popover left mid-exit: the hide the app asked for
  // lands, on a portal still mounted.
  void _left() {
    _leaving = false;
    if (super.isShowing) super.hide();
  }
}

class _CloudyPopoverState extends State<CloudyPopover>
    with SingleTickerProviderStateMixin {
  bool _reported = false;

  // 0 to 1 over whichever phase plays; the still form builds none.
  AnimationController? _clock;
  bool _closing = false;
  CloudyMove _entrance = const CloudyMove(
    CloudyMotion.near,
    CloudyMotion.easeOut,
    CloudyMotion.easeOut,
  );

  // The controller of the portal the popover floats in, read at every build:
  // a CloudyPopoverController plays the exit through it. The cut report
  // reads the portal's current controller instead (`_reportCut`).
  OverlayPortalController? _portal;

  // The portal's element, cached by the same build walk and read once, at
  // the popover's removal: the portal's widget names the controller the app
  // has then.
  Element? _portalElement;

  // The claim an open animated popover holds on Android back, whose close is
  // the one the app gave the portal.
  late final CloudyPanelBack _back = CloudyPanelBack(_closeFromBack);

  // Whether a frame has shown the exit _leave() started, and the
  // interrupted phase's clock to resume it from: read by _reopen().
  bool _exitShown = false;
  (double, Duration)? _resume;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // An open animated popover claims back like the drawn panels: hold on
    // mount, and again whenever the route's top state shows, so a route
    // pushed over the page takes the claim off and the page back on top
    // re-holds it.
    if (widget._animated && !_closing) _back.hold(context);
    // The entrance reads the platform and reduced motion, which initState
    // cannot.
    if (!widget._animated || _clock != null) return;
    _clock = AnimationController(
      vsync: this,
      duration: CloudyMotion.near,
      animationBehavior: AnimationBehavior.preserve,
    )..addStatusListener(_onStatus);
    _enter();
  }

  @override
  void activate() {
    super.activate();
    if (_clock != null) _attach();
  }

  @override
  void deactivate() {
    _reportCut();
    _detach();
    super.deactivate();
  }

  @override
  void dispose() {
    if (widget._animated) _back.release();
    _clock?.dispose();
    super.dispose();
  }

  // The close Android back runs: the controller the portal runs on, whose
  // CloudyPopoverController.hide() plays the exit; a plain one cuts and
  // reports in debug.
  void _closeFromBack() {
    final portal = _portal;
    if (portal == null) return;
    portal.hide();
  }

  void _enter() {
    _entrance = cloudyMove(
      Theme.of(context).platform,
      CloudyMotion.near,
      CloudyMotion.easeOut,
      reduce: cloudyReduceMotion(context),
    );
    _clock!
      ..duration = _entrance.duration
      ..forward(from: 0);
  }

  void _leave() {
    setState(() => _closing = true);
    _back.release();
    // The pose on screen stands on this clock: a show() before any frame has
    // shown the exit (a trackpad tap-to-click landing down and up in one
    // frame) resumes the interrupted phase from here instead of replaying it.
    _resume = (_clock!.value, _clock!.duration!);
    _exitShown = false;
    _clock!
      ..duration = CloudyMotion.outNear
      ..forward(from: 0);
  }

  // A show mid-exit, or after the exit ended and before the portal's rebuild
  // drops the popover.
  void _reopen() {
    if (!_closing) return;
    setState(() => _closing = false);
    _back.hold(context);
    final resume = _resume;
    if (_exitShown || resume == null) {
      _enter();
      return;
    }
    // No frame has shown the exit: no pose was captured at a swap, so the
    // clock resumes the interrupted phase where it stood and the pose on
    // screen carries on.
    _clock!
      ..duration = resume.$2
      ..forward(from: resume.$1);
  }

  void _onStatus(AnimationStatus status) {
    final portal = _portal;
    if (_closing &&
        status == AnimationStatus.completed &&
        portal is CloudyPopoverController &&
        identical(portal._popover, this)) {
      portal._left();
    }
  }

  void _attach() {
    Element? element;
    context.visitAncestorElements((candidate) {
      if (candidate.widget is! OverlayPortal) return true;
      element = candidate;
      return false;
    });
    _portalElement = element;
    final portal = (element?.widget as OverlayPortal?)?.controller;
    if (identical(portal, _portal)) return;
    _detach();
    _portal = portal;
    if (portal is CloudyPopoverController) portal._popover = this;
  }

  void _detach() {
    final portal = _portal;
    _portal = null;
    if (portal is! CloudyPopoverController ||
        !identical(portal._popover, this)) {
      return;
    }
    portal._popover = null;
    if (!portal._leaving) return;
    // Gone mid-exit: a reparent reattaches by the frame's end and its exit
    // runs on; otherwise the app's hide lands then.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (portal._popover == null && portal._leaving) portal._left();
    });
  }

  // A route pop or a portal leaving the tree takes the popover with its
  // portal still showing; a plain controller reading hidden here hid it.
  void _reportCut() {
    final element = _portalElement;
    _portalElement = null;
    if (!kDebugMode || element == null) return;
    // The portal's current controller, not the one cached at build: a swap
    // between the build and this removal leaves the cache reading whatever
    // it was last told, while the portal's widget names the controller the
    // app has now, and isShowing reads the portal that controller is
    // attached to.
    final portal = (element.widget as OverlayPortal).controller;
    if (portal is CloudyPopoverController || portal.isShowing) return;
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: FlutterError(
          'CloudyPopover hidden in the frame its portal hid.\n'
          'OverlayPortalController.hide() unmounts the overlay child at '
          "once, so the popover's exit never plays: give its OverlayPortal "
          'a CloudyPopoverController, whose hide() plays the exit before '
          'it hides.',
        ),
        library: 'cloudy_xui',
        context: ErrorDescription('while removing a CloudyPopover'),
      ),
    );
  }

  void _reportNested() {
    if (_reported) return;
    _reported = true;
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: FlutterError(
          'CloudyPopover inside another glass surface.\n'
          'A floating panel never nests in glass: mount it through an '
          'OverlayPortal, so it floats in the Overlay beside the surface '
          'that opens it. Until then it paints its tonal surface.',
        ),
        library: 'cloudy_xui',
        context: ErrorDescription('while building a CloudyPopover'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final nested = cloudyGlassNested(context);
    if (nested) _reportNested();
    final surface = CloudyPanelSurface(
      tonal: nested,
      shape: const CloudyGlassShape.radius(CloudyRadii.r2),
      tonalRadius: CloudyRadii.allR2,
      child: widget.child,
    );
    final clock = _clock;
    if (clock == null) return surface;
    if (_closing) _exitShown = true;
    // _attach() writes the controller binding from build() on purpose: a
    // portal rebuild is the only hook that sees a swap of the controller,
    // and the binding is what the popover's exit and the claim's close run
    // through.
    _attach();
    return cloudyPanelMotion(
      clock: clock,
      closing: _closing,
      reduce: cloudyReduceMotion(context),
      entrance: _entrance,
      enter: CloudyPanelMove.popover,
      exit: CloudyPanelMove.popover,
      origin: widget.origin,
      child: _back.inside(surface),
    );
  }
}

/// One end of a floating panel's move: the offset and scale it arrives from
/// or leaves to (a web keyframe's `translateY(dy) scale(scale)`).
@immutable
class CloudyPanelMove {
  /// Constructs a move.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyPanelMove(this.dy, this.scale);

  /// `popover-in` / `popover-out`: from and to 4px up at 0.98.
  static const CloudyPanelMove popover = CloudyPanelMove(-4, 0.98);

  /// `lift-out`, the palette's exit: 4px up at 0.99.
  static const CloudyPanelMove lift = CloudyPanelMove(-4, 0.99);

  /// `tooltip-in-top`, a panel that opened upward arriving from below.
  static const CloudyPanelMove rise = CloudyPanelMove(4, 0.98);

  /// `tooltip-out-top`, that panel leaving downward.
  static const CloudyPanelMove sink = CloudyPanelMove(4, 0.99);

  /// The vertical offset, logical px.
  final double dy;

  /// The scale.
  final double scale;
}

/// A floating panel's entrance and exit, the measured shape that keeps
/// native glass with its content: one [Opacity] and one [Transform] around
/// the whole panel, glass host included, so the glass fades and moves in the
/// same frame as the Flutter content. The entrance arrives from [enter], its
/// move and fade on [entrance]'s curves; the exit runs to [exit] on the
/// standard curve; [reduce] keeps the fades, on the standard curve, and drops
/// the moves. A swap of the direction (a close mid-entrance or a reopen
/// mid-exit) carries on from the pose the panel left on screen at the swap,
/// whatever phase produced it, each phase over its own full duration. [clock]
/// runs 0 to 1 for whichever of the two is playing, at the panel's own
/// durations.
Widget cloudyPanelMotion({
  required Animation<double> clock,
  required bool closing,
  required bool reduce,
  required CloudyMove entrance,
  required CloudyPanelMove enter,
  required CloudyPanelMove exit,
  required AlignmentGeometry origin,
  required Widget child,
}) {
  return _CloudyPanelMotion(
    clock: clock,
    closing: closing,
    reduce: reduce,
    entrance: entrance,
    enter: enter,
    exit: exit,
    origin: origin,
    child: child,
  );
}

class _CloudyPanelMotion extends StatefulWidget {
  /// Constructs the panel motion.
  // ignore: unnecessary_type_name_in_constructor
  const _CloudyPanelMotion({
    required this.clock,
    required this.closing,
    required this.reduce,
    required this.entrance,
    required this.enter,
    required this.exit,
    required this.origin,
    required this.child,
  });

  final Animation<double> clock;
  final bool closing;
  final bool reduce;
  final CloudyMove entrance;
  final CloudyPanelMove enter;
  final CloudyPanelMove exit;
  final AlignmentGeometry origin;
  final Widget child;

  @override
  State<_CloudyPanelMotion> createState() => _CloudyPanelMotionState();
}

class _CloudyPanelMotionState extends State<_CloudyPanelMotion> {
  // The pose the current phase started from: captured on screen at a swap of
  // the direction, the entrance's own start pose before the first one.
  double _fromOpacity = 0;
  double _fromDy = 0;
  double _fromScale = 1;

  // Whether the current phase started from a pose captured at a swap (true
  // from the first swap on; a fresh open rebuilds this state).
  bool _swapped = false;

  // The pose the last frame left on screen, read back at a swap.
  double _opacity = 0;
  double _dy = 0;
  double _scale = 1;

  @override
  void initState() {
    super.initState();
    _fromDy = widget.enter.dy;
    _fromScale = widget.enter.scale;
    _dy = widget.reduce ? 0 : widget.enter.dy;
    _scale = widget.reduce ? 1 : widget.enter.scale;
  }

  @override
  void didUpdateWidget(_CloudyPanelMotion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.closing != widget.closing) {
      _fromOpacity = _opacity;
      _fromDy = _dy;
      _fromScale = _scale;
      _swapped = true;
    } else if (!_swapped &&
        !widget.closing &&
        (oldWidget.enter.dy != widget.enter.dy ||
            oldWidget.enter.scale != widget.enter.scale)) {
      // The panel's natural entrance start moved (the menu's flip): follow
      // it, before any swap has frozen the pose on screen.
      _fromDy = widget.enter.dy;
      _fromScale = widget.enter.scale;
    }
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    return AnimatedBuilder(
      animation: w.clock,
      child: w.child,
      builder: (context, child) {
        final double opacity;
        final double dy;
        final double scale;
        if (w.closing) {
          final e = CloudyMotion.standard.transform(w.clock.value);
          opacity = _fromOpacity * (1 - e);
          dy = _fromDy + (w.exit.dy - _fromDy) * e;
          scale = _fromScale + (w.exit.scale - _fromScale) * e;
        } else {
          final m = (w.reduce ? CloudyMotion.standard : w.entrance.move)
              .transform(w.clock.value);
          final f = (w.reduce ? CloudyMotion.standard : w.entrance.fade)
              .transform(w.clock.value);
          opacity = _fromOpacity + (1 - _fromOpacity) * f;
          dy = _fromDy * (1 - m);
          scale = _fromScale + (1 - _fromScale) * m;
        }
        // The pose this frame leaves on screen, for a swap to read (the
        // opacity as rendered, clamped; the move dropped under reduce).
        // Recorded in build, not didUpdateWidget: the caller resets the clock
        // before the rebuild, so the last build is the only record.
        _opacity = opacity.clamp(0, 1);
        _dy = w.reduce ? 0 : dy;
        _scale = w.reduce ? 1 : scale;
        // One tree either way, so a reduced-motion flip mid-open keeps the
        // glass host's state.
        return Opacity(
          key: const ValueKey('cloudyPanelOpacity'),
          opacity: _opacity,
          child: Transform.translate(
            key: const ValueKey('cloudyPanelTranslate'),
            offset: Offset(0, _dy),
            child: Transform.scale(
              key: const ValueKey('cloudyPanelScale'),
              scale: _scale,
              alignment: w.origin,
              child: child,
            ),
          ),
        );
      },
    );
  }
}
