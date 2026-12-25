// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// How strong one of a few things is, as bars that rise: a model, a signal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/oklab.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/widgets.dart';

/// Rising bars, as many of them lit as the thing is strong.
///
/// ```dart
/// CloudyComposerTool(
///   label: model.name,
///   mark: CloudyStrength(model.strength),
///   atRest: true,
///   onPressed: pickModel,
/// )
/// ```
///
/// Given another [level] the bars light up or go out one after the other. Pair
/// it with the thing's name, never let it stand for that.
class CloudyStrength extends StatelessWidget {
  /// The bars of [level] out of [of].
  const CloudyStrength(this.level, {super.key, this.of = 3})
    : assert(of >= 2 && of <= 4, 'CloudyStrength draws two to four bars.');

  /// How many bars are lit.
  final int level;

  /// How many there are.
  final int of;

  static const double _place = 18;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return CloudyGlideBuilder(
      to: level.toDouble(),
      moves: false,
      builder: (context, shown, _) => CustomPaint(
        size: const Size.square(_place),
        painter: _BarsPainter(shown, of, p),
      ),
    );
  }
}

class _BarsPainter extends CustomPainter {
  _BarsPainter(this.level, this.of, this.palette);

  final double level;
  final int of;
  final CloudyPalette palette;

  static const double _low = 5;
  static const double _high = 13;
  static const double _apart = 2;

  @override
  void paint(Canvas canvas, Size size) {
    final wide = (size.width - 1 - _apart * (of - 1)) / of;
    final foot = (size.height + _high) / 2;
    final off = palette.text4.withValues(alpha: 0.28);
    for (var i = 0; i < of; i++) {
      final high = _low + (_high - _low) * i / (of - 1);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0.5 + i * (wide + _apart), foot - high, wide, high),
          const Radius.circular(2),
        ),
        Paint()
          ..color = cloudyOklabLerp(
            off,
            palette.accent,
            (level - i).clamp(0.0, 1.0),
            palette.declared,
          ),
      );
    }
  }

  @override
  bool shouldRepaint(_BarsPainter oldDelegate) =>
      oldDelegate.level != level ||
      oldDelegate.of != of ||
      oldDelegate.palette != palette;
}
