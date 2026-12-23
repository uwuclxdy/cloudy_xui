// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyImagePlaceholder: the `.img-placeholder` (components.css "---- Image
// placeholder ----"), space a real asset has not filled. A striped well with a
// monospace label naming what belongs there, never an illustration standing
// in for the asset. No border and no shadow: a well neither floats nor takes
// the lit edge. The stripes are the system's one placeholder pattern; the sona
// paints its empty slot with the same painter.
import 'dart:math' as math;

import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/widgets.dart';

/// One widget for the image placeholder. It takes the width it is given and
/// derives its height from [aspectRatio], so it needs a bounded width.
///
/// ```dart
/// CloudyImagePlaceholder(label: 'shot.png 1200x900', aspectRatio: 4 / 3)
/// ```
class CloudyImagePlaceholder extends StatelessWidget {
  /// Constructs a [CloudyImagePlaceholder].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyImagePlaceholder({
    required this.label,
    super.key,
    this.aspectRatio = 16 / 9,
  });

  /// What belongs here, as typed: a file name and its size, in sentence case.
  final String label;

  /// Width over height; the web's `--img-ratio`, 16 / 9 by default.
  final double aspectRatio;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return AspectRatio(
      aspectRatio: aspectRatio,
      child: ClipRRect(
        key: const ValueKey('cloudyImagePlaceholderBody'),
        borderRadius: CloudyRadii.allR2,
        child: CustomPaint(
          painter: CloudyStripes.placeholder(p),
          child: Center(
            child: DecoratedBox(
              key: const ValueKey('cloudyImagePlaceholderLabel'),
              decoration: BoxDecoration(
                color: p.surface1,
                borderRadius: CloudyRadii.all,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: CloudySpace.s3,
                  vertical: CloudySpace.s2,
                ),
                // The web's `400 var(--t-1)/1 var(--font-mono)`.
                child: Text(
                  label,
                  style: CloudyType.code.copyWith(
                    fontSize: CloudyType.xs.fontSize,
                    color: p.text3,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The placeholder stripes: a ground crossed by 1px diagonal stripes on a 9px
/// period (the web's `repeating-linear-gradient(-45deg, ... 0 1px,
/// transparent 1px 9px)`). Internal: the image placeholder and the sona share
/// it; the package exports neither painter.
class CloudyStripes extends CustomPainter {
  /// Constructs the stripes painter with its [ground] and [stripe] colours.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyStripes(this.ground, this.stripe);

  /// The web's placeholder colours: the well, crossed by text-4 at 18 percent
  /// (`color-mix(in srgb, var(--text-4) 18%, transparent)`).
  // ignore: unnecessary_type_name_in_constructor
  CloudyStripes.placeholder(CloudyPalette p)
    : this(p.well, p.text4.withValues(alpha: 0.18));

  /// The ground colour.
  final Color ground;

  /// The stripe colour.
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
  bool shouldRepaint(covariant CloudyStripes oldDelegate) =>
      oldDelegate.ground != ground || oldDelegate.stripe != stripe;
}
