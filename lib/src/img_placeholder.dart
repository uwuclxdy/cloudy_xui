// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyImagePlaceholder: the place of a picture or a drawing that is not there
// yet: stripes on the lowest tone and a word for what belongs there, never a
// picture standing in for it. The sona paints its empty slot with the same
// stripes.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/code_selection.dart' show cloudyCopiesDrawn;
import 'package:cloudy_xui/src/exact_signs.dart' show cloudyDrawnWords;
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:flutter/widgets.dart';

/// The place of a picture that is not there yet. It takes the width it is given
/// and derives its height from [aspectRatio], so it needs a bounded width.
///
/// ```dart
/// CloudyImagePlaceholder(label: 'shot.png 1200x900', aspectRatio: 4 / 3)
/// ```
class CloudyImagePlaceholder extends StatelessWidget {
  /// Constructs a [CloudyImagePlaceholder].
  const CloudyImagePlaceholder({
    required this.label,
    super.key,
    this.aspectRatio = 16 / 9,
  });

  /// What belongs here, as typed: a file name and its size, in sentence case.
  final String label;

  /// Width over height, 16 / 9 by default.
  final double aspectRatio;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final drawn = cloudyDrawnWords(label);
    return AspectRatio(
      aspectRatio: aspectRatio,
      child: ClipRRect(
        key: const ValueKey('cloudyImagePlaceholderBody'),
        borderRadius: CloudyGround.maybeOf(context) == null
            ? CloudyRadii.allBlock
            : CloudyRadii.allNested,
        child: CustomPaint(
          painter: CloudyStripes.placeholder(p),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(CloudySpace.nested),
              // A name too long for its place, or too large, shrinks into it.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: DecoratedBox(
                  key: const ValueKey('cloudyImagePlaceholderLabel'),
                  decoration: BoxDecoration(
                    color: p.well,
                    borderRadius: CloudyRadii.allNested,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: CloudySpace.inset,
                      vertical: 4,
                    ),
                    child: cloudyCopiesDrawn(
                      drawn,
                      Text(
                        drawn,
                        style: CloudyType.codeLines.copyWith(color: p.text3),
                      ),
                    ),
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
/// period. Internal: the image placeholder and the sona share it; the package
/// exports neither painter.
class CloudyStripes extends CustomPainter {
  /// Constructs the stripes painter with its [ground] and [stripe] colours.
  const CloudyStripes(this.ground, this.stripe);

  /// The placeholder's colours: the lowest tone, crossed by a faint ink.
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
    // 9px is the period across the 45-degree stripes, so the horizontal step
    // between them is 9 * sqrt2.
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
