// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// Where the marks of a chart stand, and how they get to where they are to be.
// Every value has a number that it keeps for as long as it is known, and the
// chart looks at a stretch of those numbers: when a value arrives, the stretch
// moves on and nothing in it is drawn anew. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/springs.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart';

/// Which mark a series draws.
enum CloudyChartVariant {
  /// A line through the values, for how something moves.
  line,

  /// A bar for each value, for amounts that stand beside each other.
  bar,
}

/// One series: its values on their way, whether it is seen, and its place among
/// the bars of one sample.
class CloudyChartRun {
  /// A series with no values yet, the [index]th of [count].
  CloudyChartRun(this._vsync, this._clock, {required this.index, int count = 1})
    : _slot = CloudySpring(_clock, index.toDouble()),
      _of = CloudySpring(_clock, count.toDouble());

  final TickerProvider _vsync;
  final CloudySpringClock _clock;
  final CloudySpring _slot;
  final CloudySpring _of;
  CloudyGlide? _seen;

  // The number of the first mark, and the marks; null where there is no value.
  int _start = 0;
  List<CloudySpring?> _marks = [];

  /// Its place among the series, which picks its colour.
  int index;

  /// The number of its first value.
  int get start => _start;

  /// How many values it knows.
  int get length => _marks.length;

  /// How high value [number] stands now, from 0 at the floor to 1 at the top;
  /// null where there is none.
  double? height(int number) {
    final i = number - _start;
    return i < 0 || i >= _marks.length ? null : _marks[i]?.value;
  }

  /// Its place among the bars of a sample now, and how many share it.
  double get slot => _slot.value;

  /// See [slot].
  double get of => _of.value;

  /// How much of it is seen now.
  double get seen => (_seen?.value ?? 1).clamp(0.0, 1.0);

  /// Whether it is out of sight for good.
  bool get gone => _seen != null && _seen!.goal == 0 && !_seen!.moving;

  /// Heads for [shares], the first of them number [first].
  void head(
    List<double?> shares, {
    required int first,
    required int count,
    required bool still,
  }) {
    void send(CloudySpring spring, double to) =>
        still ? spring.hold(to) : spring.go(to);
    if (_marks.isEmpty) _start = first;
    if (first < _start) {
      _marks = [...List.filled(_start - first, null), ..._marks];
      _start = first;
    }
    for (final (i, share) in shares.indexed) {
      final at = first + i - _start;
      while (at >= _marks.length) {
        _marks.add(null);
      }
      final mark = _marks[at];
      if (share == null || mark == null) {
        mark?.hold(mark.goal);
        _marks[at] = share == null ? null : CloudySpring(_clock, share);
      } else {
        send(mark, share);
      }
    }
    send(_slot, index.toDouble());
    send(_of, count.toDouble());
  }

  /// Forgets the values outside [first] to [last].
  void trim(int first, int last) {
    final from = (first - _start).clamp(0, _marks.length);
    final to = (last + 1 - _start).clamp(from, _marks.length);
    if (from == 0 && to == _marks.length) return;
    _marks = _marks.sublist(from, to);
    _start += from;
  }

  /// Shows it or takes it out of sight; one that is new comes [from] nothing.
  void show(BuildContext context, {required bool on, double from = 1}) {
    if (on && _seen == null && from == 1) return;
    (_seen ??= CloudyGlide(
      vsync: _vsync,
      value: from,
    )..addListener(_changed)).go(context, on ? 1 : 0, moves: false);
  }

  VoidCallback? _tell;
  void _changed() => _tell?.call();

  void _dispose() {
    for (final spring in [..._marks, _slot, _of]) {
      spring?.hold(spring.goal);
    }
    _seen?.dispose();
  }
}

/// All the marks over one stretch of samples. A chart that changes to samples
/// of another kind gets new ones, and the old ones sink.
class CloudyChartMarks extends ChangeNotifier {
  /// Marks for the samples called `labels`, drawn as [variant]; they stand once
  /// [entrance] has run.
  CloudyChartMarks(
    TickerProvider vsync, {
    required this.variant,
    required this._labels,
    this.replaces = false,
  }) : _vsync = vsync,
       clock = CloudySpringClock(vsync),
       entrance = CloudyGlide(vsync: vsync) {
    clock.addListener(_moved);
    entrance.addListener(notifyListeners);
    final (from, to) = _stretch;
    _from = CloudySpring(clock, from);
    _to = CloudySpring(clock, to);
  }

  final TickerProvider _vsync;

  /// What all of its springs run on.
  final CloudySpringClock clock;

  /// How far the marks have come up.
  final CloudyGlide entrance;

  /// Lines or bars.
  final CloudyChartVariant variant;

  /// Whether other marks go for these or come for them: the names of the
  /// samples then wait for each other. Else they are there from the start.
  bool replaces;

  /// How much of the names of its samples is seen.
  double get named => replaces ? (2 * entrance.value - 1).clamp(0.0, 1.0) : 1;

  /// The series by name: one that changes its place keeps its marks, and one
  /// that left stays until it is out of sight.
  final Map<String, CloudyChartRun> runs = {};

  late final CloudySpring _from;
  late final CloudySpring _to;
  List<String> _labels;
  final Map<int, String> _names = {};
  int _first = 0;

  /// The number of the first sample there is.
  int get first => _first;

  /// The number of the last one.
  int get last => _first + _labels.length - 1;

  /// How many samples there are.
  int get length => _labels.length;

  /// What sample [number] is called, one on its way out included.
  String? label(int number) => number < _first || number > last
      ? _names[number]
      : _labels[number - _first];

  /// The first number the chart shows now, and the last.
  double get from => _from.value;

  /// See [from].
  double get to => _to.value;

  /// Whether the stretch it shows is on its way.
  bool get travels => _from.moving || _to.moving;

  // A line of one value ends at the right as every other one does.
  (double, double) get _stretch => (
    _labels.length == 1 && variant == CloudyChartVariant.line
        ? _first - 1
        : _first.toDouble(),
    last.toDouble(),
  );

  /// How far along the chart [number] stands, from 0 to 1.
  double along(double number) => variant == CloudyChartVariant.line
      ? (number - from) / (to - from)
      : (number - from + 0.5) / (to - from + 1);

  /// The width of one sample as a share of the chart, once it stands.
  double get pitch => variant == CloudyChartVariant.line
      ? 1 / (_to.goal - _from.goal)
      : 1 / length;

  /// The sample nearest to [share] of the way along the chart.
  int nearest(double share) {
    final at = variant == CloudyChartVariant.line
        ? _from.goal + share * (_to.goal - _from.goal)
        : _from.goal - 0.5 + share * length;
    return (at.round() - _first).clamp(0, length - 1);
  }

  /// How far the mark of [number] has risen.
  double rise(int number) {
    final way = entrance.value;
    if (still) return 1;
    if (variant == CloudyChartVariant.line) return way;
    // One bar after the other, all from the sixth on together.
    final turn = math.min(number - _first, 5).clamp(0, 5);
    return (way * (1 + 5 * _apart) - turn * _apart).clamp(0.0, 1.0);
  }

  static const double _apart = 0.12;

  /// Whether nothing may travel: the marks stand and only fade.
  bool still = false;

  /// How many samples [labels] has moved on from what it shows: the first ones
  /// are gone, and new ones came at the end. Null when they are others.
  int? _movedOn(List<String> labels) {
    if (listEquals(labels, _labels)) return 0;
    bool runsOn(List<String> old, List<String> now, int by) {
      final shared = math.min(old.length - by, now.length);
      for (var i = 0; i < shared; i++) {
        if (old[by + i] != now[i]) return false;
      }
      return true;
    }

    for (var by = 0; by < _labels.length; by++) {
      if (runsOn(_labels, labels, by)) return by;
    }
    for (var by = 1; by < labels.length; by++) {
      if (runsOn(labels, _labels, by)) return -by;
    }
    return null;
  }

  /// Whether it can go over into [labels] drawn as [variant].
  bool takes(CloudyChartVariant variant, List<String> labels) =>
      variant == this.variant && _movedOn(labels) != null;

  /// Heads for [series], each with its name, its shares of the height and
  /// whether it is seen.
  void head(
    BuildContext context,
    List<String> labels,
    List<({String name, List<double?> shares, bool on})> series,
  ) {
    still = cloudyReduceMotion(context);
    final by = _movedOn(labels)!;
    for (var number = _first; number <= last; number++) {
      _names[number] = _labels[number - _first];
    }
    _first += by;
    _labels = labels;
    final (from, to) = _stretch;
    for (final (spring, to) in [(_from, from), (_to, to)]) {
      still ? spring.hold(to) : spring.go(to);
    }
    final fresh = runs.isEmpty;
    for (final (i, (:name, :shares, :on)) in series.indexed) {
      final had = runs[name];
      runs[name] ??= CloudyChartRun(
        _vsync,
        clock,
        index: i,
        count: series.length,
      ).._tell = notifyListeners;
      runs[name]!
        ..index = i
        ..head(shares, first: _first, count: series.length, still: still)
        // One that joins the others comes up beside them.
        ..show(context, on: on, from: had != null || fresh ? 1 : 0);
    }
    for (final MapEntry(key: name, value: run) in runs.entries) {
      if (!series.any((one) => one.name == name)) run.show(context, on: false);
    }
    if (!travels) _trim();
    notifyListeners();
  }

  void _trim() {
    _names.clear();
    for (final run in runs.values) {
      run.trim(_first, last);
    }
  }

  void _moved() {
    if (!travels && _names.isNotEmpty) _trim();
    notifyListeners();
  }

  /// Forgets the series that are out of sight and not among [names].
  void tidy(Set<String> names) => runs.removeWhere((name, run) {
    if (names.contains(name) || !run.gone) return false;
    run._dispose();
    return true;
  });

  @override
  void dispose() {
    for (final run in runs.values) {
      run._dispose();
    }
    entrance.dispose();
    clock.dispose();
    super.dispose();
  }
}

/// What fills the place under a line in [box]: its [ink], [seen] so far, going
/// out toward the floor.
Shader cloudyUnderLine(Rect box, Color ink, {double seen = 1}) =>
    LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        ink.withValues(alpha: 0.24 * seen),
        ink.withValues(alpha: 0.04 * seen),
      ],
    ).createShader(box);

/// The curve through heights that stand one apart. Between two values it never
/// goes above the higher or under the lower one.
class CloudyChartCurve {
  /// The curve through [heights], the first of them at [first].
  CloudyChartCurve(this.first, this.heights) : _along = null;

  /// The curve through heights that stand wherever their points do, from start
  /// to end.
  CloudyChartCurve.through(List<Offset> points)
    : first = 0,
      heights = [for (final point in points) point.dy],
      _along = [for (final point in points) point.dx];

  /// Where it begins.
  final int first;

  /// What it goes through.
  final List<double> heights;

  final List<double>? _along;

  /// Where it ends.
  int get last => first + heights.length - 1;

  double _x(int i) => _along?[i] ?? (first + i).toDouble();

  late final List<double> _slopes = () {
    final n = heights.length;
    if (n < 2) return List<double>.filled(n, 0);
    double wide(int i) => _x(i + 1) - _x(i);
    double step(int i) =>
        wide(i) <= 0 ? 0 : (heights[i + 1] - heights[i]) / wide(i);
    // The harmonic mean of both sides, the shorter one counting more, and level
    // at a turn.
    double between(int i) {
      final (a, b) = (step(i - 1), step(i));
      if (a * b <= 0) return 0;
      final (before, after) = (wide(i - 1), wide(i));
      final (ofA, ofB) = (before + 2 * after, 2 * before + after);
      return (ofA + ofB) / (ofA / a + ofB / b);
    }

    return [step(0), for (var i = 1; i < n - 1; i++) between(i), step(n - 2)];
  }();

  /// How high it is at [x]; null beside it.
  double? at(double x) {
    if (x < first || x > last) return null;
    final i = math.min(x.floor() - first, math.max(0, heights.length - 2));
    if (heights.length == 1) return heights.first;
    final t = x - first - i;
    final (t2, t3) = (t * t, t * t * t);
    return heights[i] * (2 * t3 - 3 * t2 + 1) +
        _slopes[i] * (t3 - 2 * t2 + t) +
        heights[i + 1] * (3 * t2 - 2 * t3) +
        _slopes[i + 1] * (t3 - t2);
  }

  /// It as a path; [place] says where a point of it lies.
  Path path(Offset Function(double x, double height) place) {
    final start = place(_x(0), heights.first);
    final path = Path()..moveTo(start.dx, start.dy);
    for (var i = 0; i < heights.length - 1; i++) {
      final x = _x(i);
      final third = (_x(i + 1) - x) / 3;
      final a = place(x + third, heights[i] + _slopes[i] * third);
      final b = place(x + 2 * third, heights[i + 1] - _slopes[i + 1] * third);
      final end = place(_x(i + 1), heights[i + 1]);
      path.cubicTo(a.dx, a.dy, b.dx, b.dy, end.dx, end.dy);
    }
    return path;
  }

  /// What lies between [path] and the [floor].
  Path under(
    Path path,
    Offset Function(double x, double height) place, {
    required double floor,
  }) {
    final end = place(_x(heights.length - 1), floor);
    final start = place(_x(0), floor);
    return Path.from(path)
      ..lineTo(end.dx, end.dy)
      ..lineTo(start.dx, start.dy)
      ..close();
  }
}
