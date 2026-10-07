// CloudySona: the `.sona` slot (components.css "---- Sona ----"). A 32px
// image slot on the well with the rose brand ring and a striped placeholder
// when empty. The brand art is cloudy's; the stripes reuse the img-placeholder
// pattern (1px text-4 at 18 percent, 9px period, -45deg).
import 'dart:math' as math;

import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/widgets.dart';

/// The striped placeholder ground behind [CloudySona]: the well, crossed by
/// 1px diagonal stripes of text-4 at 18 percent on a 9px period (the web's
/// `repeating-linear-gradient(-45deg, ... 0 1px, transparent 1px 9px)`).
/// Internal: the package exports [CloudySona], never this plumbing.
class SonaStripes extends CustomPainter {
  /// Constructs the stripes painter with the well [ground] and [stripe] colour.
  // ignore: unnecessary_type_name_in_constructor
  const SonaStripes(this.ground, this.stripe);

  /// The placeholder ground colour (well).
  final Color ground;

  /// The stripe colour (text-4 at 18 percent).
  final Color stripe;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = ground);
    final paint = Paint()
      ..color = stripe
      ..strokeWidth = 1;
    // The web's 9px is the period perpendicular to the 45-degree stripes, so
    // the horizontal step between them is 9 * sqrt2.
    const period = 9 * math.sqrt2;
    for (var x = -size.height; x < size.width; x += period) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height, 0),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant SonaStripes oldDelegate) =>
      oldDelegate.ground != ground || oldDelegate.stripe != stripe;
}

/// One widget for the `.sona` slot: the brand mark's ring with an image, or the
/// striped placeholder when empty. Decorative by itself; the wordmark beside it
/// keeps the accessible name.
class CloudySona extends StatelessWidget {
  /// Constructs a [CloudySona].
  // ignore: unnecessary_type_name_in_constructor
  const CloudySona({super.key, this.size = 32, this.image});

  /// The slot's side length; the web base is 32px.
  final double size;

  /// The brand art; a broken one reveals the striped placeholder.
  final ImageProvider? image;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return Container(
      key: const ValueKey('cloudySonaBody'),
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(CloudyRadii.r1),
        border: Border.all(color: p.brandRing, width: 2),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(CloudyRadii.r1),
        child: Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(
              painter: SonaStripes(p.well, p.text4.withValues(alpha: 0.18)),
            ),
            if (image != null)
              Image(
                image: image!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
          ],
        ),
      ),
    );
  }
}
