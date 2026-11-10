// CloudyChart: the chart family (components.css "---- Charts ----" through its
// "---- Reduced motion ----" block, charts.md `.chart` through Legend). The
// shell lays out the axis titles, the tick labels and the plot; the plot
// paints the gridlines and the series marks; the area under a line and its end
// mark are derived from the line's own points ([cloudyLineMarks], the
// sparkline's code), never handed in. Marks keep their css-px stroke widths
// and diameters at any plot size (the web's non-scaling stroke), so the
// entrance scales point coordinates, never the canvas. On Android the
// entrance's scales and the plate's move ride the M3 springs; their fades
// keep the web's clock.
import 'dart:math' as math;
import 'dart:ui' as ui show FlutterView, SceneBuilder;

import 'package:cloudy_xui/src/callout.dart';
import 'package:cloudy_xui/src/empty_state.dart';
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/skeleton.dart';
import 'package:cloudy_xui/src/spring.dart';
import 'package:cloudy_xui/src/stat_card.dart' show cloudyLineMarks;
import 'package:cloudy_xui/src/surface.dart' show CloudyLitEdgeDecoration;
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart' show listEquals, visibleForTesting;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart'
    show
        BoxHitTestResult,
        ClipPathLayer,
        ClipRRectLayer,
        ClipRSuperellipseLayer,
        ClipRectLayer,
        ContainerBoxParentData,
        ContainerLayer,
        ContainerRenderObjectMixin,
        Layer,
        RenderBoxContainerDefaultsMixin,
        RenderProxyBox;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The mark a series draws. The web writes either a `.chart-line` polyline
/// (which takes its derived area and end point) or `.chart-bar` columns.
enum CloudyChartVariant {
  /// `.chart-line`: a 2px line, its flat area and its end point.
  line,

  /// `.chart-bar`: square columns, one band per sample, ticks centred.
  bar,
}

/// The key under the chart (`.legend`).
enum CloudyChartLegend {
  /// No legend.
  none,

  /// `.legend-item`: a static mark and its label.
  key,

  /// `.legend-toggle`: each item a button that switches its series off.
  toggle,
}

/// One series: its legend name and one value per x sample. Its colour is the
/// palette's chart slot at its index in [CloudyChart.series].
@immutable
class CloudyChartSeries {
  /// Constructs a [CloudyChartSeries].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyChartSeries({
    required this.name,
    required this.values,
    this.format,
  });

  /// The legend and readout name, and the series' identity: the legend's
  /// off state follows it, so a renamed series is a new series (it comes
  /// back on). Unique within a chart.
  final String name;

  /// One value per x sample, in [CloudyChart.xLabels] order.
  final List<double> values;

  /// Formats this series' readout value; null falls back to the y axis's.
  final String Function(double value)? format;
}

/// The value axis: the range the plot spans, its optional title, and how a
/// value reads as a tick label.
@immutable
class CloudyChartAxis {
  /// Constructs a [CloudyChartAxis].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyChartAxis({
    required this.min,
    required this.max,
    this.title,
    this.format = _oneDecimal,
  });

  /// The value at the plot's floor.
  final double min;

  /// The value at the plot's top.
  final double max;

  /// The vertical axis title, read bottom to top.
  final String? title;

  /// Formats a tick label and, by default, a readout value.
  final String Function(double value) format;

  static String _oneDecimal(double value) => value.toStringAsFixed(1);
}

// One x label per 64px of plot width (the 33px mono label plus --space-4,
// rounded up the spacing scale), clamped 3..7; one y gridline per 48px of
// plot height. charts.md, "How many ticks a width gets".
const double _xTickPitch = CloudySpace.s16;
const double _yTickPitch = CloudySpace.s12;
const int _xTickMin = 3;
const int _xTickMax = 7;

// The container query that drops every second x label: `@container
// (max-width: 480px)` on the chart's own width, when five or more ship.
const double _narrowChart = 480;

/// The x label count a plot width earns over [samples] samples: one per
/// [pitch] (64px, the label's width at --t-1 plus --space-4), clamped to 3
/// and 7, then stepped down until the labels divide the samples
/// evenly (a stride of 1.8 puts two labels touching). The step may land under
/// the clamp: twelve samples divide only into 2 or 12.
int cloudyChartXTickCount(
  double plotWidth,
  int samples, {
  double pitch = _xTickPitch,
}) {
  if (samples <= 2) return samples;
  var count = (plotWidth / pitch).floor().clamp(_xTickMin, _xTickMax);
  count = math.min(count, samples);
  while (count > 2 && (samples - 1) % (count - 1) != 0) {
    count--;
  }
  return count;
}

/// The y tick count a plot height earns: 5 when it holds five 48px pitches,
/// else 3 (closer gridlines read as hatching).
int cloudyChartYTickCount(double plotHeight) =>
    (plotHeight / _yTickPitch).floor() >= 5 ? 5 : 3;

/// Which x labels draw, by sample index: [count] evenly strided over
/// [samples]; under 480px of chart with five or more, every second one
/// (`:nth-child(even)`) drops, so an odd count keeps both ends.
List<int> cloudyChartXTickIndices({
  required int samples,
  required int count,
  required double chartWidth,
}) {
  if (count <= 0) return const [];
  if (count == 1) return const [0];
  final stride = (samples - 1) ~/ (count - 1);
  final halve = chartWidth <= _narrowChart && count >= 5;
  return [
    for (var j = 0; j < count; j++)
      if (!halve || j.isEven) j * stride,
  ];
}

// The web's px for the furniture: the y tick label's 7px end padding holds
// the 4px tick mark; the plot's axis lines are 1px; the line is 2px, a point
// 7px, the readout's active point 11px; the gridline dash is `2 5`, the
// crosshair a 1px dashed border, measured in Chrome at 3 on / 2 off.
const double _tickLabelPad = 7;
const double _tickMark = 4;
const double _axis = 1;
const double _lineWidth = 2;
const double _point = 7;
const double _activePoint = 11;
const double _gridDash = 2;
const double _gridGap = 5;
const double _crossDash = 3;
const double _crossGap = 2;
// --chart-area-alpha.
const double _areaAlpha = 0.16;
// A bar group fills the middle two thirds of its band; the web leaves bar
// geometry to the page, so this is the port's own call.
const double _barGroup = 2 / 3;
// The tooltip's own box: `padding: 5px 10px; max-width: 240px`.
const EdgeInsets _platePad = EdgeInsets.symmetric(vertical: 5, horizontal: 10);
const double _plateMax = 240;
// The loading columns, as the web's reference specimen sizes them.
const List<double> _skeletonHeights = [0.40, 0.60, 0.35, 0.70, 0.50];
// The share of the view's height, at its bottom, that does not count as on
// screen for the entrance (ui.js's IntersectionObserver rootMargin).
const double _viewBottomMargin = 0.10;
// The entrance stagger caps at six bars: band five and later share one delay.
const int _staggerCap = 5;

/// One widget for the chart family: the shell (axis titles, tick labels, the
/// plot with its axis lines), the series marks with their data entrance, the
/// hover and keyboard readout, the empty, loading and error states, and the
/// legend.
///
/// ```dart
/// CloudyChart(
///   semanticLabel: 'Requests served, seven days',
///   xLabels: const ['Mar 03', 'Mar 04', 'Mar 05', 'Mar 06'],
///   yAxis: const CloudyChartAxis(min: 0, max: 40, title: 'Requests'),
///   series: const [
///     CloudyChartSeries(name: 'requests', values: [18.2, 22, 15.4, 34.6]),
///   ],
///   legend: CloudyChartLegend.toggle,
/// )
/// ```
class CloudyChart extends StatefulWidget {
  /// Constructs a [CloudyChart].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyChart({
    required this.semanticLabel,
    required this.xLabels,
    required this.yAxis,
    super.key,
    this.series = const [],
    this.variant = CloudyChartVariant.line,
    this.xTitle,
    this.aspectRatio = 16 / 6,
    this.legend = CloudyChartLegend.none,
    this.loading,
    this.error,
    this.emptyMessage,
    this.emptyState,
  });

  /// What the chart shows, for assistive tech (the svg's title and desc).
  final String semanticLabel;

  /// One label per x sample; the readout's head and the tick labels.
  final List<String> xLabels;

  /// The value axis.
  final CloudyChartAxis yAxis;

  /// Up to four series, coloured by the palette's chart slots in order.
  final List<CloudyChartSeries> series;

  /// Lines or bars.
  final CloudyChartVariant variant;

  /// The horizontal axis title.
  final String? xTitle;

  /// The plot's width over its height (`--chart-aspect`).
  final double aspectRatio;

  /// The key under the chart.
  final CloudyChartLegend legend;

  /// Non-null while the data loads: the status line assistive tech reads.
  final String? loading;

  /// Non-null when the data failed: the danger callout seated in the plot.
  final ({String title, String body})? error;

  /// The one line an empty chart shows.
  final String? emptyMessage;

  /// An empty state with a way out, in place of [emptyMessage]. The plot grows
  /// to its height, so under a parent that sizes by intrinsic height
  /// (`IntrinsicHeight`, an equal-height card row) the chart asks it for one:
  /// there its action must not hold a `LayoutBuilder`, which cannot answer
  /// intrinsic dimensions. Ordinary layout never asks.
  final CloudyEmptyState? emptyState;

  @override
  State<CloudyChart> createState() => _CloudyChartState();
}

enum _Status { data, loading, error, empty }

// A name as it reads in an error: quoted, its own quotes escaped.
String _quote(String name) =>
    "'${name.replaceAll(r'\', r'\\').replaceAll("'", r"\'")}'";

class _CloudyChartState extends State<CloudyChart>
    with TickerProviderStateMixin {
  // The web keeps `.chart-series`'s fade and the plate's popover fades under
  // reduced motion, so the OS disable-animations flag must not cut them to
  // the 5% a normal controller runs under it.
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    animationBehavior: AnimationBehavior.preserve,
  );
  late final AnimationController _plate = AnimationController(
    vsync: this,
    duration: CloudyMotion.near,
    reverseDuration: CloudyMotion.outNear,
    animationBehavior: AnimationBehavior.preserve,
  )..addStatusListener(_onPlateStatus);
  final FocusNode _plotFocus = FocusNode(debugLabel: 'cloudyChartPlot');
  // Series switched off at the legend, by name: the name is the legend's key,
  // so a series that moves position keeps its state and one that leaves
  // drops it.
  final Set<String> _off = {};
  bool _reduceMotion = false;
  int? _active;
  int? _plateIndex;
  bool _entranceStarted = false;
  // The entrance's scales and the plate's arrival, read when each starts.
  CloudyMove _entranceMove = const CloudyMove(
    CloudyMotion.far,
    CloudyMotion.easeOut,
    CloudyMotion.easeOut,
  );
  CloudyMove _plateMove = const CloudyMove(
    CloudyMotion.near,
    CloudyMotion.easeOut,
    CloudyMotion.easeOut,
  );

  int get _samples => widget.xLabels.length;

  _Status get _status {
    if (widget.loading != null) return _Status.loading;
    if (widget.error != null) return _Status.error;
    if (_samples == 0 || widget.series.isEmpty) return _Status.empty;
    return _Status.data;
  }

  // The bar entrance runs one scale per band (--dur-far, on Android the
  // default spring's settle), the sixth band onward leaving five staggers
  // late.
  Duration get _entranceDuration => widget.variant == CloudyChartVariant.bar
      ? _entranceMove.duration + CloudyMotion.stagger * _staggerCap
      : _entranceMove.duration;

  @override
  void initState() {
    super.initState();
    _plotFocus.addListener(_onFocusChange);
    FocusManager.instance.addHighlightModeListener(_onHighlightMode);
  }

  @override
  void didUpdateWidget(covariant CloudyChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    _off.removeWhere((name) => !widget.series.any((s) => s.name == name));
    if (_status != _Status.data || (_active ?? 0) >= _samples) _hide();
    // A closing plate whose sample the new data no longer holds goes at once.
    if (_plateIndex != null && _plateIndex! >= _samples) {
      _plate.value = 0;
      _plateIndex = null;
    }
  }

  @override
  void dispose() {
    _plotFocus
      ..removeListener(_onFocusChange)
      ..dispose();
    FocusManager.instance.removeHighlightModeListener(_onHighlightMode);
    _entrance.dispose();
    _plate.dispose();
    super.dispose();
  }

  // ui.js's watchEntrance: a chart on screen plays once past the line, or at
  // once if no scroller can lift it there.
  void _onSeen({required bool pastLine}) {
    if (!mounted || (!pastLine && !_cannotRise())) return;
    _maybeStartEntrance();
  }

  // ui.js's cannotRise: every vertical scroll view holding the chart sits at
  // the end that lifts its content, within 1px (`scrollTop >= max - 1`). The
  // positions are read now, so a scroll view that swapped its position since
  // the last look is read at the new one.
  bool _cannotRise() {
    for (
      var s = context.findAncestorStateOfType<ScrollableState>();
      s != null;
      s = s.context.findAncestorStateOfType<ScrollableState>()
    ) {
      final p = s.position;
      if (!p.hasContentDimensions || !p.hasPixels) continue;
      final atEnd = switch (s.axisDirection) {
        AxisDirection.down => p.pixels >= p.maxScrollExtent - 1,
        AxisDirection.up => p.pixels <= p.minScrollExtent + 1,
        AxisDirection.left || AxisDirection.right => true,
      };
      if (!atEnd) return false;
    }
    return true;
  }

  // The web adds `.is-drawn` once, when the chart first intersects the
  // viewport, and the entrance never replays. Here it starts after the first
  // frame that composites some of the chart, with data, on screen
  // ([_EntranceProbe]); a chart that never shows never plays.
  void _maybeStartEntrance() {
    if (!mounted || _entranceStarted || _status != _Status.data) return;
    setState(() => _entranceStarted = true);
    _entranceMove = cloudyMove(
      Theme.of(context).platform,
      CloudyMotion.far,
      CloudyMotion.easeOut,
      reduce: _reduceMotion,
    );
    _entrance
      ..duration = _reduceMotion ? CloudyMotion.far : _entranceDuration
      ..forward(from: 0);
  }

  void _onFocusChange() {
    if (!_plotFocus.hasFocus) _hide();
    if (mounted) setState(() {});
  }

  void _onHighlightMode(FocusHighlightMode mode) {
    if (mounted) setState(() {});
  }

  void _onPlateStatus(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && mounted) {
      setState(() => _plateIndex = null);
    }
  }

  // A held finger's hit path keeps the plot's Listener after the chart leaves
  // the tree, so its move, up and cancel can call these on a disposed state.
  void _show(int index) {
    if (!mounted || _active == index) return;
    final wasShown = _active != null;
    setState(() {
      _active = index;
      _plateIndex = index;
    });
    if (wasShown) return;
    _plateMove = cloudyMove(
      Theme.of(context).platform,
      CloudyMotion.near,
      CloudyMotion.easeOut,
      reduce: cloudyReduceMotion(context),
    );
    _plate
      ..duration = _plateMove.duration
      ..forward(from: 0);
  }

  void _hide() {
    if (!mounted || _active == null) return;
    setState(() => _active = null);
    _plate.reverse();
  }

  int _indexAt(double dx, double width) {
    final f = width <= 0 ? 0.0 : (dx / width).clamp(0.0, 1.0);
    if (widget.variant == CloudyChartVariant.bar) {
      return math.min((f * _samples).floor(), _samples - 1);
    }
    return _samples == 1 ? 0 : (f * (_samples - 1)).round();
  }

  KeyEventResult _onPlotKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final last = _samples - 1;
    if (key == LogicalKeyboardKey.arrowRight) {
      _show(_active == null ? 0 : math.min(_active! + 1, last));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft) {
      _show(_active == null ? last : math.max(_active! - 1, 0));
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  // The boundary: the data a caller hands in, checked before any of it is
  // laid out or painted. A non-finite number would drop a whole series from
  // its path without a word, and a short series would throw on a hover.
  void _validate() {
    final cap = CloudyTokens.of(context).palette.chartSeries.length;
    if (widget.series.length > cap) {
      throw ArgumentError(
        'CloudyChart: ${widget.series.length} series, past the cap of $cap; '
        'a fifth series is a legend problem, so drop or merge one',
      );
    }
    final axis = widget.yAxis;
    for (final (bound, value) in [('min', axis.min), ('max', axis.max)]) {
      if (!value.isFinite) {
        throw ArgumentError(
          'CloudyChart: yAxis.$bound is $value; pass finite axis bounds',
        );
      }
    }
    final names = <String>{};
    for (final s in widget.series) {
      if (!names.add(s.name)) {
        throw ArgumentError(
          'CloudyChart: two series are named ${_quote(s.name)}; '
          'series names key the legend, so make them unique',
        );
      }
      if (s.values.length != _samples) {
        throw ArgumentError(
          'CloudyChart: series ${_quote(s.name)} has ${s.values.length} '
          'values for $_samples x labels; pass one value per x label',
        );
      }
      for (var i = 0; i < s.values.length; i++) {
        if (!s.values[i].isFinite) {
          throw ArgumentError(
            'CloudyChart: series ${_quote(s.name)} value $i is '
            '${s.values[i]}; pass a finite number for every sample',
          );
        }
      }
    }
  }

  bool _isOff(int index) => _off.contains(widget.series[index].name);

  void _toggle(int index) {
    setState(() {
      final name = widget.series[index].name;
      if (!_off.remove(name)) _off.add(name);
    });
  }

  String _valueText(int series, int index) {
    final s = widget.series[series];
    return (s.format ?? widget.yAxis.format)(s.values[index]);
  }

  // The live region's reading: the x value, then each visible series.
  String _reading(int index) {
    final rows = [
      for (var i = 0; i < widget.series.length; i++)
        if (!_isOff(i)) '${widget.series[i].name} ${_valueText(i, index)}',
    ];
    final head = widget.xLabels[index];
    return rows.isEmpty ? head : '$head: ${rows.join(', ')}';
  }

  @override
  Widget build(BuildContext context) {
    _validate();
    _reduceMotion = cloudyReduceMotion(context);
    final p = CloudyTokens.of(context).palette;
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    _ShellGeometry geometry(double width) =>
        _geometry(p, width, scaler, direction);
    // The shell's height is a function of its width, so it answers a parent's
    // intrinsic and dry-layout questions without running the LayoutBuilder.
    final chart = switch (_status) {
      _Status.error || _Status.empty => _overlayShell(context, p, geometry),
      _Status.data || _Status.loading => _HeightForWidth(
        heightFor: (width) => geometry(width).height,
        baselineFor: (width, baseline) => geometry(width).baselineOf(baseline),
        ownBaseline: _status == _Status.loading,
        child: LayoutBuilder(
          builder: (context, constraints) {
            assert(
              constraints.maxWidth.isFinite,
              'CloudyChart stretches to its column: bound its width',
            );
            return _shell(context, p, geometry(constraints.maxWidth));
          },
        ),
      ),
    };
    return _EntranceProbe(
      // A muted ticker could not run the entrance, so a muted chart waits; an
      // offstage one waits because it never composites.
      armed:
          !_entranceStarted &&
          _status == _Status.data &&
          TickerMode.valuesOf(context).enabled,
      onSeen: _onSeen,
      child: widget.legend == CloudyChartLegend.none || widget.series.isEmpty
          ? chart
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                chart,
                const SizedBox(height: CloudySpace.s4),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: _ChartLegend(
                    series: widget.series,
                    variant: widget.variant,
                    interactive: widget.legend == CloudyChartLegend.toggle,
                    off: {
                      for (var i = 0; i < widget.series.length; i++)
                        if (_isOff(i)) i,
                    },
                    onToggle: _toggle,
                  ),
                ),
              ],
            ),
    );
  }

  // Lays the shell out for one width: the y title's lane, the tick column,
  // the plot at its aspect, the x tick row and the x title.
  _ShellGeometry _geometry(
    CloudyPalette p,
    double width,
    TextScaler scaler,
    TextDirection direction,
  ) {
    final tick = _tickStyle(p);
    final title = _titleStyle(p);
    Size measure(String text, TextStyle style, {double? wrapAt}) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: direction,
        textScaler: scaler,
        maxLines: wrapAt == null ? 1 : null,
      )..layout(maxWidth: wrapAt ?? double.infinity);
      final size = painter.size;
      painter.dispose();
      return size;
    }

    // The tick column: the widest label, its 7px mark padding, the column's
    // --space-2. The 3-tick values are a subset of the 5-tick ones, so the
    // 5-tick widths size the column first; a plot that then earns only 3
    // re-sizes it to its own labels.
    final axis = widget.yAxis;
    double column(int count) =>
        _yValues(count)
            .map((v) => measure(axis.format(v), tick).width)
            .reduce(math.max) +
        _tickLabelPad +
        CloudySpace.s2;
    (int, double, double) plotFor(double yTitleW) {
      var columnW = column(5);
      var plotW = math.max(0, width - yTitleW - columnW).toDouble();
      if (cloudyChartYTickCount(plotW / widget.aspectRatio) >= 5) {
        return (5, columnW, plotW);
      }
      columnW = column(3);
      plotW = math.max(0, width - yTitleW - columnW).toDouble();
      return (3, columnW, plotW);
    }

    // The y title's lane: its rotated lines plus a 4px gutter; none when there
    // is no title, which is why each part carries its own gutter. A title
    // longer than the plot is tall wraps into a second line, as the web's
    // vertical writing mode does, which narrows the plot it wrapped against:
    // two passes settle it.
    final yTitle = widget.yAxis.title;
    var yTitleW = yTitle == null
        ? 0.0
        : measure(yTitle, title).height + CloudySpace.s1;
    var (yCount, columnW, plotW) = plotFor(yTitleW);
    for (var pass = 0; yTitle != null && pass < 2; pass++) {
      final wrapped =
          measure(
            yTitle,
            title,
            wrapAt: math.max(1, plotW / widget.aspectRatio).toDouble(),
          ).height +
          CloudySpace.s1;
      if (wrapped <= yTitleW) break;
      yTitleW = wrapped;
      (yCount, columnW, plotW) = plotFor(yTitleW);
    }
    final plotH = plotW / widget.aspectRatio;
    final tickH = measure('0', tick).height;
    final tickPainter = TextPainter(
      text: TextSpan(text: '0', style: tick),
      textDirection: direction,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final tickBaseline = tickPainter.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    tickPainter.dispose();
    final xTitle = widget.xTitle;
    return (
      width: width,
      yTitleW: yTitleW,
      yCount: yCount,
      plotLeft: yTitleW + columnW,
      plotW: plotW,
      plotH: plotH,
      tickH: tickH,
      // The top y tick sits centred on the plot's top edge, so its baseline
      // is the shell's highest one.
      topTickBaseline: tickBaseline - tickH / 2,
      xRowH: CloudySpace.s2 + tickH,
      xTitleH: xTitle == null
          ? 0.0
          : CloudySpace.s1 + measure(xTitle, title).height,
    );
  }

  List<double> _yValues(int count) {
    final axis = widget.yAxis;
    return [
      for (var j = 0; j < count; j++)
        axis.max - (axis.max - axis.min) * j / (count - 1),
    ];
  }

  Widget _shell(BuildContext context, CloudyPalette p, _ShellGeometry g) {
    final status = _status;
    final furniture = status == _Status.data;
    final tick = _tickStyle(p);
    final title = _titleStyle(p);
    final axis = widget.yAxis;
    final yTitle = axis.title;
    final xTitle = widget.xTitle;
    final (
      :width,
      :yTitleW,
      :yCount,
      :plotLeft,
      :plotW,
      :plotH,
      :tickH,
      topTickBaseline: _,
      :xRowH,
      xTitleH: _,
    ) = g;
    final contentW = math.max(0, plotW - _axis).toDouble();
    final contentH = math.max(0, plotH - _axis).toDouble();

    final children = <Widget>[];
    if (yTitle != null) {
      children.add(
        Positioned(
          left: 0,
          top: 0,
          width: yTitleW - CloudySpace.s1,
          height: plotH,
          child: _yTitle(yTitle, title),
        ),
      );
    }
    if (furniture) {
      final markRight = plotLeft - CloudySpace.s2;
      final ys = _yValues(yCount);
      for (var j = 0; j < yCount; j++) {
        final centre = plotH * j / (yCount - 1);
        children.add(
          Positioned(
            right: width - markRight + _tickLabelPad,
            top: centre - tickH / 2,
            child: Text(
              axis.format(ys[j]),
              key: ValueKey('cloudyChartYTick$j'),
              maxLines: 1,
              textAlign: TextAlign.right,
              style: tick,
            ),
          ),
        );
      }
      children
        ..add(
          Positioned(
            left: markRight - _tickMark,
            top: 0,
            width: _tickMark,
            height: plotH,
            child: CustomPaint(
              key: const ValueKey('cloudyChartTickMarks'),
              painter: _TickMarkPainter(count: yCount, color: p.text4),
            ),
          ),
        )
        ..addAll(
          _xTicks(
            plotLeft,
            plotW,
            plotH,
            width,
            tick,
            MediaQuery.textScalerOf(context),
          ),
        );
    }
    children.add(
      Positioned(
        left: plotLeft,
        top: 0,
        width: plotW,
        height: plotH,
        child: _plot(context, p, status, yCount, contentW, contentH),
      ),
    );
    if (xTitle != null) {
      children.add(
        Positioned(
          left: plotLeft,
          top: plotH + xRowH + CloudySpace.s1,
          width: plotW,
          child: _xTitle(xTitle, title),
        ),
      );
    }
    return SizedBox(
      key: const ValueKey('cloudyChartShell'),
      width: width,
      height: g.height,
      child: Stack(clipBehavior: Clip.none, children: children),
    );
  }

  Widget _yTitle(String text, TextStyle style) => Center(
    child: RotatedBox(
      quarterTurns: 3,
      child: Text(text, textAlign: TextAlign.center, style: style),
    ),
  );

  Widget _xTitle(String text, TextStyle style) => Text(
    text,
    textAlign: TextAlign.center,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: style,
  );

  // The error and empty states: the plot holds its overlay and no marks, so
  // the shell lays out from the overlay's own height ([_OverlayShell]).
  Widget _overlayShell(
    BuildContext context,
    CloudyPalette p,
    _ShellGeometry Function(double width) geometry,
  ) {
    final title = _titleStyle(p);
    final yTitle = widget.yAxis.title;
    final xTitle = widget.xTitle;
    return _OverlayShell(
      key: const ValueKey('cloudyChartShell'),
      geometry: geometry,
      hasYTitle: yTitle != null,
      children: [
        Semantics(
          container: true,
          child: _axes(p, _overlay(_overlayContent(p))),
        ),
        if (yTitle != null) _yTitle(yTitle, title),
        if (xTitle != null) _xTitle(xTitle, title),
      ],
    );
  }

  Widget _overlayContent(CloudyPalette p) {
    if (_status == _Status.error) {
      // As wide as it needs up to the plot's: the callout's row fills any
      // width it is offered. The empty content (a column, a line of text)
      // already sizes to itself, so its app widgets are never asked for an
      // intrinsic width they may not answer.
      return IntrinsicWidth(
        child: CloudyCallout(
          title: widget.error!.title,
          body: widget.error!.body,
          variant: CloudyCalloutVariant.danger,
        ),
      );
    }
    return widget.emptyState ??
        (widget.emptyMessage == null
            ? const SizedBox.shrink()
            : Text(
                widget.emptyMessage!,
                textAlign: TextAlign.center,
                // `.chart-empty`: --t-2 at the body's 1.55, --text-4.
                style: CloudyType.base.copyWith(
                  fontSize: CloudyType.sm.fontSize,
                  color: p.text4,
                ),
              ));
  }

  // The axis lines are the plot's own left and bottom borders; the marks sit
  // in the box inside them.
  Widget _axes(CloudyPalette p, Widget child) => DecoratedBox(
    key: const ValueKey('cloudyChartPlot'),
    decoration: BoxDecoration(
      border: Border(
        left: BorderSide(color: p.text4),
        bottom: BorderSide(color: p.text4),
      ),
    ),
    child: Padding(
      padding: const EdgeInsets.only(left: _axis, bottom: _axis),
      child: child,
    ),
  );

  // `.chart-tick`: 400 --t-1/1 mono, tabular, --text-4.
  TextStyle _tickStyle(CloudyPalette p) => CloudyType.data.copyWith(
    fontSize: CloudyType.xs.fontSize,
    height: 1,
    color: p.text4,
  );

  // `.chart-axis-title`: 400 --t-2/1.4 sans, --text-3.
  TextStyle _titleStyle(CloudyPalette p) =>
      CloudyType.sm.copyWith(height: 1.4, color: p.text3);

  List<Widget> _xTicks(
    double plotLeft,
    double plotW,
    double plotH,
    double chartW,
    TextStyle style,
    TextScaler scaler,
  ) {
    final top = plotH + CloudySpace.s2;
    if (widget.variant == CloudyChartVariant.bar) {
      // `.chart-ticks-band`: one label per band, centred, truncating; the
      // container query thins it like the point ticks.
      final band = plotW / _samples;
      final halve = chartW <= _narrowChart && _samples >= 5;
      return [
        for (var i = 0; i < _samples; i++)
          if (!halve || i.isEven)
            Positioned(
              left: plotLeft + band * i,
              top: top,
              width: band,
              child: Text(
                widget.xLabels[i],
                key: ValueKey('cloudyChartXTick$i'),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: style,
              ),
            ),
      ];
    }
    // The pitch is the label's own width plus its gap, so it grows with the
    // text scale the label does.
    final size = style.fontSize!;
    final count = cloudyChartXTickCount(
      plotW,
      _samples,
      pitch: _xTickPitch * scaler.scale(size) / size,
    );
    final indices = cloudyChartXTickIndices(
      samples: _samples,
      count: count,
      chartWidth: chartW,
    );
    final stride = count <= 1 ? 0 : (_samples - 1) ~/ (count - 1);
    final lastIndex = (count - 1) * stride;
    return [
      for (final i in indices)
        Positioned(
          left: plotLeft + plotW * _fraction(i),
          top: top,
          child: FractionalTranslation(
            // The ends pull flush with the plot instead of overhanging.
            translation: Offset(i == 0 ? 0 : (i == lastIndex ? -1 : -0.5), 0),
            child: Text(
              widget.xLabels[i],
              key: ValueKey('cloudyChartXTick$i'),
              maxLines: 1,
              style: style,
            ),
          ),
        ),
    ];
  }

  // A sample's x along the plot: the band centre for bars, `i/(n-1)` for
  // points (a lone point sits at the start).
  double _fraction(int i) {
    if (widget.variant == CloudyChartVariant.bar) return (i + 0.5) / _samples;
    return _samples <= 1 ? 0 : i / (_samples - 1);
  }

  Widget _plot(
    BuildContext context,
    CloudyPalette p,
    _Status status,
    int yCount,
    double contentW,
    double contentH,
  ) {
    final reduce = cloudyReduceMotion(context);
    final focused =
        _plotFocus.hasFocus &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    final layers = <Widget>[
      if (status == _Status.data) ...[
        CustomPaint(
          key: const ValueKey('cloudyChartGrid'),
          painter: _GridPainter(count: yCount, color: p.surface3),
        ),
        for (var i = 0; i < widget.series.length; i++)
          _seriesLayer(i, p, reduce),
        if (_active != null)
          CustomPaint(
            key: const ValueKey('cloudyChartCrosshair'),
            painter: _CrosshairPainter(
              x: contentW * _fraction(_active!),
              color: p.text4,
            ),
          ),
        if (_plateIndex != null) _plateLayer(p, reduce, contentW),
      ],
      if (status == _Status.loading) _loading(),
    ];
    var plot = _axes(
      p,
      Stack(clipBehavior: Clip.none, fit: StackFit.expand, children: layers),
    );
    if (status != _Status.data) {
      return Semantics(container: true, label: widget.loading, child: plot);
    }
    plot = MouseRegion(
      onHover: (e) => _show(_indexAt(e.localPosition.dx - _axis, contentW)),
      onExit: (_) => _hide(),
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (e) {
          if (e.kind == PointerDeviceKind.mouse) return;
          _show(_indexAt(e.localPosition.dx - _axis, contentW));
        },
        onPointerMove: (e) {
          if (e.kind == PointerDeviceKind.mouse) return;
          _show(_indexAt(e.localPosition.dx - _axis, contentW));
        },
        onPointerUp: (e) {
          if (e.kind != PointerDeviceKind.mouse) _hide();
        },
        onPointerCancel: (_) => _hide(),
        child: plot,
      ),
    );
    return Focus(
      focusNode: _plotFocus,
      onKeyEvent: _onPlotKey,
      child: Semantics(
        container: true,
        image: true,
        focusable: true,
        focused: _plotFocus.hasFocus,
        label: widget.semanticLabel,
        child: Stack(
          clipBehavior: Clip.none,
          fit: StackFit.expand,
          children: [
            plot,
            // Each reading posts as a live region of its own, present only
            // while there is one: merged up, the flag would make the plot's
            // node live, and iOS speaks a live region new to the tree
            // whatever its label, so a resting region would post at mount.
            if (_active case final active?)
              Semantics(
                key: const ValueKey('cloudyChartLive'),
                container: true,
                liveRegion: true,
                label: _reading(active),
                child: const SizedBox.shrink(),
              ),
            if (focused)
              Positioned.fill(
                child: IgnorePointer(
                  child: cloudyFocusRing(
                    focused: true,
                    accent: p.accent,
                    radius: 0,
                    keyline: p.bg,
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // `.chart-empty`: centred on the plot. [_OverlayShell] lays the plot out
  // with no height cap, so it is as tall as this content, floored at its
  // aspect height.
  Widget _overlay(Widget child) {
    return Center(key: const ValueKey('cloudyChartEmpty'), child: child);
  }

  // `.chart-skeleton`: columns on the floor, --space-2 apart, no shimmer.
  Widget _loading() {
    return ExcludeSemantics(
      child: LayoutBuilder(
        key: const ValueKey('cloudyChartSkeleton'),
        builder: (context, box) => Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: CloudySpace.s2,
          children: [
            for (final h in _skeletonHeights)
              Expanded(
                child: CloudySkeleton(
                  width: double.infinity,
                  height: box.maxHeight * h,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _seriesLayer(int index, CloudyPalette p, bool reduce) {
    final off = _isOff(index);
    // Off fades over --dur-out on --ease; back on rides the series' own
    // transition, --dur-far on --ease-out (--ease under reduced motion).
    return IgnorePointer(
      child: AnimatedOpacityPreserved(
        key: ValueKey('cloudyChartSeries.${widget.series[index].name}'),
        opacity: off ? 0 : 1,
        duration: off ? CloudyMotion.outTint : CloudyMotion.far,
        curve: off || reduce ? CloudyMotion.standard : CloudyMotion.easeOut,
        child: AnimatedBuilder(
          animation: _entrance,
          builder: (context, _) {
            final elapsed = _entrance.value * _entranceMs(reduce);
            final fade = _ease(elapsed, 0, reduce: reduce);
            return Opacity(
              key: ValueKey('cloudyChartEntrance.${widget.series[index].name}'),
              opacity: fade,
              child: CustomPaint(
                painter: CloudyChartSeriesPainter(
                  values: widget.series[index].values,
                  min: widget.yAxis.min,
                  max: widget.yAxis.max,
                  variant: widget.variant,
                  index: index,
                  count: widget.series.length,
                  color: p.chartSeries[index],
                  scale: reduce || widget.variant == CloudyChartVariant.bar
                      ? 1
                      : _rise(elapsed, 0),
                  barScales: List.generate(
                    widget.series[index].values.length,
                    (b) => reduce ? 1.0 : _barScale(elapsed, b),
                  ),
                  active: off ? null : _active,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  // A bar's own scale: its band's stagger, capped at six, then its rise.
  double _barScale(double elapsedMs, int band) => _rise(
    elapsedMs,
    (CloudyMotion.stagger * math.min(band, _staggerCap)).inMilliseconds
        .toDouble(),
  );

  // One mark's scale after its own delay: --dur-far on --ease-out, on
  // Android the default spring.
  double _rise(double elapsedMs, double delayMs) {
    final t =
        ((elapsedMs - delayMs) * 1000 / _entranceMove.duration.inMicroseconds)
            .clamp(0.0, 1.0);
    return _entranceMove.move.transform(t);
  }

  double _entranceMs(bool reduce) =>
      (reduce ? CloudyMotion.far : _entranceDuration).inMicroseconds / 1000;

  // One mark's eased progress: --dur-far after its own delay, on --ease-out
  // (the reduced-motion fade rides --ease).
  double _ease(double elapsedMs, double delayMs, {required bool reduce}) {
    final t = ((elapsedMs - delayMs) / CloudyMotion.far.inMilliseconds).clamp(
      0.0,
      1.0,
    );
    return (reduce ? CloudyMotion.standard : CloudyMotion.easeOut).transform(t);
  }

  Widget _plateLayer(CloudyPalette p, bool reduce, double contentW) {
    final index = _plateIndex!;
    final rows = [
      for (var i = 0; i < widget.series.length; i++)
        if (!_isOff(i)) i,
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    return IgnorePointer(
      child: CustomSingleChildLayout(
        delegate: _PlateLayout(
          at: contentW * _fraction(index),
          top: CloudySpace.s2,
        ),
        child: AnimatedBuilder(
          animation: _plate,
          builder: (context, child) {
            final closing = _plate.status == AnimationStatus.reverse;
            // Enter: tooltip-in-below over --dur-near on --ease-out. Exit:
            // lift-out over --dur-out-near on --ease. Reduced: fades only.
            final double opacity;
            final double rise;
            final double scale;
            if (closing) {
              final e = CloudyMotion.standard.transform(1 - _plate.value);
              opacity = 1 - e;
              rise = -4 * e;
              scale = 1 - 0.01 * e;
            } else {
              final e = _plateMove.move.transform(_plate.value);
              opacity = _plateMove.fade.transform(_plate.value);
              rise = -4 * (1 - e);
              scale = 0.98 + 0.02 * e;
            }
            return Opacity(
              opacity: opacity,
              child: reduce
                  ? child
                  : Transform.translate(
                      offset: Offset(0, rise),
                      child: Transform.scale(scale: scale, child: child),
                    ),
            );
          },
          child: _ChartPlate(
            head: widget.xLabels[index],
            rows: [
              for (final i in rows)
                (
                  color: p.chartSeries[i],
                  name: widget.series[i].name,
                  value: _valueText(i, index),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Seats the plate [top] below the plot's top, centred on [at] and clamped so
/// it never hangs past either end of the plot.
class _PlateLayout extends SingleChildLayoutDelegate {
  /// Constructs the plate placement.
  // ignore: unnecessary_type_name_in_constructor
  const _PlateLayout({required this.at, required this.top});

  final double at;
  final double top;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(maxWidth: math.min(_plateMax, constraints.maxWidth));

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final room = math.max(0, size.width - childSize.width).toDouble();
    return Offset((at - childSize.width / 2).clamp(0.0, room), top);
  }

  @override
  bool shouldRelayout(covariant _PlateLayout oldDelegate) =>
      oldDelegate.at != at || oldDelegate.top != top;
}

/// The readout plate: the shipped tooltip's surface (opaque surface1 here,
/// the package's tooltip material), the x value as its mono head, one row per
/// visible series.
class _ChartPlate extends StatelessWidget {
  /// Constructs the readout plate.
  // ignore: unnecessary_type_name_in_constructor
  const _ChartPlate({required this.head, required this.rows});

  final String head;
  final List<({Color color, String name, String value})> rows;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    // `.tooltip`: 400 --t-2/1.4 sans, --text-2; the mono parts in --text.
    final base = CloudyType.sm.copyWith(height: 1.4, color: p.text2);
    final mono = CloudyType.data.copyWith(color: p.text);
    return Container(
      key: const ValueKey('cloudyChartPlate'),
      padding: _platePad,
      decoration: CloudyLitEdgeDecoration(
        color: p.surface1,
        borderRadius: CloudyRadii.allR2,
        border: p.litEdge2,
        boxShadow: p.elevFloat,
      ),
      child: IntrinsicWidth(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              head,
              key: const ValueKey('cloudyChartPlateHead'),
              style: mono,
            ),
            const SizedBox(height: CloudySpace.s1),
            for (final (i, row) in rows.indexed) ...[
              if (i > 0) const SizedBox(height: CloudySpace.s1),
              Row(
                children: [
                  _LegendMark(color: row.color, line: false, on: true),
                  const SizedBox(width: CloudySpace.s2),
                  // the name wraps inside the tooltip's 240px cap
                  Expanded(child: Text(row.name, style: base)),
                  const SizedBox(width: CloudySpace.s3),
                  Text(
                    row.value,
                    key: ValueKey('cloudyChartPlateValue$i'),
                    style: mono,
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// `.legend`: wrapping items --space-3 apart, each a mark and its name.
class _ChartLegend extends StatelessWidget {
  /// Constructs the legend row.
  // ignore: unnecessary_type_name_in_constructor
  const _ChartLegend({
    required this.series,
    required this.variant,
    required this.interactive,
    required this.off,
    required this.onToggle,
  });

  final List<CloudyChartSeries> series;
  final CloudyChartVariant variant;
  final bool interactive;
  final Set<int> off;
  final ValueChanged<int> onToggle;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final line = variant == CloudyChartVariant.line;
    return CloudyReadingOrder(
      child: Wrap(
        spacing: CloudySpace.s3,
        runSpacing: CloudySpace.s3,
        children: [
          for (var i = 0; i < series.length; i++)
            if (interactive)
              _LegendToggle(
                key: ValueKey('cloudyChartLegend.${series[i].name}'),
                name: series[i].name,
                color: p.chartSeries[i],
                line: line,
                on: !off.contains(i),
                onPressed: () => onToggle(i),
              )
            else
              _LegendItem(
                key: ValueKey('cloudyChartLegend.${series[i].name}'),
                name: series[i].name,
                color: p.chartSeries[i],
                line: line,
                textColor: p.text3,
                on: true,
              ),
        ],
      ),
    );
  }
}

// `.legend-item`: --t-2 at the body's 1.55.
TextStyle get _legendStyle =>
    CloudyType.base.copyWith(fontSize: CloudyType.sm.fontSize);

class _LegendItem extends StatelessWidget {
  /// Constructs one legend item.
  // ignore: unnecessary_type_name_in_constructor
  const _LegendItem({
    required this.name,
    required this.color,
    required this.line,
    required this.textColor,
    required this.on,
    super.key,
  });

  final String name;
  final Color color;
  final bool line;
  final Color textColor;
  final bool on;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _LegendMark(color: color, line: line, on: on),
        const SizedBox(width: CloudySpace.s2),
        AnimatedDefaultTextStylePreserved(
          duration: CloudyMotion.tint,
          curve: CloudyMotion.standard,
          style: _legendStyle.copyWith(color: textColor),
          child: Text(name),
        ),
      ],
    );
  }
}

/// `.legend-line` (12x3 pill) for a line series, `.legend-swatch` (12x8, a
/// 3px corner) for anything filled. Off hollows to a 1.5px inset ring in its
/// own colour, so nothing changes size.
class _LegendMark extends StatelessWidget {
  /// Constructs a legend mark.
  // ignore: unnecessary_type_name_in_constructor
  const _LegendMark({
    required this.color,
    required this.line,
    required this.on,
  });

  final Color color;
  final bool line;
  final bool on;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('cloudyChartLegendMark'),
      width: 12,
      height: line ? 3 : 8,
      decoration: BoxDecoration(
        color: on ? color : null,
        border: on ? null : Border.all(color: color, width: 1.5),
        borderRadius: line
            ? CloudyRadii.pillAll
            : BorderRadius.circular(CloudyRadii.r1 * 0.3),
      ),
    );
  }
}

/// `.legend-toggle`: a real button whose pressed state is its series being on.
/// --text-3 at rest, --text on hover; off steps to --text-4 and still answers
/// the pointer at --text-3. A coarse pointer gives the row the 44px floor.
class _LegendToggle extends StatefulWidget {
  /// Constructs a legend toggle.
  // ignore: unnecessary_type_name_in_constructor
  const _LegendToggle({
    required this.name,
    required this.color,
    required this.line,
    required this.on,
    required this.onPressed,
    super.key,
  });

  final String name;
  final Color color;
  final bool line;
  final bool on;
  final VoidCallback onPressed;

  @override
  State<_LegendToggle> createState() => _LegendToggleState();
}

class _LegendToggleState extends State<_LegendToggle> {
  final FocusNode _focusNode = FocusNode();

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  bool _coarse(BuildContext context) {
    final platform = Theme.of(context).platform;
    return platform == TargetPlatform.iOS || platform == TargetPlatform.android;
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final coarse = _coarse(context);
    return CloudyPress(
      onPressed: widget.onPressed,
      focusNode: _focusNode,
      semanticLabel: widget.name,
      // The web's press block names .btn and .tab-box only.
      squash: false,
      toggled: widget.on,
      builder:
          (context, {required hovered, required pressed, required focused}) {
            final text = widget.on
                ? (hovered ? p.text : p.text3)
                : (hovered ? p.text3 : p.text4);
            final item = _LegendItem(
              name: widget.name,
              color: widget.color,
              line: widget.line,
              textColor: text,
              on: widget.on,
            );
            return Stack(
              clipBehavior: Clip.none,
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: coarse ? CloudyControls.minTarget : 0,
                  ),
                  child: Align(widthFactor: 1, heightFactor: 1, child: item),
                ),
                // The ring is the web's outline: it takes no layout.
                if (focused)
                  Positioned.fill(
                    child: cloudyFocusRing(
                      focused: true,
                      accent: p.accent,
                      radius: 0,
                      keyline: p.bg,
                      child: const SizedBox.expand(),
                    ),
                  ),
              ],
            );
          },
    );
  }
}

/// The y tick marks: a 4px, 1px rule on each label's axis side, its top at
/// the label's half height (`inset-block-start: 50%`).
class _TickMarkPainter extends CustomPainter {
  /// Constructs the tick-mark painter.
  // ignore: unnecessary_type_name_in_constructor
  const _TickMarkPainter({required this.count, required this.color});

  final int count;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..isAntiAlias = false;
    for (var j = 0; j < count; j++) {
      final centre = size.height * j / (count - 1);
      canvas.drawRect(Rect.fromLTWH(0, centre, size.width, _axis), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _TickMarkPainter oldDelegate) =>
      oldDelegate.count != count || oldDelegate.color != color;
}

/// The gridlines: 1px, dashed `2 5`, on --chart-grid, one per y tick but the
/// floor (the axis line is that one), snapped like `shape-rendering:
/// crispEdges`.
class _GridPainter extends CustomPainter {
  /// Constructs the gridline painter.
  // ignore: unnecessary_type_name_in_constructor
  const _GridPainter({required this.count, required this.color});

  final int count;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..isAntiAlias = false;
    for (var j = 0; j < count - 1; j++) {
      final y = (size.height * j / (count - 1)).floorToDouble();
      for (var x = 0.0; x < size.width; x += _gridDash + _gridGap) {
        canvas.drawRect(
          Rect.fromLTRB(x, y, math.min(x + _gridDash, size.width), y + 1),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GridPainter oldDelegate) =>
      oldDelegate.count != count || oldDelegate.color != color;
}

/// The readout's crosshair: a 1px dashed rule on --text-4 down the plot, its
/// left edge on the reading's x (`inset-inline-start: var(--at)`).
class _CrosshairPainter extends CustomPainter {
  /// Constructs the crosshair painter.
  // ignore: unnecessary_type_name_in_constructor
  const _CrosshairPainter({required this.x, required this.color});

  final double x;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..isAntiAlias = false;
    final left = x.floorToDouble();
    for (var y = 0.0; y < size.height; y += _crossDash + _crossGap) {
      canvas.drawRect(
        Rect.fromLTRB(left, y, left + 1, math.min(y + _crossDash, size.height)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CrosshairPainter oldDelegate) =>
      oldDelegate.x != x || oldDelegate.color != color;
}

/// Paints one series inside the plot's axis lines. A line takes the area
/// and end point [cloudyLineMarks] derives from its points; bars are square
/// fills. [scale] grows the line's points out of the floor (the entrance's
/// `scaleY` from `center bottom`), [barScales] each bar's own; strokes and
/// point diameters stay in logical px at any size or scale.
class CloudyChartSeriesPainter extends CustomPainter {
  /// Constructs the painter.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyChartSeriesPainter({
    required this.values,
    required this.min,
    required this.max,
    required this.variant,
    required this.index,
    required this.count,
    required this.color,
    required this.scale,
    required this.barScales,
    this.active,
  });

  /// One value per sample.
  final List<double> values;

  /// The value at the floor.
  final double min;

  /// The value at the top.
  final double max;

  /// Lines or bars.
  final CloudyChartVariant variant;

  /// This series' place among [count], which seats its bar in each band.
  final int index;

  /// How many series share the bands.
  final int count;

  /// The series slot colour.
  final Color color;

  /// The line entrance's scale from the floor, 0..1.
  final double scale;

  /// Each bar's entrance scale from the floor, 0..1.
  final List<double> barScales;

  /// The readout's sample, drawn as the 11px active point on a line.
  final int? active;

  double _y(double value, double height) {
    final span = max - min;
    final f = span == 0 ? 0.0 : (value - min) / span;
    return height * (1 - f);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final n = values.length;
    final h = size.height;
    if (variant == CloudyChartVariant.bar) {
      final band = size.width / n;
      final group = band * _barGroup;
      final bar = group / count;
      final fill = Paint()..color = color;
      for (var b = 0; b < n; b++) {
        final left = band * b + (band - group) / 2 + bar * index;
        final top = h - (h - _y(values[b], h)) * barScales[b];
        canvas.drawRect(Rect.fromLTRB(left, top, left + bar, h), fill);
      }
      return;
    }
    final points = [
      for (var i = 0; i < n; i++)
        Offset(
          n == 1 ? 0 : size.width * i / (n - 1),
          h - (h - _y(values[i], h)) * scale,
        ),
    ];
    final marks = cloudyLineMarks(points, h);
    if (n >= 2) {
      canvas
        ..drawPath(
          marks.area,
          Paint()..color = color.withValues(alpha: _areaAlpha),
        )
        ..drawPath(
          marks.line,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = _lineWidth
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..color = color,
        );
    }
    final dot = Paint()..color = color;
    canvas.drawCircle(marks.end, _point / 2, dot);
    final a = active;
    if (a != null && a < n) {
      canvas.drawCircle(points[a], _activePoint / 2, dot);
    }
  }

  @override
  bool shouldRepaint(covariant CloudyChartSeriesPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.scale != scale ||
      oldDelegate.active != active ||
      oldDelegate.min != min ||
      oldDelegate.max != max ||
      oldDelegate.variant != variant ||
      oldDelegate.index != index ||
      oldDelegate.count != count ||
      !listEquals(oldDelegate.values, values) ||
      !listEquals(oldDelegate.barScales, barScales);
}

/// One width's shell layout. Its `height` is the plot, the x tick row and the x
/// title stacked.
typedef _ShellGeometry = ({
  double width,
  double yTitleW,
  int yCount,
  double plotLeft,
  double plotW,
  double plotH,
  double tickH,
  double topTickBaseline,
  double xRowH,
  double xTitleH,
});

extension on _ShellGeometry {
  double get height => plotH + xRowH + xTitleH;

  /// The data shell's highest baseline, its top y tick's, for either
  /// [baseline]: a `Text` answers its alphabetic one for both (the SDK's
  /// `RenderParagraph`, flutter/flutter#22625), so the data shell does too.
  double baselineOf(TextBaseline baseline) => topTickBaseline;
}

/// The error and empty states' shell: the plot (the first child) at the
/// geometry's place and width, at least its aspect height and as tall as its
/// overlay needs, then the y title (when [hasYTitle]) beside it and the x
/// title under it. The plot's own height sets the shell's, for layout, dry
/// layout and the intrinsic answers alike, so a parent's spare height never
/// stretches it and an intrinsic parent sees the overlay's height.
class _OverlayShell extends MultiChildRenderObjectWidget {
  /// Constructs the shell.
  // ignore: unnecessary_type_name_in_constructor
  const _OverlayShell({
    required this.geometry,
    required this.hasYTitle,
    required super.children,
    super.key,
  });

  final _ShellGeometry Function(double width) geometry;
  final bool hasYTitle;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderOverlayShell(geometry, hasYTitle: hasYTitle);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderOverlayShell renderObject,
  ) {
    renderObject
      ..geometry = geometry
      ..hasYTitle = hasYTitle;
  }
}

class _OverlayShellParentData extends ContainerBoxParentData<RenderBox>;

class _RenderOverlayShell extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _OverlayShellParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _OverlayShellParentData> {
  /// Constructs the render box.
  // ignore: unnecessary_type_name_in_constructor
  _RenderOverlayShell(this._geometry, {required this._hasYTitle});

  _ShellGeometry Function(double width) _geometry;
  _ShellGeometry Function(double width) get geometry => _geometry;
  set geometry(_ShellGeometry Function(double width) value) {
    _geometry = value;
    markNeedsLayout();
  }

  bool _hasYTitle;
  bool get hasYTitle => _hasYTitle;
  set hasYTitle(bool value) {
    if (value == _hasYTitle) return;
    _hasYTitle = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _OverlayShellParentData) {
      child.parentData = _OverlayShellParentData();
    }
  }

  RenderBox? _after(RenderBox child) =>
      (child.parentData! as _OverlayShellParentData).nextSibling;

  ({RenderBox plot, RenderBox? yTitle, RenderBox? xTitle}) get _parts {
    final plot = firstChild!;
    final second = _after(plot);
    return _hasYTitle
        ? (
            plot: plot,
            yTitle: second,
            xTitle: second == null ? null : _after(second),
          )
        : (plot: plot, yTitle: null, xTitle: second);
  }

  BoxConstraints _plotConstraints(_ShellGeometry g) =>
      BoxConstraints(minWidth: g.plotW, maxWidth: g.plotW, minHeight: g.plotH);

  // The plot's height plus the x tick row and the x title under it.
  double _height(_ShellGeometry g, double plotH) => plotH + g.height - g.plotH;

  double _intrinsicHeight(double width) {
    if (!width.isFinite) return 0;
    final g = _geometry(width);
    final content = _parts.plot.getMaxIntrinsicHeight(g.plotW);
    return _height(g, math.max(g.plotH, content));
  }

  @override
  double computeMinIntrinsicWidth(double height) => 0;

  @override
  double computeMaxIntrinsicWidth(double height) => 0;

  @override
  double computeMinIntrinsicHeight(double width) => _intrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) => _intrinsicHeight(width);

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final width = constraints.maxWidth;
    if (!width.isFinite) return constraints.smallest;
    final g = _geometry(width);
    final plot = _parts.plot.getDryLayout(_plotConstraints(g));
    return constraints.constrain(Size(width, _height(g, plot.height)));
  }

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    assert(
      width.isFinite,
      'CloudyChart stretches to its column: bound its width',
    );
    final g = _geometry(width);
    final (:plot, :yTitle, :xTitle) = _parts;
    plot.layout(_plotConstraints(g), parentUsesSize: true);
    final plotH = plot.size.height;
    (plot.parentData! as _OverlayShellParentData).offset = Offset(
      g.plotLeft,
      0,
    );
    if (yTitle != null) {
      yTitle.layout(
        BoxConstraints.tight(Size(g.yTitleW - CloudySpace.s1, plotH)),
      );
      (yTitle.parentData! as _OverlayShellParentData).offset = Offset.zero;
    }
    if (xTitle != null) {
      xTitle.layout(BoxConstraints.tightFor(width: g.plotW));
      (xTitle.parentData! as _OverlayShellParentData).offset = Offset(
        g.plotLeft,
        plotH + g.xRowH + CloudySpace.s1,
      );
    }
    size = constraints.constrain(Size(width, _height(g, plotH)));
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  // The data shell's baseline, so a baseline-aligned row keeps the chart in
  // place when it goes into error or empty.
  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      _geometry(size.width).baselineOf(baseline);

  @override
  double? computeDryBaseline(
    covariant BoxConstraints constraints,
    TextBaseline baseline,
  ) => constraints.maxWidth.isFinite
      ? _geometry(constraints.maxWidth).baselineOf(baseline)
      : null;
}

/// Sizes its child to the full width it is offered and answers intrinsic and
/// dry-layout height from [heightFor], and the dry baseline from
/// [baselineFor], so a chart sits inside a table, an intrinsic parent or a
/// baseline row without its LayoutBuilder running speculatively. With
/// [ownBaseline] (the loading shell, which paints no ticks) the laid-out
/// baseline is [baselineFor]'s too, so the chart holds the data shell's.
class _HeightForWidth extends SingleChildRenderObjectWidget {
  /// Constructs the height-for-width box.
  // ignore: unnecessary_type_name_in_constructor
  const _HeightForWidth({
    required this.heightFor,
    required this.baselineFor,
    required this.ownBaseline,
    super.child,
  });

  final double Function(double width) heightFor;
  final double Function(double width, TextBaseline baseline) baselineFor;
  final bool ownBaseline;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderHeightForWidth(heightFor, baselineFor, ownBaseline: ownBaseline);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderHeightForWidth renderObject,
  ) {
    renderObject
      ..heightFor = heightFor
      ..baselineFor = baselineFor
      ..ownBaseline = ownBaseline;
  }
}

class _RenderHeightForWidth extends RenderProxyBox {
  /// Constructs the render box.
  // ignore: unnecessary_type_name_in_constructor
  _RenderHeightForWidth(
    this._heightFor,
    this._baselineFor, {
    required this._ownBaseline,
  });

  double Function(double width) _heightFor;

  double Function(double width) get heightFor => _heightFor;

  set heightFor(double Function(double width) value) {
    _heightFor = value;
    markNeedsLayout();
  }

  double Function(double width, TextBaseline baseline) _baselineFor;

  double Function(double width, TextBaseline baseline) get baselineFor =>
      _baselineFor;

  set baselineFor(double Function(double width, TextBaseline baseline) value) {
    _baselineFor = value;
    markNeedsLayout();
  }

  bool _ownBaseline;

  bool get ownBaseline => _ownBaseline;

  set ownBaseline(bool value) {
    if (value == _ownBaseline) return;
    _ownBaseline = value;
    markNeedsLayout();
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) => _ownBaseline
      ? _baselineFor(size.width, baseline)
      : super.computeDistanceToActualBaseline(baseline);

  @override
  double? computeDryBaseline(
    covariant BoxConstraints constraints,
    TextBaseline baseline,
  ) => constraints.maxWidth.isFinite
      ? _baselineFor(constraints.maxWidth, baseline)
      : null;

  // The chart takes its column's width; it asks for none of its own.
  @override
  double computeMinIntrinsicWidth(double height) => 0;

  @override
  double computeMaxIntrinsicWidth(double height) => 0;

  @override
  double computeMinIntrinsicHeight(double width) =>
      width.isFinite ? _heightFor(width) : 0;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      width.isFinite ? _heightFor(width) : 0;

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final width = constraints.maxWidth;
    return constraints.constrain(
      Size(width, width.isFinite ? _heightFor(width) : 0),
    );
  }
}

typedef _OnSeen = void Function({required bool pastLine});

/// How many frames an armed entrance probe has checked the screen, for the
/// test that pins the probe's cost and its disarm after the play.
@visibleForTesting
int debugChartEntranceProbeChecks = 0;

/// While [armed], composites its child under a layer that rechecks, on every
/// frame that composites it, whether any of the child lands on screen, and
/// after each frame where it does calls [onSeen], saying whether it reaches
/// above the view's bottom tenth. Disarmed it paints its child directly, so
/// the layers along its path cache again.
class _EntranceProbe extends SingleChildRenderObjectWidget {
  /// Constructs the probe.
  // ignore: unnecessary_type_name_in_constructor
  const _EntranceProbe({
    required this.armed,
    required this.onSeen,
    super.child,
  });

  final bool armed;
  final _OnSeen onSeen;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderEntranceProbe(
    armed: armed,
    onSeen: onSeen,
    view: View.of(context),
  );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderEntranceProbe renderObject,
  ) {
    renderObject
      ..armed = armed
      ..onSeen = onSeen
      ..view = View.of(context);
  }
}

class _RenderEntranceProbe extends RenderProxyBox {
  /// Constructs the render box.
  // ignore: unnecessary_type_name_in_constructor
  _RenderEntranceProbe({
    required this._armed,
    required this.onSeen,
    required this.view,
  });

  bool _armed;
  _OnSeen onSeen;
  ui.FlutterView view;

  bool get armed => _armed;

  set armed(bool value) {
    if (value == _armed) return;
    _armed = value;
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  // Compositing makes every clip above paint as a clip layer rather than a
  // canvas clip, so the probe can read it off the layer chain.
  @override
  bool get alwaysNeedsCompositing => _armed;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_armed) {
      layer = null;
      super.paint(context, offset);
      return;
    }
    final probe = (layer as _EntranceProbeLayer?) ?? _EntranceProbeLayer()
      ..bounds = offset & size
      ..view = view
      ..onSeen = onSeen;
    layer = probe;
    context.pushLayer(probe, super.paint, offset);
  }
}

class _EntranceProbeLayer extends ContainerLayer {
  Rect bounds = Rect.zero;
  ui.FlutterView? view;
  _OnSeen? onSeen;
  bool _pending = false;

  // Re-added on every frame, so it sees any ancestor move it: a scroll, a
  // swapped scroll position, a transform, a route.
  @override
  bool get alwaysNeedsAddToScene => true;

  @override
  void addToScene(ui.SceneBuilder builder) {
    super.addToScene(builder);
    assert(() {
      debugChartEntranceProbeChecks++;
      return true;
    }(), 'counts in debug builds only');
    final view = this.view;
    if (_pending || view == null) return;
    final visible = _visible();
    if (visible == null) return;
    final screen = Offset.zero & view.physicalSize;
    if (visible.intersect(screen).isEmpty) return;
    // ui.js's line: `rootMargin: '0px 0px -10% 0px'`
    final pastLine = !visible
        .intersect(
          Rect.fromLTWH(
            0,
            0,
            screen.width,
            screen.height * (1 - _viewBottomMargin),
          ),
        )
        .isEmpty;
    _pending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pending = false;
      onSeen?.call(pastLine: pastLine);
    });
  }

  // The child's box, clipped by every clip layer above it and carried up
  // each layer's transform to the scene's physical pixels; null once a clip
  // hides all of it.
  Rect? _visible() {
    var visible = bounds;
    Layer child = this;
    for (var above = parent; above != null; above = above.parent) {
      final clip = switch (above) {
        ClipRectLayer(:final clipRect) => clipRect,
        ClipRRectLayer(:final clipRRect) => clipRRect?.outerRect,
        ClipRSuperellipseLayer(:final clipRSuperellipse) =>
          clipRSuperellipse?.outerRect,
        ClipPathLayer(:final clipPath) => clipPath?.getBounds(),
        _ => null,
      };
      if (clip != null) visible = visible.intersect(clip);
      if (visible.isEmpty) return null;
      final transform = Matrix4.identity();
      above.applyTransform(child, transform);
      visible = MatrixUtils.transformRect(transform, visible);
      child = above;
    }
    return visible;
  }
}
