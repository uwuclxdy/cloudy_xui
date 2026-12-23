// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyStatCard: the KPI tile (components.css ".stat-card" / ".stat-value" /
// ".stat-delta" / ".stat-spark"). The card surface with the drawn line and the
// card's r2 corners; a sentence-case label, the mono tabular value, a delta
// line that colours only through its up/down tone, and an optional sparkline
// whose line, area and end dot are all built from the points by
// [CloudySparklinePainter] (the web ui.js derives the area and the end mark
// from the polyline a consumer writes).
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart';

/// The delta direction. Null [CloudyStatCard.deltaTone] is a neutral delta
/// (text-3); [up] and [down] tint it success or danger like the web's
/// `.stat-delta.up` / `.stat-delta.down`.
enum CloudyDeltaTone {
  /// The `.stat-delta.up` tone: success.
  up,

  /// The `.stat-delta.down` tone: danger.
  down,
}

/// The marks the web's `ui.js` derives from one polyline's points
/// (`drawLineMarks`), so a caller hands over the line and never the area or
/// the end mark: the `line` through [points], the flat `area` under it (the
/// points, then [floor] under the last and the first point, closed), and the
/// `end` mark's centre on the last point. The sparkline and the chart both
/// draw from it. [points] must not be empty.
({Path line, Path area, Offset end}) cloudyLineMarks(
  List<Offset> points,
  double floor,
) {
  final line = Path()..moveTo(points.first.dx, points.first.dy);
  for (final p in points.skip(1)) {
    line.lineTo(p.dx, p.dy);
  }
  final area = Path()..moveTo(points.first.dx, points.first.dy);
  for (final p in points.skip(1)) {
    area.lineTo(p.dx, p.dy);
  }
  area
    ..lineTo(points.last.dx, floor)
    ..lineTo(points.first.dx, floor)
    ..close();
  return (line: line, area: area, end: points.last);
}

/// Paints a sparkline from normalized points: line (1.5px, round), the flat
/// 16 percent tint under it down to the box floor, and a 6px round mark on the
/// last point. x and y are both 0..1, y growing down, matching the web's
/// stretched `viewBox="0 0 100 28"` (series colour `--chart-series-1`).
class CloudySparklinePainter extends CustomPainter {
  /// Constructs the painter with [points] and the series [color].
  // ignore: unnecessary_type_name_in_constructor
  const CloudySparklinePainter(this.points, this.color);

  /// The polyline points, normalized (x and y in 0..1, y grows down).
  final List<Offset> points;

  /// The line, area and end-dot colour.
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final scaled = <Offset>[
      for (final p in points) Offset(p.dx * size.width, p.dy * size.height),
    ];
    final marks = cloudyLineMarks(scaled, size.height);
    if (scaled.length >= 2) {
      canvas
        ..drawPath(
          marks.line,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..color = color,
        )
        // The area: ui.js's polygon down to the box floor, filled at 0.16.
        ..drawPath(
          marks.area,
          Paint()
            ..style = PaintingStyle.fill
            ..color = color.withValues(alpha: 0.16),
        );
    }
    // The end mark: the web's zero-length round-capped line, stroke-width 6
    // (its diameter), drawn as a filled circle of radius 3.
    canvas.drawCircle(marks.end, 3, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant CloudySparklinePainter oldDelegate) =>
      oldDelegate.color != color || !listEquals(oldDelegate.points, points);
}

/// One widget for the KPI tile. The value is the mono tabular readout; the
/// sparkline is drawn from its points and carries no axes or numbers.
///
/// ```dart
/// CloudyStatCard(
///   label: 'Deployments',
///   value: '1,284',
///   delta: '12% vs last month',
///   deltaTone: CloudyDeltaTone.up,
///   sparkline: const [Offset(0, 0.7), Offset(0.5, 0.4), Offset(1, 0.2)],
/// )
/// ```
class CloudyStatCard extends StatelessWidget {
  /// Constructs a [CloudyStatCard].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyStatCard({
    required this.label,
    required this.value,
    super.key,
    this.delta,
    this.deltaTone,
    this.sparkline,
  });

  /// The sentence-case label above the value.
  final String label;

  /// The mono tabular value.
  final String value;

  /// An optional delta line under the value.
  final String? delta;

  /// The delta's direction; null keeps it neutral (text-3).
  final CloudyDeltaTone? deltaTone;

  /// Optional sparkline points (normalized x/y, y grows down).
  final List<Offset>? sparkline;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final deltaColor = switch (deltaTone) {
      null => p.text3,
      CloudyDeltaTone.up => p.success,
      CloudyDeltaTone.down => p.danger,
    };
    // The web's `@media (max-width: 768px)`, inclusive, steps `.stat-value`
    // down to --t-6; its `-0.03em` tracking re-resolves at that size.
    const stat = CloudyType.statValue;
    final valueSize = MediaQuery.sizeOf(context).width <= 768
        ? CloudyType.xl.fontSize!
        : stat.fontSize!;
    final valueTracking = stat.letterSpacing! / stat.fontSize! * valueSize;
    return Container(
      key: const ValueKey('cloudyStatCardBody'),
      padding: const EdgeInsets.all(CloudySpace.s5),
      decoration: BoxDecoration(
        color: p.surface1,
        borderRadius: BorderRadius.circular(CloudyRadii.r2),
        boxShadow: [p.cardLine],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: CloudyType.xs.copyWith(height: 1, color: p.text3)),
          const SizedBox(height: CloudySpace.s3),
          Text(
            value,
            style: CloudyType.scaled(
              stat.copyWith(
                fontSize: valueSize,
                letterSpacing: valueTracking,
                color: p.text,
              ),
              MediaQuery.textScalerOf(context),
            ),
          ),
          if (delta != null) ...[
            const SizedBox(height: CloudySpace.s2),
            Text(
              delta!,
              style: CloudyType.sm.copyWith(height: 1, color: deltaColor),
            ),
          ],
          if (sparkline != null) ...[
            const SizedBox(height: CloudySpace.s3),
            SizedBox(
              height: 28,
              width: double.infinity,
              child: CustomPaint(
                painter: CloudySparklinePainter(sparkline!, p.chartSeries[0]),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
