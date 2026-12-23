// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The floating-panel costume and the scrim the overlay families share, and the
// lit-edge decoration the opaque raised surfaces share. Internal: the
// families export their own widgets built on these.
//
// The panel is the web's `.popover` / `.modal` surface: on iOS 26+ one
// static glass pane in the panel material, Apple's rim standing in for
// --glass-edge; everywhere else, and under Reduce Transparency, the opaque
// surface-1 with --elev-float and its --lit-2 edge. The scrim is the
// `.modal-backdrop`'s flat --backdrop, faded on its colour.
import 'dart:math' as math;

import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/spring.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/toast.dart'
    show CloudyToastHold, cloudyToastHold;
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart'
    show DiagnosticPropertiesBuilder, DiagnosticsProperty, protected;
import 'package:material_ui/material_ui.dart';

/// The decoration of a surface wearing a --lit-* edge, which on the web is an
/// inset box-shadow: it paints inside the padding box and takes no layout,
/// while a `Container` adds a decoration's padding to its own. [border] is
/// that lit edge, so it moves no content. [layoutBorder] is a real CSS
/// border (`.callout-bleed`'s line-soft bottom): it paints at the outer edge,
/// takes its width in layout, and the lit edge paints inside it.
class CloudyLitEdgeDecoration extends BoxDecoration {
  /// Constructs the decoration.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyLitEdgeDecoration({
    super.color,
    super.border,
    super.borderRadius,
    super.boxShadow,
    this.layoutBorder,
  }) : assert(
         layoutBorder == null ||
             borderRadius == null ||
             borderRadius == BorderRadius.zero,
         'CloudyLitEdgeDecoration: a layout border takes a square box',
       );

  /// The real border, outside the lit edge; null for none.
  final Border? layoutBorder;

  @override
  EdgeInsetsGeometry get padding => layoutBorder?.dimensions ?? EdgeInsets.zero;

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) => layoutBorder == null
      ? super.createBoxPainter(onChanged)
      : _LitEdgePainter(this, onChanged);

  @override
  bool operator ==(Object other) =>
      other is CloudyLitEdgeDecoration &&
      super == other &&
      other.layoutBorder == layoutBorder;

  @override
  int get hashCode => Object.hash(super.hashCode, layoutBorder);

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(
      DiagnosticsProperty<Border>(
        'layoutBorder',
        layoutBorder,
        defaultValue: null,
      ),
    );
  }
}

/// Paints the ground and the layout border at the outer edge, then the lit
/// edge on the padding box inside it.
class _LitEdgePainter extends BoxPainter {
  /// Constructs the painter.
  // ignore: unnecessary_type_name_in_constructor
  _LitEdgePainter(this._decoration, super.onChanged)
    : _ground = BoxDecoration(
        color: _decoration.color,
        border: _decoration.layoutBorder,
        boxShadow: _decoration.boxShadow,
      ).createBoxPainter(onChanged);

  final CloudyLitEdgeDecoration _decoration;
  final BoxPainter _ground;

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    _ground.paint(canvas, offset, configuration);
    final padding = _decoration.layoutBorder!.dimensions
        .resolve(configuration.textDirection)
        .deflateRect(offset & configuration.size!);
    _decoration.border?.paint(
      canvas,
      padding,
      textDirection: configuration.textDirection,
    );
  }

  @override
  void dispose() {
    _ground.dispose();
    super.dispose();
  }
}

/// The panel pane: the panel material in [shape] on glass, surface-1 on
/// [tonalRadius] with --elev-float and the --lit-2 edge off it, the content
/// clipped to whichever outline paints. Never interactive: no panel plays
/// Apple's press swell. [veil] lays surface-1 over the glass tint, 0 to 1
/// (the sheet going opaque toward its full stop).
class CloudyPanelPane extends StatelessWidget {
  /// Constructs a [CloudyPanelPane].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyPanelPane({
    required this.shape,
    required this.tonalRadius,
    required this.child,
    super.key,
    this.veil = 0,
  });

  /// The native corner shape on glass.
  final CloudyGlassShape shape;

  /// The web radius off glass.
  final BorderRadius tonalRadius;

  /// How much surface-1 lies opaque over the glass tint, 0 to 1.
  final double veil;

  /// The panel's content.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return CloudyGlassPane(
      material: CloudyGlassMaterial.panel,
      shape: shape,
      tonal: p.surface1,
      tonalRadius: tonalRadius,
      tonalBorder: p.litEdge2,
      clip: true,
      veil: veil,
      child: child,
    );
  }
}

/// A panel on its own glass host: the popover's and the modal's surface.
/// [tonal] holds it on its tonal surface (a panel that must not join glass
/// where it stands).
class CloudyPanelSurface extends StatelessWidget {
  /// Constructs a [CloudyPanelSurface].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyPanelSurface({
    required this.shape,
    required this.tonalRadius,
    required this.child,
    super.key,
    this.tonal = false,
  });

  /// The native corner shape on glass.
  final CloudyGlassShape shape;

  /// The web radius off glass.
  final BorderRadius tonalRadius;

  /// Holds the panel on its tonal surface.
  final bool tonal;

  /// The panel's content.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // The panel resets --tint-ground on its opaque surface, and as a new
    // surface it is off any card it opened over; on glass the pane mixes
    // every tint onto surface-1 instead.
    return CloudyOpaqueGround(
      kind: CloudyGroundKind.surface,
      child: CloudyGlassHost(
        tonal: tonal,
        child: CloudyPanelPane(
          shape: shape,
          tonalRadius: tonalRadius,
          child: child,
        ),
      ),
    );
  }
}

/// The share a scrim paints at [clock] for a phase whose starting share is
/// [from]: a fade out keeps that share less the clock's run, a fade in brings
/// it back to one. [CloudyScrim] paints it; a route reads it for the share a
/// remounted barrier has to resume.
double cloudyScrimShare(double from, double clock, {required bool closing}) {
  final t = CloudyMotion.standard.transform(clock);
  return closing ? from * (1 - t) : from + (1 - from) * t;
}

/// The `.modal-backdrop` scrim: the flat --backdrop, faded on its colour as
/// the web's `backdrop-in` / `backdrop-out` do, never on an opacity.
/// [clock] runs 0 to 1 for whichever fade plays, on the standard curve; a
/// [closing] scrim fades out. A swap of the direction carries on from the
/// fade the scrim left on screen at the swap, whatever phase produced it; a
/// scrim mounted [closing] fades out from the share its fade in, from none,
/// reached at [entered]. A scrim mounted opening starts at [openFrom], none
/// by default. [onTap] makes it a tap target.
class CloudyScrim extends StatefulWidget {
  /// Constructs a [CloudyScrim].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyScrim({
    required this.clock,
    required this.closing,
    required this.entered,
    super.key,
    this.openFrom = 0,
    this.closingFrom,
    this.onTap,
  });

  /// The fade's clock, 0 to 1.
  final Animation<double> clock;

  /// Whether the scrim is fading out.
  final bool closing;

  /// How far the fade in had run on its clock when the fade out began, read
  /// only by a scrim mounted [closing] (a route barrier remounted mid-exit);
  /// 0 for a scrim that always mounts opening.
  final double entered;

  /// The share the fade in starts from, none by default: a barrier mounted
  /// mid-spring-back starts at the share the cancel left on screen, its
  /// clock already part-way.
  final double openFrom;

  /// The share the fade out starts from when this scrim mounts [closing];
  /// null reads it from [entered], the plain fade in's clock.
  final double? closingFrom;

  /// Called on a tap; null leaves taps to whatever sits above.
  final VoidCallback? onTap;

  @override
  State<CloudyScrim> createState() => _CloudyScrimState();
}

class _CloudyScrimState extends State<CloudyScrim> {
  // The share of the colour the current phase started from: captured on
  // screen at a swap of the direction, none before the first fade in.
  double _fromShare = 0;

  // The share the last frame left on screen, read back at a swap.
  double _share = 0;

  @override
  void initState() {
    super.initState();
    if (widget.closing) {
      _fromShare =
          widget.closingFrom ??
          cloudyScrimShare(0, widget.entered, closing: false);
    } else {
      _fromShare = widget.openFrom;
    }
  }

  @override
  void didUpdateWidget(CloudyScrim oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.closing != widget.closing) _fromShare = _share;
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final scrim = AnimatedBuilder(
      animation: widget.clock,
      builder: (context, _) {
        _share = cloudyScrimShare(
          _fromShare,
          widget.clock.value,
          closing: widget.closing,
        );
        return ColoredBox(
          key: const ValueKey('cloudyScrim'),
          color: Color.lerp(
            p.backdrop.withValues(alpha: 0),
            p.backdrop,
            _share,
          )!,
        );
      },
    );
    if (widget.onTap == null) return scrim;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      child: scrim,
    );
  }
}

/// The share of a route [push] a --dur-near fade plays over, when the push
/// runs longer (a --dur-far token, or an Android spring's settle): the scrim's
/// `backdrop-in`, and reduced motion's `fade-in`.
double cloudyNearShare(Duration push) =>
    math.min(1, CloudyMotion.near.inMicroseconds / push.inMicroseconds);

/// The entrance clock a push runs at [value] over [span]: 0 at the push's
/// start, 1 where the entrance's share ends. One mapping for the route clock
/// and for a route reading the pose's share.
double cloudyEnterClock(double value, double span) =>
    (value / math.min(1, span)).clamp(0.0, 1.0);

/// Maps the raw route value to the entrance clock (see [cloudyEnterClock]).
class _EnterClock extends Animatable<double> {
  /// Constructs it.
  // ignore: unnecessary_type_name_in_constructor
  _EnterClock(this._span);

  final double _span;

  @override
  double transform(double t) => cloudyEnterClock(t, _span);
}

/// A route's [animation] (0 to 1 on push, 1 to 0 on pop) read as the clock
/// the overlay motion runs on: 0 to 1 over the first [span] of the push, then
/// 0 to 1 again across the pop, `closing` set. Rebuilds [builder] only when
/// the direction flips; the clock drives each frame. A clock mounted while
/// the route already reverses runs the exit from [exitFrom].
class CloudyRouteClock extends StatefulWidget {
  /// Constructs a [CloudyRouteClock].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyRouteClock({
    required this.animation,
    required this.span,
    required this.builder,
    super.key,
    this.exitFrom = 1,
  });

  /// The route's animation.
  final Animation<double> animation;

  /// The share of the push the entrance plays over, from its start.
  final double span;

  /// The raw route value where the pop interrupted the entrance, read only
  /// by a clock mounted mid-exit; 1, an exit from rest, by default.
  final double exitFrom;

  /// Builds the motion from the clock and its direction; `entered` is how
  /// far the entrance's clock had run where the exit began, 1 while the
  /// route is not reversing.
  final Widget Function(
    BuildContext context,
    Animation<double> clock, {
    required bool closing,
    required double entered,
  })
  builder;

  @override
  State<CloudyRouteClock> createState() => _CloudyRouteClockState();
}

class _CloudyRouteClockState extends State<CloudyRouteClock> {
  late double _span;
  late Animation<double> _enter;
  late Animation<double> _exit;
  late bool _closing;

  // The raw route value where the pop interrupted the entrance, which drives
  // the exit clock.
  late double _exitRawFrom = widget.exitFrom;

  @override
  void initState() {
    super.initState();
    _bind();
  }

  @override
  void didUpdateWidget(CloudyRouteClock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation != widget.animation ||
        oldWidget.span != widget.span) {
      oldWidget.animation.removeStatusListener(_onStatus);
      _bind();
    }
  }

  @override
  void dispose() {
    widget.animation.removeStatusListener(_onStatus);
    super.dispose();
  }

  void _bind() {
    final animation = widget.animation..addStatusListener(_onStatus);
    _span = widget.span;
    _enter = animation.drive(_EnterClock(_span));
    _closing = animation.status == AnimationStatus.reverse;
    // A rebind mid-exit (a span change) keeps the exit anchored where the pop
    // left it, a mount mid-exit where [CloudyRouteClock.exitFrom] says; only
    // a fresh entrance resets it.
    if (!_closing) _exitRawFrom = 1;
    _exit = _exitClock();
  }

  // The exit clock: 0 where the pop interrupted the entrance, 1 where it
  // ends, over the full reverse duration, read off the raw route value (the
  // enter clock's span would hold it at 1 until the value drops below span).
  Animation<double> _exitClock() {
    final from = _exitRawFrom;
    if (from <= 0) return const AlwaysStoppedAnimation<double>(1);
    return widget.animation.drive(_ExitShareAnimatable(from));
  }

  void _onStatus(AnimationStatus status) {
    final closing = status == AnimationStatus.reverse;
    if (closing == _closing) return;
    if (closing) {
      _exitRawFrom = widget.animation.value;
      _exit = _exitClock();
    }
    setState(() => _closing = closing);
  }

  @override
  Widget build(BuildContext context) => widget.builder(
    context,
    _closing ? _exit : _enter,
    closing: _closing,
    entered: cloudyEnterClock(_exitRawFrom, _span),
  );
}

/// A route's entrance over [token], read off the navigator it is pushed on:
/// the move decelerates (on Android on the token's spring), the fade keeps
/// the web's curve; reduced motion keeps the web's clock.
CloudyMove cloudyRouteEntrance(
  NavigatorState navigator, {
  Duration token = CloudyMotion.far,
}) {
  final context = navigator.context;
  final reduce = cloudyMaybeReduceMotion(context);
  return cloudyMove(
    Theme.of(context).platform,
    token,
    CloudyMotion.easeOut,
    reduce: reduce,
  );
}

/// A route's barrier: the [CloudyScrim] fading in over --dur-near of the
/// push and out across the pop, under the route's own
/// [ModalBarrier], which owns the dismiss tap and its semantics. A barrier
/// remounted mid-exit (an opaque route pushed over the leaving route and
/// removed) carries on with the exit the pop started. [animation] is the
/// clock the route's panel reads, the route's own by default; [openFrom]
/// and [closingFrom] carry a remounted scrim's start share ([CloudyScrim]).
Widget cloudyRouteBarrier(
  CloudyOverlayRouteMixin<Object?> route, {
  Animation<double>? animation,
  double openFrom = 0,
  double? closingFrom,
}) => Stack(
  fit: StackFit.expand,
  children: [
    CloudyRouteClock(
      animation: animation ?? route.animation!,
      span: cloudyNearShare(route.transitionDuration),
      exitFrom: route.exitAnchor ?? route._exitFrom,
      builder: (context, clock, {required closing, required entered}) =>
          CloudyScrim(
            clock: clock,
            closing: closing,
            entered: entered,
            openFrom: openFrom,
            closingFrom: closingFrom,
          ),
    ),
    ModalBarrier(
      dismissible: route.barrierDismissible,
      semanticsLabel: route.barrierLabel,
      barrierSemanticsDismissible: route.semanticsDismissible,
    ),
  ],
);

/// A route's [page], reporting to the route's hold on the toasts whether the
/// route sits on screen.
Widget cloudyRoutePage(CloudyOverlayRouteMixin<Object?> route, Widget page) =>
    _RouteOnScreen(route: route, child: page);

/// Reports to [route]'s hold whether the route sits on screen, read off the
/// visibility scopes above it: an offstage tab (an `IndexedStack` child, a
/// `Visibility`) hides the surface with no route event, and its hold counts
/// nothing while hidden. It lives in the route's page, which the overlay
/// keeps mounted under an opaque page pushed over it (`maintainState`), so a
/// cover on the route's own navigator neither removes it nor reads as off
/// screen: the overlay mutes the covered page's tickers but adds no
/// visibility scope, and a covered surface still holds the toasts. Every
/// read goes to the hold, which keeps the last, so a page built again
/// reports against the hold's own state. A subtree hidden by a raw
/// `TickerMode` with no visibility scope is the shape this misses.
class _RouteOnScreen extends StatefulWidget {
  /// Constructs the reporter around [route]'s page.
  // ignore: unnecessary_type_name_in_constructor
  const _RouteOnScreen({required this.route, required this.child});

  final CloudyOverlayRouteMixin<Object?> route;

  /// The page.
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

/// The exit's share of a route animation: 0 where the pop interrupted the
/// entrance (the raw route value [from]), 1 where the pop ends ([value] 0).
double cloudyExitShare(double from, double value) {
  if (from <= 0) return 1;
  return ((from - value) / from).clamp(0.0, 1.0);
}

/// Maps the raw route value to the exit's share (see [cloudyExitShare]).
class _ExitShareAnimatable extends Animatable<double> {
  /// Constructs it.
  // ignore: unnecessary_type_name_in_constructor
  _ExitShareAnimatable(this._from);

  final double _from;

  @override
  double transform(double t) => cloudyExitShare(_from, t);
}

/// The back disposition and exit timing the sheet and modal routes share:
/// back closes them only when the barrier dismisses (a local history entry
/// still comes first), and a pop runs the exit over the full reverse duration
/// whatever the entrance's remaining fraction, under the OS
/// disable-animations flag too. While the route is on its navigator it holds
/// the toasts ([cloudyToastHold]), until its exit has played — its page
/// ([cloudyRoutePage]) reports whether the route sits in an offstage
/// subtree, which the hold counts nothing by.
mixin CloudyOverlayRouteMixin<T> on ModalRoute<T> {
  CloudyToastHold? _toasts;
  bool _popped = false;

  @override
  void install() {
    super.install();
    _toasts = cloudyToastHold(
      navigator!.context,
      // The barrier's scrim: in over --dur-near of the push, out across the
      // pop from the pose it starts at.
      open: () => transitionDuration * cloudyNearShare(transitionDuration),
      close: () => reverseTransitionDuration * _exitRemaining,
      leaving: () => _popped,
    );
    animation!.addStatusListener(_onToastStatus);
  }

  // The scrim's fade is over once the pop's exit has played: the toasts'
  // lives run again from that frame.
  void _onToastStatus(AnimationStatus status) {
    if (_popped && status.isDismissed) _toasts?.release();
  }

  @override
  void dispose() {
    animation?.removeStatusListener(_onToastStatus);
    _toasts?.release();
    super.dispose();
  }

  @override
  RoutePopDisposition get popDisposition =>
      !barrierDismissible && !willHandlePopInternally
      ? RoutePopDisposition.doNotPop
      : super.popDisposition;

  // The web keeps the modal's fades and the scrim under reduced motion, and
  // the sheet's reduced form is that fade, so the OS disable-animations flag
  // must not cut the route clock to the 5% a normal controller runs under it.
  // The rest is `TransitionRoute.createAnimationController`'s own controller,
  // rebuilt because a controller's behaviour is final.
  @override
  AnimationController createAnimationController() {
    assert(
      !debugTransitionCompleted(),
      'Cannot reuse a $runtimeType after disposing it.',
    );
    return AnimationController(
      duration: transitionDuration,
      reverseDuration: reverseTransitionDuration,
      debugLabel: debugLabel,
      vsync: navigator!,
      animationBehavior: AnimationBehavior.preserve,
    );
  }

  // The route value where the pop interrupted the entrance, read by a
  // barrier remounted mid-exit.
  double _exitFrom = 1;

  /// The route value the exit runs from, set while a back drag scrubs the
  /// route's own exit (null otherwise): the drag moves the value off the
  /// pose it took, and a pop it commits finishes that exit from where the
  /// drag left it, at the exit's own rate.
  @protected
  double? exitAnchor;

  // The exit's remaining share where a pop leaves it: 1 for a pop that runs
  // the whole exit, less after a back drag committed part of it, which the
  // toast fade back matches.
  double _exitRemaining = 1;

  @override
  bool didPop(T? result) {
    final anchor = exitAnchor;
    // What the exit runs from: the drag's own pose, or the value on screen.
    final value = anchor ?? controller!.value;
    // What the drag left of that pose, and so of the scrim's fade out.
    final left = controller!.value;
    exitAnchor = null;
    // A drag commit leaves the exit as short as the drag left it: the toast
    // fade back runs over what remains of the scrim's fade out.
    _exitRemaining = anchor == null || anchor <= 0
        ? 1
        : (left / anchor).clamp(0.0, 1.0);
    if (value > 0) {
      // reverse() shrinks its duration by the fraction of the range the
      // entrance still had left; undo that so the exit runs the full reverse
      // duration.
      controller!.reverseDuration = reverseTransitionDuration * (1.0 / value);
    }
    final popped = super.didPop(result);
    if (popped) {
      _exitFrom = value;
      _popped = true;
      _toasts?.changed();
    }
    return popped;
  }
}
