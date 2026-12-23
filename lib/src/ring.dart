// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyRing: ring progress (components.css "---- Ring progress ----"), the
// meter's radial form for a card that has height and no width. A sunken track
// circle and one arc from twelve o'clock, both on the viewBox-100 contract
// (radius 45, stroke 8, so the stroke's outer edge lands at 49 and nothing
// clips), butt caps so an empty ring paints no dot, and an optional centre
// readout capped at the inscribed square. `.loading` is the indeterminate
// form: a turning arc whose tail breathes.
import 'dart:math' as math;
import 'dart:ui' show SemanticsRole;

import 'package:cloudy_xui/src/meter.dart';
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/spring.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The web classes one widget maps onto: the meter's thresholds and
/// vocabulary, plus the indeterminate `.loading` form.
enum CloudyRingVariant {
  /// `.ring`: the arc `--accent`, the reading `--text`.
  normal,

  /// `.ring.warn`: the arc and the reading take `--warning`.
  warn,

  /// `.ring.over`: the ring's error; arc and reading take `--danger`.
  over,

  /// `.ring.unknown`: no reading; the reading says so in `--text-4` and the
  /// ring stays empty.
  unknown,

  /// `.ring.loading`: indeterminate, a turning arc that breathes; announced
  /// as a busy indicator, never as a reading.
  loading,
}

/// The two ring sizes (`.ring` and `.ring-sm`).
enum CloudyRingSize {
  /// 96px at 1.0x text: room for a `--t-6` reading over a `--t-1` label.
  md,

  /// `.ring-sm`, 64px at 1.0x text: a `--t-4` reading, alone.
  sm,
}

/// The resolved costume for one state: the arc and the reading.
typedef CloudyRingColors = ({Color fill, Color value});

/// Resolves a ring's (arc, reading) for a state: warn and over colour both,
/// unknown drops the reading to text4.
CloudyRingColors cloudyRingColors(
  CloudyPalette p, {
  required CloudyRingVariant variant,
}) {
  return switch (variant) {
    CloudyRingVariant.warn => (fill: p.warning, value: p.warning),
    CloudyRingVariant.over => (fill: p.danger, value: p.danger),
    CloudyRingVariant.unknown => (fill: p.accent, value: p.text4),
    _ => (fill: p.accent, value: p.text),
  };
}

/// One widget for ring progress. A determinate ring announces
/// [semanticLabel] with its reading; the [CloudyRingVariant.loading] ring is
/// a busy indicator with no reading at all.
///
/// ```dart
/// CloudyRing(
///   value: 0.62,
///   semanticLabel: 'Object storage',
///   semanticValue: '62 percent used',
///   valueText: '62%',
///   label: 'used',
/// )
/// ```
class CloudyRing extends StatelessWidget {
  /// Constructs a [CloudyRing].
  // ignore: unnecessary_type_name_in_constructor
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
         'CloudyRing: the small ring holds the reading alone',
       );

  /// The share, 0..1 (`--ring-v`); 1 and above paints a closed ring.
  final double value;

  /// The announced name (`aria-label`).
  final String semanticLabel;

  /// Which state the ring is in.
  final CloudyRingVariant variant;

  /// The ring's diameter.
  final CloudyRingSize size;

  /// The centre reading, mono (`62%`, or `–` when unknown).
  final String? valueText;

  /// What the ring counts, under the reading; the small ring takes none.
  final String? label;

  /// The announced reading (`aria-valuetext`); defaults to [valueText], then
  /// to the value as a percentage.
  final String? semanticValue;

  // Geometry, not tokens: the inscribed square is 70.7 percent of the
  // diameter, so 96 leaves 68px for a --t-6 reading over a --t-1 label and 64
  // leaves 45px, which holds the reading alone. The box grows with the text
  // scale so that ratio holds at every size: the web's px box would let a
  // larger reading wrap and run across the arc.
  static const double _md = 96;
  static const double _sm = 64;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final colors = cloudyRingColors(p, variant: variant);
    final valueSize = size == CloudyRingSize.md
        ? CloudyType.xl.fontSize!
        : CloudyType.md.fontSize!;
    // The box takes the reading's own scale factor, not the scaler applied
    // to the box: a nonlinear scaler grows small text more than large, and a
    // box scaled as a 96px "font" would fall behind its own reading.
    final scaler = MediaQuery.textScalerOf(context);
    final diameter =
        (size == CloudyRingSize.md ? _md : _sm) *
        scaler.scale(valueSize) /
        valueSize;
    final loading = variant == CloudyRingVariant.loading;
    final reduce = cloudyReduceMotion(context);
    final clamped = variant == CloudyRingVariant.unknown
        ? 0.0
        : value.clamp(0.0, 1.0);
    final arc = loading
        ? _CloudyRingLoading(track: p.well, fill: colors.fill, reduce: reduce)
        : _CloudyRingDeterminate(
            track: p.well,
            fill: colors.fill,
            value: clamped,
            reduce: reduce,
          );
    final hasCenter = valueText != null || label != null;
    return Semantics(
      container: true,
      label: semanticLabel,
      value: loading
          ? null
          : semanticValue ?? valueText ?? '${(clamped * 100).round()}%',
      role: loading ? SemanticsRole.loadingSpinner : null,
      child: ExcludeSemantics(
        child: _ScaleDownSquare(
          dimension: diameter,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(child: arc),
              if (hasCenter)
                // Capped at the inscribed square's width and free to run
                // past the box's height, as the web's grid item overflows
                // visibly rather than clipping.
                OverflowBox(
                  maxWidth: diameter * 0.7,
                  maxHeight: double.infinity,
                  child: Column(
                    key: const ValueKey('cloudyRingCenter'),
                    mainAxisSize: MainAxisSize.min,
                    spacing: 2,
                    children: [
                      if (valueText != null)
                        Text(
                          valueText!,
                          key: const ValueKey('cloudyRingValue'),
                          textAlign: TextAlign.center,
                          style: CloudyType.scaled(
                            CloudyType.statValue.copyWith(
                              fontSize: valueSize,
                              letterSpacing: 0,
                              color: colors.value,
                            ),
                            scaler,
                          ),
                        ),
                      if (label != null)
                        Text(
                          label!,
                          key: const ValueKey('cloudyRingLabel'),
                          textAlign: TextAlign.center,
                          style: CloudyType.xs.copyWith(
                            height: 1.2,
                            color: p.text3,
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The ring's square at [dimension], scaled down whole, arc and reading
/// together, into a parent that offers less on either axis, and centred in
/// one that forces more: the reading keeps its share of the hole, and the arc
/// never stretches past the box the reading was laid out in.
class _ScaleDownSquare extends StatelessWidget {
  /// Constructs the square.
  // ignore: unnecessary_type_name_in_constructor
  const _ScaleDownSquare({required this.dimension, required this.child});

  final double dimension;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: SizedBox.square(
        key: const ValueKey('cloudyRing'),
        dimension: dimension,
        child: child,
      ),
    );
  }
}

/// Paints the ring on the viewBox-100 contract: the track circle and one arc
/// spanning [start]..[end] (fractions of the circle, clockwise from twelve
/// o'clock), the whole arc turned by [rotation] radians and drawn at
/// [opacity]. A span of 1 or more paints closed; 0 or less paints no arc.
class CloudyRingPainter extends CustomPainter {
  /// Constructs the painter.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyRingPainter({
    required this.track,
    required this.fill,
    required this.start,
    required this.end,
    this.rotation = 0,
    this.opacity = 1,
  });

  /// The track colour (`--well`).
  final Color track;

  /// The arc colour.
  final Color fill;

  /// Where the arc starts, as a fraction of the circle.
  final double start;

  /// Where the arc ends, as a fraction of the circle.
  final double end;

  /// The arc's turn, radians clockwise.
  final double rotation;

  /// The arc's opacity, 0..1.
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    // viewBox 0 0 100 100, r 45, stroke-width 8: uniform, so the stroke
    // scales with the ring the way a donut's thickness should.
    final unit = size.shortestSide / 100;
    final center = size.center(Offset.zero);
    final radius = 45 * unit;
    Paint stroke(Color color) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8 * unit
      ..strokeCap = StrokeCap.butt
      ..color = color;
    canvas.drawCircle(center, radius, stroke(track));
    final span = end - start;
    if (span <= 0) return;
    final arc = stroke(fill.withValues(alpha: fill.a * opacity));
    if (span >= 1) {
      canvas.drawCircle(center, radius, arc);
      return;
    }
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2 + 2 * math.pi * start + rotation,
      2 * math.pi * span,
      false,
      arc,
    );
  }

  @override
  bool shouldRepaint(covariant CloudyRingPainter oldDelegate) =>
      oldDelegate.track != track ||
      oldDelegate.fill != fill ||
      oldDelegate.start != start ||
      oldDelegate.end != end ||
      oldDelegate.rotation != rotation ||
      oldDelegate.opacity != opacity;
}

/// The determinate arc: the sweep travels over `--dur-far`, on Android on the
/// default spring (the named deviation from transform-and-opacity, since the
/// arc's length IS the value) and the colour over `--dur-tint`. Reduced
/// motion keeps the value and drops the travel to it; the colour still fades.
class _CloudyRingDeterminate extends StatelessWidget {
  /// Constructs the determinate arc at [value].
  // ignore: unnecessary_type_name_in_constructor
  const _CloudyRingDeterminate({
    required this.track,
    required this.fill,
    required this.value,
    required this.reduce,
  });

  final Color track;
  final Color fill;
  final double value;
  final bool reduce;

  @override
  Widget build(BuildContext context) {
    final travel = cloudyMove(
      Theme.of(context).platform,
      CloudyMotion.far,
      CloudyMotion.standard,
    );
    return TweenAnimationBuilderPreserved<Color?>(
      tween: ColorTween(end: fill),
      duration: CloudyMotion.tint,
      curve: CloudyMotion.standard,
      builder: (context, color, _) => TweenAnimationBuilderPreserved<double>(
        tween: Tween<double>(end: value),
        duration: reduce ? Duration.zero : travel.duration,
        curve: travel.move,
        builder: (context, v, _) => CustomPaint(
          key: const ValueKey('cloudyRingArc'),
          painter: CloudyRingPainter(
            track: track,
            fill: color!,
            start: 0,
            end: v,
          ),
        ),
      ),
    );
  }
}

/// `.ring.loading`: two clocks on one arc. A 1.4s linear turn, and a 1.5s
/// ease-in-out breath (alternate) opening the arc from 16 to 46 percent with
/// its head held at the path's midpoint, so the head keeps one speed around
/// the rim and the tail swings behind it. Reduced motion replaces the pair
/// with a 31 percent arc held at its own anchor, its opacity pulsing to the
/// 3:1 graphics floor over the track on the same 1.4s ease-in-out tempo.
class _CloudyRingLoading extends StatefulWidget {
  /// Constructs the loading arc.
  // ignore: unnecessary_type_name_in_constructor
  const _CloudyRingLoading({
    required this.track,
    required this.fill,
    required this.reduce,
  });

  final Color track;
  final Color fill;
  final bool reduce;

  @override
  State<_CloudyRingLoading> createState() => _CloudyRingLoadingState();
}

class _CloudyRingLoadingState extends State<_CloudyRingLoading>
    with TickerProviderStateMixin {
  // The web's own keyframe clocks (`spin 1.4s linear`, `ring-tail-breathe
  // 1.5s ease-in-out alternate`, `ring-hold 1.4s ease-in-out`). Preserve, as
  // every package clock is: `repeat` runs whole under the OS
  // disable-animations flag either way.
  late final AnimationController _turn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
    animationBehavior: AnimationBehavior.preserve,
  );
  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
    animationBehavior: AnimationBehavior.preserve,
  );

  @override
  void initState() {
    super.initState();
    _run();
  }

  @override
  void didUpdateWidget(covariant _CloudyRingLoading oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reduce != widget.reduce) _run();
  }

  void _run() {
    // The turn clock doubles as the reduced-motion pulse's clock: both run
    // 1.4s. The breath only runs while the arc turns.
    if (!_turn.isAnimating) _turn.repeat();
    if (widget.reduce) {
      _breath.stop();
    } else if (!_breath.isAnimating) {
      _breath.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _turn.dispose();
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_turn, _breath]),
      builder: (context, _) {
        final CloudyRingPainter painter;
        if (widget.reduce) {
          // ring-hold: 1 -> trough at 50% -> 1, eased per half. The trough is
          // where the arc lands on the 3:1 floor over the track: an opacity
          // over the painted arc, never a color-mix of its declared channels.
          final dim = cloudyQuietShare(
            widget.track,
            (share) => Color.alphaBlend(
              widget.fill.withValues(alpha: share),
              widget.track,
            ),
          );
          final t = _turn.value;
          final half = t < 0.5 ? t * 2 : (t - 0.5) * 2;
          final e = Curves.easeInOut.transform(half);
          final opacity = t < 0.5 ? 1 + (dim - 1) * e : dim + (1 - dim) * e;
          painter = CloudyRingPainter(
            track: widget.track,
            fill: widget.fill,
            start: 0.19,
            end: 0.50,
            opacity: opacity,
          );
        } else {
          // dasharray 16 -> 46 with dashoffset -34 -> -4: the arc runs from
          // 34 - 30e to 50 percent while the whole arc turns.
          final e = Curves.easeInOut.transform(_breath.value);
          painter = CloudyRingPainter(
            track: widget.track,
            fill: widget.fill,
            start: (34 - 30 * e) / 100,
            end: 0.50,
            rotation: 2 * math.pi * _turn.value,
          );
        }
        return CustomPaint(
          key: const ValueKey('cloudyRingArc'),
          painter: painter,
        );
      },
    );
  }
}
