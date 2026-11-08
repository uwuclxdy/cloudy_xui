// CloudySpinner: the loading ring, one family for both web rings. `.spinner`
// (components.css "---- Spinner (loading outside buttons) ----") is the 14px
// mark on a solid accent ring, a graphic held to the 3:1 floor;
// `.btn-loading::after` (components.css "Loading spinner") is the busy
// button's 12px ring in the button's own label colour.
// Both are a 2px border with its top side transparent, turning once per the
// web's `spin 0.6s linear infinite`. Under reduced motion both rest at the
// unturned frame (the web's `animation: none`): a loading indicator is the one
// sanctioned loop, and its resting ring still reads as busy. On iOS 26+ the
// standalone spinner is Apple's medium UIActivityIndicatorView
// (native_control.dart), tinted the accent in dark and the deeper sapphire in
// light (a host's colour in both), turning as Apple's does under Reduce
// Motion too; the busy button's ring stays drawn.
import 'dart:math' as math;

import 'package:cloudy_xui/src/callout.dart' show CloudyAnnouncementOwner;
import 'package:cloudy_xui/src/native_control.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:material_ui/material_ui.dart';

/// Which web ring this is.
enum CloudySpinnerVariant {
  /// `.spinner`: the loading mark anywhere a button is not; 14px, the
  /// accent ring.
  standalone,

  /// `.btn-loading::after`: the busy button's 12px ring, accent-text unless
  /// the button hands it its own label colour.
  button,
}

/// One widget for the loading ring.
///
/// ```dart
/// CloudySpinner(semanticLabel: 'Loading results')
/// ```
class CloudySpinner extends StatelessWidget {
  /// Constructs a [CloudySpinner].
  // ignore: unnecessary_type_name_in_constructor
  const CloudySpinner({
    super.key,
    this.variant = CloudySpinnerVariant.standalone,
    this.color,
    this.semanticLabel,
  });

  /// Which web ring this is.
  final CloudySpinnerVariant variant;

  /// The ring colour where the host sets `currentColor` (a filled button's
  /// on-colour, a step mark's glyph colour). Null takes the variant's own.
  /// On iOS 26+ with Liquid Glass it tints Apple's spinner; null there takes
  /// the accent in dark and the light palette's `accentHover` in light.
  final Color? color;

  /// What the spinner announces, politely, as the web's `role="status"`
  /// wrapper does; on iOS 26+ with Liquid Glass Apple's spinner's own
  /// Flutter node announces it. Null leaves it decorative on every platform
  /// (inside a button that already carries the label). Inside a
  /// `CloudyDataTable` failure the label stays readable and announces
  /// nothing: the table's alert is the one announcement.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    // Under an owner's region (a data table's failure) the label stays
    // readable and posts nothing: the owner's region is the one announcement.
    final announces = !CloudyAnnouncementOwner.owns(context);
    final ring = _Ring(spinner: this, announces: announces);
    if (variant == CloudySpinnerVariant.button) return ring;
    final label = semanticLabel;
    return CloudyNativeSwitchover(
      // Apple's spinner's own Flutter node announces its label; none without
      // one.
      builder: (context, {required native}) {
        if (!native) return ring;
        final apple = CloudyNativeControl<Never>(
          kind: CloudyNativeSpinner(
            label: announces ? label : null,
            tint: color ?? _appleTint(context),
          ),
          onChanged: null,
        );
        if (announces || label == null) return apple;
        return Semantics(container: true, label: label, child: apple);
      },
    );
  }

  // Apple's spinner fades its spokes as it turns, so on the light page its
  // lead spoke dips under the 3:1 floor between frames at the accent: light
  // takes the palette's deeper sapphire, dark the accent (cloudy's ruling,
  // 2026-10-18).
  static Color _appleTint(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return Theme.of(context).brightness == Brightness.light
        ? p.accentHover
        : p.accent;
  }
}

/// The web's `spin 0.6s linear infinite`. The web writes this as a keyframe
/// literal, not a token, so it has no `CloudyMotion` entry.
const Duration _spinPeriod = Duration(milliseconds: 600);

/// The drawn ring, turning on its own clock.
class _Ring extends StatefulWidget {
  /// Constructs the ring [spinner] draws.
  // ignore: unnecessary_type_name_in_constructor
  const _Ring({required this.spinner, required this.announces});

  final CloudySpinner spinner;

  /// Whether a labelled ring is a live region of its own.
  final bool announces;

  @override
  State<_Ring> createState() => _RingState();
}

class _RingState extends State<_Ring> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    // Preserve, as every package clock is: `repeat` runs whole under the OS
    // disable-animations flag either way.
    _controller = AnimationController(
      vsync: this,
      duration: _spinPeriod,
      animationBehavior: AnimationBehavior.preserve,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (cloudyReduceMotion(context)) {
      // `animation: none` drops the transform: the ring rests unturned.
      _controller.reset();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final spinner = widget.spinner;
    final (side, rest) = switch (spinner.variant) {
      CloudySpinnerVariant.standalone => (14.0, p.accent),
      CloudySpinnerVariant.button => (12.0, p.accentText),
    };
    final ring = AnimatedBuilder(
      animation: _controller,
      builder: (context, child) => Transform.rotate(
        angle: _controller.value * 2 * math.pi,
        child: child,
      ),
      child: CustomPaint(
        size: Size.square(side),
        painter: CloudyRingPainter(spinner.color ?? rest),
      ),
    );
    final label = spinner.semanticLabel;
    if (label == null) return ring;
    return Semantics(liveRegion: widget.announces, label: label, child: ring);
  }
}

/// The web's ring: a 2px border with the top side transparent
/// (`border: 2px solid; border-top-color: transparent; border-radius: 50%`),
/// so the gap is the quarter centred on 12 o'clock. Internal: tests read it.
class CloudyRingPainter extends CustomPainter {
  /// Constructs the ring painter with its [color].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyRingPainter(this.color);

  /// The ring colour.
  final Color color;

  /// The web's 2px border.
  static const double stroke = 2;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = color;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    canvas.drawArc(rect, -math.pi / 4, 3 * math.pi / 2, false, paint);
  }

  @override
  bool shouldRepaint(covariant CloudyRingPainter oldDelegate) =>
      oldDelegate.color != color;
}
