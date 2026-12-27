// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The line grows by a repaint: a new value lays nothing out.
import 'dart:math' as math;

import 'package:cloudy_xui/src/control_paint.dart';
import 'package:cloudy_xui/src/endless.dart' show CloudyTurn;
import 'package:cloudy_xui/src/gauge.dart';
import 'package:cloudy_xui/src/native_control.dart';
import 'package:cloudy_xui/src/spinner.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

/// How much of a job is done, as wide as the space given to it.
class CloudyProgress extends StatelessWidget {
  /// Constructs a [CloudyProgress] with a [value] in 0..1.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyProgress({required this.value, super.key, this.semanticLabel})
    : _unknown = false;

  /// Work whose extent is not known yet. No percentage is announced.
  /// On iOS 26+ this is Apple's activity indicator instead of a progress bar.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyProgress.indeterminate({super.key, this.semanticLabel})
    : _unknown = true,
      value = 0;

  /// The fraction complete, 0..1. Unused for [CloudyProgress.indeterminate].
  final double value;

  /// The announced label.
  final String? semanticLabel;

  final bool _unknown;

  @override
  Widget build(BuildContext context) {
    final clamped = value.clamp(0.0, 1.0);
    return CloudyNativeSwitchover(
      builder: (context, {required native}) {
        if (!native) return _drawn(context, clamped);
        if (_unknown) return CloudySpinner(semanticLabel: semanticLabel);
        return CloudyNativeControl<Never>(
          kind: CloudyNativeProgress(value: clamped, label: semanticLabel),
          onChanged: null,
        );
      },
    );
  }

  Widget _drawn(BuildContext context, double clamped) => Semantics(
    label: semanticLabel,
    value: _unknown ? null : '${(clamped * 100).round()}%',
    child: CloudyFollow(
      to: _unknown ? 0.30 : clamped,
      builder: (context, done) => CloudyFollow(
        to: _unknown ? 1 : 0,
        builder: (context, unknown) => CloudyTurning(
          turn: CloudyTurn.new,
          turns: _unknown,
          builder: (context, turn) => CustomPaint(
            key: const ValueKey('cloudyProgressTrack'),
            size: const Size(double.infinity, CloudyControls.level),
            painter: _ProgressPainter(
              done: done,
              unknown: unknown,
              turn: turn,
              mirrored: Directionality.of(context) == TextDirection.rtl,
              palette: CloudyTokens.of(context).palette,
              ground: CloudyGround.maybeOf(context),
            ),
          ),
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
    required this.unknown,
    required this.turn,
    required CloudyGround? ground,
  }) : color = cloudyBarAccent(palette, ground),
       super(repaint: Listenable.merge([turn, done, unknown]));

  final Color color;

  final ValueListenable<double> done;
  final ValueListenable<double> unknown;
  final CloudyTurn turn;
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
    final level = done.value.clamp(0.0, 1.0);
    var start = 0.0;
    if (unknown.value > 0) {
      turn.painted();
      // Stay clear of either end, even at rest under reduced motion.
      final swing = 0.5 + 0.38 * math.sin(2 * math.pi * turn.value);
      start = (1 - level) * swing * unknown.value.clamp(0.0, 1.0);
    }
    CloudyLinePainter.paintBar(
      canvas,
      size,
      palette: palette,
      color: color,
      level: level,
      start: start,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ProgressPainter oldDelegate) =>
      oldDelegate.done != done ||
      oldDelegate.unknown != unknown ||
      oldDelegate.turn != turn ||
      oldDelegate.mirrored != mirrored ||
      oldDelegate.color != color ||
      oldDelegate.palette != palette;
}
