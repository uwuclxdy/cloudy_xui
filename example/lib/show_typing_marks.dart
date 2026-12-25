// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The drawings the typing box's pages need and the icon set lacks: the strength
// of a model and a stand-in for a photograph.
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

/// How strong a model is, one to three bars.
class StrengthMark extends StatelessWidget {
  /// Constructs the mark for [strength].
  const StrengthMark(this.strength, {super.key});

  /// One to three.
  final int strength;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return CustomPaint(
      size: const Size.square(18),
      painter: _StrengthPainter(strength, p.accent, p.surface3),
    );
  }
}

class _StrengthPainter extends CustomPainter {
  const _StrengthPainter(this.strength, this.on, this.off);

  final int strength;
  final Color on;
  final Color off;

  @override
  void paint(Canvas canvas, Size size) {
    const wide = 4.0;
    for (var i = 0; i < 3; i++) {
      final tall = 5.0 + 4 * i;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(1 + i * 6, size.height - 2 - tall, wide, tall),
          const Radius.circular(1.5),
        ),
        Paint()..color = i < strength ? on : off,
      );
    }
  }

  @override
  bool shouldRepaint(_StrengthPainter oldDelegate) =>
      oldDelegate.strength != strength ||
      oldDelegate.on != on ||
      oldDelegate.off != off;
}

/// A stand-in for a photograph, a little different for every [seed].
class Landscape extends StatelessWidget {
  /// Constructs the picture.
  const Landscape(this.seed, {super.key});

  /// What tells one from another.
  final int seed;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return CustomPaint(
      size: Size.infinite,
      painter: _LandscapePainter(seed, p.chartSeries, p.ink),
    );
  }
}

class _LandscapePainter extends CustomPainter {
  const _LandscapePainter(this.seed, this.tones, this.light);

  final int seed;
  final List<Color> tones;
  final Color light;

  @override
  void paint(Canvas canvas, Size size) {
    Color tone(int i) => tones[(seed + i) % tones.length];
    canvas
      ..drawRect(Offset.zero & size, Paint()..color = light)
      ..drawCircle(
        size.topLeft(Offset(size.width * 0.68, size.height * 0.32)),
        size.width * 0.13,
        Paint()..color = tone(0),
      );
    for (var hill = 1; hill < 3; hill++) {
      final path = Path()..moveTo(0, size.height);
      for (var x = 0.0; x <= size.width; x += size.width / 16) {
        final wave = math.sin(x / size.width * 4 + seed + hill * 2);
        path.lineTo(x, size.height * (0.5 + hill * 0.14 - wave * 0.1));
      }
      path
        ..lineTo(size.width, size.height)
        ..close();
      canvas.drawPath(path, Paint()..color = tone(hill));
    }
  }

  @override
  bool shouldRepaint(_LandscapePainter oldDelegate) =>
      oldDelegate.seed != seed ||
      oldDelegate.tones != tones ||
      oldDelegate.light != light;
}
