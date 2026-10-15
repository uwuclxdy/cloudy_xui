// CloudyPopover: the floating-panel surface (components.css `.popover`,
// overlays.md §Popover / menu). Bare, as the web's is: no position, no open
// state, no motion; the consumer places it (in an OverlayPortal, as every
// floating panel mounts) and runs its own clock. On iOS 26+ it is one
// static glass pane at --r-2 on its own glass host, Apple's rim standing in
// for --glass-edge; everywhere else, and under Reduce Transparency, the
// opaque surface-1 on --r-2 with --elev-float and its --lit-2 edge. The
// content clips to --r-2 (the web's `overflow: hidden`): the native pane
// rounds its own material but never the Flutter content above it.
import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/spring.dart';
import 'package:cloudy_xui/src/surface.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The floating-panel surface the menu and the command palette wear.
///
/// ```dart
/// OverlayPortal(
///   controller: portal,
///   overlayChildBuilder: (context) => Positioned(
///     left: 16,
///     top: 64,
///     width: 240,
///     child: CloudyPopover(child: rows),
///   ),
///   child: trigger,
/// )
/// ```
///
/// Mount it through an [OverlayPortal]: glass never nests, so a popover
/// painted inside another glass surface reports a [FlutterError] naming
/// that fix and paints its tonal surface instead.
class CloudyPopover extends StatefulWidget {
  /// Constructs a [CloudyPopover].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyPopover({required this.child, super.key});

  /// The panel's content, clipped to the panel's corners.
  final Widget child;

  @override
  State<CloudyPopover> createState() => _CloudyPopoverState();
}

class _CloudyPopoverState extends State<CloudyPopover> {
  bool _reported = false;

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
    return CloudyPanelSurface(
      tonal: nested,
      shape: const CloudyGlassShape.radius(CloudyRadii.r2),
      tonalRadius: CloudyRadii.allR2,
      child: widget.child,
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

  /// `modal-in`, the modal arriving from the front: 12px down at 0.98.
  static const CloudyPanelMove modalIn = CloudyPanelMove(12, 0.98);

  /// `modal-out`, the modal leaving: 6px down at 0.99.
  static const CloudyPanelMove modalOut = CloudyPanelMove(6, 0.99);

  /// The vertical offset, logical px.
  final double dy;

  /// The scale.
  final double scale;
}

/// A floating panel's entrance and exit, the measured shape that keeps
/// native glass with its content: one [Opacity] and one [Transform] around
/// the whole panel, glass host included, so the glass fades and moves in the
/// same frame as the Flutter content (the X4c spike's variant (a)). The
/// entrance arrives from [enter], its move and fade on [entrance]'s curves;
/// the exit runs to [exit] on the standard curve; [reduce] keeps the fades,
/// on the standard curve, and drops the moves. A swap of the direction (a
/// close mid-entrance or a reopen mid-exit) carries on from the pose the
/// panel left on screen at the swap, whatever phase produced it, each phase
/// over its own full duration. [clock] runs 0 to 1 for whichever of the two
/// is playing, at the panel's own durations.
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
