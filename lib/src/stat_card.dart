// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyStatCard: one figure with its name, how it changed and the line it came
// along. The line, the area under it and the mark at its end are all built from
// the points by [CloudySparklinePainter].
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/block.dart';
import 'package:cloudy_xui/src/chart_marks.dart'
    show CloudyChartCurve, cloudyUnderLine;
import 'package:cloudy_xui/src/loading_swap.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/skeleton.dart';
import 'package:cloudy_xui/src/springs.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/words.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart';

/// Whether a change is good news. Null [CloudyStatCard.deltaTone] says neither.
enum CloudyDeltaTone {
  /// Good: success.
  up,

  /// Bad: danger.
  down,
}

/// Paints a sparkline from normalized points as a chart paints its line: curved
/// through them, over a tint that goes out toward the box floor, with a round
/// mark on the last one. x and y are both 0..1, y growing down.
class CloudySparklinePainter extends CustomPainter {
  /// Constructs the painter with [points] and the series [color].
  const CloudySparklinePainter(this.points, this.color);

  /// The points of the line, from start to end, normalized (x and y in 0..1, y
  /// grows down).
  final List<Offset> points;

  /// The line, area and end-dot colour.
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    Offset place(double x, double y) => Offset(x * size.width, y * size.height);
    if (points.length >= 2) {
      final curve = CloudyChartCurve.through(points);
      final line = curve.path(place);
      canvas
        ..drawPath(
          curve.under(line, place, floor: 1),
          Paint()..shader = cloudyUnderLine(Offset.zero & size, color),
        )
        ..drawPath(
          line,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..color = color,
        );
    }
    canvas.drawCircle(
      place(points.last.dx, points.last.dy),
      3,
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant CloudySparklinePainter oldDelegate) =>
      oldDelegate.color != color || !listEquals(oldDelegate.points, points);
}

/// The line under a figure. New points of the same count glide to their
/// places, each from where it stands.
class _Sparkline extends StatefulWidget {
  const _Sparkline(this.points, this.color);

  final List<Offset> points;
  final Color color;

  @override
  State<_Sparkline> createState() => _SparklineState();
}

class _SparklineState extends State<_Sparkline> with TickerProviderStateMixin {
  late final CloudySpringClock _clock;
  List<(CloudySpring, CloudySpring)> _points = const [];

  @override
  void initState() {
    super.initState();
    _clock = CloudySpringClock(this);
    _stand();
  }

  void _stand() => _points = [
    for (final Offset(:dx, :dy) in widget.points)
      (CloudySpring(_clock, dx), CloudySpring(_clock, dy)),
  ];

  @override
  void didUpdateWidget(_Sparkline oldWidget) {
    super.didUpdateWidget(oldWidget);
    final points = widget.points;
    if (listEquals(points, oldWidget.points)) return;
    if (points.length != _points.length || cloudyReduceMotion(context)) {
      for (final (x, y) in _points) {
        x.hold(x.goal);
        y.hold(y.goal);
      }
      return _stand();
    }
    for (final (i, (x, y)) in _points.indexed) {
      x.go(points[i].dx);
      y.go(points[i].dy);
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _SparklineRun(_clock, _points, widget.color));
}

class _SparklineRun extends CustomPainter {
  _SparklineRun(CloudySpringClock clock, this.points, this.color)
    : super(repaint: clock);

  final List<(CloudySpring, CloudySpring)> points;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => CloudySparklinePainter([
    for (final (x, y) in points) Offset(x.value, y.value),
  ], color).paint(canvas, size);

  @override
  bool shouldRepaint(_SparklineRun oldDelegate) =>
      oldDelegate.points != points || oldDelegate.color != color;
}

/// One number a page is about: its name, the figure, how it changed, and the
/// line it came along.
///
/// ```dart
/// CloudyStatCard(
///   label: 'Deployments',
///   value: count, // null while it is still read
///   delta: '12% more than last month',
///   deltaTone: CloudyDeltaTone.up,
///   sparkline: const [Offset(0, 0.7), Offset(0.5, 0.4), Offset(1, 0.2)],
/// )
/// ```
///
/// It is a block of its own, or a nested one inside another. While [value] is
/// null a placeholder of the figure's own height stands in its place and the
/// rest crosses over it.
class CloudyStatCard extends StatelessWidget {
  /// Constructs a [CloudyStatCard].
  const CloudyStatCard({
    required this.label,
    required this.value,
    super.key,
    this.delta,
    this.deltaTone,
    this.sparkline,
  });

  /// What is counted.
  final String label;

  /// The figure; null while it is still read.
  final String? value;

  /// How it changed.
  final String? delta;

  /// Whether that is good or bad; null says neither.
  final CloudyDeltaTone? deltaTone;

  /// The line under it, its points normalized (x and y 0 to 1, y growing
  /// down).
  final List<Offset>? sparkline;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final CloudyStatCard(:value, :delta, :sparkline) = this;
    return CloudyBlock(
      children: [
        CloudyBlockRow(
          minHeight: CloudyControls.rowStory,
          padding: const EdgeInsets.all(CloudySpace.inset),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(label, style: CloudyType.note.copyWith(color: p.text3)),
              CloudyLoadingSwap(
                waiting: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const CloudySkeleton.line(
                      style: CloudyType.figure,
                      width: 88,
                    ),
                    if (delta != null) const CloudySkeleton.line(width: 120),
                    if (sparkline != null) ...const [
                      SizedBox(height: CloudySpace.part),
                      CloudySkeleton(width: double.infinity, height: _spark),
                    ],
                  ],
                ),
                child: value == null
                    ? null
                    : CloudyClock(
                        builder: (context, vsync) => Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CloudyWords(
                              value,
                              vsync: vsync,
                              maxLines: 1,
                              softWrap: false,
                              style: CloudyType.figure.copyWith(color: p.text),
                            ),
                            CloudyWords(
                              delta,
                              vsync: vsync,
                              style: CloudyType.note.copyWith(
                                color: switch (deltaTone) {
                                  null => p.text4,
                                  CloudyDeltaTone.up => p.success,
                                  CloudyDeltaTone.down => p.danger,
                                },
                              ),
                            ),
                            if (sparkline != null) ...[
                              const SizedBox(height: CloudySpace.part),
                              SizedBox(
                                height: _spark,
                                width: double.infinity,
                                child: _Sparkline(sparkline, p.chartSeries[0]),
                              ),
                            ],
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static const double _spark = 28;
}
