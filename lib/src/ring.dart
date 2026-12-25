// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyRing: how full something is, where there is room for a mark and none
// for a line: at the end of a row, in a page's head, or large with its reading
// in it.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;
import 'dart:ui' show SemanticsRole;

import 'package:cloudy_xui/src/endless.dart';
import 'package:cloudy_xui/src/gauge.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/words.dart';
import 'package:flutter/widgets.dart';

/// What a [CloudyRing] says about its level.
enum CloudyRingVariant {
  /// Nothing to note: in the accent when it is large, quiet in a row and in a
  /// head.
  normal,

  /// Close to full.
  warn,

  /// Full, or over what there is.
  over,

  /// There is no reading: a ring of dots, so that it never looks like nothing
  /// used.
  unknown,

  /// The reading is on its way: an arc that turns. A screen reader hears that
  /// it is busy, never a level.
  loading,
}

/// The sizes of a [CloudyRing]. Each grows with the text beside or in it.
enum CloudyRingSize {
  /// 96px, with a reading and a word under it.
  md,

  /// 64px, with a reading.
  sm,

  /// 20px, in a page's head.
  head,

  /// 14px, at the end of a row.
  row,
}

/// The colours of one state: the arc and the reading.
typedef CloudyRingColors = ({Color fill, Color value});

/// Resolves a ring's (arc, reading) for a state.
CloudyRingColors cloudyRingColors(
  CloudyPalette p, {
  required CloudyRingVariant variant,
  CloudyRingSize size = CloudyRingSize.md,
}) => switch (variant) {
  CloudyRingVariant.warn => (fill: p.warning, value: p.warning),
  CloudyRingVariant.over => (fill: p.danger, value: p.danger),
  CloudyRingVariant.unknown => (fill: p.text4, value: p.text4),
  // One of many in a list never calls for the eye.
  CloudyRingVariant.normal || CloudyRingVariant.loading => (
    fill: size.index >= CloudyRingSize.head.index ? p.text4 : p.accent,
    value: p.text,
  ),
};

/// How full something is, as a ring.
///
/// ```dart
/// CloudyRing(
///   value: 0.62,
///   size: CloudyRingSize.row,
///   semanticLabel: 'Context used',
/// )
/// ```
///
/// The two small sizes only show, so they stand beside something that says what
/// they mean. The two large ones carry their reading in [valueText]. A new
/// level sweeps, a new state fades, and neither builds or lays out anything.
class CloudyRing extends StatefulWidget {
  /// Constructs a [CloudyRing].
  const CloudyRing({
    required this.value,
    required this.semanticLabel,
    super.key,
    this.variant = CloudyRingVariant.normal,
    this.size = CloudyRingSize.md,
    this.valueText,
    this.label,
    this.semanticValue,
  }) : assert(
         size == CloudyRingSize.md || label == null,
         'CloudyRing: only the large ring has room for a word',
       ),
       assert(
         size == CloudyRingSize.md ||
             size == CloudyRingSize.sm ||
             valueText == null,
         'CloudyRing: a ring in a row or a head has no room for a reading',
       );

  /// The level, 0 to 1; 1 and above is a closed ring.
  final double value;

  /// What a screen reader calls it.
  final String semanticLabel;

  /// Which state the ring is in.
  final CloudyRingVariant variant;

  /// How large it is.
  final CloudyRingSize size;

  /// The reading in it (`62%`, or `–` when unknown).
  final String? valueText;

  /// One word under the reading, what it counts; the large ring alone has room
  /// for it.
  final String? label;

  /// What a screen reader says for the reading; defaults to [valueText], then
  /// to the level in percent.
  final String? semanticValue;

  @override
  State<CloudyRing> createState() => _CloudyRingState();
}

class _CloudyRingState extends State<CloudyRing> with TickerProviderStateMixin {
  CloudyGaugeRun? _run;

  // How far the turning arc is shown, and its turn; made when it first waits.
  CloudyGlide? _busy;
  CloudyWaitingArc? _turn;

  late CloudyPalette _palette;
  late CloudyRingColors _colors;
  bool _still = false;

  bool get _loading => widget.variant == CloudyRingVariant.loading;

  double get _level => switch (widget.variant) {
    CloudyRingVariant.unknown || CloudyRingVariant.loading => 0,
    _ => widget.value.clamp(0.0, 1.0),
  };

  // The round ends reach past the arc, so one that is almost full stops short
  // of its start: only a full ring is closed.
  double get _sweep {
    final level = _level;
    final (edge, _, width) = _sizes;
    final gap = math.asin(width / (edge - width)) * 1.3 / math.pi;
    return level == 1 ? 1 : math.min(level, 1 - gap);
  }

  CloudyReading get _reading => widget.variant == CloudyRingVariant.unknown
      ? CloudyReading.none
      : CloudyReading.fresh;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = cloudyReduceMotion(context);
    _head();
    _sync();
  }

  @override
  void didUpdateWidget(CloudyRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    _head();
  }

  void _head() {
    final p = _palette = CloudyTokens.of(context).palette;
    _colors = cloudyRingColors(p, variant: widget.variant, size: widget.size);
    final run = _run;
    if (run == null) {
      _run = CloudyGaugeRun(
        this,
        level: _sweep,
        color: _colors.fill,
        state: widget.variant,
        reading: _reading,
      );
      if (_loading) _wait(shown: true);
      return;
    }
    run.head(
      context,
      level: _sweep,
      color: _colors.fill,
      state: widget.variant,
      palette: p,
      reading: _reading,
    );
    if (_loading) {
      _wait();
    } else if (_busy case final busy? when busy.goal != 0) {
      busy.go(context, 0, moves: false);
    }
  }

  void _wait({bool shown = false}) {
    (_busy ??= CloudyGlide(
      vsync: this,
      value: shown ? 1 : 0,
    )..addListener(_rest)).go(context, 1, moves: false);
    _turn ??= CloudyWaitingArc();
    _sync();
  }

  // The turn ends once its arc has faded out.
  void _rest() {
    if (!_busy!.moving && _busy!.value == 0) _turn?.runs = false;
  }

  void _sync() => _turn
    ?..still = _still
    ..runs =
        TickerMode.valuesOf(context).enabled && (_loading || _busy!.value > 0);

  @override
  void dispose() {
    _run?.dispose();
    _busy?.dispose();
    _turn?.dispose();
    super.dispose();
  }

  // The large sizes keep their reading's square inside the hole: the box grows
  // by the reading's own factor, so a scaler that grows small text more than
  // large never lets the reading run into the arc.
  static const double _md = 96;
  static const double _sm = 64;

  // The ring's edge, its reading's style and the arc's width.
  (double, TextStyle, double) get _sizes => switch (widget.size) {
    CloudyRingSize.md => (_md, CloudyType.figure, CloudyControls.level),
    CloudyRingSize.sm => (_sm, CloudyType.name, 8.0),
    CloudyRingSize.head => (
      CloudyControls.ringInHead,
      CloudyType.name,
      CloudyControls.ringInHead / 5,
    ),
    CloudyRingSize.row => (
      CloudyControls.ringInRow,
      CloudyType.note,
      CloudyControls.ringInRow / 5,
    ),
  };

  @override
  Widget build(BuildContext context) {
    final CloudyRing(:valueText, :label) = widget;
    final (edge, reading, width) = _sizes;
    final scaler = MediaQuery.textScalerOf(context);
    final grown = scaler.scale(reading.fontSize!) / reading.fontSize!;
    Widget ring = CustomPaint(
      key: const ValueKey('cloudyRingArc'),
      size: Size.square(edge * grown),
      painter: CloudyRingPainter(
        run: _run!,
        palette: _palette,
        level: _level,
        fill: _colors.fill,
        stroke: width / edge,
        busy: _busy,
        turn: _turn,
      ),
    );
    // It paints in every frame while it waits: alone.
    if (_busy != null) ring = RepaintBoundary(child: ring);
    if (widget.size case CloudyRingSize.md || CloudyRingSize.sm) {
      ring = _WithReading(
        ring: ring,
        diameter: edge * grown,
        valueText: valueText,
        valueStyle: reading.copyWith(
          color: _colors.value,
          fontFeatures: CloudyType.tnum,
        ),
        state: widget.variant,
        label: label,
        labelColor: _palette.text4,
      );
    }
    return Semantics(
      container: true,
      label: widget.semanticLabel,
      value: _loading
          ? null
          : widget.semanticValue ?? valueText ?? '${(_level * 100).round()}%',
      role: _loading ? SemanticsRole.loadingSpinner : null,
      child: ExcludeSemantics(
        // Into a parent that offers less it shrinks whole, arc and reading.
        child: FittedBox(fit: BoxFit.scaleDown, child: ring),
      ),
    );
  }
}

/// The arc of a ring that waits. One that is [still] fades up and down where it
/// stands, and a fade is slow. Internal.
class CloudyWaitingArc extends CloudyTurn {
  /// Whether it fades where it stands instead of turning.
  bool still = false;

  /// How strong the arc is at [ms].
  double strengthAt(double ms) =>
      still ? 0.75 + 0.25 * math.cos(CloudyTurn.at(ms) * 2 * math.pi) : 1;

  // From the ring's ground to the arc a person tells at most as many steps of
  // colour apart.
  static const double _shades = 35;

  @override
  bool get isQuick => !still;

  @override
  double wayTo(double at) =>
      (strengthAt(at) - strengthAt(shown)).abs() * _shades;
}

class _WithReading extends StatelessWidget {
  const _WithReading({
    required this.ring,
    required this.diameter,
    required this.valueText,
    required this.valueStyle,
    required this.state,
    required this.label,
    required this.labelColor,
  });

  final Widget ring;
  final double diameter;
  final String? valueText;
  final TextStyle valueStyle;
  final Object state;
  final String? label;
  final Color labelColor;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    key: const ValueKey('cloudyRing'),
    dimension: diameter,
    child: Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        ring,
        // Each on one line, smaller where it would run into the arc, and free
        // to be taller than the ring rather than cut.
        OverflowBox(
          maxWidth: diameter * 0.64,
          maxHeight: double.infinity,
          child: Column(
            key: const ValueKey('cloudyRingCenter'),
            mainAxisSize: MainAxisSize.min,
            children: [
              CloudySwap(
                state: valueText != null,
                child: switch (valueText) {
                  final valueText? => FittedBox(
                    fit: BoxFit.scaleDown,
                    child: CloudyClock(
                      builder: (context, vsync) => CloudyWords(
                        valueText,
                        vsync: vsync,
                        textKey: const ValueKey('cloudyRingValue'),
                        maxLines: 1,
                        softWrap: false,
                        style: valueStyle,
                        keeps: AlignmentDirectional.center,
                      ),
                    ),
                  ),
                  // The word keeps its place while the reading is on its way.
                  null when state == CloudyRingVariant.loading => Text(
                    '',
                    style: valueStyle,
                  ),
                  null => const SizedBox.shrink(),
                },
              ),
              if (label != null)
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label!,
                    key: const ValueKey('cloudyRingLabel'),
                    style: CloudyType.note.copyWith(
                      height: 1,
                      color: labelColor,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Paints a ring at the numbers of a [CloudyGaugeRun], and over it the arc of
/// one that waits. Internal.
class CloudyRingPainter extends CustomPainter {
  /// Paints [run].
  CloudyRingPainter({
    required this.run,
    required this.palette,
    required this.level,
    required this.fill,
    required this.stroke,
    this.busy,
    this.turn,
  }) : super(repaint: Listenable.merge([run.repaint, busy, turn]));

  /// The numbers.
  final CloudyGaugeRun run;

  /// The colours round the arc.
  final CloudyPalette palette;

  /// Where the level heads.
  final double level;

  /// The colour the arc heads for.
  final Color fill;

  /// The arc's width, as a share of the ring's.
  final double stroke;

  /// How far the turning arc is shown.
  final CloudyGlide? busy;

  /// The turn of the arc.
  final CloudyWaitingArc? turn;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final width = size.width * stroke;
    final box = (Offset.zero & size).deflate(width / 2);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    final color = run.color(palette);
    final none = run.none;
    if (none > 0) {
      _dots(canvas, box, width, color.withValues(alpha: color.a * none));
    }
    if (none < 1) {
      final free = cloudyGaugeFree(palette);
      canvas.drawOval(
        box,
        line..color = free.withValues(alpha: free.a * (1 - none)),
      );
    }
    final share = run.level.clamp(0.0, 1.0);
    if (share == 1) {
      canvas.drawOval(box, line..color = color);
    } else if (share > 0) {
      canvas.drawArc(
        box,
        -math.pi / 2,
        share * 2 * math.pi,
        false,
        // The round ends of an arc that has only just begun are a whole dot:
        // it comes up over the first hundredth.
        line
          ..color = color.withValues(
            alpha: color.a * math.min(1, share / 0.01),
          ),
      );
    }
    final shown = (busy?.value ?? 0).clamp(0.0, 1.0);
    if (shown == 0) return;
    final turn = this.turn!;
    final strength = turn.strengthAt(turn.painted());
    canvas.drawArc(
      box,
      -math.pi / 2 + (turn.still ? 0 : turn.value * 2 * math.pi),
      0.28 * 2 * math.pi,
      false,
      line..color = color.withValues(alpha: color.a * shown * strength),
    );
  }

  static void _dots(Canvas canvas, Rect box, double width, Color color) {
    final count = (box.width * math.pi / (width * 1.6)).round();
    for (var i = 0; i < count; i++) {
      final at = i / count * 2 * math.pi;
      canvas.drawCircle(
        box.center + Offset(math.sin(at), -math.cos(at)) * (box.width / 2),
        width * 0.3,
        Paint()..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(CloudyRingPainter oldDelegate) =>
      oldDelegate.level != level ||
      oldDelegate.fill != fill ||
      oldDelegate.palette != palette ||
      oldDelegate.stroke != stroke ||
      oldDelegate.busy != busy ||
      oldDelegate.turn != turn;
}
