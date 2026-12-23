// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyMeter: the meter family (components.css "---- Meter ----"): a level
// against a capacity. A head of label and reading on one baseline, a sunken
// pill track whose fill rides scaleX from the left, an optional limit tick
// standing ABOVE the track, and an optional hint naming what the limit means.
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/skeleton.dart';
import 'package:cloudy_xui/src/spring.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The web classes one widget maps onto (`status.md` §The state table).
enum CloudyMeterVariant {
  /// `.meter`: the reading in `--text`, the fill `--accent`.
  normal,

  /// `.meter.warn`: the fill and the reading take `--warning`.
  warn,

  /// `.meter.over`: the meter's error; fill and reading take `--danger`.
  over,

  /// `.meter.unknown`: a configured meter with no reading; the reading says
  /// so in `--text-4` and the track stays empty.
  unknown,

  /// Loading: a skeleton in the reading's slot, the track left empty.
  loading,
}

/// The resolved costume for one state: the fill, the reading and the label.
typedef CloudyMeterColors = ({Color fill, Color value, Color label});

/// The quietest whole-percent share whose painted (8-bit) [composite] over
/// [track] still clears the 3:1 graphics floor against the track.
///
/// The web picks its disabled meter fills (`.meter[aria-disabled="true"]`, a
/// `color-mix()` into the track) and the ring's reduced-motion trough
/// (`--ring-hold-dim`, the painted arc at that opacity) by this rule and
/// writes the result down per theme. Deriving it holds the rule on the
/// package's own painted colours and under the dynamic accent; each caller
/// passes the composite its web rule paints, and the shipped palettes land
/// on every web share.
double cloudyQuietShare(Color track, Color Function(double share) composite) {
  final lt = track.computeLuminance();
  for (var percent = 1; percent < 100; percent++) {
    final mixed = composite(percent / 100);
    final lm = Color(mixed.toARGB32()).computeLuminance();
    final hi = lm > lt ? lm : lt;
    final lo = lm > lt ? lt : lm;
    if ((hi + 0.05) / (lo + 0.05) >= 3) return percent / 100;
  }
  return 1;
}

/// Resolves a meter's (fill, value, label) for a state. Warn and over colour
/// the fill and the reading; unknown drops the reading to text4. Disabled
/// takes both lines to textDisabled and drops the fill to the quiet form of
/// its state colour, mixed into the well at [cloudyQuietShare].
CloudyMeterColors cloudyMeterColors(
  CloudyPalette p, {
  required CloudyMeterVariant variant,
  required bool enabled,
}) {
  final state = switch (variant) {
    CloudyMeterVariant.warn => p.warning,
    CloudyMeterVariant.over => p.danger,
    _ => p.accent,
  };
  if (!enabled) {
    Color mix(double share) => CloudyMix.tint(state, share, p.well, p);
    return (
      fill: mix(cloudyQuietShare(p.well, mix)),
      value: p.textDisabled,
      label: p.textDisabled,
    );
  }
  final value = switch (variant) {
    CloudyMeterVariant.warn => p.warning,
    CloudyMeterVariant.over => p.danger,
    CloudyMeterVariant.unknown => p.text4,
    _ => p.text,
  };
  return (fill: state, value: value, label: p.text2);
}

/// One widget for the meter family. Reach for `CloudyProgress` when the number
/// climbs to 100 and the job is then done; reach for a meter when the number
/// can sit anywhere and 100 is a problem.
///
/// ```dart
/// CloudyMeter(
///   label: 'Object storage',
///   value: 0.62,
///   valueText: '9.2 / 15 GB',
///   semanticValue: '9.2 GB of 15 GB used',
///   limit: 0.8,
///   hint: 'Soft limit at 12 GB. Above it, uploads queue instead of failing.',
/// )
/// ```
class CloudyMeter extends StatelessWidget {
  /// Constructs a [CloudyMeter].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyMeter({
    required this.label,
    required this.value,
    required this.valueText,
    super.key,
    this.variant = CloudyMeterVariant.normal,
    this.limit,
    this.hint,
    this.semanticValue,
    this.enabled = true,
  });

  /// What is being measured, sentence case.
  final String label;

  /// The level, 0..1 (`--meter-v`).
  final double value;

  /// The visible reading, mono and tabular (`9.2 / 15 GB`, or `–` when
  /// unknown). Under [CloudyMeterVariant.loading] it only sizes the skeleton.
  final String valueText;

  /// Which state the meter is in.
  final CloudyMeterVariant variant;

  /// The limit tick's position, 0..1 (`--meter-limit`); null draws no tick.
  final double? limit;

  /// What the limit means; the tick has no voice of its own.
  final String? hint;

  /// The announced reading (`aria-valuetext`); defaults to [valueText].
  final String? semanticValue;

  /// False is `[aria-disabled="true"]`: a meter whose feature is off.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final colors = cloudyMeterColors(p, variant: variant, enabled: enabled);
    final reduce = cloudyReduceMotion(context);
    final empty =
        variant == CloudyMeterVariant.loading ||
        variant == CloudyMeterVariant.unknown;
    final level = empty ? 0.0 : value.clamp(0.0, 1.0);
    final loading = variant == CloudyMeterVariant.loading;
    // One node for the meter, its reading announced as the value; the hint
    // follows as its own node, since the tick has no voice and the hint is
    // what names the limit.
    final meter = Semantics(
      container: true,
      label: label,
      value: loading ? null : (semanticValue ?? valueText),
      enabled: enabled ? null : false,
      child: ExcludeSemantics(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: CloudySpace.s2,
          children: [
            _MeterHead(
              label: label,
              valueText: valueText,
              loading: loading,
              labelColor: colors.label,
              valueColor: colors.value,
            ),
            _MeterBody(
              level: level,
              limit: limit?.clamp(0.0, 1.0),
              fill: colors.fill,
              reduce: reduce,
            ),
          ],
        ),
      ),
    );
    if (hint == null) return meter;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: CloudySpace.s2,
      children: [
        meter,
        Text(
          hint!,
          key: const ValueKey('cloudyMeterHint'),
          style: CloudyType.xs.copyWith(
            fontWeight: CloudyType.w400,
            color: p.text4,
          ),
        ),
      ],
    );
  }
}

/// `.meter-head`: label and reading on one baseline, `--space-3` apart; the
/// label truncates, the reading never wraps.
class _MeterHead extends StatelessWidget {
  /// Constructs the head with its strings and resolved colours.
  // ignore: unnecessary_type_name_in_constructor
  const _MeterHead({
    required this.label,
    required this.valueText,
    required this.loading,
    required this.labelColor,
    required this.valueColor,
  });

  final String label;
  final String valueText;
  final bool loading;
  final Color labelColor;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    final valueStyle = CloudyType.data.copyWith(
      fontWeight: CloudyType.w500,
      height: 1.3,
      color: valueColor,
    );
    final reading = Text(
      valueText,
      key: const ValueKey('cloudyMeterValue'),
      maxLines: 1,
      softWrap: false,
      style: valueStyle,
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      spacing: CloudySpace.s3,
      children: [
        Expanded(
          child: Text(
            label,
            key: const ValueKey('cloudyMeterLabel'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: CloudyType.fieldLabel.copyWith(
              height: 1.3,
              color: labelColor,
            ),
          ),
        ),
        if (loading)
          // The skeleton takes the reading's own box: the shape of the
          // content that is arriving.
          Stack(
            children: [
              Visibility.maintain(visible: false, child: reading),
              // The reading's text carries the row's baseline; the
              // childless skeleton has none to give.
              const Positioned.fill(
                key: ValueKey('cloudyMeterSkeleton'),
                child: IgnoreBaseline(
                  child: CloudySkeleton(
                    width: double.infinity,
                    height: double.infinity,
                  ),
                ),
              ),
            ],
          )
        else
          reading,
      ],
    );
  }
}

/// `.meter-body`: the track and its fill, plus the limit tick in a reserved
/// `--space-2` strip above the track (6px tall with 2px of air under it).
class _MeterBody extends StatelessWidget {
  /// Constructs the body at a [level], with an optional [limit] tick.
  // ignore: unnecessary_type_name_in_constructor
  const _MeterBody({
    required this.level,
    required this.limit,
    required this.fill,
    required this.reduce,
  });

  final double level;
  final double? limit;
  final Color fill;
  final bool reduce;

  static const double _markWidth = 2;
  static const double _markHeight = 6;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    // The track clips at its own pill radius, so the fill declares no radius
    // and the scale cannot distort a cap. scaleX, not width: a value change
    // is never a layout change; on Android the travel rides the default
    // spring. Reduced motion keeps the colour's fade and drops the travel to
    // the value.
    final travel = cloudyMove(
      Theme.of(context).platform,
      CloudyMotion.far,
      CloudyMotion.standard,
    );
    final track = ClipRRect(
      key: const ValueKey('cloudyMeterTrack'),
      borderRadius: CloudyRadii.pillAll,
      child: SizedBox(
        height: CloudySpace.s2,
        child: ColoredBox(
          color: p.well,
          child: TweenAnimationBuilderPreserved<Color?>(
            tween: ColorTween(end: fill),
            duration: CloudyMotion.tint,
            curve: CloudyMotion.standard,
            builder: (context, color, _) =>
                TweenAnimationBuilderPreserved<double>(
                  tween: Tween<double>(end: level),
                  duration: reduce ? Duration.zero : travel.duration,
                  curve: travel.move,
                  builder: (context, v, _) => Transform.scale(
                    key: const ValueKey('cloudyMeterFill'),
                    scaleX: v,
                    scaleY: 1,
                    alignment: Alignment.centerLeft,
                    child: SizedBox.expand(child: ColoredBox(color: color!)),
                  ),
                ),
          ),
        ),
      ),
    );
    final at = limit;
    if (at == null) return track;
    return Stack(
      children: [
        Padding(
          padding: const EdgeInsets.only(top: CloudySpace.s2),
          child: track,
        ),
        // Above the track, never across it: no neutral reads on the track and
        // on every fill, so the tick stands in the reserved strip.
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: _markHeight,
          child: CustomSingleChildLayout(
            delegate: _MarkLayout(at),
            child: DecoratedBox(
              key: const ValueKey('cloudyMeterMark'),
              decoration: BoxDecoration(
                color: p.text3,
                borderRadius: CloudyRadii.pillAll,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Centres the 2x6 tick on the limit: `left: calc(limit * 100%)` with
/// `translateX(-50%)`.
class _MarkLayout extends SingleChildLayoutDelegate {
  /// Constructs the layout for a tick at [limit].
  // ignore: unnecessary_type_name_in_constructor
  const _MarkLayout(this.limit);

  final double limit;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints.tight(
        const Size(_MeterBody._markWidth, _MeterBody._markHeight),
      );

  @override
  Offset getPositionForChild(Size size, Size childSize) =>
      Offset(size.width * limit - childSize.width / 2, 0);

  @override
  bool shouldRelayout(_MarkLayout oldDelegate) => oldDelegate.limit != limit;
}
