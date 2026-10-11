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
