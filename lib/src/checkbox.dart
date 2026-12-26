// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyCheckbox: a box that is ticked, and a dot that is picked, each with its
// words or bare. Ink, the hand's tone, comes in from the edge until the box is
// full, and its tick is drawn into it; a dot is what the ink leaves open.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/block.dart' show CloudySlot;
import 'package:cloudy_xui/src/control_paint.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/haptics.dart';
import 'package:cloudy_xui/src/pair.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

/// Which of the two a [CloudyCheckbox] is.
enum CloudyCheckboxVariant {
  /// Any number of a set: a tick, or a bar when [CloudyCheckbox.value] is
  /// null.
  checkbox,

  /// One of a set: a dot.
  radio,
}

/// One widget for the checkbox/radio family. The label form:
///
/// ```dart
/// CloudyCheckbox(
///   label: 'Enable auto-deploy',
///   value: true,
///   onChanged: (v) => setState(() => deploy = v),
/// )
/// ```
///
/// A null [value] (checkbox only) stands for some of a set, not all; a
/// label-less form names itself through [semanticLabel].
///
/// With a [label] in a `CloudyBlock` it is a row of it, by itself or in a
/// `CloudyBlockRow` that holds nothing else, and is pressed all over.
class CloudyCheckbox extends StatelessWidget implements CloudyOwnRow {
  /// Constructs a [CloudyCheckbox].
  const CloudyCheckbox({
    required this.value,
    required this.onChanged,
    super.key,
    this.variant = CloudyCheckboxVariant.checkbox,
    this.label,
    this.trailing,
    this.semanticLabel,
    this.focusNode,
    this.autofocus = false,
  }) : assert(
         label != null || semanticLabel != null,
         'CloudyCheckbox: an unlabelled checkbox needs a semanticLabel',
       ),
       assert(
         variant == CloudyCheckboxVariant.checkbox || value != null,
         'CloudyCheckbox: a radio cannot be indeterminate',
       );

  /// The checked state. Null (checkbox only) is indeterminate.
  final bool? value;

  /// Invoked with the next value on a tap, Enter, or Space: a checkbox toggles
  /// (null steps to true), a radio selects. Null means disabled.
  final ValueChanged<bool>? onChanged;

  /// Which of the two this is.
  final CloudyCheckboxVariant variant;

  /// The optional visible label, sentence case, beside the box, the two one
  /// target at least a row high. A label longer than the width the checkbox is
  /// given wraps, the box centred on the wrapped lines; straight in a `Row`,
  /// which gives its children no width limit, wrap the checkbox in `Flexible`
  /// for that (`Expanded` would stretch it to the row).
  final String? label;

  /// Something drawn at the row's end, after [label]: a count, a tag. Shown
  /// only with a [label]; a press on it is a press on the row.
  final Widget? trailing;

  /// The semantics label. Defaults to [label], then [trailing]; required for
  /// the bare form.
  final String? semanticLabel;

  /// The focus node the checkbox wires keyboard activation onto. One is created
  /// and disposed when null.
  final FocusNode? focusNode;

  /// Whether the checkbox requests focus on mount.
  final bool autofocus;

  bool get _radio => variant == CloudyCheckboxVariant.radio;

  @override
  bool get isRow => label != null;

  // A press that changes the value ticks; a radio pressed on itself does not.
  void _press(BuildContext context) {
    final next = _radio || value != true;
    if (next != value) cloudySelectionTick(context);
    onChanged!(next);
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final enabled = onChanged != null;
    final ink = enabled ? p.text : p.textDisabled;
    final box = _Box(value: value, radio: _radio, enabled: enabled);
    final label = this.label;
    final onPressed = enabled ? () => _press(context) : null;
    final mixed = value == null ? true : null;
    if (label == null) {
      return CloudyPressable(
        onPressed: onPressed,
        focusNode: focusNode,
        autofocus: autofocus,
        semanticLabel: semanticLabel ?? '',
        checked: value,
        mixed: mixed,
        inMutuallyExclusiveGroup: _radio,
        corners: _radio
            ? CloudyRadii.pillAll
            : const BorderRadius.all(
                Radius.circular(_BoxPainter.corner + CloudySpace.loose),
              ),
        groundInset: const EdgeInsets.all(-CloudySpace.loose),
        child: box,
      );
    }
    final trailing = this.trailing;
    final words = CloudyToneFade(
      state: enabled,
      tone: (fill: const Color(0x00000000), ink: ink),
      corners: BorderRadius.zero,
      child: Text(label, style: CloudyType.row.copyWith(color: ink)),
    );
    final line = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: CloudySpace.inset,
      children: [
        box,
        if (trailing == null)
          Flexible(child: words)
        else
          Flexible(
            child: CloudyPair(text: words, end: trailing),
          ),
      ],
    );
    // Beside a trailing widget the node reads the label and then it.
    final says = semanticLabel ?? (trailing == null ? label : null);
    if (CloudySlot.maybeOf(context) != null) {
      return CloudyBlockRow.pressable(
        onPressed: onPressed,
        focusNode: focusNode,
        autofocus: autofocus,
        semanticLabel: says,
        checked: value,
        mixed: mixed,
        inMutuallyExclusiveGroup: _radio,
        child: line,
      );
    }
    return CloudyPressable(
      onPressed: onPressed,
      focusNode: focusNode,
      autofocus: autofocus,
      semanticLabel: says,
      checked: value,
      mixed: mixed,
      inMutuallyExclusiveGroup: _radio,
      // It starts at the edge of the text round it, and its ground a little
      // before that.
      groundInset: const EdgeInsets.symmetric(
        horizontal: -CloudySpace.between,
        vertical: CloudySpace.loose,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: CloudyControls.row),
        child: line,
      ),
    );
  }
}

class _Box extends StatefulWidget {
  const _Box({required this.value, required this.radio, required this.enabled});

  final bool? value;
  final bool radio;
  final bool enabled;

  @override
  State<_Box> createState() => _BoxState();
}

class _BoxState extends State<_Box> with TickerProviderStateMixin {
  late final CloudyGlide _full = CloudyGlide(vsync: this, value: _filled);
  // 0 is the tick, 1 the bar. A box that empties keeps the mark it had.
  late final CloudyGlide _bar = CloudyGlide(
    vsync: this,
    value: widget.value == null ? 1 : 0,
  );

  double get _filled => widget.value == false ? 0 : 1;

  @override
  void didUpdateWidget(_Box oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value == widget.value) return;
    if (widget.value != false) {
      final bar = widget.value == null ? 1.0 : 0.0;
      // No mark is drawn yet: the new one has nothing to come from.
      if (_full.value <= _BoxPainter.marks) {
        _bar.hold(bar);
      } else {
        _bar.go(context, bar, moves: false);
      }
    }
    _full.go(context, _filled, moves: false);
  }

  @override
  void dispose() {
    _full.dispose();
    _bar.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return CloudyFollow(
      to: widget.enabled ? 1 : 0,
      moves: false,
      builder: (context, live) => SizedBox.square(
        key: const ValueKey('cloudyCheckboxBox'),
        dimension: 20,
        child: CustomPaint(
          painter: _BoxPainter(
            full: _full,
            bar: _bar,
            live: live,
            radio: widget.radio,
            empty: p.text4,
            ink: p.ink,
            onInk: p.onInk,
            off: p.textDisabled,
            still: cloudyReduceMotion(context),
          ),
        ),
      ),
    );
  }
}

class _BoxPainter extends CustomPainter {
  _BoxPainter({
    required this.full,
    required this.bar,
    required this.live,
    required this.radio,
    required this.empty,
    required this.ink,
    required this.onInk,
    required this.off,
    required this.still,
  }) : super(repaint: Listenable.merge([full, bar, live]));

  final ValueListenable<double> full;
  final ValueListenable<double> bar;
  final ValueListenable<double> live;
  final bool radio;
  final Color empty;
  final Color ink;
  final Color onInk;
  final Color off;
  final bool still;

  static const double corner = 6;
  static const double _line = 1.5;
  static const double _stroke = 2;
  static const double _dot = 4;

  /// How far along the ink has closed the box and its mark begins.
  static const double marks = 0.6;

  // An empty ring looks larger than a full disc of its size: it is drawn this
  // much smaller a side.
  static const double _ringLess = 0.5;

  @override
  void paint(Canvas canvas, Size size) {
    final share = full.value.clamp(0.0, 1.0);
    final alive = live.value.clamp(0.0, 1.0);
    final ink = Color.lerp(off, this.ink, alive)!;
    final line = Color.lerp(Color.lerp(off, empty, alive), ink, share)!;
    final half = size.height / 2;
    final box = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radio ? half : corner),
    ).deflate(radio ? _ringLess * (1 - share) : 0);
    // How thick the ink is from the edge inwards.
    void edge(double thick, Color color) =>
        canvas.drawDRRect(box, box.deflate(thick), Paint()..color = color);
    Color mark(double alpha) => onInk.withValues(alpha: onInk.a * alpha);
    if (still) {
      edge(_line, line);
      canvas.drawRRect(
        box,
        Paint()..color = ink.withValues(alpha: ink.a * share),
      );
    }
    final centre = size.center(Offset.zero);
    if (radio) {
      if (still) {
        canvas.drawCircle(centre, _dot, Paint()..color = mark(share));
        return;
      }
      final hole = _line + (half - _dot - _line) * share;
      canvas.drawCircle(centre, half - hole, Paint()..color = mark(share));
      edge(hole, line);
      return;
    }
    if (!still) {
      final open = (half - _line) * math.max(0, 1 - share / marks);
      canvas.drawDRRect(
        box,
        RRect.fromRectAndRadius(
          Rect.fromCircle(center: centre, radius: open),
          Radius.circular(math.min(corner - _line, open * 0.6)),
        ),
        Paint()..color = line,
      );
    }
    // The tick, or the bar it turns into, is drawn from its start once the ink
    // has come in under it; it fades in whole where nothing moves.
    final drawn = still ? 1.0 : (share - marks) / (1 - marks);
    if (drawn <= 0 || share == 0) return;
    final barred = bar.value.clamp(0.0, 1.0);
    Offset point(double x, double y, double barX) =>
        centre + Offset.lerp(Offset(x, y), Offset(barX, 0), barred)!;
    final [start, knee, end] = [
      point(-4.5, 0.4, -4),
      point(-1.4, 3.5, -1.2),
      point(4.5, -3.2, 4),
    ];
    final whole =
        (Path()
              ..moveTo(start.dx, start.dy)
              ..lineTo(knee.dx, knee.dy)
              ..lineTo(end.dx, end.dy))
            .computeMetrics()
            .single;
    canvas.drawPath(
      whole.extractPath(0, whole.length * drawn),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = mark(still ? share : 1),
    );
  }

  @override
  bool shouldRepaint(_BoxPainter oldDelegate) =>
      oldDelegate.radio != radio ||
      oldDelegate.empty != empty ||
      oldDelegate.ink != ink ||
      oldDelegate.onInk != onInk ||
      oldDelegate.off != off ||
      oldDelegate.still != still;
}
