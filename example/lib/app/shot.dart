// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// Stands in for the pictures on the phone: a few plain shapes in the app's own
// colours. An app has an Image in its place.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/widgets.dart';

/// The picture [index] of the phone, cut to a square.
class Shot extends StatelessWidget {
  /// Constructs the picture.
  const Shot(this.index, {super.key});

  /// Which one.
  final int index;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _ShotPainter(index % _shots.length),
    child: const SizedBox.expand(),
  );
}

class _ShotPainter extends CustomPainter {
  const _ShotPainter(this.index);

  final int index;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100, size.height / 100);
    _shots[index](canvas);
  }

  @override
  bool shouldRepaint(_ShotPainter oldDelegate) => oldDelegate.index != index;
}

const CloudyPalette _day = cloudyLatte;
const CloudyPalette _night = cloudyMocha;

void _all(Canvas canvas, Color colour) => canvas.drawRect(
  const Rect.fromLTWH(0, 0, 100, 100),
  Paint()..color = colour,
);

void _bar(Canvas canvas, Rect box, Color colour, [double round = 2]) =>
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, Radius.circular(round)),
      Paint()..color = colour,
    );

final List<void Function(Canvas canvas)> _shots = [
  // A page to log in.
  (canvas) {
    _all(canvas, _day.surface3);
    _bar(canvas, const Rect.fromLTWH(20, 14, 60, 72), _day.surface1, 7);
    _bar(canvas, const Rect.fromLTWH(29, 24, 28, 6), _day.text);
    _bar(canvas, const Rect.fromLTWH(29, 38, 42, 9), _day.surface2, 3);
    _bar(canvas, const Rect.fromLTWH(29, 51, 42, 9), _day.surface2, 3);
    _bar(canvas, const Rect.fromLTWH(29, 68, 42, 10), _day.accent, 4);
  },
  // Columns.
  (canvas) {
    _all(canvas, _day.surface1);
    for (final (i, high) in const [
      30.0,
      46.0,
      38.0,
      62.0,
      54.0,
      74.0,
    ].indexed) {
      _bar(
        canvas,
        Rect.fromLTWH(12 + i * 13.0, 88 - high, 9, high),
        i == 5 ? _day.warning : _day.accent.withValues(alpha: 0.55),
      );
    }
  },
  // Lines of a terminal.
  (canvas) {
    _all(canvas, _night.well);
    for (final (i, wide) in const [
      44.0,
      62.0,
      30.0,
      70.0,
      52.0,
      24.0,
    ].indexed) {
      _bar(
        canvas,
        Rect.fromLTWH(12, 16 + i * 12.0, wide, 4),
        i == 3
            ? _night.danger
            : i.isEven
            ? _night.success
            : _night.text4,
      );
    }
  },
];
