// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// A slider's value: the steps it stands on, the words it is written in, and
// where those words stand, at the end of the line or in the row that holds the
// slider. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/slider.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// [value] as [slider] writes it, clamped to its range: its
/// [CloudySlider.format], or the plain number at the finer of the step's and
/// the min's decimals ("50", "37.3"). The readout and the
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
  final CloudySlider(:min, :max, :step) = slider;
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
  final CloudySlider(:min, :max, :step) = slider;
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
  const CloudySliderRowScope({
    required super.child,
    this.name,
    this.drawsValue = false,
    this.enabled = true,
    this.place,
    super.key,
  });

  /// The name the hosting row gives the slider, its label and description.
  final String? name;

  /// Whether the row draws the value on its label line (a phone), so the
  /// slider draws none of its own.
  final bool drawsValue;

  /// Whether the row lets the slider act.
  final bool enabled;

  /// Where the slider's knob stands, for the value the row draws.
  final CloudySliderPlace? place;

  /// The row that hosts the slider at [context], null outside one.
  static CloudySliderRowScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CloudySliderRowScope>();

  @override
  bool updateShouldNotify(CloudySliderRowScope oldWidget) =>
      name != oldWidget.name ||
      drawsValue != oldWidget.drawsValue ||
      enabled != oldWidget.enabled ||
      !identical(place, oldWidget.place);
}

/// The value a slider's knob stands at, for a number drawn elsewhere: while the
/// knob travels the number counts along with it, so the two never disagree.
/// Internal.
class CloudySliderPlace extends ChangeNotifier {
  double Function(CloudySlider next)? _reads;

  /// The value to write for [slider] now.
  double of(CloudySlider slider) =>
      _reads?.call(slider) ?? cloudySliderShown(slider);

  /// The slider whose knob [reads] tells from now on.
  // The other half of [leave].
  // ignore: use_setters_to_change_properties
  void join(double Function(CloudySlider next) reads) => _reads = reads;

  /// That slider is gone.
  void leave(double Function(CloudySlider next) reads) {
    if (_reads == reads) _reads = null;
  }

  /// The knob stands at another value.
  void moved() => notifyListeners();
}

/// A slider's drawn value: [slider]'s text in [style], end-aligned in a box as
/// wide as the widest string the step grid can draw (each finite bound's and
/// one step in, measured through the formatter), so the track beside it keeps
/// its length while a drag crosses a digit. Kept out of the semantics tree:
/// the slider's own node reads the value. Internal: the package exports the
/// families, never this piece.
class CloudySliderValue extends StatelessWidget {
  /// Constructs a [CloudySliderValue].
  const CloudySliderValue({
    required this.slider,
    required this.style,
    required this.textKey,
    required this.place,
    this.reserve,
    super.key,
  });

  /// The slider whose value, bounds and formatter this draws.
  final CloudySlider slider;

  /// Where the slider's knob stands.
  final CloudySliderPlace place;

  /// The shown text's style, merged over the ambient one as a [Text]'s is.
  final TextStyle style;

  /// The key on the shown [Text].
  final Key textKey;

  /// The box's width, the widest value the step grid can draw, when the
  /// caller measured it in this build; null measures it here.
  final double? reserve;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      width: reserve ?? cloudySliderReserve(context, slider, style),
      child: Align(
        alignment: AlignmentDirectional.centerEnd,
        heightFactor: 1,
        child: ListenableBuilder(
          listenable: place,
          builder: (context, _) => Text(
            cloudySliderText(slider, place.of(slider)),
            key: textKey,
            style: style,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    ),
  );
}

/// The width of the widest string [slider] draws, measured in [style] at the
/// ambient text scale and bold-text setting: each finite bound and one step
/// in, through the formatter as the readout draws it. A slider whose value is
/// wider than this ellipsizes it rather than growing the reserve.
double cloudySliderReserve(
  BuildContext context,
  CloudySlider slider,
  TextStyle style,
) {
  var set = DefaultTextStyle.of(context).style.merge(style);
  if (MediaQuery.boldTextOf(context)) {
    set = set.merge(const TextStyle(fontWeight: FontWeight.bold));
  }
  // An open end reserves nothing, so an app's formatter never meets an
  // infinite bound; one step in covers a spelling the bounds miss.
  final said = {
    for (final value in [
      slider.min,
      slider.max,
      if (slider.step.isFinite && slider.step > 0) slider.min + slider.step,
    ])
      if (value.isFinite) cloudySliderText(slider, value),
  };
  // An open range leaves no bound to measure, so the shown value is the one
  // string there is.
  if (said.isEmpty) {
    said.add(cloudySliderText(slider, cloudySliderShown(slider)));
  }
  return said.fold(
    0,
    (widest, words) => math.max(
      widest,
      TextPainter.computeWidth(
        text: TextSpan(text: words, style: set),
        textScaler:
            MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling,
        textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
        maxLines: 1,
      ),
    ),
  );
}

/// The line, and the value at its end: the value keeps [reserve] where that
/// fits, and in a slider narrower than that takes what room there is. It asks
/// for no width of its own.
class CloudySliderLine extends MultiChildRenderObjectWidget {
  /// Lays out the control, then its value.
  CloudySliderLine({
    required this.reserve,
    required Widget control,
    required Widget value,
    super.key,
  }) : super(children: [control, value]);

  /// How wide the widest value is.
  final double reserve;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderLine(reserve, Directionality.of(context));

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderLine).take(reserve, Directionality.of(context));
}

class _LineParentData extends ContainerBoxParentData<RenderBox>;

class _RenderLine extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _LineParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _LineParentData> {
  _RenderLine(this._reserve, this._direction);

  double _reserve;
  TextDirection _direction;

  void take(double reserve, TextDirection direction) {
    if (reserve == _reserve && direction == _direction) return;
    _reserve = reserve;
    _direction = direction;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _LineParentData) {
      child.parentData = _LineParentData();
    }
  }

  static const double _gap = CloudySpace.inset;

  ({double control, double value}) _parts(double width) {
    final room = math.max<double>(0, width - _gap);
    // A long value leaves half of the room to the line, or it could not be
    // moved.
    final value = math.min(_reserve, room / 2);
    return (control: room - value, value: value);
  }

  @override
  double computeMinIntrinsicWidth(double height) => 0;

  @override
  double computeMaxIntrinsicWidth(double height) => 0;

  @override
  double computeMinIntrinsicHeight(double width) =>
      computeMaxIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) {
    final parts = _parts(width);
    return math.max(
      firstChild!.getMaxIntrinsicHeight(parts.control),
      lastChild!.getMaxIntrinsicHeight(parts.value),
    );
  }

  // Answered from the children's intrinsics: a native control's dry layout is
  // not its intrinsic one.
  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final width = constraints.maxWidth;
    if (!width.isFinite) return constraints.smallest;
    return constraints.constrain(Size(width, computeMaxIntrinsicHeight(width)));
  }

  @override
  void performLayout() {
    final BoxConstraints(maxWidth: width, maxHeight: height) = constraints;
    assert(width.isFinite, 'CloudySlider fills its column: bound its width');
    final parts = _parts(width);
    final control = firstChild!
      ..layout(
        BoxConstraints(
          minWidth: parts.control,
          maxWidth: parts.control,
          maxHeight: height,
        ),
        parentUsesSize: true,
      );
    final value = lastChild!
      ..layout(
        BoxConstraints(maxWidth: parts.value, maxHeight: height),
        parentUsesSize: true,
      );
    size = constraints.constrain(
      Size(width, math.max(control.size.height, value.size.height)),
    );
    final ltr = _direction == TextDirection.ltr;
    void place(RenderBox child, {required bool left}) =>
        (child.parentData! as _LineParentData).offset = Offset(
          left ? 0 : size.width - child.size.width,
          (size.height - child.size.height) / 2,
        );
    place(control, left: ltr);
    place(value, left: !ltr);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}
