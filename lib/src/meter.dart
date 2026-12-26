// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyMeter: how full something is. One line with a mark on it where a limit
// lies, in four shapes: under its label, on one line with it, small in a row
// beside others, and alone.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/finger.dart';
import 'package:cloudy_xui/src/gauge.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/haptics.dart';
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/own_way.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/skeleton.dart';
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:cloudy_xui/src/words.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// What a [CloudyMeter] says about its level.
enum CloudyMeterVariant {
  /// In the accent: the one level that counts here.
  normal,

  /// Quiet: one of several beside the one that counts, or any level in a row.
  quiet,

  /// Past its limit, or close to full.
  warn,

  /// Full, or over what there is.
  over,

  /// There is no reading: dots in place of the line, so that it never looks
  /// like nothing used.
  unknown,

  /// The reading is on its way: a still placeholder as wide as
  /// [CloudyMeter.valueText], and an empty line.
  loading,
}

/// The colours of one state: the filled part, the reading and the label.
typedef CloudyMeterColors = ({Color fill, Color value, Color label});

/// The quietest whole-percent share whose painted (8-bit) [composite] over
/// [track] still clears the 3:1 graphics floor against the track.
///
/// Deriving it holds the rule on the package's own painted colours and under
/// the dynamic accent.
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
/// the line and the reading; one whose feature is off loses its colour whole.
CloudyMeterColors cloudyMeterColors(
  CloudyPalette p, {
  required CloudyMeterVariant variant,
  required bool enabled,
}) {
  if (!enabled) {
    return (fill: p.textDisabled, value: p.textDisabled, label: p.textDisabled);
  }
  return switch (variant) {
    CloudyMeterVariant.normal || CloudyMeterVariant.loading => (
      fill: p.accent,
      value: p.text,
      label: p.text3,
    ),
    CloudyMeterVariant.quiet => (fill: p.text4, value: p.text, label: p.text3),
    CloudyMeterVariant.warn => (
      fill: p.warning,
      value: p.warning,
      label: p.text3,
    ),
    CloudyMeterVariant.over => (
      fill: p.danger,
      value: p.danger,
      label: p.text3,
    ),
    CloudyMeterVariant.unknown => (
      fill: p.text4,
      value: p.text4,
      label: p.text3,
    ),
  };
}

enum _MeterShape { stacked, line, small, bar }

/// How full something is: storage, a plan's hours, a budget. Take
/// `CloudyProgress` for a job that is done at 100; take a meter where 100 is a
/// problem.
///
/// ```dart
/// CloudyMeter(
///   label: 'Object storage',
///   note: 'Resets in 3 days',
///   value: 0.62,
///   valueText: '9.2 of 15 GB',
///   limit: 0.8,
///   hint: 'Above 12 GB uploads wait.',
/// )
/// ```
///
/// [CloudyMeter.line] puts label, line and reading side by side,
/// [CloudyMeter.small] is for the end of a row, and [CloudyMeter.bar] is the
/// line alone. Each takes the width it is given; a new level glides, a new
/// state fades, and neither builds or lays out anything.
class CloudyMeter extends StatelessWidget {
  /// A line under its label and its reading.
  const CloudyMeter({
    required this.label,
    required this.value,
    required String this.valueText,
    super.key,
    this.variant = CloudyMeterVariant.normal,
    this.note,
    this.limit,
    this.onLimitChanged,
    this.onLimitChangeEnd,
    this.limitLabel,
    this.limitMin = 0.05,
    this.hint,
    this.semanticValue,
    this.enabled = true,
    this.stale = false,
  }) : assert(
         onLimitChanged == null ||
             (limitLabel != null &&
                 limitLabel != '' &&
                 limitMin >= 0 &&
                 limit != null &&
                 limit >= limitMin &&
                 limit <= 1),
         'CloudyMeter: give the knob a limitLabel and '
         '0 <= limitMin <= limit <= 1',
       ),
       _shape = _MeterShape.stacked,
       labelWidth = 0;

  /// Label, line and reading side by side: several under each other line up,
  /// as long as their labels fit [labelWidth].
  const CloudyMeter.line({
    required this.label,
    required this.value,
    required String this.valueText,
    super.key,
    this.variant = CloudyMeterVariant.normal,
    this.limit,
    this.hint,
    this.semanticValue,
    this.enabled = true,
    this.stale = false,
    this.labelWidth = 26,
  }) : _shape = _MeterShape.line,
       onLimitChanged = null,
       onLimitChangeEnd = null,
       limitLabel = null,
       limitMin = 0.05,
       note = null;

  /// A short label and a thin line, for the end of a row: its reading is only
  /// spoken. Give it a width.
  const CloudyMeter.small({
    required this.label,
    required this.value,
    super.key,
    this.variant = CloudyMeterVariant.quiet,
    this.limit,
    this.semanticValue,
    this.enabled = true,
    this.stale = false,
    this.labelWidth = 22,
  }) : _shape = _MeterShape.small,
       valueText = null,
       onLimitChanged = null,
       onLimitChangeEnd = null,
       limitLabel = null,
       limitMin = 0.05,
       note = null,
       hint = null;

  /// The thin line alone; [label] is only spoken.
  const CloudyMeter.bar({
    required this.label,
    required this.value,
    super.key,
    this.variant = CloudyMeterVariant.quiet,
    this.limit,
    this.semanticValue,
    this.enabled = true,
    this.stale = false,
  }) : _shape = _MeterShape.bar,
       valueText = null,
       onLimitChanged = null,
       onLimitChangeEnd = null,
       limitLabel = null,
       limitMin = 0.05,
       note = null,
       hint = null,
       labelWidth = 0;

  /// What is being measured.
  final String label;

  /// The level, 0 to 1.
  final double value;

  /// The reading as it is shown (`9.2 of 15 GB`, or `–` when unknown). Under
  /// [CloudyMeterVariant.loading] it only holds the room the reading will
  /// take.
  final String? valueText;

  /// Which state the meter is in.
  final CloudyMeterVariant variant;

  /// A quiet word beside the label: when it starts again, since when it runs.
  final String? note;

  /// Where a limit lies, 0 to 1; null draws no mark.
  final double? limit;

  /// Makes [limit] a knob. Pass each new value back as [limit]. A drag reports
  /// each hundredth it crosses, in order; the knob follows the finger until
  /// release, then takes the app's value. Requires [limit] and [limitLabel].
  final ValueChanged<double>? onLimitChanged;

  /// The last change once per drag (including cancellation), key or reader
  /// action. A gesture that changed nothing sends nothing.
  final ValueChanged<double>? onLimitChangeEnd;

  /// The knob's name for a screen reader, distinct from [label].
  final String? limitLabel;

  /// The least limit the knob can set, between zero and [limit].
  final double limitMin;

  /// A sentence under the line: what the limit means, when it starts again.
  final String? hint;

  /// What a screen reader says for the reading; defaults to [valueText], then
  /// to the level in percent.
  final String? semanticValue;

  /// False for a meter whose feature is off.
  final bool enabled;

  /// Whether the reading is from before, and nobody knows whether it still
  /// holds: the line turns to stripes and [CloudyMeterVariant.normal] loses its
  /// accent.
  final bool stale;

  /// The least width of the label, at the plain text size: longer than the
  /// longest label of the meters that stand under each other.
  final double labelWidth;

  final _MeterShape _shape;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    // What is only from before never calls for the eye by its colour, unless it
    // is a warning.
    final said = stale && variant == CloudyMeterVariant.normal
        ? CloudyMeterVariant.quiet
        : variant;
    final colors = cloudyMeterColors(p, variant: said, enabled: enabled);
    final loading = variant == CloudyMeterVariant.loading;
    final empty = loading || variant == CloudyMeterVariant.unknown;
    final level = empty ? 0.0 : value.clamp(0.0, 1.0);
    final adjusts = enabled && !empty && onLimitChanged != null;
    final line = _MeterLine(
      level: level,
      limit: adjusts ? null : limit?.clamp(0.0, 1.0),
      state: (said, enabled),
      reading: switch (variant) {
        CloudyMeterVariant.unknown => CloudyReading.none,
        _ when stale => CloudyReading.stale,
        _ => CloudyReading.fresh,
      },
      fill: enabled && said == CloudyMeterVariant.normal
          ? cloudyBarAccent(p, CloudyGround.maybeOf(context))
          : colors.fill,
      palette: p,
      height: switch (_shape) {
        _MeterShape.stacked || _MeterShape.line => CloudyControls.level,
        _MeterShape.small || _MeterShape.bar => CloudyControls.levelInRow,
      },
    );
    // The hint and the adjustable limit each have a voice of their own.
    Widget reading(Widget child) => Semantics(
      container: true,
      label: label,
      value: loading
          ? null
          : semanticValue ?? valueText ?? '${(level * 100).round()}%',
      enabled: enabled ? null : false,
      child: ExcludeSemantics(child: child),
    );
    final content = switch (_shape) {
      _MeterShape.stacked => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: CloudySpace.nested,
        children: [
          if (onLimitChanged != null) ...[
            reading(_head(p, colors, said)),
            _Limit(this, line, active: adjusts),
          ] else ...[
            _head(p, colors, said),
            line,
          ],
        ],
      ),
      _MeterShape.line => _line(context, colors, said, line),
      _MeterShape.small => _small(context, p, line),
      _MeterShape.bar => line,
    };
    final meter = onLimitChanged == null ? reading(content) : content;
    if (hint == null) return meter;
    final under = CloudyOwnWay(
      hint!,
      textKey: const ValueKey('cloudyMeterHint'),
      style: CloudyType.note.copyWith(color: p.text4),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: _shape == _MeterShape.stacked ? CloudySpace.nested : 0,
      children: [
        meter,
        if (_shape == _MeterShape.line)
          Padding(
            padding: EdgeInsetsDirectional.only(
              start: _labelRoom(context, CloudyType.note) + CloudySpace.between,
            ),
            child: under,
          )
        else
          under,
      ],
    );
  }

  double _labelRoom(BuildContext context, TextStyle style) =>
      _grown(context, style, labelWidth);

  // A label longer than the room the others share takes its own, up to [most].
  BoxConstraints _labelBox(BuildContext context, TextStyle style, double most) {
    final room = _labelRoom(context, style);
    return BoxConstraints(
      minWidth: room,
      maxWidth: math.max(room, _grown(context, style, most)),
    );
  }

  static double _grown(BuildContext context, TextStyle style, double width) =>
      MediaQuery.textScalerOf(context).scale(style.fontSize!) /
      style.fontSize! *
      width;

  Widget _head(
    CloudyPalette p,
    CloudyMeterColors colors,
    CloudyMeterVariant said,
  ) => Row(
    crossAxisAlignment: CrossAxisAlignment.baseline,
    textBaseline: TextBaseline.alphabetic,
    spacing: CloudySpace.inset,
    children: [
      Expanded(
        child: Text.rich(
          TextSpan(
            text: label,
            children: [
              if (note != null)
                TextSpan(
                  text: '  $note',
                  style: CloudyType.note.copyWith(
                    color: enabled ? p.text4 : colors.label,
                  ),
                ),
            ],
          ),
          key: const ValueKey('cloudyMeterLabel'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: CloudyType.group.copyWith(
            color: enabled ? p.text : colors.label,
          ),
        ),
      ),
      _Reading(text: valueText!, color: colors.value, state: (said, enabled)),
    ],
  );

  Widget _line(
    BuildContext context,
    CloudyMeterColors colors,
    CloudyMeterVariant said,
    Widget line,
  ) => Row(
    children: [
      ConstrainedBox(
        constraints: _labelBox(context, CloudyType.note, 96),
        child: Text(
          label,
          key: const ValueKey('cloudyMeterLabel'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: CloudyType.note.copyWith(color: colors.label),
        ),
      ),
      const SizedBox(width: CloudySpace.between),
      Expanded(child: line),
      // As wide as "100%", so lines under each other end together.
      ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: _grown(context, CloudyType.group, 48),
        ),
        child: Align(
          alignment: AlignmentDirectional.centerEnd,
          widthFactor: 1,
          heightFactor: 1,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(
              start: CloudySpace.between,
            ),
            child: _Reading(
              text: valueText!,
              color: colors.value,
              state: (said, enabled),
            ),
          ),
        ),
      ),
    ],
  );

  Widget _small(BuildContext context, CloudyPalette p, Widget line) => Row(
    children: [
      ConstrainedBox(
        constraints: _labelBox(context, CloudyType.codeLines, 48),
        child: Text(
          label,
          key: const ValueKey('cloudyMeterLabel'),
          textAlign: TextAlign.end,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: CloudyType.codeLines.copyWith(
            color: enabled ? p.text4 : p.textDisabled,
          ),
        ),
      ),
      const SizedBox(width: CloudySpace.nested),
      Expanded(child: line),
    ],
  );
}

class _Limit extends StatefulWidget {
  const _Limit(this.meter, this.line, {required this.active});

  final CloudyMeter meter;
  final Widget line;
  final bool active;

  @override
  State<_Limit> createState() => _LimitState();
}

class _LimitState extends State<_Limit>
    with SingleTickerProviderStateMixin
    implements CloudyDragged {
  final _focus = FocusNode();
  late final _knob = CloudyGlide(vsync: this, value: _home);
  bool _focused = false;
  double? _start;
  double? _last;

  bool get _held => _start != null;
  double get _home => widget.meter.limit!;
  double get _min => widget.meter.limitMin;
  double get _value => _last ?? _start ?? _home;
  bool get _rtl => Directionality.of(context) == TextDirection.rtl;
  double get _way => context.size!.width - 2 * _Knob.radius;

  @override
  void didUpdateWidget(_Limit oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.active) {
      final last = _last;
      _start = null;
      _last = null;
      _focused = false;
      _knob.hold(_home);
      // A change of state ends the drag during a build. The app may rebuild
      // in its end callback, but must not hear it after the meter is gone.
      final end = oldWidget.meter.onLimitChangeEnd;
      if (last != null && end != null) {
        cloudyOnceAnswered(this, () => end(last));
      }
    } else if (!_held && _home != oldWidget.meter.limit) {
      _knob.go(context, _home);
    }
  }

  @override
  void dispose() {
    _knob.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  double get middle =>
      _Knob.radius + _way * (_rtl ? 1 - _knob.value : _knob.value);

  @override
  bool covers(double x) => (x - middle).abs() <= CloudyControls.hit / 2;

  double _at(double x) {
    if (_way <= 0) return _home;
    final share = (x - _Knob.radius) / _way;
    return (_rtl ? 1 - share : share).clamp(_min, 1.0);
  }

  @override
  void stand(double middle) {
    _start ??= _home;
    _knob.hold(_at(middle));
  }

  // Before the horizontal drag wins, the list can still take the finger.
  // One move can cross several steps. Only the last needs a frame.
  @override
  void reach(double middle) {
    final share = _at(middle);
    final to = (share * 100).round();
    final from = (_value * 100).round();
    final by = (to - from).sign;
    final target = share == _min ? _min : math.max(_min, to / 100);
    if (target == _value) return;
    for (var at = from; at != to;) {
      at += by;
      if (at != to && at / 100 >= _min) _send(at / 100);
    }
    setState(() => _last = target);
    _send(target);
  }

  void _send(double next) {
    if (next * 100 % 5 == 0) cloudySelectionTick(context);
    widget.meter.onLimitChanged!(next);
  }

  void _choose(double next) {
    if (_held || next == _value) return;
    _send(next);
    widget.meter.onLimitChangeEnd?.call(next);
  }

  @override
  void letGo(double middle, double speed) => goHome();

  @override
  void goHome() {
    final last = _last;
    _start = null;
    if (last != null) {
      setState(() => _last = null);
      widget.meter.onLimitChangeEnd?.call(last);
    }
    cloudyOnceAnswered(this, () {
      if (!_held) _knob.go(context, _home);
    });
  }

  double _step(int by) =>
      (((_value * 100).round() + by) / 100).clamp(_min, 1.0);

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final next = switch (event.logicalKey) {
      LogicalKeyboardKey.home => _min,
      LogicalKeyboardKey.end => 1.0,
      LogicalKeyboardKey.pageUp => _step(10),
      LogicalKeyboardKey.pageDown => _step(-10),
      LogicalKeyboardKey.arrowUp => _step(1),
      LogicalKeyboardKey.arrowDown => _step(-1),
      LogicalKeyboardKey.arrowRight => _step(_rtl ? -1 : 1),
      LogicalKeyboardKey.arrowLeft => _step(_rtl ? 1 : -1),
      _ => null,
    };
    if (next == null) return KeyEventResult.ignored;
    _choose(next);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active) return widget.line;
    final up = _step(1);
    final down = _step(-1);
    final p = CloudyTokens.of(context).palette;
    String percent(double value) => '${(value * 100).round()}%';
    return CloudyHitArea(
      child: Focus(
        canRequestFocus: false,
        includeSemantics: false,
        onKeyEvent: _key,
        child: FocusableActionDetector(
          focusNode: _focus,
          onShowFocusHighlight: (value) => setState(() => _focused = value),
          mouseCursor: SystemMouseCursors.click,
          child: Semantics(
            slider: true,
            enabled: true,
            label: widget.meter.limitLabel,
            value: percent(_value),
            increasedValue: up > _value ? percent(up) : null,
            decreasedValue: down < _value ? percent(down) : null,
            onIncrease: up > _value ? () => _choose(up) : null,
            onDecrease: down < _value ? () => _choose(down) : null,
            onTap: _focus.requestFocus,
            child: CloudyFinger(
              live: true,
              dragged: () => this,
              onTaken: _focus.requestFocus,
              answersBeside: true,
              builder: (context, pressed) => CustomPaint(
                foregroundPainter: _Knob(
                  _knob,
                  pressed,
                  ink: p.ink,
                  hole: CloudyGround.under(context, p),
                  ring: _focused ? p.focusRing : null,
                  rtl: _rtl,
                  still: cloudyReduceMotion(context),
                ),
                child: SizedBox(
                  height: CloudyControls.hit,
                  child: Center(child: widget.line),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Knob extends CustomPainter {
  _Knob(
    this.at,
    this.down, {
    required this.ink,
    required this.hole,
    required this.ring,
    required this.rtl,
    required this.still,
  }) : super(repaint: Listenable.merge([at, down]));

  final ValueListenable<double> at;
  final ValueListenable<double> down;
  final Color ink;
  final Color hole;
  final Color? ring;
  final bool rtl;
  final bool still;
  static const double radius = 11;

  @override
  void paint(Canvas canvas, Size size) {
    final share = at.value.clamp(0.0, 1.0);
    final x = radius + (size.width - 2 * radius) * (rtl ? 1 - share : share);
    final center = Offset(x, size.height / 2);
    final r = radius + (still ? 0 : 2 * down.value);
    canvas
      ..drawCircle(center, r + 2, Paint()..color = hole)
      ..drawCircle(center, r, Paint()..color = ink)
      ..drawCircle(
        center,
        r - 1.5,
        Paint()..color = Color.lerp(hole, ink, down.value.clamp(0.0, 1.0))!,
      );
    if (ring case final color?) {
      canvas.drawCircle(
        center,
        radius + 4,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(_Knob old) =>
      old.at != at ||
      old.down != down ||
      old.ink != ink ||
      old.hole != hole ||
      old.ring != ring ||
      old.rtl != rtl ||
      old.still != still;
}

/// The reading, or a placeholder in exactly its room.
class _Reading extends StatelessWidget {
  const _Reading({
    required this.text,
    required this.color,
    required this.state,
  });

  final String text;
  final Color color;
  final (CloudyMeterVariant, bool) state;

  @override
  Widget build(BuildContext context) {
    const key = ValueKey('cloudyMeterValue');
    final style = CloudyType.group.copyWith(
      color: color,
      fontFeatures: CloudyType.tnum,
    );
    final loading = state.$1 == CloudyMeterVariant.loading;
    return CloudySwap(
      state: loading,
      child: loading
          ? CloudySkeleton.over(
              key: const ValueKey('cloudyMeterSkeleton'),
              child: CloudyOwnWay(
                text,
                textKey: key,
                maxLines: 1,
                softWrap: false,
                style: style,
              ),
            )
          : CloudyClock(
              builder: (context, vsync) => CloudyWords(
                text,
                vsync: vsync,
                textKey: key,
                maxLines: 1,
                softWrap: false,
                style: style,
                keeps: AlignmentDirectional.centerEnd,
              ),
            ),
    );
  }
}

class _MeterLine extends StatefulWidget {
  const _MeterLine({
    required this.level,
    required this.limit,
    required this.state,
    required this.reading,
    required this.fill,
    required this.palette,
    required this.height,
  });

  final double level;
  final double? limit;
  final Object state;
  final CloudyReading reading;
  final Color fill;
  final CloudyPalette palette;
  final double height;

  @override
  State<_MeterLine> createState() => _MeterLineState();
}

class _MeterLineState extends State<_MeterLine> with TickerProviderStateMixin {
  late final CloudyGaugeRun _run = CloudyGaugeRun(
    this,
    level: widget.level,
    limit: widget.limit,
    color: widget.fill,
    state: widget.state,
    reading: widget.reading,
  );

  @override
  void didUpdateWidget(_MeterLine oldWidget) {
    super.didUpdateWidget(oldWidget);
    _run.head(
      context,
      level: widget.level,
      limit: widget.limit,
      color: widget.fill,
      state: widget.state,
      palette: widget.palette,
      reading: widget.reading,
    );
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    key: const ValueKey('cloudyMeterLine'),
    size: Size(double.infinity, widget.height),
    painter: CloudyLinePainter(
      run: _run,
      palette: widget.palette,
      reading: widget.reading,
      rtl: Directionality.maybeOf(context) == TextDirection.rtl,
      to: (widget.level, widget.limit, widget.fill),
    ),
  );
}
