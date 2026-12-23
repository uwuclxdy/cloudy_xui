// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyCheckbox: the checkbox/radio family (components.css
// "---- Checkbox / radio ----"): a `.checkbox-label` / `.radio-label` of a
// 16px box and a label.
import 'package:cloudy_xui/src/haptics.dart';
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/spring.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The resolved costume for one state: the box fill, border and mark colour.
typedef CloudyCheckboxColors = ({Color fill, Color border, Color mark});

/// Resolves a checkbox's (fill, border, mark) for a state. Checked and
/// indeterminate fill and border accent with an onAccent mark (the web's merged
/// `:checked` / `:indeterminate` rule); disabled, they go quiet the way a
/// disabled on-toggle does: fill and border accentQuiet, mark text4 (the web's
/// `:disabled:checked` / `:disabled:indeterminate` rule), so the box still
/// reads checked and no longer reads live. Unchecked fill well, border line,
/// disabled or not (a disabled one paints them at half opacity), its mark
/// onAccent (it only shows when filled).
CloudyCheckboxColors cloudyCheckboxColors(
  CloudyPalette p, {
  required bool filled,
  required bool disabled,
}) {
  if (!filled) return (fill: p.well, border: p.line, mark: p.onAccent);
  return disabled
      ? (fill: p.accentQuiet, border: p.accentQuiet, mark: p.text4)
      : (fill: p.accent, border: p.accent, mark: p.onAccent);
}

/// The web classes one widget maps onto. `.checkbox-label` paints a check or an
/// indeterminate bar; `.radio-label` paints a dot and sits in a mutually
/// exclusive group.
enum CloudyCheckboxVariant {
  /// `.checkbox-label`: a check mark, or the indeterminate bar when
  /// [CloudyCheckbox.value] is null.
  checkbox,

  /// `.radio-label`: a dot, one-of-a-set.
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
/// A null [value] (checkbox only) is the indeterminate bar; a label-less form
/// names itself through [semanticLabel].
class CloudyCheckbox extends StatefulWidget {
  /// Constructs a [CloudyCheckbox].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyCheckbox({
    required this.value,
    required this.onChanged,
    super.key,
    this.variant = CloudyCheckboxVariant.checkbox,
    this.label,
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

  /// Which web control this is.
  final CloudyCheckboxVariant variant;

  /// The optional visible label, sentence case, beside the box. A label longer
  /// than the width the checkbox is given wraps, the box centred on the
  /// wrapped lines; straight in a `Row`, which gives its children no width
  /// limit, wrap the checkbox in `Flexible` for that (`Expanded` would stretch
  /// it to the row).
  final String? label;

  /// The semantics label. Defaults to [label]; required for the bare form.
  final String? semanticLabel;

  /// The focus node the checkbox wires keyboard activation onto. One is created
  /// and disposed when null.
  final FocusNode? focusNode;

  /// Whether the checkbox requests focus on mount.
  final bool autofocus;

  @override
  State<CloudyCheckbox> createState() => _CloudyCheckboxState();
}

class _CloudyCheckboxState extends State<CloudyCheckbox> {
  late FocusNode _focusNode;

  bool get _enabled => widget.onChanged != null;

  // Checked and indeterminate both paint the filled box (the web's merged
  // `:checked` / `:indeterminate` rule).
  bool get _filled => widget.value != false;

  // The tap's next value: a checkbox steps false -> true -> false (null steps
  // to true); a radio always selects.
  bool get _nextValue =>
      widget.variant == CloudyCheckboxVariant.radio || widget.value != true;

  // The web's coarse-pointer block: the box grows to 20px and the row carries
  // the 44px floor. Reads the theme's platform, as the button does.
  bool _coarse(BuildContext context) {
    final platform = Theme.of(context).platform;
    return platform == TargetPlatform.iOS || platform == TargetPlatform.android;
  }

  @override
  void initState() {
    super.initState();
    _focusNode = widget.focusNode ?? FocusNode();
  }

  @override
  void didUpdateWidget(covariant CloudyCheckbox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      if (oldWidget.focusNode == null) _focusNode.dispose();
      _focusNode = widget.focusNode ?? FocusNode();
    }
  }

  @override
  void dispose() {
    if (widget.focusNode == null) _focusNode.dispose();
    super.dispose();
  }

  // A press that changes the value ticks; a radio pressed on itself does not.
  void _press() {
    final next = _nextValue;
    if (next != widget.value) cloudySelectionTick(context);
    widget.onChanged!(next);
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final coarse = _coarse(context);
    final reduce = cloudyReduceMotion(context);
    return CloudyPress(
      onPressed: _enabled ? _press : null,
      focusNode: _focusNode,
      autofocus: widget.autofocus,
      semanticLabel: widget.semanticLabel ?? widget.label ?? '',
      // No jelly press (the web's press block names .btn and .tab-box only);
      // the checkbox announces its own checked/mixed state, the radio its
      // exclusive group.
      squash: false,
      button: false,
      checked: widget.value,
      mixed: widget.value == null ? true : null,
      inMutuallyExclusiveGroup: widget.variant == CloudyCheckboxVariant.radio,
      builder:
          (context, {required hovered, required pressed, required focused}) {
            final box = _box(p, coarse, reduce, focused);
            final label = widget.label;
            if (label == null) return box;
            // The label steps to text on hover (fine pointer), the web's
            // `.checkbox-label:hover`; a disabled row dims it and takes no
            // pointer, `.checkbox-label:has(input:disabled)`.
            final color = !_enabled
                ? p.textDisabled
                : hovered
                ? p.text
                : p.text2;
            // A loose fit, as the web's anonymous flex item: a long label
            // wraps beside the box, a short one still hugs its text.
            final row = Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                box,
                const SizedBox(width: CloudySpace.s2),
                Flexible(
                  child: Text(
                    label,
                    style: CloudyType.base.copyWith(color: color),
                  ),
                ),
              ],
            );
            return coarse
                ? ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: CloudyControls.minTarget,
                    ),
                    child: row,
                  )
                : row;
          },
    );
  }

  // The box: 16px fine / 20px coarse, well fill and line border, accent on
  // checked and indeterminate (accentQuiet when disabled); the mark (check /
  // dot / bar) is onAccent (text4 when disabled) inset 3px. The box colours
  // ride --dur-tint / --ease; the mark scales 0.4 -> 1 and fades on --dur-near
  // / --ease-out, the scale on Android the fast spring (reduced motion snaps
  // the scale and keeps the fade); its colour snaps, as the web's `::after`
  // background does.
  Widget _box(CloudyPalette p, bool coarse, bool reduce, bool focused) {
    final colors = cloudyCheckboxColors(
      p,
      filled: _filled,
      disabled: !_enabled,
    );
    final size = coarse ? 20.0 : 16.0;
    // The web's mark lives in the ::after inset box (components.css,
    // `.checkbox-label input[type="checkbox"]::after { inset: 3px }`): the
    // 1px border and the 3px inset take 4 a side, so the mark is box - 8.
    final markSize = size - 8;
    final pop = cloudyMove(
      Theme.of(context).platform,
      CloudyMotion.near,
      CloudyMotion.easeOut,
    );
    // Unchecked and disabled, the box fades toward its ground as the live box
    // at half: it rides the box's tint clock, so an enabled-to-disabled change
    // fades rather than cutting, and it composites over whatever it sits on.
    // A filled disabled box keeps its quiet costume whole; the label is
    // outside this veil and keeps its full-strength colour.
    final box = AnimatedOpacityPreserved(
      opacity: _enabled || _filled ? 1 : 0.5,
      duration: CloudyMotion.tint,
      curve: CloudyMotion.standard,
      child: AnimatedContainerPreserved(
        key: const ValueKey('cloudyCheckboxBox'),
        width: size,
        height: size,
        duration: CloudyMotion.tint,
        curve: CloudyMotion.standard,
        decoration: BoxDecoration(
          color: colors.fill,
          border: Border.all(color: colors.border),
          shape: widget.variant == CloudyCheckboxVariant.radio
              ? BoxShape.circle
              : BoxShape.rectangle,
          borderRadius: widget.variant == CloudyCheckboxVariant.radio
              ? null
              : BorderRadius.circular(CloudyRadii.r1 / 2),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            AnimatedOpacityPreserved(
              opacity: _filled ? 1 : 0,
              duration: CloudyMotion.near,
              curve: CloudyMotion.easeOut,
              child: AnimatedScalePreserved(
                scale: _filled ? 1 : 0.4,
                duration: reduce ? Duration.zero : pop.duration,
                curve: pop.move,
                child: _mark(colors.mark, markSize),
              ),
            ),
          ],
        ),
      ),
    );
    return cloudyFocusRing(
      focused: focused,
      accent: p.accent,
      radius: widget.variant == CloudyCheckboxVariant.radio
          ? size / 2
          : CloudyRadii.r1 / 2,
      // The web's `box-shadow: 0 0 0 1px var(--bg)`.
      keyline: p.bg,
      child: box,
    );
  }

  // The mark in [color]: the radio dot, the indeterminate 2px bar, or the
  // check polygon.
  Widget _mark(Color color, double markSize) {
    if (widget.variant == CloudyCheckboxVariant.radio) {
      return Container(
        width: markSize,
        height: markSize,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );
    }
    if (widget.value == null) {
      return Container(width: markSize, height: 2, color: color);
    }
    return ClipPath(
      clipper: const _CheckMarkClipper(),
      child: SizedBox(
        width: markSize,
        height: markSize,
        child: ColoredBox(color: color),
      ),
    );
  }
}

/// The web's check polygon (components.css `.checkbox-label input::after`):
/// a filled six-point mark in the inset box, coordinates as percentages of the
/// mark's own size.
class _CheckMarkClipper extends CustomClipper<Path> {
  /// Constructs the clipper.
  // ignore: unnecessary_type_name_in_constructor
  const _CheckMarkClipper();

  @override
  Path getClip(Size size) {
    return Path()
      ..moveTo(size.width * 0.14, size.height * 0.44)
      ..lineTo(0, size.height * 0.65)
      ..lineTo(size.width * 0.50, size.height)
      ..lineTo(size.width, size.height * 0.16)
      ..lineTo(size.width * 0.80, 0)
      ..lineTo(size.width * 0.43, size.height * 0.62)
      ..close();
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}
