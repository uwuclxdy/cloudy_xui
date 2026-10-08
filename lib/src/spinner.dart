// CloudySpinner: the loading ring, one family for both web rings. `.spinner`
// (components.css "---- Spinner (loading outside buttons) ----") is the 14px
// mark on a solid accent ring, a graphic held to the 3:1 floor;
// `.btn-loading::after` (components.css "Loading spinner") is the busy
// button's 12px ring in the button's own label colour.
// Both are a 2px border with its top side transparent, turning once per the
// web's `spin 0.6s linear infinite`. Under reduced motion both rest at the
// unturned frame (the web's `animation: none`): a loading indicator is the one
// sanctioned loop, and its resting ring still reads as busy.
import 'dart:math' as math;

import 'package:cloudy_xui/src/theme.dart';
import 'package:flutter/widgets.dart';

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
class CloudySpinner extends StatefulWidget {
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
  final Color? color;

  /// What the spinner announces, politely, as the web's `role="status"`
  /// wrapper does. Null leaves it decorative (inside a button that already
  /// carries the label).
  final String? semanticLabel;

  @override
  State<CloudySpinner> createState() => _CloudySpinnerState();
}

/// The web's `spin 0.6s linear infinite`. The web writes this as a keyframe
/// literal, not a token, so it has no `CloudyMotion` entry.
const Duration _spinPeriod = Duration(milliseconds: 600);

class _CloudySpinnerState extends State<CloudySpinner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _spinPeriod);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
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
    final (side, rest) = switch (widget.variant) {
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
        painter: CloudyRingPainter(widget.color ?? rest),
      ),
    );
    final label = widget.semanticLabel;
    if (label == null) return ring;
    return Semantics(liveRegion: true, label: label, child: ring);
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
