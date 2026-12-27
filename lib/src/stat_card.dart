// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyStatCard: one figure to be read at a glance: its name over it, how it
// changed under it, and beside it, in the room it leaves, the line it came
// along.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/block.dart';
import 'package:cloudy_xui/src/chart_marks.dart' show CloudyChartCurve;
import 'package:cloudy_xui/src/loading_swap.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/skeleton.dart';
import 'package:cloudy_xui/src/springs.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/words.dart';
import 'package:cloudy_xui/src/words_joined.dart' show CloudyApart;
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Whether a change is good news. Null [CloudyStatCard.deltaTone] says neither.
enum CloudyDeltaTone {
  /// Good: success.
  up,

  /// Bad: danger.
  down,
}

/// Paints a sparkline from normalized points: curved through them as a chart's
/// line is, faint where it begins and strong where it is now, with a round mark
/// on the last point. x and y are both 0..1, y growing down.
class CloudySparklinePainter extends CustomPainter {
  /// Constructs the painter with [points] and the series [color].
  const CloudySparklinePainter(this.points, this.color);

  /// The points of the line, from start to end, normalized (x and y in 0..1, y
  /// grows down).
  final List<Offset> points;

  /// The colour of the line and of its mark.
  final Color color;

  static const double _line = 2.5;
  static const double _mark = 4;
  static const double _faint = 0.25;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty || size.shortestSide <= 2 * _mark) return;
    // The mark lies in the box whole, wherever its point is.
    final room = (Offset.zero & size).deflate(_mark);
    Offset place(double x, double y) =>
        room.topLeft + Offset(x * room.width, y * room.height);
    if (points.length >= 2) {
      canvas.drawPath(
        CloudyChartCurve.through(points).path(place),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _line
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..shader = LinearGradient(
            colors: [
              color.withValues(alpha: color.a * _faint),
              color,
            ],
          ).createShader(room),
      );
    }
    canvas.drawCircle(
      place(points.last.dx, points.last.dy),
      _mark,
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant CloudySparklinePainter oldDelegate) =>
      oldDelegate.color != color || !listEquals(oldDelegate.points, points);
}

/// The line beside a figure. New points of the same count glide to their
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
/// rest crosses over it. The line takes the room the figure leaves beside it,
/// so it changes no height, and is left out where that is too little to read.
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

  /// The line beside it, its points normalized (x and y 0 to 1, y growing
  /// down).
  final List<Offset>? sparkline;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final CloudyStatCard(:value, :delta, :sparkline) = this;
    final card = CloudyBlock(
      children: [
        CloudyBlockRow(
          padding: const EdgeInsets.all(CloudySpace.inset),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(label, style: CloudyType.note.copyWith(color: p.text4)),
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
                  ],
                ),
                child: value == null
                    ? null
                    : CloudyClock(
                        builder: (context, vsync) => Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _Abreast(
                              direction: Directionality.of(context),
                              children: [
                                CloudyWords(
                                  value,
                                  vsync: vsync,
                                  maxLines: 1,
                                  softWrap: false,
                                  style: CloudyType.figure.copyWith(
                                    color: p.text,
                                    // It stands alone, in no column: figures of
                                    // one width would tear a 1 out of it.
                                    fontFeatures: const [],
                                  ),
                                ),
                                if (sparkline != null)
                                  _Sparkline(sparkline, p.chartSeries[0]),
                              ],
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
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
      ],
    );
    return CloudyApart(child: card);
  }
}

/// A figure at the start of its row and the line it came along at the end, as
/// high as the figure.
class _Abreast extends MultiChildRenderObjectWidget {
  const _Abreast({required this.direction, required super.children});

  final TextDirection direction;

  @override
  _RenderAbreast createRenderObject(BuildContext context) =>
      _RenderAbreast(direction);

  @override
  void updateRenderObject(BuildContext context, _RenderAbreast renderObject) =>
      renderObject.take(direction);
}

class _AbreastData extends ContainerBoxParentData<RenderBox>;

class _RenderAbreast extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _AbreastData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _AbreastData> {
  _RenderAbreast(this._direction);

  TextDirection _direction;
  void take(TextDirection direction) {
    if (direction == _direction) return;
    _direction = direction;
    markNeedsLayout();
  }

  // The most of the row the line takes, and the least it is still read at.
  static const double _most = 152;
  static const double _least = 48;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _AbreastData) child.parentData = _AbreastData();
  }

  static BoxConstraints _room(BoxConstraints constraints) =>
      BoxConstraints(maxWidth: constraints.maxWidth);

  static Size _around(BoxConstraints room, Size figure) => room.constrain(
    Size(room.hasBoundedWidth ? room.maxWidth : figure.width, figure.height),
  );

  @override
  void performLayout() {
    final figure = firstChild!
      ..layout(_room(constraints), parentUsesSize: true);
    size = _around(constraints, figure.size);
    final right = _direction == TextDirection.rtl;
    (figure.parentData! as _AbreastData).offset = Offset(
      right ? size.width - figure.size.width : 0,
      0,
    );
    final line = childAfter(figure);
    if (line == null) return;
    final free = size.width - figure.size.width - CloudySpace.answers;
    final width = free < _least ? 0.0 : math.min(free, _most);
    line.layout(BoxConstraints.tight(Size(width, size.height)));
    (line.parentData! as _AbreastData).offset = Offset(
      right ? 0 : size.width - width,
      0,
    );
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      _around(constraints, firstChild!.getDryLayout(_room(constraints)));

  @override
  double computeMinIntrinsicWidth(double height) =>
      firstChild!.getMinIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) {
    final figure = firstChild!;
    return figure.getMaxIntrinsicWidth(height) +
        (childAfter(figure) == null ? 0 : CloudySpace.answers + _most);
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      firstChild!.getMinIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      firstChild!.getMaxIntrinsicHeight(width);

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      defaultComputeDistanceToFirstActualBaseline(baseline);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}
