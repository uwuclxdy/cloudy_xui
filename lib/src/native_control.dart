// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The iOS 26+ controls' Flutter side: on iOS with Liquid Glass every control
// with an Apple twin is Apple's own UIKit control, one per platform view of the
// plugin (`ios/.../NativeControls.swift`). Dart sends the control as data (its
// kind, value, range, segments or options, enabled state, its tint, the theme's
// accent unless the kind names its own, the brightness, and that UIKit's own
// accessibility element stays hidden) at creation and in each `update`, and
// asks for the control's own primary action (`primaryAction`: a select
// opening Apple's menu off its button) for a key or a screen reader's tap;
// native measures each kind's size, or for a kind sized by its content the
// metrics that give it, at launch (the glass probe's reply), and reports each
// user change (`changed`) or press (`pressed`) and the control's own size
// (`size`). The screen reader reaches each control through a Flutter node of
// its own on the control's rect: inside a scrolling list the engine's
// accessibility hit test never asks a platform view's native subtree. Each
// family builds its native path on [CloudyNativeControl] and keeps its own path
// everywhere else. Internal.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/native_bar.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/setting_row.dart'
    show CloudySettingSlotContent, cloudyJoinSlot, cloudyLeaveSlot;
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

const String _viewType = 'cloudy_xui/control';

/// One kind of Apple control as data: the fields Dart sends it, and the
/// value a user's change reports back.
@immutable
sealed class CloudyNativeKind<T> {
  /// Constructs a kind.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyNativeKind();

  /// The kind native builds: its UIKit control.
  String get name;

  /// What the control shows, as the channel carries it.
  Map<String, Object?> get fields;

  /// The value a `changed` report carries; null when it is not one of this
  /// kind's.
  T? read(Object? value);

  /// The size UIKit draws this control at before its view reports one, from
  /// what native measured; null when native measured nothing that gives it
  /// yet. Apple draws every control of a fixed-size kind alike, so this
  /// is the kind's size, which each view's report keeps current
  /// ([remember]); a kind whose size follows its content derives it from
  /// [cloudyControlMetrics] instead, its width rounded up to the pixel grid
  /// of [scale], the device pixel ratio of the view the control is on.
  CloudyControlSize? measuredSize(double scale) => cloudyControlSizes[name];

  /// Keeps [size], one view's own report, for the views that mount after it.
  void remember(CloudyControlSize size) => cloudyControlSizes[name] = size;

  /// Whether this kind's size follows its content, derived from the metrics
  /// the probe's reply carries: a view of it never holds the first frame
  /// past the probe's own hold, and with no metrics lays out at its own
  /// report.
  bool get sizedByContent => false;

  /// The fields that decide this control's size: a change of them lays the
  /// view out at [measuredSize] ahead of native's report, and any other
  /// change keeps the size native reported. Null for a kind Apple draws at
  /// one size.
  Object? get sizeKey => null;

  /// The fields that decide which values a `changed` can carry (a segmented
  /// control's titles, a slider's range). A change native made before an
  /// update of them landed reaches the app only when [read] takes it under
  /// the new fields and the value means the same under both
  /// ([valuesFollowDomain] false). Null for a kind whose values hold
  /// whatever its fields.
  Object? get valueDomain => null;

  /// Whether a value names a place in [valueDomain] rather than standing on
  /// its own: a segment's index names a title, so one picked before new
  /// titles landed names the wrong title; a slider's value is a number, true
  /// under any range that holds it.
  bool get valuesFollowDomain => false;

  /// The tint native colours the control with; null takes the theme's
  /// accent.
  Color? get tint => null;

  /// Whether native reports a `pressed` when the user activates the control.
  bool get presses => false;

  /// The control's own screen-reader node: what UIKit's hidden element
  /// read, and the actions a touch on the control takes, each running the
  /// Dart path the control's own event runs ([onChanged], [onPressed], or
  /// [open] for its primary action). [hint] and
  /// [expanded] are what a family around it adds (a tooltip's message, a
  /// menu anchor's open state). Null for a kind with no node of its own: its
  /// family's nodes speak for it, or it is decorative.
  SemanticsProperties? semantics({
    required ValueChanged<T>? onChanged,
    required VoidCallback? onPressed,
    required VoidCallback open,
    required String? hint,
    required bool? expanded,
  }) => null;

  /// The least height of the control's node, around the control's own box:
  /// the touch target UIKit's element had where it outgrew what UIKit draws.
  double get nodeHeight => 0;

  /// The gestures the control claims from the Flutter arena. A horizontal
  /// drag is the control's from the slop on (a slider's thumb, a switch's
  /// knob); a vertical one scrolls the list it sits in, and a tap reaches
  /// the control once nothing else wants it.
  Set<Factory<OneSequenceGestureRecognizer>> get gestures => const {
    Factory<OneSequenceGestureRecognizer>(HorizontalDragGestureRecognizer.new),
  };
}

/// Apple's `UISwitch`.
final class CloudyNativeSwitch extends CloudyNativeKind<bool> {
  /// Constructs the switch's data.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyNativeSwitch({
    required this.value,
    required this.enabled,
    required this.busy,
    required this.label,
  });

  /// The switch state: true = on.
  final bool value;

  /// Whether the switch shows and reads enabled.
  final bool enabled;

  /// Whether the app's request is running: Apple's switch keeps its enabled
  /// look and refuses the user's flip itself, and the node reads enabled
  /// with no tap, as a busy drawn switch does.
  final bool busy;

  /// The name VoiceOver reads.
  final String label;

  @override
  String get name => 'switch';

  @override
  Map<String, Object?> get fields => {
    'value': value,
    'enabled': enabled,
    'busy': busy,
  };

  @override
  bool? read(Object? value) => value is bool ? value : null;

  @override
  SemanticsProperties semantics({
    required ValueChanged<bool>? onChanged,
    required VoidCallback? onPressed,
    required VoidCallback open,
    required String? hint,
    required bool? expanded,
  }) => SemanticsProperties(
    label: label,
    hint: hint,
    expanded: expanded,
    toggled: value,
    enabled: enabled,
    onTap: enabled && !busy && onChanged != null
        ? () => onChanged(!value)
        : null,
  );
}

/// Apple's `UISlider`.
final class CloudyNativeSlider extends CloudyNativeKind<double> {
  /// Constructs the slider's data.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyNativeSlider({
    required this.value,
    required this.min,
    required this.max,
    required this.enabled,
    required this.text,
    this.label,
    this.snap,
    this.nextStep,
  });

  /// The current value, inside [min]..[max].
  final double value;

  /// The lower bound.
  final double min;

  /// The upper bound.
  final double max;

  /// Whether the user can move it.
  final bool enabled;

  /// The string a value announces: the same text the slider draws, for the
  /// current value and for each step's.
  final String Function(double value) text;

  /// The name VoiceOver reads; null for a slider nothing names.
  final String? label;

  /// The grid a step's value lands on, the drawn slider's step; null keeps
  /// UIKit's own step.
  final double Function(double value)? snap;

  /// The first grid value past [value] in a direction (+1 up, -1 down), for
  /// a grid coarser than UIKit's tenth of the range, which snaps back onto
  /// the value there; null keeps the tenth's own value.
  final double? Function(double value, int direction)? nextStep;

  @override
  String get name => 'slider';

  @override
  Map<String, Object?> get fields => {
    'value': value,
    'min': min,
    'max': max,
    'enabled': enabled,
  };

  /// UIKit holds the range as float32, so a thumb at a bound reports that
  /// bound's float32 rounding, which may sit a hair past the app's double
  /// bound: it reads as the app's own bound. A bound float32 cannot hold
  /// keeps its double.
  @override
  double? read(Object? value) {
    if (value is! double || !value.isFinite) return null;
    final rounded = Float32List.fromList([min, max]);
    final low = rounded[0].isFinite ? math.min(min, rounded[0]) : min;
    final high = rounded[1].isFinite ? math.max(max, rounded[1]) : max;
    return value >= low && value <= high ? value.clamp(min, max) : null;
  }

  @override
  Object? get valueDomain => (min, max);

  // A tenth of the range per step, clamped to it and landed on the drawn
  // slider's step grid, as UIKit's own `accessibilityIncrement` /
  // `accessibilityDecrement` step a `UISlider` (30 to 40 and 20 of 0..100,
  // 3 to 3.5 of 0..5, 99.5 to 100, on the iOS 27.0 simulator). Only bounds
  // whose difference overflows a double take the tenth of each bound
  // instead, which can drift in the last bit on an ordinary range (1..8
  // would step to 1.7000000000000002). On a grid coarser than the tenth that
  // tenth can snap back onto the value (five steps or fewer): the step is
  // then one grid value in that direction, so the node keeps both actions
  // wherever a step exists. Null at the bound it would step past, and with no
  // tenth to step (an infinite bound, which would hand the app an infinite
  // value, or a subnormal range whose tenth is 0), so the node never sends a
  // change that changes nothing.
  double? _stepped(int direction) {
    final span = max - min;
    final step = span.isFinite ? span / 10 : max / 10 - min / 10;
    if (!step.isFinite || step <= 0) return null;
    final raw = (value + direction * step).clamp(min, max);
    final next = snap?.call(raw) ?? raw;
    if (next != value) return next;
    return nextStep?.call(value, direction);
  }

  /// Each step and the value it announces are a pair: both, or neither.
  @override
  SemanticsProperties semantics({
    required ValueChanged<double>? onChanged,
    required VoidCallback? onPressed,
    required VoidCallback open,
    required String? hint,
    required bool? expanded,
  }) {
    final live = enabled && onChanged != null;
    final up = live ? _stepped(1) : null;
    final down = live ? _stepped(-1) : null;
    return SemanticsProperties(
      slider: true,
      label: label,
      hint: hint,
      expanded: expanded,
      enabled: enabled,
      value: text(value),
      increasedValue: up == null ? null : text(up),
      decreasedValue: down == null ? null : text(down),
      onIncrease: up == null ? null : () => onChanged!(up),
      onDecrease: down == null ? null : () => onChanged!(down),
    );
  }
}

/// Apple's `UIButton` in one of its glass configurations. It reports no
/// value, only each press.
final class CloudyNativeButton extends CloudyNativeKind<Never> {
  /// Constructs the button's data.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyNativeButton({
    required this.style,
    required this.size,
    required this.title,
    required this.label,
    required this.icon,
    required this.glyph,
    required this.enabled,
    required this.loading,
    required this.selected,
    this.tint,
  });

  /// The tier's glass: `fill`, `primary`, `secondary` or `danger`; or
  /// [plain], a strip action's Apple plain button.
  final String style;

  /// The style of Apple's plain button, no glass and no background: a
  /// notice strip's action, never a tier of its own.
  static const String plain = 'plain';

  /// Apple's button size: `small`, `medium` or `large`.
  final String size;

  /// The visible title; null for the icon-only form.
  final String? title;

  /// The name VoiceOver reads.
  final String label;

  /// The glyph the button shows, which decides its shape before [glyph]
  /// has rendered.
  final CloudyIcons? icon;

  /// [icon]'s template image, as the native bars take it.
  final Uint8List? glyph;

  /// Whether the user can press it.
  final bool enabled;

  /// Whether Apple's activity indicator shows in the image's place.
  final bool loading;

  /// Whether it is its group's selected one (a pager's current page), which
  /// VoiceOver reads.
  final bool selected;

  @override
  final Color? tint;

  @override
  String get name => 'button';

  @override
  Map<String, Object?> get fields => {
    'style': style,
    'size': size,
    'title': title,
    'icon': glyph,
    'enabled': enabled,
    'loading': loading,
  };

  @override
  Never? read(Object? value) => null;

  @override
  bool get presses => true;

  /// A loading button reads not enabled and takes no press; the drawn one
  /// reads enabled with no tap action.
  @override
  SemanticsProperties semantics({
    required ValueChanged<Never>? onChanged,
    required VoidCallback? onPressed,
    required VoidCallback open,
    required String? hint,
    required bool? expanded,
  }) {
    final live = enabled && !loading;
    return SemanticsProperties(
      button: true,
      label: label,
      hint: hint,
      expanded: expanded,
      enabled: live,
      selected: selected ? true : null,
      onTap: live ? onPressed : null,
    );
  }

  @override
  bool get sizedByContent => true;

  @override
  Object? get sizeKey => (title, icon, size, loading);

  // A tap reaches the button once nothing else wants it; a drag starting on
  // it scrolls whatever it sits in, a pager's strip included.
  @override
  Set<Factory<OneSequenceGestureRecognizer>> get gestures => const {};

  // Apple's activity indicator takes the glyph's place and box; with no
  // glyph it leads the title in a box of its own.
  String get _shape => switch ((icon != null, title != null)) {
    (true, true) => 'glyphTitle',
    (true, false) => 'glyph',
    (false, _) => loading ? 'spinnerTitle' : 'title',
  };

  /// Native measured each shape at each of Apple's sizes, with its
  /// title's own width taken out, and the title's font: the title's width in
  /// that font goes back in. One tier stands for the four glass ones, which
  /// UIKit draws alike; the plain button has its own (`plain` under the
  /// size), which draws a glyph alone in a shorter box.
  @override
  CloudyControlSize? measuredSize(double scale) {
    final sized = _at(cloudyControlMetrics['button'], [size]);
    final metrics = style == plain ? _at(sized, [plain]) : sized;
    final shape = cloudyControlSize(_at(metrics, [_shape]));
    final title = this.title;
    if (shape == null || title == null) return shape;
    final font = _at(metrics, ['font']);
    final width = shape.width;
    if (font is! double || width == null) return null;
    return (
      width: _onPixelGrid(
        width + _titleWidth(title, font, CloudyType.w500),
        scale,
      ),
      height: shape.height,
    );
  }

  // Each button's size follows its own content, never a kind-wide size.
  @override
  void remember(CloudyControlSize size) {}
}

/// [value] in [min]..[max] as the whole percent UIKit reads a slider or a
/// progress view at: UIKit holds the value in float32 and scales it there,
/// then rounds half to even (a slider at 12.5 of 0..100 reads 12%, 13.5
/// 14%, 29.5 29%; a bar at 0.015 2%, 0.295 29%, 0.565 56%, on the iOS 27.0
/// simulator).
String _uikitPercent(double value, {double min = 0, double max = 1}) {
  final range = _float32(_float32(max) - _float32(min));
  final scaled = _float32(_float32(value) - _float32(min)) / range;
  // Bounds float32 cannot tell apart (a zero range) or cannot hold (an
  // infinite one) leave no float32 fraction: the double fraction stands in,
  // as [CloudyNativeSlider.read] keeps a double bound float32 cannot hold.
  final fraction = range != 0 && range.isFinite && scaled.isFinite
      ? _float32(scaled)
      : _doubleFraction(value, min, max);
  // Infinite bounds give no fraction at all.
  if (!fraction.isFinite) return '0%';
  final percent = _float32(fraction * 100);
  final whole = percent.floorToDouble();
  final rounded = percent - whole == 0.5
      ? (whole.toInt().isEven ? whole : whole + 1)
      : percent.roundToDouble();
  return '${rounded.toInt()}%';
}

// [value]'s place in [min]..[max] in doubles; halved when the range
// overflows a double (bounds as far apart as doubles go), and not finite only
// for an infinite bound.
double _doubleFraction(double value, double min, double max) {
  final span = max - min;
  final plain = (value - min) / span;
  if (span.isFinite && plain.isFinite) return plain;
  return (value / 2 - min / 2) / (max / 2 - min / 2);
}

// [x] rounded to the nearest float32, as UIKit holds it.
double _float32(double x) => (Float32List(1)..[0] = x)[0];

Object? _at(Object? node, List<String> keys) {
  var at = node;
  for (final key in keys) {
    if (at is! Map<Object?, Object?>) return null;
    at = at[key];
  }
  return at;
}

// [width] rounded up to the 1/[scale] pixel grid, as UIKit rounds the
// control it draws: a box any narrower wraps the title. Within a millionth
// of a pixel counts as on the grid.
double _onPixelGrid(double width, double scale) =>
    (width * scale - 1e-6).ceilToDouble() / scale;

// Onest at the point size native sets the title in, at [weight]; that size
// already carries the user's text size.
double _titleWidth(String title, double font, FontWeight weight) {
  final painter = TextPainter(
    text: TextSpan(
      text: title,
      style: CloudyType.base.copyWith(fontSize: font, fontWeight: weight),
    ),
    textDirection: TextDirection.ltr,
    maxLines: 1,
    textScaler: TextScaler.noScaling,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

/// Apple's `UISegmentedControl`.
final class CloudyNativeSegmented extends CloudyNativeKind<int> {
  /// Constructs the segmented control's data.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyNativeSegmented({
    required this.segments,
    required this.value,
    required this.enabled,
    required this.rtl,
  });

  /// The segment titles, in reading order.
  final List<String> segments;

  /// The index of the selected segment.
  final int value;

  /// Whether the user can pick a segment.
  final bool enabled;

  /// Whether the segments run from the right: the `Directionality` around
  /// the control, which native cannot read off the Flutter tree. It moves no
  /// segment's width, so it is no [sizeKey].
  final bool rtl;

  @override
  String get name => 'segmented';

  @override
  Map<String, Object?> get fields => {
    'segments': segments,
    'value': value,
    'enabled': enabled,
    'rtl': rtl,
  };

  @override
  int? read(Object? value) =>
      value is int && value >= 0 && value < segments.length ? value : null;

  @override
  Object? get valueDomain => segments;

  @override
  bool get valuesFollowDomain => true;

  @override
  bool get sizedByContent => true;

  @override
  Object? get sizeKey => segments;

  /// Apple splits the control's width equally: every segment takes the
  /// widest title's width in the selected title's weight, rounded up to a
  /// whole point, plus the padding native measured, at the height native
  /// measured.
  @override
  CloudyControlSize? measuredSize(double scale) {
    final metrics = cloudyControlMetrics['segmented'];
    final segment = cloudyControlSize(_at(metrics, ['segment']));
    final font = _at(metrics, ['font']);
    final padding = segment?.width;
    if (segment == null || font is! double || padding == null) return null;
    var widest = 0.0;
    for (final title in segments) {
      widest = math.max(widest, _titleWidth(title, font, CloudyType.w500));
    }
    return (
      width: segments.length * (widest.ceilToDouble() + padding),
      height: segment.height,
    );
  }

  // Each control's size follows its own titles, never a kind-wide size.
  @override
  void remember(CloudyControlSize size) {}
}

/// Apple's pop-up menu button: a `UIButton` showing the picked option's
/// title, its menu of the options hanging off it with the picked one
/// checked. A user's pick reports the option's index.
final class CloudyNativeSelect extends CloudyNativeKind<int> {
  /// Constructs the select's data.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyNativeSelect({
    required this.options,
    required this.optionsEnabled,
    required this.value,
    required this.enabled,
    this.invalid = false,
    this.label,
    this.tint,
  });

  /// The options' titles, top to bottom.
  final List<String> options;

  /// Whether each option, by index, takes a pick.
  final List<bool> optionsEnabled;

  /// The index of the picked option.
  final int value;

  /// Whether the user can open the menu.
  final bool enabled;

  /// Whether the title and chevrons take [tint], the danger colour; a valid
  /// select keeps Apple's own label colour on its glass.
  final bool invalid;

  /// The field's name VoiceOver reads, the picked title then its value;
  /// null reads the title once, as the button's own label.
  final String? label;

  @override
  final Color? tint;

  @override
  String get name => 'select';

  @override
  Map<String, Object?> get fields => {
    'options': options,
    'optionsEnabled': optionsEnabled,
    'value': value,
    'enabled': enabled,
    'invalid': invalid,
  };

  /// A tap opens Apple's menu off its button, as a touch on it does.
  @override
  SemanticsProperties semantics({
    required ValueChanged<int>? onChanged,
    required VoidCallback? onPressed,
    required VoidCallback open,
    required String? hint,
    required bool? expanded,
  }) {
    final title = _title;
    return SemanticsProperties(
      button: true,
      label: label ?? title,
      value: label == null ? null : title,
      hint: hint,
      expanded: expanded,
      enabled: enabled,
      onTap: enabled ? open : null,
    );
  }

  /// Only the index of an option that takes a pick: Apple greys a disabled
  /// row, so native naming one is a bad report.
  @override
  int? read(Object? value) =>
      value is int &&
          value >= 0 &&
          value < options.length &&
          value < optionsEnabled.length &&
          optionsEnabled[value]
      ? value
      : null;

  /// Each option's title with whether it takes a pick, compared item by
  /// item.
  @override
  Object? get valueDomain => [
    for (final (i, title) in options.indexed)
      (title, i < optionsEnabled.length && optionsEnabled[i]),
  ];

  @override
  bool get valuesFollowDomain => true;

  @override
  bool get sizedByContent => true;

  // The picked option's title; null for an index outside the options.
  String? get _title =>
      value >= 0 && value < options.length ? options[value] : null;

  // Apple's pop-up button is as wide as the picked title.
  @override
  Object? get sizeKey => _title;

  // A tap reaches the button once nothing else wants it; a drag starting on
  // it scrolls whatever it sits in.
  @override
  Set<Factory<OneSequenceGestureRecognizer>> get gestures => const {};

  /// Native measured a pop-up button with its title's own width taken out,
  /// and the title's font: the picked title's width in that font goes back
  /// in.
  @override
  CloudyControlSize? measuredSize(double scale) {
    final metrics = cloudyControlMetrics['select'];
    final shape = cloudyControlSize(_at(metrics, ['title']));
    final font = _at(metrics, ['font']);
    final width = shape?.width;
    final title = sizeKey;
    if (shape == null || width == null || font is! double || title is! String) {
      return null;
    }
    return (
      width: _onPixelGrid(
        width + _titleWidth(title, font, CloudyType.w400),
        scale,
      ),
      height: shape.height,
    );
  }

  // Each select's size follows its own picked title, never a kind-wide size.
  @override
  void remember(CloudyControlSize size) {}
}

/// Apple's `UIProgressView` in its default style: the tint fills Apple's own
/// track, and UIKit animates each new value in. It reports no value and takes
/// no touch; VoiceOver reads its label and the percent UIKit reads.
final class CloudyNativeProgress extends CloudyNativeKind<Never> {
  /// Constructs the progress view's data.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyNativeProgress({required this.value, this.label});

  /// The fraction complete, 0..1.
  final double value;

  /// The name VoiceOver reads before the percent.
  final String? label;

  @override
  String get name => 'progress';

  @override
  Map<String, Object?> get fields => {'value': value};

  @override
  Never? read(Object? value) => null;

  @override
  SemanticsProperties semantics({
    required ValueChanged<Never>? onChanged,
    required VoidCallback? onPressed,
    required VoidCallback open,
    required String? hint,
    required bool? expanded,
  }) => SemanticsProperties(
    label: label,
    value: _uikitPercent(value),
    hint: hint,
  );

  /// UIKit's element is 24pt tall around its 4pt bar (iOS 27.0 simulator),
  /// kept as the node's touch target.
  @override
  double get nodeHeight => 24;

  // A drag starting on the bar scrolls whatever it sits in, and a tap goes
  // to whatever holds it.
  @override
  Set<Factory<OneSequenceGestureRecognizer>> get gestures => const {};
}

/// Apple's medium `UIActivityIndicatorView`, turning from creation, Reduce
/// Motion or not, as Apple's own does. It reports no value and takes no
/// touch.
final class CloudyNativeSpinner extends CloudyNativeKind<Never> {
  /// Constructs the spinner's data.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyNativeSpinner({this.label, this.live = true, this.tint});

  /// What VoiceOver announces, politely, as the drawn ring does; null
  /// leaves the spinner decorative, with no node.
  final String? label;

  /// Whether the node posts [label] as a live region; false keeps it
  /// readable only, where an announcement owner's region speaks for it.
  final bool live;

  @override
  final Color? tint;

  @override
  String get name => 'spinner';

  @override
  Map<String, Object?> get fields => const {};

  @override
  Never? read(Object? value) => null;

  @override
  SemanticsProperties? semantics({
    required ValueChanged<Never>? onChanged,
    required VoidCallback? onPressed,
    required VoidCallback open,
    required String? hint,
    required bool? expanded,
  }) => switch (label) {
    final String label => SemanticsProperties(
      liveRegion: live,
      label: label,
      hint: hint,
    ),
    null => null,
  };

  // A drag starting on the spinner scrolls whatever it sits in, and a tap
  // goes to whatever holds it.
  @override
  Set<Factory<OneSequenceGestureRecognizer>> get gestures => const {};
}

/// Lets the family holding a native control ask the control's view to run
/// its own primary action (a select opening Apple's menu off its button).
/// Internal.
final class CloudyNativePrimaryAction {
  bool Function()? _run;

  /// Runs the control's primary action; false, running nothing, while no
  /// view is live.
  bool run() => _run?.call() ?? false;
}

/// Builds a family's native path where Apple's controls render
/// ([cloudyNativeApple]) and its own path everywhere else, rebuilding when
/// the glass probe answers.
class CloudyNativeSwitchover extends StatefulWidget {
  /// Constructs a [CloudyNativeSwitchover].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyNativeSwitchover({required this.builder, super.key});

  /// Builds the family, native or its own.
  final Widget Function(BuildContext context, {required bool native}) builder;

  @override
  State<CloudyNativeSwitchover> createState() => _CloudyNativeSwitchoverState();
}

class _CloudyNativeSwitchoverState extends State<CloudyNativeSwitchover> {
  late final CloudyGlassSupport _support;

  @override
  void initState() {
    super.initState();
    _support = CloudyGlassSupport.instance..addListener(_onSupport);
    cloudyHoldForProbe();
  }

  @override
  void dispose() {
    _support.removeListener(_onSupport);
    super.dispose();
  }

  void _onSupport() => setState(() {});

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, native: cloudyNativeApple());
}

/// One Apple control in its own platform view, fed [kind] as data and sized
/// to what native reports; [onChanged] hears each change the user makes on
/// it, and the control then shows whatever [kind] the app rebuilds with
/// (an app refusing the change snaps it back); [onPressed] hears each press
/// of a kind that [CloudyNativeKind.presses]. The control's screen-reader
/// node is a Flutter one of its own on the view's rect
/// ([CloudyNativeKind.semantics]), and UIKit's element stays hidden; [focused]
/// draws the package's focus ring around it for the family that owns its
/// focus.
class CloudyNativeControl<T> extends StatefulWidget {
  /// Constructs a [CloudyNativeControl].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyNativeControl({
    required this.kind,
    required this.onChanged,
    super.key,
    this.onPressed,
    this.focused = false,
    this.primaryAction,
  });

  /// What the control shows.
  final CloudyNativeKind<T> kind;

  /// A change the user made on the control itself.
  final ValueChanged<T>? onChanged;

  /// A press the user made on the control itself; null hears none.
  final VoidCallback? onPressed;

  /// Whether the family holding the control has keyboard focus.
  final bool focused;

  /// The family's hold on the control's primary action, bound while the
  /// control is mounted.
  final CloudyNativePrimaryAction? primaryAction;

  @override
  State<CloudyNativeControl<T>> createState() => _CloudyNativeControlState<T>();
}

class _CloudyNativeControlState<T> extends State<CloudyNativeControl<T>> {
  MethodChannel? _channel;
  // The view is created from the payload of the first build.
  Map<String, Object?>? _createdWith;
  // What the control should show, and what native shows as Dart knows it.
  Map<String, Object?> _wanted = const {};
  Map<String, Object?> _shown = const {};
  CloudyControlSize? _size;
  // Whether [_size] is Dart's estimate rather than native's report, and the
  // device pixel ratio of the view it was derived for.
  bool _derived = false;
  double _scale = 1;
  // Holds the app's first frame until this view reports its size, when
  // native measured none for its kind at launch, so the first frame never
  // lays the control out at 0x0.
  CloudyFirstFrameHold? _hold;
  // Updates sent and not yet answered, and whether a change from native
  // arrived while one was.
  int _inFlight = 0;
  bool _crossed = false;
  // The value domain native shows as Dart knows it, and the updates in
  // flight that change it.
  Object? _shownDomain;
  int _domainsInFlight = 0;
  // What a family around the control adds (a tooltip's hint, a menu
  // anchor's open state), and the families it counts itself into.
  CloudyMergedAdditionsScope? _additions;
  List<CloudyNativeChildren> _counted = const [];
  // The settings row slot the control joined with its width, which the row
  // weighs against the room beside its text.
  CloudySettingSlotContent? _slot;

  void _joinSlot() =>
      _slot = cloudyJoinSlot(context, this, _slot, nativeWidth: _size?.width);

  @override
  void initState() {
    super.initState();
    widget.primaryAction?._run = _runPrimaryAction;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _additions = CloudyMergedAdditions.of(context);
    _counted = cloudyRecount(context, _counted);
    // The view's own screen (MediaQuery follows the view's metrics; View.of
    // notifies only when the view itself changes).
    final scale = MediaQuery.devicePixelRatioOf(context);
    final moved = scale != _scale;
    _scale = scale;
    if (_createdWith == null) {
      _derive();
      if (_size == null &&
          !widget.kind.sizedByContent &&
          !WidgetsBinding.instance.firstFrameRasterized) {
        _hold = CloudyFirstFrameHold();
      }
    } else if (moved && _derived) {
      // An estimate for the old screen's grid; native's own report stays.
      _derive();
    }
    _want();
    _joinSlot();
  }

  // Lays the view out at what its content measures to, until native
  // reports; with nothing measured it keeps what it had.
  void _derive() {
    final measured = widget.kind.measuredSize(_scale);
    if (measured == null) return;
    _size = measured;
    _derived = true;
  }

  @override
  void didUpdateWidget(CloudyNativeControl<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.primaryAction != widget.primaryAction) {
      _unbind(oldWidget.primaryAction);
      widget.primaryAction?._run = _runPrimaryAction;
    }
    // New content lays out at what it measures to on this frame; native's
    // report after the update then lands on what UIKit drew. A change that
    // cannot move the size keeps native's own, as does content native
    // already shows (a pick on Apple's select retitles it): no update goes,
    // so its report, sent or on its way, is the last.
    if (!_equal(oldWidget.kind.sizeKey, widget.kind.sizeKey) &&
        !_nativeShows(widget.kind.fields)) {
      _derive();
    }
    _want();
    _joinSlot();
  }

  bool _nativeShows(Map<String, Object?> fields) => fields.entries.every(
    (e) => _shown.containsKey(e.key) && _equal(e.value, _shown[e.key]),
  );

  @override
  void activate() {
    super.activate();
    _counted = cloudyRecount(context, _counted);
    _joinSlot();
  }

  @override
  void deactivate() {
    _counted = cloudyUncount(_counted);
    cloudyLeaveSlot(this, _slot);
    _slot = null;
    super.deactivate();
  }

  @override
  void dispose() {
    _unbind(widget.primaryAction);
    _hold?.release();
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  void _unbind(CloudyNativePrimaryAction? action) {
    if (action != null && action._run == _runPrimaryAction) action._run = null;
  }

  bool _runPrimaryAction() {
    final channel = _channel;
    if (channel == null) return false;
    unawaited(
      channel
          .invokeMethod<void>('primaryAction')
          .catchError(
            (Object error, StackTrace stack) => cloudyReport(
              error,
              stack,
              "while running the native ${widget.kind.name}'s primary action",
            ),
          ),
    );
    return true;
  }

  void _want() {
    final theme = Theme.of(context);
    _wanted = {
      'kind': widget.kind.name,
      ...widget.kind.fields,
      'tint': (widget.kind.tint ?? CloudyTokens.of(context).palette.accent)
          .toARGB32(),
      'dark': theme.brightness == Brightness.dark,
      // The Flutter node speaks for the control (or its family's, or none
      // for a decorative one), so UIKit's element is never a second stop.
      'accessibilityHidden': true,
    };
    if (_createdWith == null) {
      _createdWith = _wanted;
      _shownDomain = widget.kind.valueDomain;
    }
    _sync();
  }

  /// Sends what the control should show, when native shows anything else.
  void _sync() {
    final channel = _channel;
    if (channel == null || _same(_wanted, _shown)) return;
    _shown = _wanted;
    final domain = widget.kind.valueDomain;
    final redomains = !_equal(domain, _shownDomain);
    _shownDomain = domain;
    _inFlight++;
    if (redomains) _domainsInFlight++;
    unawaited(
      channel
          .invokeMethod<void>('update', _wanted)
          .catchError(
            (Object error, StackTrace stack) => cloudyReport(
              error,
              stack,
              'while updating the native ${widget.kind.name}',
            ),
          )
          .whenComplete(() {
            if (redomains) _domainsInFlight--;
            _landed();
          }),
    );
  }

  static bool _same(Map<String, Object?> a, Map<String, Object?> b) =>
      a.length == b.length &&
      a.entries.every((e) => b.containsKey(e.key) && _equal(e.value, b[e.key]));

  // A list (the segments) compares by its items, so an app rebuilding with
  // an equal new list sends nothing and keeps native's size.
  static bool _equal(Object? x, Object? y) => switch ((x, y)) {
    (final List<Object?> x, final List<Object?> y) => listEquals(x, y),
    _ => x == y,
  };

  // An update in flight when native reported a change lands after it and
  // may set native back to a value the app no longer holds: once the last
  // update landed, send what the app holds.
  void _landed() {
    _inFlight--;
    if (_inFlight > 0 || !_crossed || !mounted) return;
    _crossed = false;
    _shown = const {};
    _sync();
  }

  void _onCreated(int id) {
    _channel = MethodChannel('$_viewType/$id')..setMethodCallHandler(_onNative);
    _shown = _createdWith!;
    _sync();
  }

  Future<Object?> _onNative(MethodCall call) async {
    switch ((call.method, call.arguments)) {
      // A change native made before an update of the value's domain landed
      // may name a value the new domain does not hold (a segment of the old
      // titles, a point past the new range); the landing update sets native
      // to what the app holds.
      case ('changed', {'value': final Object? raw})
          when _domainsInFlight > 0 &&
              (widget.kind.valuesFollowDomain || widget.kind.read(raw) == null):
        break;
      case ('changed', {'value': final Object? raw})
          when widget.kind.read(raw) != null:
        final value = widget.kind.read(raw) as T;
        if (_inFlight > 0) _crossed = true;
        _shown = {..._shown, 'value': value};
        _runApp(call, () => widget.onChanged?.call(value));
        // The app rebuilds with the change, or keeps its value (or throws)
        // and the control snaps back to it after the frame.
        SchedulerBinding.instance
          ..addPostFrameCallback((_) {
            if (mounted) _sync();
          }, debugLabel: 'CloudyNativeControl.sync')
          ..ensureVisualUpdate();
      case ('pressed', null) when widget.kind.presses:
        _runApp(call, () => widget.onPressed?.call());
      case ('size', final Object? raw) when cloudyControlSize(raw) != null:
        final size = cloudyControlSize(raw)!;
        widget.kind.remember(size);
        _hold?.release();
        _hold = null;
        _derived = false;
        if (_size != size && mounted) {
          setState(() => _size = size);
          _joinSlot();
        }
      case ('changed' || 'size' || 'pressed', _):
        // Native already shows the change it reported (Apple's select
        // retitled itself), so a refused one sends it back to what the app
        // holds.
        if (call.method == 'changed') {
          _shown = const {};
          _sync();
        }
        final error = ArgumentError.value(
          call.arguments,
          call.method,
          switch (call.method) {
            'changed' => 'expected {value: a ${widget.kind.name} value}',
            'pressed' => 'expected no arguments, from a control that presses',
            _ =>
              'expected {width: finite double >= 0 or null, height: '
                  'finite double >= 0}',
          },
        );
        // Native sends its reports without a reply handler, so the error
        // reply alone would vanish.
        cloudyReport(
          error,
          StackTrace.current,
          "while reading the native ${widget.kind.name}'s ${call.method} "
          'report ${cloudyRepr(call.arguments)}',
        );
        throw error;
      default:
        throw MissingPluginException('no native control method ${call.method}');
    }
    return null;
  }

  void _runApp(MethodCall call, VoidCallback callback) => cloudyRunAppCallback(
    "while handling the native ${widget.kind.name}'s ${call.method} event",
    callback,
  );

  // A screen reader's action on the control's node, run as a native event's
  // callback is: a throw is reported, naming the control.
  void _runNode(VoidCallback callback) => cloudyRunAppCallback(
    "while handling a screen reader's action on the native "
    '${widget.kind.name}',
    callback,
  );

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final size = _size;
    // The view's own focus node would be a second Tab stop inside the
    // family's (every other Tab landed on it on the iOS 27 simulator); the
    // family's node is the control's one stop.
    // UIKit's element is hidden (`accessibilityHidden`), so the view gives
    // no node either: under a merging ancestor (a field) a platform view's
    // node lends the merged node its id, and the engine then builds that
    // node as the view, handing VoiceOver the hidden control.
    final Widget view = ExcludeSemantics(
      child: ExcludeFocus(
        child: UiKitView(
          viewType: _viewType,
          creationParams: _createdWith,
          creationParamsCodec: const StandardMessageCodec(),
          gestureRecognizers: widget.kind.gestures,
          onPlatformViewCreated: _onCreated,
        ),
      ),
    );
    final onChanged = widget.onChanged;
    final onPressed = widget.onPressed;
    final node = widget.kind.semantics(
      onChanged: onChanged == null
          ? null
          : (value) => _runNode(() => onChanged(value)),
      onPressed: onPressed == null ? null : () => _runNode(onPressed),
      // Present from the first frame, though it opens nothing until the view
      // exists (as the keys): an action gained with no rebuild above a
      // tooltip or menu anchor never reaches its one-control count, and the
      // select's tap, waiting on the view, would be one.
      open: _runPrimaryAction,
      hint: _additions?.hint,
      expanded: _additions?.expanded,
    );
    return cloudyFocusRing(
      focused: widget.focused,
      accent: p.accent,
      radius: (size?.height ?? 0) / 2,
      keyline: p.bg,
      // Zero until native reports the control's size.
      child: SizedBox(
        width: size == null ? 0 : size.width ?? double.infinity,
        height: size?.height ?? 0,
        // A node of its own, never merged into a list child a Text labels:
        // the engine's hit test then returns it, on the control's rect.
        child: node == null
            ? view
            : _NativeNode(
                height: widget.kind.nodeHeight,
                child: Semantics.fromProperties(properties: node, child: view),
              ),
      ),
    );
  }
}

/// The control's own screen-reader node, on the control's box grown to at
/// least [height] around its centre ([CloudyNativeKind.nodeHeight]); what
/// the node carries comes from the semantics under it.
class _NativeNode extends SingleChildRenderObjectWidget {
  /// Constructs the node.
  // ignore: unnecessary_type_name_in_constructor
  const _NativeNode({required this.height, required super.child});

  final double height;

  @override
  _RenderNativeNode createRenderObject(BuildContext context) =>
      _RenderNativeNode(height);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderNativeNode renderObject,
  ) {
    renderObject.height = height;
  }
}

class _RenderNativeNode extends RenderProxyBox {
  /// Constructs the render box.
  // ignore: unnecessary_type_name_in_constructor
  _RenderNativeNode(this._height);

  double _height;
  double get height => _height;
  set height(double value) {
    if (value == _height) return;
    _height = value;
    markNeedsSemanticsUpdate();
  }

  // Grown past the box, the node takes VoiceOver touch area from a control
  // within 10pt above it; a clip hugging the box cuts it back.
  @override
  Rect get semanticBounds => Rect.fromCenter(
    center: size.center(Offset.zero),
    width: size.width,
    height: math.max(size.height, _height),
  );

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config.isSemanticBoundary = true;
  }
}
