// CloudyPopover: the floating-panel surface (components.css `.popover`,
// overlays.md §Popover / menu). Bare, as the web's is: no position, no open
// state, no motion; the consumer places it (in an OverlayPortal, as every
// floating panel mounts) and runs its own clock. On iOS / macOS 26+ it is one
// static glass pane at --r-2 on its own glass host, Apple's rim standing in
// for --glass-edge; everywhere else, and under Reduce Transparency, the
// opaque surface-1 on --r-2 with --elev-float and its --lit-2 edge. The
// content clips to --r-2 (the web's `overflow: hidden`): the native pane
// rounds its own material but never the Flutter content above it.
import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/theme.dart';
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
    final p = CloudyTokens.of(context).palette;
    // `.popover` resets --tint-ground on its opaque surface; on glass the
    // pane mixes every tint onto surface-1 instead.
    return CloudyOpaqueGround(
      child: CloudyGlassHost(
        tonal: nested,
        child: CloudyGlassPane(
          material: CloudyGlassMaterial.panel,
          shape: const CloudyGlassShape.radius(CloudyRadii.r2),
          tonal: p.surface1,
          tonalRadius: CloudyRadii.allR2,
          tonalBorder: p.litEdge2,
          child: ClipRRect(
            borderRadius: CloudyRadii.allR2,
            child: widget.child,
          ),
        ),
      ),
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
/// same frame as the Flutter content (the X4c spike's variant (a)). The
/// entrance decelerates from [enter] over `--dur-near`; the exit runs to
/// [exit] at 0.6x on the standard curve; [reduce] keeps the fades and drops
/// the moves. [clock] runs 0 to 1 for whichever of the two is playing.
Widget cloudyPanelMotion({
  required Animation<double> clock,
  required bool closing,
  required bool reduce,
  required CloudyPanelMove enter,
  required CloudyPanelMove exit,
  required AlignmentGeometry origin,
  required Widget child,
}) {
  return AnimatedBuilder(
    animation: clock,
    child: child,
    builder: (context, child) {
      final double opacity;
      final double dy;
      final double scale;
      if (closing) {
        final e = CloudyMotion.standard.transform(clock.value);
        opacity = 1 - e;
        dy = exit.dy * e;
        scale = 1 + (exit.scale - 1) * e;
      } else {
        final e = (reduce ? CloudyMotion.standard : CloudyMotion.easeOut)
            .transform(clock.value);
        opacity = e;
        dy = enter.dy * (1 - e);
        scale = enter.scale + (1 - enter.scale) * e;
      }
      // One tree either way, so a reduced-motion flip mid-open keeps the
      // glass host's state.
      return Opacity(
        key: const ValueKey('cloudyPanelOpacity'),
        opacity: opacity.clamp(0, 1),
        child: Transform.translate(
          key: const ValueKey('cloudyPanelTranslate'),
          offset: Offset(0, reduce ? 0 : dy),
          child: Transform.scale(
            key: const ValueKey('cloudyPanelScale'),
            scale: reduce ? 1 : scale,
            alignment: origin,
            child: child,
          ),
        ),
      );
    },
  );
}
