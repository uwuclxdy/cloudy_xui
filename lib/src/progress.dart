// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The line grows by a repaint: a new value lays nothing out.
import 'package:cloudy_xui/src/control_paint.dart';
import 'package:cloudy_xui/src/gauge.dart';
import 'package:cloudy_xui/src/native_control.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

/// How much of a job is done, as wide as the space given to it.
class CloudyProgress extends StatelessWidget {
  /// Constructs a [CloudyProgress] with a [value] in 0..1.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyProgress({required this.value, super.key, this.semanticLabel});

  /// The fraction complete, 0..1.
  final double value;

  /// The announced label.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final clamped = value.clamp(0.0, 1.0);
    return CloudyNativeSwitchover(
      builder: (context, {required native}) {
        if (!native) return _drawn(context, clamped);
        return CloudyNativeControl<Never>(
          kind: CloudyNativeProgress(value: clamped, label: semanticLabel),
          onChanged: null,
        );
      },
    );
  }

  Widget _drawn(BuildContext context, double clamped) => Semantics(
    label: semanticLabel,
    value: '${(clamped * 100).round()}%',
    child: CloudyFollow(
      to: clamped,
      builder: (context, done) => CustomPaint(
        key: const ValueKey('cloudyProgressTrack'),
        size: const Size(double.infinity, CloudyControls.level),
        painter: _ProgressPainter(
          done: done,
          mirrored: Directionality.of(context) == TextDirection.rtl,
          palette: CloudyTokens.of(context).palette,
          ground: CloudyGround.maybeOf(context),
        ),
      ),
    ),
  );
}

class _ProgressPainter extends CustomPainter {
  // Keep the spelling of the other painters.
  // ignore: unnecessary_type_name_in_constructor
  _ProgressPainter({
    required this.done,
    required this.palette,
    required this.mirrored,
    required CloudyGround? ground,
  }) : color = cloudyBarAccent(palette, ground),
       super(repaint: done);

  final Color color;

  final ValueListenable<double> done;
  final bool mirrored;
  final CloudyPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    if (mirrored) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    CloudyLinePainter.paintBar(
      canvas,
      size,
      palette: palette,
      color: color,
      level: done.value.clamp(0.0, 1.0),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ProgressPainter oldDelegate) =>
      oldDelegate.done != done ||
      oldDelegate.mirrored != mirrored ||
      oldDelegate.color != color ||
      oldDelegate.palette != palette;
}
