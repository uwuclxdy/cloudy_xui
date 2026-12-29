// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The chart: where something stands and where it goes. The last value is
// written over the drawing, and a finger on it writes any other one there,
// where no finger hides it.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/src/callout.dart';
import 'package:cloudy_xui/src/chart_marks.dart';
import 'package:cloudy_xui/src/chart_plot.dart';
import 'package:cloudy_xui/src/comings.dart';
import 'package:cloudy_xui/src/empty_state.dart';
import 'package:cloudy_xui/src/first_sight.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/haptics.dart';
import 'package:cloudy_xui/src/hit_area.dart' show CloudyReadingOrder;
import 'package:cloudy_xui/src/letters.dart';
import 'package:cloudy_xui/src/lights.dart';
import 'package:cloudy_xui/src/loading_swap.dart';
import 'package:cloudy_xui/src/oklab.dart';
import 'package:cloudy_xui/src/press.dart' show cloudyFocusRing;
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/skeleton.dart';
import 'package:cloudy_xui/src/springs.dart';
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:cloudy_xui/src/words.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

export 'package:cloudy_xui/src/chart_marks.dart' show CloudyChartVariant;

/// What the values over a chart say of their series.
enum CloudyChartLegend {
  /// Only the values, for one series under a name of the app's own.
  none,

  /// The name of each series over its value.
  key,

  /// The same, and a tap on one takes its series out of the chart and brings it
  /// back.
  toggle,
}

/// One series: its name and one value for each sample. Its colour is the
/// palette's at its place in [CloudyChart.series].
@immutable
class CloudyChartSeries {
  /// Constructs a series.
  const CloudyChartSeries({
    required this.name,
    required this.values,
    this.format,
  });

  /// What it is called. It is known by its name: one with another name is
  /// another series. No two in a chart share one.
  final String name;

  /// One value for each of [CloudyChart.xLabels]; null where nothing was
  /// measured, which leaves a gap.
  final List<double?> values;

  /// Writes a value of this series over the chart; null writes it as the axis
  /// does.
  final String Function(double value)? format;
}

/// What the height of a chart stands for.
@immutable
class CloudyChartAxis {
  /// Constructs the axis.
  const CloudyChartAxis({
    required this.min,
    required this.max,
    this.title,
    this.format = _oneDecimal,
  });

  /// The value at the floor.
  final double min;

  /// The value at the top.
  final double max;

  /// What the numbers count, over their column. Leave it out where the page
  /// says so already.
  final String? title;

  /// Writes a number beside its line and, for a series without a way of its
  /// own, a value over the chart.
  final String Function(double value) format;

  static String _oneDecimal(double value) => value.toStringAsFixed(1);
}

/// Where something stands and where it goes: requests a day, tokens an hour.
///
/// ```dart
/// CloudyBlockRow(
///   child: CloudyChart(
///     semanticLabel: 'Requests served, four days',
///     xLabels: const ['Mar 03', 'Mar 04', 'Mar 05', 'Mar 06'],
///     yAxis: CloudyChartAxis(
///       min: 0,
///       max: 40,
///       format: (value) => '${value.round()}k',
///     ),
///     series: const [
///       CloudyChartSeries(name: 'Requests', values: [18.2, 22, 15.4, 34.6]),
///     ],
///   ),
/// )
/// ```
///
/// The last value stands over the drawing. A finger that rests on the drawing
/// or moves along it writes the value under it there instead, with a tick at
/// each, and lets go again; a list round the chart still scrolls under a finger
/// that moves up or down. The arrow keys, a mouse and a screen reader reach
/// every value too.
///
/// It draws itself once, when it is first seen. Values that change glide to
/// their new places, and values that arrive at the end push the others on, as
/// long as the samples that stay keep their labels. It has no ground of its
/// own: give it a part of a block.
class CloudyChart extends StatefulWidget {
  /// Constructs a chart.
  const CloudyChart({
    required this.semanticLabel,
    required this.xLabels,
    required this.yAxis,
    super.key,
    this.series = const [],
    this.variant = CloudyChartVariant.line,
    this.xTitle,
    this.aspectRatio = 2,
    this.legend = CloudyChartLegend.none,
    this.loading,
    this.error,
    this.errorActions = const [],
    this.emptyMessage,
    this.emptyState,
    // PLACEHOLDER(copy)
    this.noValue = 'no value',
  });

  /// What the chart shows, for a screen reader.
  final String semanticLabel;

  /// What each sample is called, first to last. As many stand under the chart
  /// as have room, the last one always.
  final List<String> xLabels;

  /// What the height stands for.
  final CloudyChartAxis yAxis;

  /// Up to four series, in the order of the palette's colours.
  final List<CloudyChartSeries> series;

  /// Lines or bars.
  final CloudyChartVariant variant;

  /// What the samples count, under their labels.
  final String? xTitle;

  /// The chart's width over the height of its marks.
  final double aspectRatio;

  /// What the values over the chart say of their series.
  final CloudyChartLegend legend;

  /// Non-null while the values are read: what a screen reader says for the
  /// wait. A still shape of the chart holds the place, and the chart crosses
  /// over it.
  final String? loading;

  /// Non-null when they could not be read: what went wrong, in the place of
  /// the chart.
  final ({String title, String body})? error;

  /// What can be done about the [error]: a `CloudyButton` that tries again.
  final List<Widget> errorActions;

  /// The one line of a chart with no values.
  final String? emptyMessage;

  /// An empty state with a way out, in place of [emptyMessage].
  final CloudyEmptyState? emptyState;

  /// What a screen reader says for a sample without a value.
  final String noValue;

  @override
  State<CloudyChart> createState() => _CloudyChartState();
}

enum _Status { data, loading, error, empty }

/// What is read by hand: the sample, and a number that changes with every
/// reading, so that a value that is only passed is written at once and one that
/// is let go of crosses over.
typedef _Reading = ({int? sample, int turn, bool aloud});

class _CloudyChartState extends State<CloudyChart>
    with TickerProviderStateMixin {
  final GlobalKey _drawing = GlobalKey(debugLabel: 'CloudyChart drawing');
  final FocusNode _focus = FocusNode(debugLabel: 'CloudyChart');
  final Set<String> _off = {};
  final List<CloudyChartMarks> _sinking = [];
  CloudyChartMarks? _marks;
  Map<String, String> _widest = const {};
  bool _seen = false;

  late final CloudyGlide _held = CloudyGlide(vsync: this);
  late final CloudySpringClock _hand = CloudySpringClock(this)
    ..addListener(_wentHome);
  late final CloudySpring _at = CloudySpring(_hand, 0);

  /// Whether the mark stands at the last value and moves with it.
  bool _home = true;

  /// The light on the bar that is read.
  late final CloudyLights _lights = CloudyLights(_hand);
  final ValueNotifier<_Reading> _reading = ValueNotifier((
    sample: null,
    turn: 0,
    aloud: true,
  ));
  Timer? _lingers;

  int get _samples => widget.xLabels.length;

  _Status get _status {
    if (widget.loading != null) return _Status.loading;
    if (widget.error != null) return _Status.error;
    if (_samples == 0 || widget.series.isEmpty) return _Status.empty;
    return _Status.data;
  }

  @override
  void initState() {
    super.initState();
    _focus.addListener(_focused);
    FocusManager.instance.addHighlightModeListener(_highlighted);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _check();
    _head();
  }

  @override
  void didUpdateWidget(CloudyChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    _check();
    _off.removeWhere((name) => !widget.series.any((s) => s.name == name));
    _head();
  }

  @override
  void dispose() {
    FocusManager.instance.removeHighlightModeListener(_highlighted);
    _lingers?.cancel();
    _focus.dispose();
    _reading.dispose();
    _held.dispose();
    _hand.dispose();
    for (final marks in [?_marks, ..._sinking]) {
      marks.dispose();
    }
    super.dispose();
  }

  // What an app hands in, before any of it is laid out: a number that is none
  // would take a whole line away without a word, and a series that is too short
  // would throw under a finger.
  void _check() {
    final cap = CloudyTokens.of(context).palette.chartSeries.length;
    final CloudyChart(:series, :yAxis) = widget;
    if (series.length > cap) {
      throw ArgumentError(
        'CloudyChart: ${series.length} series, past the cap of $cap; '
        'drop or merge one',
      );
    }
    for (final (bound, value) in [('min', yAxis.min), ('max', yAxis.max)]) {
      if (value.isFinite) continue;
      throw ArgumentError(
        'CloudyChart: yAxis.$bound is $value; pass finite axis bounds',
      );
    }
    final names = <String>{};
    for (final CloudyChartSeries(:name, :values) in series) {
      if (!names.add(name)) {
        throw ArgumentError(
          'CloudyChart: two series are named ${_quote(name)}; '
          'a series is known by its name, so make them unique',
        );
      }
      if (values.length != _samples) {
        throw ArgumentError(
          'CloudyChart: series ${_quote(name)} has ${values.length} values '
          'for $_samples x labels; pass one value per x label',
        );
      }
      for (final (i, value) in values.indexed) {
        if (value?.isFinite ?? true) continue;
        throw ArgumentError(
          'CloudyChart: series ${_quote(name)} value $i is $value; '
          'pass a finite number, or null for a gap',
        );
      }
    }
  }

  static String _quote(String name) =>
      "'${name.replaceAll(r'\', r'\\').replaceAll("'", r"\'")}'";

  double _share(double value) {
    final CloudyChartAxis(:min, :max) = widget.yAxis;
    return max == min ? 0 : (value - min) / (max - min);
  }

  // Sends the marks to where the values have them.
  void _head() {
    if (_status != _Status.data) return _letGo();
    final CloudyChart(:variant, :xLabels, :series) = widget;
    final before = _marks;
    final others = before == null || !before.takes(variant, xLabels);
    if (others) {
      if (before != null) {
        _sinking.add(before..replaces = true);
        before.entrance.go(context, 0, spring: CloudyMotion.page, moves: false);
      }
      // Turned round half way, it goes on with the marks that still sink.
      final again = _sinking
          .where((marks) => marks != before && marks.takes(variant, xLabels))
          .firstOrNull;
      _sinking.remove(again);
      _marks =
          again ??
          (CloudyChartMarks(
            this,
            variant: variant,
            labels: xLabels,
            replaces: _seen,
          )..addListener(_tidy));
      _letGo();
      _home = true;
      if (_seen) _draw();
    }
    final marks = _marks!
      ..head(context, xLabels, [
        for (final CloudyChartSeries(:name, :values) in series)
          (
            name: name,
            shares: [
              for (final value in values)
                if (value == null) null else _share(value),
            ],
            on: !_off.contains(name),
          ),
      ]);
    _widest = {
      for (final one in series)
        one.name: [for (var i = 0; i < _samples; i++) _write(one, i)]
            .reduce((a, b) => b.length > a.length ? b : a),
    };
    final sample = _reading.value.sample;
    if (sample != null && sample >= _samples) return _letGo();
    final number = marks.first + (sample ?? _last);
    if (!_home) _goTo(number);
    others ? _lights.hold({number}) : _lights.go({number});
  }

  void _draw() =>
      _marks!.entrance.go(context, 1, spring: CloudyMotion.page, moves: false);

  void _onSeen() {
    if (_seen || _status != _Status.data) return;
    setState(() => _seen = true);
    _draw();
  }

  // Lets go of what is out of sight.
  void _tidy() {
    bool sunk(CloudyChartMarks marks) =>
        marks.entrance.goal == 0 && !marks.entrance.moving;
    final names = {for (final series in widget.series) series.name};
    final runs = _marks!.runs.entries;
    if (!_sinking.any(sunk) &&
        !runs.any((run) => run.value.gone && !names.contains(run.key))) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _marks!.tidy({for (final series in widget.series) series.name});
      final gone = _sinking.where(sunk).toList();
      if (gone.isEmpty) return;
      setState(() => gone.forEach(_sinking.remove));
      WidgetsBinding.instance.addPostFrameCallback((_) {
        for (final marks in gone) {
          marks.dispose();
        }
      });
    });
  }

  Iterable<CloudyChartSeries> get _shown =>
      widget.series.where((series) => !_off.contains(series.name));

  // The last sample that has a value.
  int get _last {
    for (var i = _samples - 1; i >= 0; i--) {
      if (_shown.any((series) => series.values[i] != null)) return i;
    }
    return _samples - 1;
  }

  double _cursor() {
    final marks = _marks!;
    return _home ? marks.to - (_samples - 1 - _last) : _at.value;
  }

  // How far a finger moves in a frame, in px: samples closer than this stand
  // under the finger.
  static const double _fingerWay = 16;

  void _goTo(int number, [SpringDescription spring = CloudyMotion.travel]) {
    final way = (number - _at.value).abs() * (_plot?.step ?? 0);
    // Where the samples stand closer than a finger moves in a frame, the mark
    // stands under the finger.
    if (cloudyReduceMotion(context) ||
        (spring == CloudyMotion.fingerDown && way < _fingerWay)) {
      _at.hold(number.toDouble());
      _plot?.markNeedsPaint();
    } else {
      _at.go(number.toDouble(), spring: spring);
    }
  }

  void _wentHome() {
    if (_reading.value.sample == null && !_at.moving) _home = true;
  }

  RenderCloudyChartPlot? get _plot =>
      _drawing.currentContext?.findRenderObject() as RenderCloudyChartPlot?;

  // Reads [sample]; a finger that comes over another one feels it.
  void _read(int sample, {bool feels = false, bool aloud = true}) {
    _lingers?.cancel();
    final before = _reading.value;
    if (before.sample == sample && before.aloud == aloud) return;
    if (feels && (_plot?.ticks(before.sample, sample) ?? false)) {
      cloudySelectionTick(context);
    }
    if (_home) {
      _at.hold(_cursor());
      _home = false;
    }
    _reading.value = (sample: sample, turn: before.turn + 1, aloud: aloud);
    final number = _marks!.first + sample;
    _goTo(number, CloudyMotion.fingerDown);
    _lights.go({number}, spring: CloudyMotion.fingerDown);
    if (_held.goal != 1) {
      _held.go(context, 1, spring: CloudyMotion.fingerDown, moves: false);
    }
  }

  void _letGo() {
    _lingers?.cancel();
    final (:sample, :turn, aloud: _) = _reading.value;
    if (sample == null) return;
    cloudyOutOfBuild(() {
      if (!mounted || _reading.value.turn != turn) return;
      _reading.value = (sample: null, turn: turn, aloud: true);
      _held.go(context, 0, moves: false);
      if (_marks case final marks? when !_home) {
        final number = marks.first + _last;
        _goTo(number);
        _lights.go({number});
        _wentHome();
      }
    });
  }

  void _finger(Offset at) {
    if (_plot case final plot? when _status == _Status.data) {
      _read(plot.sampleAt(at.dx), feels: true);
    }
  }

  void _tapped(TapUpDetails tap) {
    _finger(tap.localPosition);
    _lingers = Timer(CloudyMotion.reopen, _letGo);
  }

  void _hovered(PointerHoverEvent event) {
    // A browser hovers where a finger has just left, and nothing tells when
    // that ends.
    if (event.kind != PointerDeviceKind.mouse) return;
    if (_plot case final plot?) _read(plot.sampleAt(event.localPosition.dx));
  }

  void _focused() {
    if (!_focus.hasFocus) _letGo();
    if (mounted) setState(() {});
  }

  void _highlighted(FocusHighlightMode mode) {
    if (mounted) setState(() {});
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final at = _reading.value.sample;
    final on = Directionality.of(context) == TextDirection.ltr ? 1 : -1;
    final by = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowRight => on,
      LogicalKeyboardKey.arrowLeft => -on,
      _ => 0,
    };
    if (by == 0) return KeyEventResult.ignored;
    _step(by, at: at);
    return KeyEventResult.handled;
  }

  void _step(int by, {required int? at, bool aloud = true}) => _read(
    at == null ? (by > 0 ? 0 : _samples - 1) : (at + by).clamp(0, _samples - 1),
    aloud: aloud,
  );

  void _toggle(String name) {
    cloudySelectionTick(context);
    setState(() {
      if (!_off.remove(name)) _off.add(name);
    });
    _head();
  }

  String _write(CloudyChartSeries series, int sample, {String none = '–'}) =>
      switch (series.values[sample]) {
        null => none,
        final value => (series.format ?? widget.yAxis.format)(value),
      };

  // What a screen reader says for a sample: its label, then each series.
  String _say(int sample) {
    final values = [
      for (final series in _shown)
        '${series.name} ${_write(series, sample, none: widget.noValue)}',
    ];
    final label = widget.xLabels[sample];
    return values.isEmpty ? label : '$label: ${values.join(', ')}';
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final status = _status;
    return CloudyLoadingSwap(
      semanticLabel: widget.loading,
      waiting: _waiting(p),
      child: status == _Status.loading
          ? null
          : CloudySwap(
              state: status,
              room: CloudySwapRoom.glides,
              child: switch (status) {
                _Status.data => _chart(p),
                _ => _instead(p, status),
              },
            ),
    );
  }

  CloudyChartPlot _plotted(
    CloudyPalette p,
    CloudyChartScene scene, {
    Key? key,
    CloudyChartCursor? cursor,
    ValueListenable<double>? shown,
  }) => CloudyChartPlot(
    key: key,
    scene: scene,
    vsync: this,
    variant: widget.variant,
    lowest: widget.yAxis.min,
    highest: widget.yAxis.max,
    format: widget.yAxis.format,
    title: widget.yAxis.title,
    along: widget.xTitle,
    aspect: widget.aspectRatio,
    marks: scene == CloudyChartScene.marks ? _marks : null,
    sinking: scene == CloudyChartScene.marks ? [..._sinking] : const [],
    cursor: cursor,
    shown: shown,
    inks: CloudyChartInks(
      series: p.chartSeries,
      words: p.text4,
      floor: p.surface3,
      level: p.line,
      ground: CloudyGround.under(context, p),
      waiting: p.text4.withValues(alpha: 0.14),
    ),
  );

  static const SizedBox _gap = SizedBox(height: CloudySpace.part);

  bool get _alone => widget.series.length < 2;

  Widget _waiting(CloudyPalette p) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const CloudySkeleton.line(width: 52),
      CloudySkeleton.line(
        width: 96,
        style: _alone ? CloudyType.figure : CloudyType.strong,
      ),
      _gap,
      Builder(
        builder: (context) => _plotted(
          p,
          CloudyChartScene.waiting,
          shown: CloudySkeletonFade.maybeOf(context),
        ),
      ),
    ],
  );

  // A chart that has nothing to draw keeps the room of one that has.
  Widget _instead(CloudyPalette p, _Status status) {
    final CloudyChart(:error, :emptyState, :emptyMessage) = widget;
    final says = status == _Status.error
        ? CloudyCallout(
            variant: CloudyCalloutVariant.danger,
            title: error!.title,
            body: error.body,
            actions: widget.errorActions,
          )
        : emptyState ??
              (emptyMessage == null
                  ? null
                  : Text(
                      emptyMessage,
                      textAlign: TextAlign.center,
                      style: CloudyType.note.copyWith(color: p.text4),
                    ));
    return Stack(
      alignment: Alignment.center,
      children: [
        _plotted(
          p,
          status == _Status.empty && emptyState == null
              ? CloudyChartScene.floor
              : CloudyChartScene.room,
        ),
        if (status == _Status.error)
          SizedBox(width: double.infinity, child: says)
        else
          ?says,
      ],
    );
  }

  // The sample that is read by hand; none once it is gone, which the reading
  // learns after the frame that takes it away.
  int? _readIn(_Reading reading) => switch (reading.sample) {
    final sample? when sample < _samples => sample,
    _ => null,
  };

  Widget _chart(CloudyPalette p) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ValueListenableBuilder(
        valueListenable: _reading,
        builder: (context, reading, _) => _Values(
          chart: widget,
          vsync: this,
          sample: _readIn(reading) ?? _last,
          turn: reading.turn,
          write: _write,
          widest: _widest,
          off: {..._off},
          onToggle: _toggle,
        ),
      ),
      _gap,
      ValueListenableBuilder(
        valueListenable: _reading,
        builder: (context, reading, drawing) => _spoken(reading, drawing!),
        child: CloudyFirstSight(
          armed: !_seen,
          onSeen: _onSeen,
          child: _plotted(
            p,
            CloudyChartScene.marks,
            key: _drawing,
            cursor: CloudyChartCursor(
              held: _held,
              at: _cursor,
              light: (number) => _lights[number],
              moved: _hand,
            ),
          ),
        ),
      ),
    ],
  );

  Widget _spoken(_Reading reading, Widget drawing) {
    final p = CloudyTokens.of(context).palette;
    final sample = _readIn(reading);
    final at = sample ?? _last;
    String? next(int by) {
      final to = at + by;
      return to < 0 || to >= _samples ? null : _say(to);
    }

    void step(int by) => _step(by, at: at, aloud: false);
    final (more, less) = (next(1), next(-1));
    final focused =
        _focus.hasFocus &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    return Focus(
      focusNode: _focus,
      onKeyEvent: _key,
      child: Semantics(
        container: true,
        image: true,
        focusable: true,
        focused: _focus.hasFocus,
        label: widget.semanticLabel,
        value: _say(at),
        increasedValue: more,
        decreasedValue: less,
        onIncrease: more == null ? null : () => step(1),
        onDecrease: less == null ? null : () => step(-1),
        child: Stack(
          children: [
            MouseRegion(
              onHover: _hovered,
              onExit: (_) => _letGo(),
              child: RawGestureDetector(
                excludeFromSemantics: true,
                behavior: HitTestBehavior.opaque,
                gestures: _gestures,
                child: cloudyFocusRing(
                  focused: focused,
                  color: p.focusRing,
                  radius: CloudyRadii.cell,
                  child: drawing,
                ),
              ),
            ),
            if (sample != null && reading.aloud)
              // A node with no size is dropped, and nothing is said.
              Positioned.fill(
                child: IgnorePointer(
                  child: Semantics(
                    key: const ValueKey('cloudyChartLive'),
                    container: true,
                    liveRegion: true,
                    label: _say(sample),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // A finger that has rested this long means the chart, not the list round it.
  static const Duration _rested = Duration(milliseconds: 160);

  static const Set<PointerDeviceKind> _fingers = {
    PointerDeviceKind.touch,
    PointerDeviceKind.stylus,
    PointerDeviceKind.invertedStylus,
    PointerDeviceKind.unknown,
  };

  late final Map<Type, GestureRecognizerFactory> _gestures = {
    LongPressGestureRecognizer:
        GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
          () => LongPressGestureRecognizer(
            duration: _rested,
            supportedDevices: _fingers,
          ),
          (press) => press
            ..onLongPressStart = ((at) => _finger(at.localPosition))
            ..onLongPressMoveUpdate = ((at) => _finger(at.localPosition))
            ..onLongPressEnd = ((_) => _letGo())
            ..onLongPressCancel = _letGo,
        ),
    HorizontalDragGestureRecognizer:
        GestureRecognizerFactoryWithHandlers<HorizontalDragGestureRecognizer>(
          () => HorizontalDragGestureRecognizer(supportedDevices: _fingers),
          (drag) => drag
            ..onStart = ((at) => _finger(at.localPosition))
            ..onUpdate = ((at) => _finger(at.localPosition))
            ..onEnd = ((_) => _letGo())
            ..onCancel = _letGo,
        ),
    TapGestureRecognizer:
        GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
          () => TapGestureRecognizer(supportedDevices: _fingers),
          (tap) => tap.onTapUp = _tapped,
        ),
  };
}

/// The values of one sample over the chart, and when they were so.
class _Values extends StatelessWidget {
  const _Values({
    required this.chart,
    required this.vsync,
    required this.sample,
    required this.turn,
    required this.write,
    required this.widest,
    required this.off,
    required this.onToggle,
  });

  final CloudyChart chart;
  final TickerProvider vsync;
  final int sample;

  /// See [_Reading].
  final int turn;
  final String Function(CloudyChartSeries series, int sample) write;

  /// The longest any value of a series is written: what stands beside it does
  /// not move while a finger runs over the values.
  final Map<String, String> widest;
  final Set<String> off;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final CloudyChart(:series, :legend, :xLabels) = chart;
    final when = CloudyWords(
      xLabels[sample],
      key: ValueKey(turn),
      vsync: vsync,
      style: CloudyType.note.copyWith(color: p.text4),
    );
    final named = legend != CloudyChartLegend.none;
    final toggles = legend == CloudyChartLegend.toggle;
    final values = CloudyComings(
      axis: Axis.horizontal,
      entries: [
        for (final (i, one) in series.indexed)
          (
            // A value without its name is the value of whatever is shown.
            id: named ? one.name : i,
            child: _Value(
              one,
              vsync: vsync,
              turn: turn,
              value: write(one, sample),
              widest: widest[one.name] ?? '',
              mark: named || series.length > 1 ? p.chartSeries[i] : null,
              named: named,
              // The one figure of a card, else one of several.
              style: named || series.length > 1
                  ? CloudyType.strong
                  : CloudyType.figure,
              on: !off.contains(one.name),
              onPressed: toggles ? () => onToggle(one.name) : null,
            ),
          ),
      ],
      builder: (values) => Wrap(
        spacing: toggles ? CloudySpace.nested : CloudySpace.text,
        runSpacing: CloudySpace.nested,
        children: values,
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: toggles ? CloudySpace.nested : 0,
      children: [
        // The drawing under it says all this.
        ExcludeSemantics(child: when),
        if (toggles)
          CloudyReadingOrder(child: values)
        else
          ExcludeSemantics(child: values),
      ],
    );
  }
}

class _Value extends StatelessWidget {
  const _Value(
    this.series, {
    required this.vsync,
    required this.turn,
    required this.value,
    required this.widest,
    required this.mark,
    required this.named,
    required this.style,
    required this.on,
    required this.onPressed,
  });

  final CloudyChartSeries series;
  final TickerProvider vsync;
  final int turn;
  final String value;
  final String widest;

  /// The colour of its marks; null leaves the dot out.
  final Color? mark;
  final bool named;
  final TextStyle style;
  final bool on;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => CloudyGlideBuilder(
    to: on ? 1 : 0,
    moves: false,
    builder: (context, share, _) => _at(context, share.clamp(0.0, 1.0)),
  );

  // The value while its series is [share] in the chart.
  Widget _at(BuildContext context, double share) {
    final p = CloudyTokens.of(context).palette;
    Color tone(Color off, Color on) =>
        cloudyOklabLerp(off, on, share, p.declared);
    final figure = style.copyWith(
      color: tone(p.textDisabled, p.text),
      fontFeatures: CloudyType.tnum,
    );
    final room = TextPainter(
      text: TextSpan(text: widest, style: figure),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = room.width.ceilToDouble();
    room.dispose();
    final dot = mark == null
        ? null
        : CustomPaint(size: const Size.square(8), painter: _Dot(mark!, share));
    final says = ConstrainedBox(
      constraints: BoxConstraints(minWidth: width),
      child: CloudyLetters(
        style: figure,
        under: named,
        child: CloudyWords(
          value,
          key: ValueKey(turn),
          vsync: vsync,
          tints: false,
          style: figure,
        ),
      ),
    );
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: named
          ? [
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: CloudySpace.point,
                children: [
                  ?dot,
                  Flexible(
                    child: CloudyLetters(
                      style: CloudyType.note,
                      child: Text(
                        series.name,
                        style: CloudyType.note.copyWith(
                          color: tone(p.textDisabled, p.text3),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              // As much room under the figure's letters as over the name's.
              Padding(
                padding: EdgeInsets.only(
                  bottom: CloudyLetters.airOver(context, CloudyType.note),
                ),
                child: says,
              ),
            ]
          : [
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: CloudySpace.point,
                children: [
                  ?dot,
                  Flexible(child: says),
                ],
              ),
            ],
    );
    final onPressed = this.onPressed;
    if (onPressed == null) return content;
    return CloudyPressable(
      key: ValueKey('cloudyChartLegend.${series.name}'),
      onPressed: onPressed,
      semanticLabel: series.name,
      semanticValue: value,
      toggled: on,
      fill: tone(p.track, CloudyGround.up(context, p)),
      pressedFill: p.surface3,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: CloudySpace.beside,
          vertical: CloudySpace.nested,
        ),
        child: content,
      ),
    );
  }
}

/// The dot of a series: whole while it is in the chart, a ring once it is not.
class _Dot extends CustomPainter {
  const _Dot(this.ink, this.on);

  final Color ink;
  final double on;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.width / 2;
    final line = 1.5 + (radius - 1.5) * on.clamp(0.0, 1.0);
    canvas.drawCircle(
      size.center(Offset.zero),
      radius - line / 2,
      Paint()
        ..color = ink.withValues(alpha: 0.5 + 0.5 * on.clamp(0.0, 1.0))
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1, line),
    );
  }

  @override
  bool shouldRepaint(_Dot oldDelegate) =>
      oldDelegate.on != on || oldDelegate.ink != ink;
}
