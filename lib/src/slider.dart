// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySlider: the range slider (components.css "---- Range slider ----").
// A 4px pill track in surface2, an accent fill, and a 14px accent thumb that
// rides the fill's right edge (the web's real-element slider, not the native
// range input). The value sits on a step grid (`min + n * step`, 1 by
// default, as the web's range input); drag, tap and the keyboard land on it,
// and the readout draws the finer of the step's and the min's decimals. Drag
// and tap jump to a position; the keyboard steps by the web's contract
// (arrows +-step, page +-10 steps, home/end the bounds). The focus indication
// is the web's 2px accent outline at a 4px offset. On iOS 26+ the slider is
// Apple's UISlider (native_control.dart), its reported drags snapped to the
// same grid and stepped by the same keys, and rings at the native hosts'
// shared 3px offset; the web's 4px is the drawn slider's own. Off, the slider
// takes no input and wears the quiet fill.
import 'dart:math' as math;

import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/meter.dart' show cloudyQuietShare;
import 'package:cloudy_xui/src/native_control.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/setting_row.dart' show CloudySettingControlScope;
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// One widget for the range slider: a value between [min] and [max], drag and
/// keyboard, its value drawn at the track's trailing end.
///
/// The value sits on a step grid: a drag, a tap or a keyboard step lands on
/// [step]. Inside a `CloudySettingRow`'s slider slot the row draws the value
/// on its label line on a phone and leaves this widget's own readout beside
/// the track over 768px, so the value draws once either way.
class CloudySlider extends StatefulWidget {
  /// Constructs a [CloudySlider].
  // ignore: unnecessary_type_name_in_constructor
  const CloudySlider({
    required this.value,
    required this.onChanged,
    super.key,
    this.min = 0.0,
    this.max = 100.0,
    this.step = 1.0,
    this.showValue = true,
    this.format,
    this.semanticLabel,
    this.enabled = true,
    this.focusNode,
    this.autofocus = false,
  }) : assert(min < max, 'CloudySlider: min must be below max'),
       assert(step > 0, 'CloudySlider: step must be above zero');

  /// The current value, clamped to [min]..[max] for painting and snapped to
  /// the [step] grid, as a drag, a tap or a key lands it.
  final double value;

  /// Invoked with the new value on a drag, a tap, or a keyboard step, on the
  /// [step] grid ([min] and [max] keep their own places).
  final ValueChanged<double> onChanged;

  /// The lower bound.
  final double min;

  /// The upper bound.
  final double max;

  /// The value's grid: every change lands on `min + n * step`, and the
  /// default readout shows as many decimals as the finer of [step] and [min]
  /// has. The web's range input steps 1 by default; 0.1 and 0.5 split a
  /// whole, 5 coarsen it.
  final double step;

  /// Whether the value is drawn at the track's trailing end, in tabular
  /// figures. Off, the track takes the whole width.
  final bool showValue;

  /// The text for a value ("6 instances", "75%"), drawn and announced alike.
  /// Null writes the plain number at the finer of [step]'s and [min]'s
  /// decimals ("50", "37.3").
  final String Function(double value)? format;

  /// Whether the user can move the slider. Off, it takes no drag, tap or key,
  /// paints its fill and thumb a quiet step under the accent, draws the value
  /// in `textDisabled` and drops the screen reader's adjust actions. A
  /// `CloudySettingRow` hosting it turns it off with the row.
  final bool enabled;

  /// The slider's screen-reader name when no row hosts it. Inside a
  /// `CloudySettingRow` the row's label and description name it, and this
  /// does nothing.
  final String? semanticLabel;

  /// The focus node the slider wires keyboard stepping onto. One is created
  /// and disposed when null.
  final FocusNode? focusNode;

  /// Whether the slider requests focus on mount.
  final bool autofocus;

  @override
  State<CloudySlider> createState() => _CloudySliderState();
}

class _CloudySliderState extends State<CloudySlider> {
  // The web's `.slider` and `.slider-thumb` heights. On coarse the slider
  // keeps this visual in a --ctl box (CloudyControls.md), its ring keeping
  // the 44 floor's tap area; nothing it paints moves.
  static const double _visualHeight = 14;
  static const double _thumbSize = 14;

  late FocusNode _focusNode;
  final GlobalKey _boxKey = GlobalKey();

  // The value as it draws: on the step grid, except that a bound keeps its
  // own place (an app may end a range off the grid).
  double get _value => cloudySliderShown(widget);

  double get _t {
    final range = widget.max - widget.min;
    return ((_value - widget.min) / range).clamp(0.0, 1.0);
  }

  bool _coarsePointer(BuildContext context) {
    final platform = Theme.of(context).platform;
    return platform == TargetPlatform.iOS || platform == TargetPlatform.android;
  }

  // A disabled slider paints no ring: it leaves the focus order.
  bool _focusedWhen(bool enabled) =>
      enabled &&
      _focusNode.hasFocus &&
      FocusManager.instance.highlightMode == FocusHighlightMode.traditional;

  @override
  void initState() {
    super.initState();
    _focusNode = widget.focusNode ?? FocusNode();
    _focusNode.addListener(_handleFocusChange);
    FocusManager.instance.addHighlightModeListener(_handleHighlightMode);
  }

  @override
  void didUpdateWidget(covariant CloudySlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      if (oldWidget.focusNode == null) _focusNode.dispose();
      _focusNode = widget.focusNode ?? FocusNode();
      _focusNode.addListener(_handleFocusChange);
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_handleFocusChange);
    FocusManager.instance.removeHighlightModeListener(_handleHighlightMode);
    if (widget.focusNode == null) _focusNode.dispose();
    super.dispose();
  }

  void _handleFocusChange() {
    if (mounted) setState(() {});
  }

  void _handleHighlightMode(FocusHighlightMode mode) {
    if (mounted) setState(() {});
  }

  String _fmt(double v) => cloudySliderText(widget, v);

  // A hosted slider takes the row's name; a bare one names itself.
  String? _nameOf(BuildContext context) =>
      CloudySliderRowScope.nameOf(context) ?? widget.semanticLabel;

  // The readout's reading: the 12px sm text, stepped off with the slider's
  // off state.
  TextStyle _readoutStyle(BuildContext context, bool enabled) {
    final p = CloudyTokens.of(context).palette;
    return CloudyType.sm.copyWith(
      color: enabled ? p.text2 : p.textDisabled,
      fontFeatures: CloudyType.tnum,
    );
  }

  /// [control] with the readout, when there is one, at its trailing end. The
  /// readout keeps the width its widest value reserves where that fits; in a
  /// slider narrower than the reserve (a long formatter at a large text
  /// scale) it takes the space beside the gap and ellipsizes, never
  /// overflows. The value is the slider's own to draw unless a setting row
  /// draws it on its label line, and the reserve is measured once and sized
  /// into the readout's box from the same pass.
  Widget _withReadout(BuildContext context, Widget control, bool enabled) {
    if (!widget.showValue || CloudySliderRowScope.drawnAbove(context)) {
      return control;
    }
    final style = _readoutStyle(context, enabled);
    final reserve = _sliderReserve(context, widget, style);
    return _SliderReadoutRow(
      reserve: reserve,
      textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
      children: [
        control,
        CloudySliderValue(
          slider: widget,
          textKey: const ValueKey('cloudySliderValue'),
          style: style,
          reserve: reserve,
        ),
      ],
    );
  }

  // The web slider jumps immediately on pointerdown, before any movement.
  void _onPointerDown(PointerDownEvent event) {
    _focusNode.requestFocus();
    _updateFromX(event.localPosition.dx);
  }

  // The drag claims the pointer (capture), so the slide keeps tracking a
  // pointer that drifts off the track vertically.
  void _onDragUpdate(DragUpdateDetails details) {
    _updateFromX(details.localPosition.dx);
  }

  void _updateFromX(double x) {
    final width = _boxKey.currentContext?.size?.width ?? 0;
    if (width <= 0) return;
    final t = (x / width).clamp(0.0, 1.0);
    // The ends are the app's own bounds, whatever the step grid says.
    if (t >= 1.0) return _commit(widget.max);
    if (t <= 0.0) return _commit(widget.min);
    _commit(widget.min + t * (widget.max - widget.min));
  }

  // The one way a drawn slider's change reaches the app: clamped, on the step
  // grid, and only when it moves.
  void _commit(double next) {
    final snapped = cloudySliderSnap(widget, next);
    if (snapped != _value) widget.onChanged(snapped);
  }

  // Native's reports reach the app even when it holds the value they snap to:
  // a drag to a bound reports that bound's float32 rounding, which reads back
  // as the app's own bound.
  void _commitNative(double next) =>
      widget.onChanged(cloudySliderSnap(widget, next));

  // One grid value in [direction]: the first past the value, so a bound off
  // the grid steps to the grid value beside it (max 10, step 3: 9).
  void _step(int direction) {
    final next = cloudySliderStep(widget, _value, direction);
    if (next != null) _commit(next);
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.home) {
      _commit(widget.min);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.end) {
      _commit(widget.max);
      return KeyEventResult.handled;
    }
    final steps = switch (key) {
      LogicalKeyboardKey.arrowUp || LogicalKeyboardKey.arrowRight => 1,
      LogicalKeyboardKey.arrowDown || LogicalKeyboardKey.arrowLeft => -1,
      LogicalKeyboardKey.pageUp => 10,
      LogicalKeyboardKey.pageDown => -10,
      _ => 0,
    };
    if (steps == 0) return KeyEventResult.ignored;
    // An arrow steps the grid from wherever the value sits, a bound included;
    // a page jumps ten steps at once, landed on the nearest grid point.
    if (steps.abs() == 1) {
      _step(steps);
    } else {
      _commit(_value + steps * widget.step);
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    // A slider in a row's control slot misses the row's slider slot, which
    // names it, draws its value and sizes its track: refuse it with the fix.
    if (CloudySettingControlScope.inSlot(context) &&
        !CloudySliderRowScope.hosted(context)) {
      throw FlutterError(
        'CloudySettingRow: a slider goes in its slider slot, never control: '
        '(a wrapper around it included): the row names the slider, draws its '
        'value and sizes its track.',
      );
    }
    final enabled =
        widget.enabled && (CloudySliderRowScope.enabledOf(context) ?? true);
    return CloudyNativeSwitchover(
      builder: (context, {required native}) =>
          native ? _apple(context, enabled) : _drawn(context, enabled),
    );
  }

  // Apple's slider takes its own drag, and its own Flutter node reads and
  // steps it as UIKit's element did; the slider keeps its place in the focus
  // order and its keys, and a touch
  // focuses it as on the drawn one (the listener joins no gesture, so the
  // drag stays Apple's). The readout beside it is ours: UISlider draws none.
  // Native's drag is continuous, so its report is snapped before the app
  // hears it and native is sent back the value the app holds.
  Widget _apple(BuildContext context, bool enabled) => Focus(
    focusNode: _focusNode,
    autofocus: widget.autofocus,
    canRequestFocus: enabled,
    onKeyEvent: enabled ? _onKeyEvent : null,
    includeSemantics: false,
    child: Listener(
      onPointerDown: enabled ? (_) => _focusNode.requestFocus() : null,
      child: _withReadout(
        context,
        CloudyNativeControl<double>(
          kind: CloudyNativeSlider(
            value: _value,
            min: widget.min,
            max: widget.max,
            enabled: enabled,
            label: _nameOf(context),
            text: _fmt,
            snap: (value) => cloudySliderSnap(widget, value),
            nextStep: (value, direction) =>
                cloudySliderStep(widget, value, direction),
          ),
          onChanged: enabled ? _commitNative : null,
          focused: _focusedWhen(enabled),
        ),
        enabled,
      ),
    ),
  );

  Widget _drawn(BuildContext context, bool enabled) {
    final p = CloudyTokens.of(context).palette;
    final height = _coarsePointer(context) ? CloudyControls.md : _visualHeight;
    final up = enabled ? cloudySliderStep(widget, _value, 1) : null;
    final down = enabled ? cloudySliderStep(widget, _value, -1) : null;
    // Its box under the 44 floor on a phone: the iOS ring keeps its tap area.
    return CloudySmallTargets(
      child: CloudyHitArea(
        child: Focus(
          focusNode: _focusNode,
          autofocus: widget.autofocus,
          canRequestFocus: enabled,
          onKeyEvent: enabled ? _onKeyEvent : null,
          child: Semantics(
            slider: true,
            enabled: enabled,
            label: _nameOf(context),
            value: _fmt(_value),
            increasedValue: up == null ? null : _fmt(up),
            decreasedValue: down == null ? null : _fmt(down),
            // The step action and its announced value are a pair: both, or
            // neither.
            onIncrease: up == null ? null : () => _step(1),
            onDecrease: down == null ? null : () => _step(-1),
            // The tap action: screen readers activate the slider through it
            // (the web's pointerdown focuses the slider), and the tap-target
            // guideline only measures nodes that expose one.
            onTap: enabled ? () => _focusNode.requestFocus() : null,
            child: _withReadout(
              context,
              // `.slider { cursor: pointer }`.
              MouseRegion(
                cursor: enabled
                    ? SystemMouseCursors.click
                    : SystemMouseCursors.basic,
                child: Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: enabled ? _onPointerDown : null,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onHorizontalDragUpdate: enabled ? _onDragUpdate : null,
                    child: SizedBox(
                      key: _boxKey,
                      height: height,
                      width: double.infinity,
                      child: Align(
                        // `.slider:focus-visible` moves the shared outline to a
                        // 4px offset; the square box keeps square corners.
                        child: cloudyFocusRing(
                          focused: _focusedWhen(enabled),
                          accent: p.accent,
                          radius: 0,
                          offset: 4,
                          keyline: p.bg,
                          child: SizedBox(
                            height: _visualHeight,
                            width: double.infinity,
                            child: _visual(p, _t, enabled),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              enabled,
            ),
          ),
        ),
      ),
    );
  }

  // No web rule paints a disabled slider; the family's one disabled-fill
  // rule is the meter's: the state colour mixed into its track at the
  // quietest share whose painted composite still clears the 3:1 graphics
  // floor.
  Color _quietFill(CloudyPalette p) {
    Color mix(double share) => CloudyMix.tint(p.accent, share, p.surface2, p);
    return mix(cloudyQuietShare(p.surface2, mix));
  }

  // The web geometry: the thumb centre rides the fill's right edge (the
  // web's `right: -7px`), so it hangs half off each end at the bounds and one
  // fraction drives both the fill width and the thumb centre.
  Widget _visual(CloudyPalette p, double t, bool enabled) {
    final fill = enabled ? p.accent : _quietFill(p);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Align(
          child: SizedBox(height: 4, width: double.infinity, child: _track(p)),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: t,
            child: SizedBox(height: 4, child: _fill(p, fill)),
          ),
        ),
        // Align alone centres the thumb inside the track; the translate shifts
        // it the remaining half-thumb so its centre lands on t*width.
        Align(
          alignment: Alignment(-1 + 2 * t, 0),
          child: Transform.translate(
            offset: Offset(_thumbSize * t - _thumbSize / 2, 0),
            child: SizedBox(
              width: _thumbSize,
              height: _thumbSize,
              child: _thumb(fill),
            ),
          ),
        ),
      ],
    );
  }

  Widget _track(CloudyPalette p) {
    return Container(
      key: const ValueKey('cloudySliderTrack'),
      decoration: BoxDecoration(
        color: p.surface2,
        borderRadius: CloudyRadii.pillAll,
      ),
    );
  }

  Widget _fill(CloudyPalette p, Color color) {
    return Container(
      key: const ValueKey('cloudySliderFill'),
      decoration: BoxDecoration(
        color: color,
        borderRadius: CloudyRadii.pillAll,
      ),
    );
  }

  Widget _thumb(Color color) {
    return Container(
      key: const ValueKey('cloudySliderThumb'),
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

/// [value] as [slider] writes it, clamped to its range: its
/// [CloudySlider.format], or the plain number at the finer of the step's and
/// the min's decimals ("50", "37.3"), the web's reading. The readout and the
/// slider's screen-reader node both read this one string.
String cloudySliderText(CloudySlider slider, double value) {
  final clamped = value.clamp(slider.min, slider.max);
  final format = slider.format;
  if (format != null) return format(clamped);
  final decimals = _valueDecimals(slider);
  // round() throws on an infinite value and saturates at 2^63 (measured on
  // the Dart VM), so a whole value past that spells itself.
  final huge = clamped.abs() >= 9223372036854775808.0;
  if (decimals == 0) {
    return !huge && clamped == clamped.roundToDouble()
        ? clamped.round().toString()
        : clamped.toString();
  }
  if (!clamped.isFinite || huge) return clamped.toString();
  return clamped.toStringAsFixed(decimals);
}

/// The decimals [x] is spelled with at 15 significant digits, capped at 20
/// (the `toStringAsFixed` limit) and none for an infinite value: 1 and 5
/// write none, 0.1 and 0.5 one, 0.25 two, 0.01 one more, and `0.1 * 3` draws
/// 0.3 rather than the seventeen digits its float bits spell. The sign is
/// dropped, so a bound below zero reads its own decimals.
int cloudySliderDecimals(double x) {
  if (!x.isFinite) return 0;
  final text = double.parse(x.abs().toStringAsPrecision(15)).toString();
  final exponent = text.indexOf('e');
  final mantissa = exponent < 0 ? text : text.substring(0, exponent);
  final dot = mantissa.indexOf('.');
  final fraction = dot < 0
      ? ''
      : mantissa.substring(dot + 1).replaceFirst(RegExp(r'0+$'), '');
  final power = exponent < 0 ? 0 : int.parse(text.substring(exponent + 1));
  return (fraction.length - power).clamp(0, 20);
}

/// The decimals a slider's values are spelled and rounded with: the finer of
/// its [CloudySlider.step]'s and its [CloudySlider.min]'s, so a grid anchored
/// off whole numbers (min 0.5 with step 1) keeps its halves, and a min below
/// zero reads its own.
int _valueDecimals(CloudySlider slider) => math.max(
  cloudySliderDecimals(slider.step),
  cloudySliderDecimals(slider.min),
);

/// [slider]'s value as it draws: its [CloudySlider.value] clamped, on the
/// step grid, with a bound kept at its own place.
double cloudySliderShown(CloudySlider slider) {
  final clamped = slider.value.clamp(slider.min, slider.max);
  if (clamped == slider.min || clamped == slider.max) return clamped;
  return cloudySliderSnap(slider, clamped);
}

/// A value on the `min + n * step` grid, clamped to `min..max` and rounded
/// to the finer of the step's and the min's decimals; a bound keeps its own
/// place, and a range or step that makes a grid impossible (an open bound, no
/// positive step) keeps the value as given.
double cloudySliderSnap(CloudySlider slider, double value) {
  final min = slider.min;
  final max = slider.max;
  final step = slider.step;
  final clamped = value.clamp(min, max);
  if (clamped == min || clamped == max) return clamped;
  if (!min.isFinite || !max.isFinite || !step.isFinite || step <= 0) {
    return clamped;
  }
  final n = ((clamped - min) / step).roundToDouble();
  if (!n.isFinite) return clamped;
  final snapped = (min + n * step).clamp(min, max);
  final decimals = _valueDecimals(slider);
  // At a magnitude past 2^63 every double is already whole.
  if (snapped.abs() >= 9223372036854775808.0) return snapped;
  if (decimals == 0) return snapped.roundToDouble();
  // The decimal rounding cleans float drift (0.1 x 3); a value finer than
  // the decimals can spell (a subnormal step) would round to zero, so it
  // keeps its own bits.
  if (snapped.abs() * math.pow(10, decimals).toDouble() < 1) return snapped;
  return double.parse(snapped.toStringAsFixed(decimals));
}

/// The first grid value past [from] in [direction] (+1 up, -1 down), clamped
/// to [slider]'s range: one step where [from] sits on the grid, and the grid
/// value beside the bound where it does not (max 10 with step 3 steps down to
/// 9). Null when no grid value lies past [from] in that direction, and on a
/// range with no grid (an open bound, no positive step) the plain step.
double? cloudySliderStep(CloudySlider slider, double from, int direction) {
  final min = slider.min;
  final max = slider.max;
  final step = slider.step;
  final clamped = from.clamp(min, max);
  if (!min.isFinite || !max.isFinite || !step.isFinite || step <= 0) {
    final raw = (clamped + direction * step).clamp(min, max);
    return raw == clamped ? null : raw;
  }
  final grid = (clamped - min) / step;
  if (!grid.isFinite) return null;
  final nearest = grid.roundToDouble();
  final index = (grid - nearest).abs() <= 1e-9
      ? nearest + direction
      : (direction > 0 ? grid.floorToDouble() + 1 : grid.ceilToDouble() - 1);
  final next = cloudySliderSnap(slider, min + index * step);
  return next == clamped ? null : next;
}

/// Marks a slider a setting row hosts: on a phone the row draws the value on
/// its label line, its label and description name the slider's screen-reader
/// node, and its `enabled` reaches the slider. Internal: the package exports
/// the families, never this scope.
class CloudySliderRowScope extends InheritedWidget {
  /// Constructs a [CloudySliderRowScope].
  // ignore: unnecessary_type_name_in_constructor
  const CloudySliderRowScope({
    required super.child,
    this.name,
    this.drawsValue = false,
    this.enabled = true,
    super.key,
  });

  /// The name the hosting row gives the slider, its label and description.
  final String? name;

  /// Whether the row draws the value on its label line (a phone), so the
  /// slider draws none of its own.
  final bool drawsValue;

  /// Whether the row lets the slider act.
  final bool enabled;

  /// Whether a row hosts the slider at [context].
  static bool hosted(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CloudySliderRowScope>() !=
      null;

  /// Whether an ancestor draws the value of the slider at [context].
  static bool drawnAbove(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<CloudySliderRowScope>()
          ?.drawsValue ??
      false;

  /// Whether the hosting row lets the slider act, null outside a row.
  static bool? enabledOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<CloudySliderRowScope>()
      ?.enabled;

  /// The name the hosting row gives the slider at [context], null outside a
  /// row.
  static String? nameOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CloudySliderRowScope>()?.name;

  @override
  bool updateShouldNotify(CloudySliderRowScope oldWidget) =>
      name != oldWidget.name ||
      drawsValue != oldWidget.drawsValue ||
      enabled != oldWidget.enabled;
}

/// A slider's drawn value: [slider]'s text in [style], end-aligned in a box as
/// wide as the widest string the step grid can draw (each finite bound's and
/// one step in, measured through the formatter), so the track beside it keeps
/// its length while a drag crosses a digit. Kept out of the semantics tree:
/// the slider's own node reads the value. Internal: the package exports the
/// families, never this piece.
class CloudySliderValue extends StatelessWidget {
  /// Constructs a [CloudySliderValue].
  // ignore: unnecessary_type_name_in_constructor
  const CloudySliderValue({
    required this.slider,
    required this.style,
    required this.textKey,
    this.reserve,
    super.key,
  });

  /// The slider whose value, bounds and formatter this draws.
  final CloudySlider slider;

  /// The shown text's style, merged over the ambient one as a [Text]'s is.
  final TextStyle style;

  /// The key on the shown [Text].
  final Key textKey;

  /// The box's width, the widest value the step grid can draw, when the
  /// caller measured it in this build; null measures it here.
  final double? reserve;

  @override
  Widget build(BuildContext context) {
    final width = reserve ?? _sliderReserve(context, slider, style);
    return ExcludeSemantics(
      child: SizedBox(
        width: width,
        // The text keeps its own box (the golden set draws a run's box) and
        // sits at the box's trailing end; a narrower reserve ellipsizes it.
        child: Stack(
          alignment: AlignmentDirectional.centerEnd,
          children: [
            Text(
              cloudySliderText(slider, cloudySliderShown(slider)),
              key: textKey,
              style: style,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

/// The width of the widest string [slider] draws, measured in [style] at the
/// ambient text scale and bold-text setting: each finite bound and one step
/// in, through the formatter as the readout draws it. A slider whose value is
/// wider than this ellipsizes it rather than growing the reserve.
double _sliderReserve(
  BuildContext context,
  CloudySlider slider,
  TextStyle style,
) {
  var reserve = DefaultTextStyle.of(context).style.merge(style);
  if (MediaQuery.boldTextOf(context)) {
    reserve = reserve.merge(const TextStyle(fontWeight: FontWeight.bold));
  }
  final scaler = MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling;
  final direction = Directionality.maybeOf(context) ?? TextDirection.ltr;
  // An open end reserves nothing, so an app's formatter never meets an
  // infinite bound; one step in covers a spelling the bounds miss.
  final candidates = [
    slider.min,
    slider.max,
    if (slider.min.isFinite && slider.step.isFinite && slider.step > 0)
      slider.min + slider.step,
  ];
  final bounds = {
    for (final candidate in candidates)
      if (candidate.isFinite) cloudySliderText(slider, candidate),
  };
  // An open range leaves no bound to measure, so the shown value is the one
  // string there is.
  if (bounds.isEmpty) {
    bounds.add(cloudySliderText(slider, cloudySliderShown(slider)));
  }
  var width = 0.0;
  for (final bound in bounds) {
    final painter = TextPainter(
      text: TextSpan(text: bound, style: reserve),
      textScaler: scaler,
      textDirection: direction,
      maxLines: 1,
    )..layout();
    width = math.max(width, painter.width);
    painter.dispose();
  }
  return width;
}

/// The slider's control and its readout: the readout keeps [reserve] where
/// that fits beside the gap, and in a narrower slider takes the space that is
/// left, ellipsizing inside it. A render object rather than a [Row] because
/// the golden groups size a scenario by its intrinsics, which a two-pass
/// layout cannot answer.
class _SliderReadoutRow extends MultiChildRenderObjectWidget {
  /// Constructs the row: the control, then the readout.
  // ignore: unnecessary_type_name_in_constructor
  const _SliderReadoutRow({
    required this.reserve,
    required this.textDirection,
    required super.children,
  });

  /// The width the readout's widest value reserves.
  final double reserve;

  /// Which visual end the control starts at: the readout takes the other.
  final TextDirection textDirection;

  @override
  _RenderSliderReadoutRow createRenderObject(BuildContext context) =>
      _RenderSliderReadoutRow(reserve, textDirection);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSliderReadoutRow renderObject,
  ) {
    renderObject
      ..reserve = reserve
      ..textDirection = textDirection;
  }
}

class _SliderReadoutParentData extends ContainerBoxParentData<RenderBox>;

class _RenderSliderReadoutRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _SliderReadoutParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _SliderReadoutParentData> {
  /// Constructs the row.
  // ignore: unnecessary_type_name_in_constructor
  _RenderSliderReadoutRow(this._reserve, this._textDirection);

  static const double _gap = CloudySpace.s3;

  double _reserve;

  double get reserve => _reserve;

  set reserve(double value) {
    if (value == _reserve) return;
    _reserve = value;
    markNeedsLayout();
  }

  TextDirection _textDirection;

  TextDirection get textDirection => _textDirection;

  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _SliderReadoutParentData) {
      child.parentData = _SliderReadoutParentData();
    }
  }

  RenderBox get _control => firstChild!;

  RenderBox get _readout => lastChild!;

  double _readoutWidth(double width) {
    final room = width - _gap;
    if (room <= 0) return 0;
    return math.min(_reserve, room);
  }

  double _controlWidth(double width) {
    final room = width - _gap - _readoutWidth(width);
    return room <= 0 ? 0 : room;
  }

  // The slider asks for no width of its own: its column's width is its own.
  @override
  double computeMinIntrinsicWidth(double height) => 0;

  @override
  double computeMaxIntrinsicWidth(double height) => 0;

  double _intrinsicHeight(double width, double Function(RenderBox, double) of) {
    if (!width.isFinite) {
      return math.max(of(_control, width), of(_readout, width));
    }
    return math.max(
      of(_control, _controlWidth(width)),
      of(_readout, _readoutWidth(width)),
    );
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      _intrinsicHeight(width, (child, w) => child.getMinIntrinsicHeight(w));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _intrinsicHeight(width, (child, w) => child.getMaxIntrinsicHeight(w));

  // Answered from the children's intrinsics: a native control's dry layout is
  // not its intrinsic one.
  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final width = constraints.maxWidth;
    if (!width.isFinite) return constraints.smallest;
    return constraints.constrain(
      Size(
        width,
        _intrinsicHeight(width, (child, w) => child.getMaxIntrinsicHeight(w)),
      ),
    );
  }

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    assert(width.isFinite, 'CloudySlider fills its column: bound its width');
    final control = _control;
    final readout = _readout;
    final trackWidth = _controlWidth(width);
    control.layout(
      BoxConstraints(
        minWidth: trackWidth,
        maxWidth: trackWidth,
        maxHeight: constraints.maxHeight,
      ),
      parentUsesSize: true,
    );
    readout.layout(
      BoxConstraints(
        maxWidth: _readoutWidth(width),
        maxHeight: constraints.maxHeight,
      ),
      parentUsesSize: true,
    );
    size = constraints.constrain(
      Size(width, math.max(control.size.height, readout.size.height)),
    );
    final ltr = _textDirection == TextDirection.ltr;
    (control.parentData! as _SliderReadoutParentData).offset = Offset(
      ltr ? 0 : size.width - control.size.width,
      (size.height - control.size.height) / 2,
    );
    (readout.parentData! as _SliderReadoutParentData).offset = Offset(
      ltr ? size.width - readout.size.width : 0,
      (size.height - readout.size.height) / 2,
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}
