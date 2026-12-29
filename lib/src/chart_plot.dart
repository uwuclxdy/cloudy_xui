// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The drawing of a chart: three quiet lines with their numbers in a column of
// their own, the names of the samples under the floor, and the marks. No word
// lies where a mark can go. A frame of any of its moves only paints. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;
import 'dart:ui' as ui show lerpDouble;

import 'package:cloudy_xui/src/chart_marks.dart';
import 'package:cloudy_xui/src/foundations.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:flutter/foundation.dart' show ValueListenable, listEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The inks of a chart.
@immutable
class CloudyChartInks {
  /// Constructs the inks.
  const CloudyChartInks({
    required this.series,
    required this.words,
    required this.floor,
    required this.level,
    required this.ground,
    required this.waiting,
  });

  /// One for each series.
  final List<Color> series;

  /// What the numbers and the names are written in.
  final Color words;

  /// The line a value of nothing stands on.
  final Color floor;

  /// The lines over it.
  final Color level;

  /// What the chart lies on.
  final Color ground;

  /// The place of marks that are not there yet.
  final Color waiting;

  @override
  bool operator ==(Object other) =>
      other is CloudyChartInks &&
      listEquals(other.series, series) &&
      other.words == words &&
      other.floor == floor &&
      other.level == level &&
      other.ground == ground &&
      other.waiting == waiting;

  @override
  int get hashCode =>
      Object.hash(Object.hashAll(series), words, floor, level, ground, waiting);
}

/// The place of the finger on a chart.
@immutable
class CloudyChartCursor {
  /// Constructs the place.
  const CloudyChartCursor({
    required this.held,
    required this.at,
    required this.light,
    required this.moved,
  });

  /// How far the chart is read by hand, from 0 to 1.
  final ValueListenable<double> held;

  /// The number of the sample that is read, on its way between two of them
  /// too.
  final ValueGetter<double> at;

  /// How much the bar of a number is the one that is read.
  final double Function(int number) light;

  /// Tells that [at] or [light] moved by itself.
  final Listenable moved;
}

/// What stands in the place of the drawing.
enum CloudyChartScene {
  /// The marks.
  marks,

  /// A still shape of the marks that will come.
  waiting,

  /// The floor alone.
  floor,

  /// Nothing, for as much room.
  room,
}

/// The drawing of a chart.
class CloudyChartPlot extends LeafRenderObjectWidget {
  /// Draws a chart.
  const CloudyChartPlot({
    required this.scene,
    required this.vsync,
    required this.variant,
    required this.lowest,
    required this.highest,
    required this.format,
    required this.inks,
    required this.aspect,
    super.key,
    this.marks,
    this.sinking = const [],
    this.cursor,
    this.title,
    this.along,
    this.shown,
  });

  /// What it draws.
  final CloudyChartScene scene;

  /// The clock it changes its numbers on.
  final TickerProvider vsync;

  /// Lines or bars, for the shape that waits.
  final CloudyChartVariant variant;

  /// The value at the floor.
  final double lowest;

  /// The value at the top.
  final double highest;

  /// Writes a value beside its line.
  final String Function(double value) format;

  /// Its inks.
  final CloudyChartInks inks;

  /// Its width over the height of the marks.
  final double aspect;

  /// The marks; null while there are none.
  final CloudyChartMarks? marks;

  /// The marks it had before, on their way out.
  final List<CloudyChartMarks> sinking;

  /// Where a finger reads it.
  final CloudyChartCursor? cursor;

  /// What the numbers count.
  final String? title;

  /// What the names count.
  final String? along;

  /// How far the waiting shape is there; null for all of it.
  final ValueListenable<double>? shown;

  @override
  RenderCloudyChartPlot createRenderObject(BuildContext context) =>
      RenderCloudyChartPlot(
        this,
        MediaQuery.textScalerOf(context),
        Directionality.of(context),
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudyChartPlot renderObject,
  ) => renderObject.take(
    context,
    this,
    MediaQuery.textScalerOf(context),
    Directionality.of(context),
  );
}

/// The names under one set of marks: every [stride]th sample from [anchor] on,
/// so that a sample keeps its name while it moves.
class _Names {
  _Names(this.anchor);

  final int anchor;
  int stride = 1;
  final Map<String, TextPainter> set = {};

  bool has(int number) => (number - anchor) % stride == 0;

  void dispose() {
    for (final name in set.values) {
      name.dispose();
    }
    set.clear();
  }
}

typedef _Lay = ({double top, double high, double names, Size size});

/// The render object of a [CloudyChartPlot].
class RenderCloudyChartPlot extends RenderBox {
  /// Draws [_plot].
  RenderCloudyChartPlot(this._plot, this._scaler, this._direction) {
    _repaint = _listenables();
  }

  CloudyChartPlot _plot;
  TextScaler _scaler;
  TextDirection _direction;
  late Listenable _repaint;

  // The numbers beside the lines, bottom to top, those they were before, and
  // the way from one to the other.
  List<TextPainter> _numbers = const [];
  List<TextPainter> _were = const [];
  double _columnWas = 0;
  CloudyGlide? _turn;

  final Map<CloudyChartMarks, _Names> _names = {};
  TextPainter? _title;
  TextPainter? _along;
  _Lay _laid = (top: 0, high: 0, names: 0, size: Size.zero);

  // The labels beside the lines and along the axis: sans 12 in a line of 16,
  // digits of one width.
  static const TextStyle _tickStyle = TextStyle(
    fontFamily: CloudyType.sansFamily,
    fontSize: 12,
    height: 16 / 12,
    fontWeight: CloudyType.w400,
    fontFeatures: CloudyType.tnum,
  );

  // The gap between the numbers and the marks, in px.
  static const double _numberGap = 8;

  // The gap under the title, in px.
  static const double _titleGap = 4;

  // The least spacing at which a finger feels every sample, in px.
  static const double _tickApart = 8;

  // The least from one line to the next when there are more than three.
  static const double _level = 72;
  static const double _line = 2.5;
  static const double _dot = 4;
  static const double _ring = 2;

  // What is left of a bar beside the one that is read: at the least 3.05 to 1
  // against a block in both themes.
  static const double _pale = 0.64;

  // What is left of a line after the finger, for as long as it is there.
  static const double _after = 0.42;

  Listenable _listenables() => Listenable.merge([
    _plot.marks,
    ..._plot.sinking,
    _plot.cursor?.held,
    _plot.cursor?.moved,
    _plot.shown,
  ]);

  /// Takes what the chart is now.
  void take(
    BuildContext context,
    CloudyChartPlot plot,
    TextScaler scaler,
    TextDirection direction,
  ) {
    final before = _plot;
    if (attached) _repaint.removeListener(markNeedsPaint);
    _plot = plot;
    _repaint = _listenables();
    if (attached) _repaint.addListener(markNeedsPaint);
    _names.removeWhere((marks, names) {
      if (marks == plot.marks || plot.sinking.contains(marks)) return false;
      names.dispose();
      return true;
    });
    if (scaler != _scaler ||
        plot.inks.words != before.inks.words ||
        direction != _direction) {
      for (final names in _names.values) {
        names.dispose();
      }
      _forget(_were);
      _were = const [];
    }
    _scaler = scaler;
    _direction = direction;
    if (hasSize &&
        before.scene == CloudyChartScene.marks &&
        (before.lowest != plot.lowest || before.highest != plot.highest) &&
        _numbers.isNotEmpty) {
      _columnWas = _column;
      _forget(_were);
      _were = _numbers;
      _numbers = const [];
      (_turn ??= CloudyGlide(vsync: plot.vsync)..addListener(markNeedsPaint))
        ..hold(0)
        ..go(context, 1, moves: false);
    }
    markNeedsLayout();
  }

  static void _forget(List<TextPainter> texts) {
    for (final text in texts) {
      text.dispose();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _repaint.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _repaint.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void dispose() {
    _turn?.dispose();
    _forget(_numbers);
    _forget(_were);
    _title?.dispose();
    _along?.dispose();
    for (final names in _names.values) {
      names.dispose();
    }
    super.dispose();
  }

  TextPainter _write(String text, {required double most}) {
    final words = _set(text)..layout();
    if (words.width > most) words.layout(maxWidth: most);
    return words;
  }

  TextPainter _set(String text) => TextPainter(
    text: TextSpan(
      text: text,
      style: _tickStyle.copyWith(color: _plot.inks.words),
    ),
    textDirection: _direction,
    textScaler: _scaler,
    maxLines: 1,
    ellipsis: '\u2026',
  );

  bool get _rtl => _direction == TextDirection.rtl;
  bool get _drawsMarks => _plot.scene == CloudyChartScene.marks;

  // The column of the numbers, its space to the marks included.
  double get _column => _numbers.isEmpty
      ? 0
      : _numbers.map((number) => number.width).reduce(math.max) + _numberGap;

  _Lay _layAt(double width) {
    assert(
      width.isFinite,
      'CloudyChart is as wide as its place: put it where the width is bounded',
    );
    final line = _scaler.scale(_tickStyle.fontSize!) * _tickStyle.height!;
    final title = _plot.title == null ? 0.0 : line + _titleGap;
    final high = width / _plot.aspect;
    final names = title + line / 2 + high + CloudySpace.line;
    return (
      top: title + line / 2,
      high: high,
      names: names,
      size: Size(
        width,
        names + line + (_plot.along == null ? 0 : line + CloudySpace.cut),
      ),
    );
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      constraints.constrain(_layAt(constraints.maxWidth).size);

  @override
  double computeMinIntrinsicHeight(double width) =>
      width.isFinite ? _layAt(width).size.height : 0;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  @override
  void performLayout() {
    _laid = _layAt(constraints.maxWidth);
    size = constraints.constrain(_laid.size);
    _forget(_numbers);
    _title?.dispose();
    _along?.dispose();
    _numbers = const [];
    _title = _along = null;
    if (_plot.scene != CloudyChartScene.marks &&
        _plot.scene != CloudyChartScene.waiting) {
      return;
    }
    final levels = _laid.high / _level >= 4 ? 5 : 3;
    final CloudyChartPlot(:lowest, :highest, :marks, :title, :along) = _plot;
    _numbers = [
      for (var i = 0; i < levels; i++)
        _write(
          _plot.format(lowest + (highest - lowest) * i / (levels - 1)),
          most: size.width / 3,
        ),
    ];
    if (title != null) _title = _write(title, most: size.width);
    if (along != null) _along = _write(along, most: size.width);
    if (marks != null) _nameSamples(marks);
  }

  TextPainter _nameOf(_Names names, String label) =>
      names.set[label] ??= _write(label, most: size.width / 2);

  // Where the name of the sample at [along] begins: centred on it, and inside
  // the chart.
  double _nameAt(double along, double width) =>
      (_x(along) - width / 2).clamp(0.0, math.max(0, size.width - width));

  // As many names as there is room for, the last sample's among them.
  void _nameSamples(CloudyChartMarks marks) {
    final names = _names[marks] ??= _Names(marks.last);
    bool fits() {
      double? edge;
      for (var number = marks.last; number >= marks.first; number--) {
        if (!names.has(number)) continue;
        final name = _nameOf(names, marks.label(number)!);
        // Measured as it will stand, not on its way there.
        final at = marks.variant == CloudyChartVariant.line
            ? 1 - (marks.last - number) * marks.pitch
            : (number - marks.first + 0.5) * marks.pitch;
        final from = _nameAt(at, name.width);
        final near = _rtl ? from : from + name.width;
        if (edge != null && (_rtl ? near < edge : near > edge)) return false;
        const apart = CloudySpace.text;
        edge = _rtl ? from + name.width + apart : from - apart;
      }
      return true;
    }

    names.stride = 1;
    while (names.stride < marks.length && !fits()) {
      names.stride++;
    }
  }

  Rect get _marksBox {
    final turn = _turned;
    final column = ui.lerpDouble(_columnWas, _column, turn)!;
    return Rect.fromLTRB(
      _rtl ? column : 0,
      _laid.top,
      size.width - (_rtl ? 0 : column),
      _laid.top + _laid.high,
    );
  }

  double get _turned => _were.isEmpty ? 1 : (_turn?.value ?? 1).clamp(0.0, 1.0);

  double _x(double along) {
    final box = _marksBox;
    return _rtl ? box.right - along * box.width : box.left + along * box.width;
  }

  double _y(double height) {
    final box = _marksBox;
    return box.bottom - height * box.height;
  }

  /// The sample nearest to [dx] of the drawing.
  int sampleAt(double dx) {
    final box = _marksBox;
    final share = (_rtl ? box.right - dx : dx - box.left) / box.width;
    return _plot.marks!.nearest(share.clamp(0.0, 1.0));
  }

  /// How far one sample stands from the next, in px.
  double get step => _plot.marks!.pitch * _marksBox.width;

  /// Whether a finger that comes over sample [now] from [before] is to feel it:
  /// each one where they stand apart, else the ones that carry a name.
  bool ticks(int? before, int now) {
    final marks = _plot.marks!;
    if (before == null || step >= _tickApart) return true;
    final names = _names[marks]!;
    int part(int sample) =>
        ((sample + marks.first - names.anchor) / names.stride).floor();
    return part(before) != part(now);
  }

  @override
  bool hitTestSelf(Offset position) => true;

  // The line a value of nothing stands on, inside the chart.
  double get _base {
    final CloudyChartPlot(:lowest, :highest) = _plot;
    return highest == lowest
        ? 0
        : (-lowest / (highest - lowest)).clamp(0.0, 1.0);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_plot.scene == CloudyChartScene.room) return;
    final canvas = context.canvas
      ..save()
      ..translate(offset.dx, offset.dy);
    if (_plot.scene == CloudyChartScene.waiting) {
      _paintWaiting(canvas);
    } else {
      _paintLevels(canvas);
    }
    if (_drawsMarks) {
      for (final marks in [..._plot.sinking, ?_plot.marks]) {
        final there = marks.entrance.value.clamp(0.0, 1.0);
        final current = marks == _plot.marks;
        _paintNames(canvas, marks, marks.named);
        if (there == 0) continue;
        marks.variant == CloudyChartVariant.line
            ? _paintLines(canvas, marks, there, current: current)
            : _paintBars(canvas, marks, there, current: current);
      }
    }
    canvas.restore();
  }

  // The shape of the marks in the tone of what waits: a hill, or bars.
  void _paintWaiting(Canvas canvas) {
    final shown = (_plot.shown?.value ?? 1).clamp(0.0, 1.0);
    if (shown == 0) return;
    final ink = _plot.inks.waiting;
    final paint = Paint()..color = ink.withValues(alpha: ink.a * shown);
    const heights = [0.34, 0.46, 0.38, 0.6, 0.52, 0.72, 0.66];
    if (_plot.variant == CloudyChartVariant.line) {
      final hill = CloudyChartCurve(0, heights);
      canvas.drawPath(
        hill.path((x, height) => Offset(_x(x / 6), _y(height)))
          ..lineTo(_x(1), _y(0))
          ..lineTo(_x(0), _y(0))
          ..close(),
        paint,
      );
      return;
    }
    final wide = _marksBox.width / heights.length;
    for (final (i, height) in heights.indexed) {
      canvas.drawRRect(
        _bar(_x((i + 0.5) / heights.length), wide * _filled, 0, height),
        paint,
      );
    }
  }

  void _paintLevels(Canvas canvas) {
    final CloudyChartPlot(:inks, :scene) = _plot;
    final box = _marksBox;
    void line(double height, Color ink) => canvas.drawLine(
      Offset(box.left, _y(height)),
      Offset(box.right, _y(height)),
      Paint()
        ..color = ink
        ..strokeWidth = 1,
    );
    if (scene == CloudyChartScene.floor) return line(0, inks.floor);
    for (var i = 0; i < _numbers.length; i++) {
      line(i / (_numbers.length - 1), inks.level);
    }
    line(_base, inks.floor);
    final turn = _turned;
    void write(List<TextPainter> numbers, double seen) {
      for (final (i, number) in numbers.indexed) {
        _paintText(
          canvas,
          number,
          Offset(
            _rtl ? 0 : size.width - number.width,
            _y(i / (numbers.length - 1)) - number.height / 2,
          ),
          seen,
        );
      }
    }

    if (turn < 1) write(_were, (1 - 2 * turn).clamp(0.0, 1.0));
    write(_numbers, _were.isEmpty ? 1 : (2 * turn - 1).clamp(0.0, 1.0));
    if (_title case final title?) {
      title.paint(canvas, Offset(_rtl ? 0 : size.width - title.width, 0));
    }
    if (_along case final along?) {
      along.paint(
        canvas,
        Offset(
          (box.center.dx - along.width / 2).clamp(
            0,
            math.max(0, size.width - along.width),
          ),
          _laid.size.height - along.height,
        ),
      );
    }
  }

  static void _paintText(Canvas canvas, TextPainter text, Offset at, double a) {
    if (a == 0) return;
    if (a == 1) return text.paint(canvas, at);
    canvas.saveLayer(
      at & text.size,
      Paint()..color = Color.from(alpha: a, red: 0, green: 0, blue: 0),
    );
    text.paint(canvas, at);
    canvas.restore();
  }

  void _paintNames(Canvas canvas, CloudyChartMarks marks, double there) {
    final names = _names[marks];
    if (names == null) return;
    for (var number = marks.from.floor(); number <= marks.to.ceil(); number++) {
      final label = marks.label(number);
      if (label == null || label.isEmpty || !names.has(number)) continue;
      final outside = math.max(marks.from - number, number - marks.to);
      final name = _nameOf(names, label);
      _paintText(
        canvas,
        name,
        Offset(
          _nameAt(marks.along(number.toDouble()), name.width),
          _laid.names,
        ),
        there * (1 - outside.clamp(0.0, 1.0)),
      );
    }
  }

  // The marks that come in and go out do so at the edges of the chart.
  void _within(Canvas canvas, CloudyChartMarks marks, VoidCallback draw) {
    if (!marks.travels) return draw();
    final box = _marksBox;
    canvas
      ..save()
      ..clipRect(
        Rect.fromLTRB(box.left, box.top - 8, box.right, box.bottom + 8),
      );
    draw();
    canvas.restore();
  }

  void _paintLines(
    Canvas canvas,
    CloudyChartMarks marks,
    double there, {
    required bool current,
  }) {
    final box = _marksBox;
    final base = _base;
    Offset place(double x, double height) =>
        Offset(_x(marks.along(x)), _y(height));
    final held = current
        ? (_plot.cursor?.held.value ?? 0).clamp(0.0, 1.0)
        : 0.0;
    // The marks on their way out keep the dot where they end.
    final cursor = (current ? _plot.cursor?.at() : null) ?? marks.to;
    final runs = marks.runs.values.toList();
    final curves = [for (final run in runs) _curves(run, marks, base)];
    final read = _x(marks.along(cursor));
    // Many values close to each other would run into one band.
    final thick = marks.pitch * box.width < 4 ? 1.5 : _line;
    if (held > 0) {
      final ink = _plot.inks.words;
      canvas.drawLine(
        Offset(read, box.top),
        Offset(read, box.bottom),
        Paint()
          ..color = ink.withValues(alpha: ink.a * 0.4 * held)
          ..strokeWidth = 1.5,
      );
    }
    _within(canvas, marks, () {
      for (final (i, run) in runs.indexed) {
        final seen = run.seen * there;
        if (seen == 0) continue;
        final ink = _plot.inks.series[run.index];
        // Only a line that is alone fills what lies under it.
        final alone = runs
            .where((other) => other != run)
            .fold<double>(1, (alone, other) => alone * (1 - other.seen));
        for (final curve in curves[i]) {
          final path = curve.path(place);
          if (alone > 0 && curve.heights.length > 1) {
            canvas.drawPath(
              curve.under(path, place, floor: base),
              Paint()..shader = cloudyUnderLine(box, ink, seen: alone * seen),
            );
          }
          void stroke(double strength) {
            final paint = Paint()
              ..color = ink.withValues(alpha: seen * strength)
              ..strokeWidth = thick
              ..strokeCap = StrokeCap.round
              ..strokeJoin = StrokeJoin.round
              ..style = PaintingStyle.stroke;
            if (curve.heights.length > 1) {
              canvas.drawPath(path, paint);
            } else {
              // A value between two gaps is a point.
              canvas.drawCircle(
                place(curve.first.toDouble(), curve.heights.first),
                _line,
                paint..style = PaintingStyle.fill,
              );
            }
          }

          if (held == 0) {
            stroke(1);
          } else {
            // What comes after the finger steps back.
            for (final (from, to, strength) in [
              (box.left - 8, read, _rtl ? _paled(held) : 1.0),
              (read, box.right + 8, _rtl ? 1.0 : _paled(held)),
            ]) {
              canvas
                ..save()
                ..clipRect(
                  Rect.fromLTRB(from, box.top - 8, to, box.bottom + 8),
                );
              stroke(strength);
              canvas.restore();
            }
          }
        }
      }
    });
    for (final (i, run) in runs.indexed) {
      final seen = run.seen * there;
      if (seen == 0) continue;
      final at = cursor.clamp(
        run.start.toDouble(),
        math.max(run.start, run.start + run.length - 1).toDouble(),
      );
      final height = curves[i]
          .map((curve) => curve.at(at))
          .nonNulls
          .firstOrNull;
      if (height == null) continue;
      final centre = place(at, height);
      final ink = _plot.inks.series[run.index];
      final radius = _dot + 1.5 * held;
      canvas
        ..drawCircle(
          centre,
          radius + _ring,
          Paint()..color = _plot.inks.ground.withValues(alpha: seen),
        )
        ..drawCircle(
          centre,
          radius,
          Paint()..color = ink.withValues(alpha: seen),
        );
    }
  }

  static double _paled(double held) => 1 - (1 - _after) * held;

  // The unbroken stretches of a series, each mark as far up as it has risen.
  static List<CloudyChartCurve> _curves(
    CloudyChartRun run,
    CloudyChartMarks marks,
    double base,
  ) {
    final curves = <CloudyChartCurve>[];
    var heights = <double>[];
    void close(int next) {
      if (heights.isEmpty) return;
      curves.add(CloudyChartCurve(next - heights.length, heights));
      heights = [];
    }

    final end = run.start + run.length;
    for (var number = run.start; number < end; number++) {
      final height = run.height(number);
      if (height == null) {
        close(number);
      } else {
        heights.add(base + (height - base) * marks.rise(number));
      }
    }
    close(end);
    return curves;
  }

  // How much of its share of the chart a sample's bars fill.
  static const double _filled = 0.68;

  // A bar from [from] to [to], [wide] wide, round at its free end.
  RRect _bar(double middle, double wide, double from, double to) {
    var (top, bottom) = (_y(math.max(from, to)), _y(math.min(from, to)));
    // A value of nothing is still a value.
    if (bottom - top < 2) to < from ? bottom = top + 2 : top = bottom - 2;
    final round = Radius.circular(
      math.min(5, math.min(wide / 2, bottom - top)),
    );
    return RRect.fromRectAndCorners(
      Rect.fromLTRB(middle - wide / 2, top, middle + wide / 2, bottom),
      topLeft: to < from ? Radius.zero : round,
      topRight: to < from ? Radius.zero : round,
      bottomLeft: to < from ? round : Radius.zero,
      bottomRight: to < from ? round : Radius.zero,
    );
  }

  void _paintBars(
    Canvas canvas,
    CloudyChartMarks marks,
    double there, {
    required bool current,
  }) {
    final base = _base;
    final cursor = current ? _plot.cursor : null;
    final whole = _marksBox.width / (marks.to - marks.from + 1);
    _within(canvas, marks, () {
      for (final run in marks.runs.values) {
        final seen = run.seen * there;
        if (seen == 0) continue;
        final ink = _plot.inks.series[run.index];
        final share = math.min(whole * _filled, 40 * run.of) / run.of;
        final wide = math.max<double>(
          1,
          share - (run.of > 1.5 ? CloudySpace.cut : 0),
        );
        final side = _rtl ? -1 : 1;
        final end = run.start + run.length;
        for (var number = run.start; number < end; number++) {
          final height = run.height(number);
          if (height == null) continue;
          // The one that is read is whole, the others step back.
          final light =
              cursor?.light(number) ?? (number == marks.last ? 1.0 : 0.0);
          canvas.drawRRect(
            _bar(
              _x(marks.along(number.toDouble())) +
                  side * (run.slot + 0.5 - run.of / 2) * share,
              wide,
              base,
              base + (height - base) * marks.rise(number),
            ),
            Paint()
              ..color = ink.withValues(
                alpha: seen * (_pale + (1 - _pale) * light),
              ),
          );
        }
      }
    });
  }
}
