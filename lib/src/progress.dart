// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyProgress: how much of a job is done. The line grows by a repaint: a
// new value builds the widget once and lays nothing out. On iOS 26+ the bar is
// Apple's UIProgressView (native_control.dart): Apple's 4pt track, the accent
// fill and UIKit's own fill animation.
import 'package:cloudy_xui/src/control_paint.dart';
import 'package:cloudy_xui/src/native_control.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

/// One widget for the determinate progress bar, as wide as it is given. Use it
/// for a value that climbs to 100 and is then done, never as a busy indicator.
class CloudyProgress extends StatelessWidget {
  /// Constructs a [CloudyProgress] with a [value] in 0..1.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyProgress({required this.value, super.key, this.semanticLabel});

  /// The fraction complete, 0..1.
  final double value;

  /// The announced label; the value is announced as a percentage.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final clamped = value.clamp(0.0, 1.0);
    return CloudyNativeSwitchover(
      // Apple's bar's own Flutter node reads its label, and the percent
      // UIKit reads as its value.
      builder: (context, {required native}) => native
          ? CloudyNativeControl<Never>(
              kind: CloudyNativeProgress(value: clamped, label: semanticLabel),
              onChanged: null,
            )
          : _drawn(context, clamped),
    );
  }

  Widget _drawn(BuildContext context, double clamped) {
    final p = CloudyTokens.of(context).palette;
    return Semantics(
      label: semanticLabel,
      value: '${(clamped * 100).round()}%',
      child: CloudyFollow(
        to: clamped,
        builder: (context, done) => SizedBox(
          key: const ValueKey('cloudyProgressTrack'),
          height: 4,
          width: double.infinity,
          child: CustomPaint(
            painter: CloudyProgressPainter(
              done: done,
              free: cloudyFreeLine(p),
              line: p.accent,
            ),
          ),
        ),
      ),
    );
  }
}

/// Draws the line, thick as far as it is [done] and thin after that, as a
/// slider's. Internal: tests read it.
class CloudyProgressPainter extends CustomPainter {
  /// Constructs the painter.
  // ignore: unnecessary_type_name_in_constructor
  CloudyProgressPainter({
    required this.done,
    required this.free,
    required this.line,
  }) : super(repaint: done);

  /// How much is done, 0 to 1.
  final ValueListenable<double> done;

  /// What is left.
  final Color free;

  /// What is done.
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..clipRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          Radius.circular(size.height / 2),
        ),
      );
    cloudyPaintLine(
      canvas,
      size,
      at: size.width * done.value.clamp(0.0, 1.0),
      ink: line,
      free: free,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(CloudyProgressPainter oldDelegate) =>
      oldDelegate.done != done ||
      oldDelegate.free != free ||
      oldDelegate.line != line;
}
