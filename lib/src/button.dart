// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyButton: the button family, one widget plus a variant enum. Ports the
// web .btn family (components.css, "---- Buttons ----"): primary is outlined,
// fill is the one filled CTA, secondary and danger are outlined, and a
// label-less form is the .btn-icon (36 wide at the size's height; 36 x 36
// coarse). Every colour, radius, height and duration comes from the token
// table; a color-mix the web writes is computed by CloudyMix, never a raw hex.
// On iOS 26+ the button is Apple's UIButton (native_control.dart), each tier
// its own glass, at Apple's own size, with no 44 floor: UIKit draws and
// hit-tests that box.
import 'dart:async';

import 'package:cloudy_xui/src/bar_item.dart';
import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/native_control.dart';
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/setting_row.dart' show CloudySettingControlScope;
import 'package:cloudy_xui/src/spinner.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The web button variants. `.btn-ghost` is retired on the web, so it has no
/// seat here; `.btn-icon` is a form (a label-less `CloudyButton`), not a
/// variant.
enum CloudyButtonVariant {
  /// `.btn-primary`: outlined, the default. Accent never fills area.
  primary,

  /// `.btn-fill`: the ONE filled CTA on a screen.
  fill,

  /// `.btn-secondary`: transparent, a `surface-3` edge.
  secondary,

  /// `.btn-danger`: transparent, a danger edge.
  danger,
}

/// The control ladder. On iOS and Android every size draws 36 tall (the
/// web's coarse-pointer block), a text scale that needs more growing it, and
/// keeps the 44 floor's tap area in its ring; padding and type size still
/// separate them. The icon form keeps its 36 width at every size and takes
/// the size's height, as `.btn.btn-icon.btn-sm` does (36 x 30). On iOS 26+
/// each size is Apple's (`.small`, `.medium`, `.large`) at the box UIKit
/// draws, under the floor included.
enum CloudyButtonSize {
  /// `.btn-sm`: 30px; Apple's `.small`.
  sm,

  /// `.btn`: 36px, the default; Apple's `.medium`.
  md,

  /// `.btn-lg`: 44px on a desktop; Apple's `.large`.
  lg,
}

/// The resolved decoration colours for one state. `fill` is the box fill as
/// painted (transparent where the variant has no fill); `label` and `border`
/// are opaque or a tint.
typedef CloudyButtonColors = ({Color fill, Color label, Color border});

/// The web classes a button maps onto (`.btn-icon` reached when
/// `CloudyButton.label` is null). Internal: tests read it to pin colours.
enum CloudyButtonAppearance {
  /// `.btn-primary`.
  primary,

  /// `.btn-fill`.
  fill,

  /// `.btn-secondary`.
  secondary,

  /// `.btn-danger`.
  danger,

  /// `.btn-icon`.
  icon,
}

/// Resolves a button's (fill, label, border) for a state. [brightness] is the
/// theme's brightness (the label rule and the dark/light tint split read it,
/// never a palette lightness proxy). The state precedence mirrors the CSS
/// cascade: disabled outranks everything, a press applies the `:active`
/// overrides over the hover (if hovered) else the rest, hover applies its own.
/// `fill` keeps the web's transparency; callers composite it over the page
/// tone when they need the effective ground.
CloudyButtonColors cloudyButtonColors(
  CloudyPalette p,
  CloudyButtonAppearance appearance, {
  required Brightness brightness,
  required bool hovered,
  required bool pressed,
  required bool disabled,
}) {
  if (disabled) {
    return switch (appearance) {
      CloudyButtonAppearance.primary => (
        fill: p.surface2,
        label: p.textDisabled,
        border: p.surface3,
      ),
      CloudyButtonAppearance.fill => (
        fill: p.surface2,
        label: p.textDisabled,
        border: p.surface2,
      ),
      // secondary, danger and icon keep no fill when off; their edge falls to
      // the line and their label to the disabled colour.
      _ => (fill: Colors.transparent, label: p.textDisabled, border: p.line),
    };
  }
  return switch (appearance) {
    CloudyButtonAppearance.primary => _primary(p, brightness, hovered, pressed),
    CloudyButtonAppearance.fill => _fill(p, hovered, pressed),
    CloudyButtonAppearance.secondary => _secondary(p, hovered, pressed),
    CloudyButtonAppearance.danger => _danger(p, hovered, pressed),
    CloudyButtonAppearance.icon => _icon(p, hovered),
  };
}

CloudyButtonColors _primary(
  CloudyPalette p,
  Brightness brightness,
  bool hovered,
  bool pressed,
) {
  // The web writes the light label as color-mix(in srgb, accent 50%, text
  // 50%): a deeper mix than the tag's 70/30 because the hover fill sits under
  // it. Dark keeps accentText.
  final label = brightness == Brightness.dark
      ? p.accentText
      : CloudyMix.tint(p.accent, 0.5, p.text, p);
  if (pressed) {
    return (
      fill: CloudyMix.tint(p.accent, 0.27, p.tintGround, p),
      label: label,
      border: CloudyMix.tint(p.accent, 0.60, p.tintGround, p),
    );
  }
  if (hovered) {
    return (
      fill: CloudyMix.tint(p.accent, 0.24, p.tintGround, p),
      label: label,
      border: CloudyMix.tint(p.accent, 0.60, p.tintGround, p),
    );
  }
  return (fill: p.accentQuiet, label: label, border: p.accentLine);
}

CloudyButtonColors _fill(CloudyPalette p, bool hovered, bool pressed) {
  final fill = pressed
      ? p.accentPress
      : hovered
      ? p.accentHover
      : p.accent;
  return (fill: fill, label: p.onAccent, border: fill);
}

CloudyButtonColors _secondary(CloudyPalette p, bool hovered, bool pressed) {
  if (pressed) {
    // The web's `.btn-secondary:active` overrides only the background; a touch
    // press (not hovered) keeps the rest `color: var(--text-2)`.
    return (
      fill: p.surface3,
      label: hovered ? p.text : p.text2,
      border: p.surface3,
    );
  }
  if (hovered) {
    return (fill: p.surface2, label: p.text, border: p.surface3);
  }
  return (fill: Colors.transparent, label: p.text2, border: p.surface3);
}

CloudyButtonColors _danger(CloudyPalette p, bool hovered, bool pressed) {
  final border = hovered
      ? CloudyMix.tint(p.danger, 0.60, p.tintGround, p)
      : CloudyMix.tint(p.danger, 0.40, p.tintGround, p);
  // Label and tint share one hue, so the tinted states step the label to
  // dangerText; the plain danger label falls under 4.5:1 there.
  if (pressed) {
    return (
      fill: CloudyMix.tint(p.danger, 0.24, p.tintGround, p),
      label: p.dangerText,
      border: border,
    );
  }
  if (hovered) {
    return (
      fill: CloudyMix.tint(p.danger, 0.16, p.tintGround, p),
      label: p.dangerText,
      border: border,
    );
  }
  return (fill: Colors.transparent, label: p.danger, border: border);
}

// The icon button has no :active rule on the web: its press is the transform
// alone, so pressed keeps the hover (if a fine pointer holds it) else rest.
CloudyButtonColors _icon(CloudyPalette p, bool hovered) {
  if (hovered) {
    return (fill: p.surface2, label: p.text, border: p.surface3);
  }
  return (fill: Colors.transparent, label: p.text3, border: p.line);
}

/// Marks the buttons under it as a notice strip's actions: each is a ghost
/// small button (`--ctl-sm` tall, 0/12 padding, 500 `--t-2`, the drawn
/// `.btn-primary` rest label, no fill and no edge), and on iOS 26+ with
/// glass Apple's plain button. Internal: only `CloudyCallout`'s strip places
/// it.
class CloudyStripActions extends InheritedWidget {
  /// Constructs the marker.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyStripActions({required super.child, super.key});

  /// Whether a [CloudyStripActions] sits above [context]. Registers no
  /// dependency: the strip builds the marker on every build.
  static bool holds(BuildContext context) =>
      context.getInheritedWidgetOfExactType<CloudyStripActions>() != null;

  @override
  bool updateShouldNotify(CloudyStripActions oldWidget) => false;
}

/// A strip action's colours: the drawn `.btn-primary` rest label (the
/// disabled label when off) on no fill and no edge, in every state.
CloudyButtonColors _ghostColors(
  CloudyPalette p,
  Brightness brightness, {
  required bool disabled,
}) => (
  fill: Colors.transparent,
  label: disabled
      ? p.textDisabled
      : _primary(p, brightness, false, false).label,
  border: Colors.transparent,
);

/// The button box every `.btn` paints: the fill, the 1px edge, the r1
/// corners, and on focus the page keyline under the ring (the web's
/// `:focus-visible`, painted outside the box with no layout). With [grows]
/// the box is at least [height] and taller when its child is. Internal: the
/// pager's page buttons wear it too.
Widget cloudyButtonFrame({
  required CloudyPalette p,
  required CloudyButtonColors colors,
  required bool focused,
  required double height,
  required Widget child,
  double? width,
  EdgeInsetsGeometry? padding,
  bool grows = false,
}) {
  return cloudyFocusRing(
    focused: focused,
    accent: p.accent,
    radius: CloudyRadii.r1,
    // The web's `box-shadow: 0 0 0 1px var(--bg)`, which separates an accent
    // ring from an accent fill.
    keyline: p.bg,
    // `.btn`'s `background` and `border-color` transitions: the fill and the
    // edge ease, the box's size never does.
    child: TweenAnimationBuilderPreserved<Decoration>(
      tween: DecorationTween(
        end: BoxDecoration(
          color: colors.fill,
          border: Border.all(color: colors.border),
          borderRadius: CloudyRadii.all,
        ),
      ),
      duration: CloudyMotion.tint,
      curve: CloudyMotion.standard,
      builder: (context, decoration, child) => Container(
        key: const ValueKey('cloudyButtonBody'),
        height: grows ? null : height,
        constraints: grows ? BoxConstraints(minHeight: height) : null,
        width: width,
        padding: padding,
        decoration: decoration,
        child: child,
      ),
      child: child,
    ),
  );
}

/// One widget for the whole button family. The label form:
///
/// ```dart
/// CloudyButton(
///   variant: CloudyButtonVariant.fill,
///   label: 'Deploy',
///   onPressed: deploy,
/// )
/// ```
///
/// The icon form leaves [label] null and takes a required [semanticLabel] (the
/// web's `.btn-icon` needs its `aria-label`): an icon-only control, 36 wide at
/// the size's height (36 x 36 on a coarse pointer).
class CloudyButton extends StatefulWidget {
  /// Constructs a [CloudyButton].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyButton({
    required this.onPressed,
    super.key,
    this.label,
    this.variant = CloudyButtonVariant.primary,
    this.size = CloudyButtonSize.md,
    this.icon,
    this.semanticLabel,
    this.loading = false,
    this.focusNode,
    this.autofocus = false,
  }) : assert(
         label != null || (icon != null && semanticLabel != null),
         'CloudyButton: an icon-only button needs both icon and semanticLabel',
       ),
       _wraps = false;

  @internal
  /// A button whose [label] wraps to the lines it needs, the button growing
  /// taller, as Apple's alert wraps a long action title; every other button
  /// keeps one line. Internal: the drawn alert builds it.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyButton.wrapping({
    required String this.label,
    required this.onPressed,
    super.key,
    this.variant = CloudyButtonVariant.primary,
  }) : size = CloudyButtonSize.md,
       icon = null,
       semanticLabel = null,
       loading = false,
       focusNode = null,
       autofocus = false,
       _wraps = true;

  final bool _wraps;

  /// The visible label, sentence case. Null selects the icon-only form. The
  /// public constructor keeps it on one line: wider than the room the button
  /// is given (a `Flexible` slot in a row, a column's width), it ends in `…`
  /// and the button keeps its height, while a screen reader hears the whole
  /// label. A box too tight for that one ellipsized line shows no text.
  final String? label;

  /// Invoked on a tap release, Enter, or Space. Null means disabled: no
  /// transform, no callback.
  final VoidCallback? onPressed;

  /// Which web button this is.
  final CloudyButtonVariant variant;

  /// The control-ladder height. The icon-only form keeps the web's
  /// `.btn-icon` width (36) and takes this height.
  final CloudyButtonSize size;

  /// An optional leading glyph (14px, inherits the label colour). The only
  /// content of the icon-only form (15px). On iOS 26+ Apple's button draws
  /// it as the native bars do.
  final CloudyIcons? icon;

  /// The semantics label. Defaults to [label]; required for the icon-only form.
  final String? semanticLabel;

  /// Whether the busy cue replaces the label. Keeps the button's width and its
  /// enabled look. A busy drawn button keeps keyboard focus and its focus
  /// ring and runs nothing on a tap, a click, Enter, Space or a screen
  /// reader's tap, so a button the app turns busy from its own [onPressed]
  /// holds the user's place and Tab goes on to the control after it; it
  /// reads to a screen reader as an enabled button with no tap action. Under
  /// a mouse it keeps the click cursor and its hover grow and tint follow
  /// the pointer. A press already held when it turns busy keeps its squash
  /// until release, which runs nothing; a new press never squashes. The
  /// web's `.btn-loading` still matches `.btn:not(:disabled):hover` and
  /// `:active`. On iOS 26+ Apple's button reads not enabled and gives up
  /// focus while loading.
  final bool loading;

  /// The focus node the button wires keyboard activation onto. One is created
  /// and disposed when null.
  final FocusNode? focusNode;

  /// Whether the button requests focus on mount.
  final bool autofocus;

  @override
  State<CloudyButton> createState() => _CloudyButtonState();
}

/// A [CloudyButton] that is one of a group, which knows whether it is the
/// group's selected one (a pager's current page): on iOS 26+ Apple's
/// button's node reads selected. Internal: a family builds it, so an app's
/// own button never reads as selected.
class CloudySelectableButton extends CloudyButton {
  /// Constructs a selectable button.
  // ignore: unnecessary_type_name_in_constructor
  const CloudySelectableButton({
    required this.selected,
    required super.onPressed,
    super.key,
    super.label,
    super.variant,
    super.semanticLabel,
  });

  /// Whether this button is its group's selected one.
  final bool selected;
}

class _CloudyButtonState extends State<CloudyButton> {
  late FocusNode _focusNode;

  bool get _isIconOnly => widget.label == null;

  // The alert's own `.wrapping` form, and a settings row's control slot on
  // a phone, where the web's coarse `.setting-control .btn` wraps its label
  // and grows the button; a desktop row keeps the one ellipsized line.
  bool _wraps(BuildContext context) =>
      widget._wraps ||
      (!_isIconOnly &&
          _coarsePointer(context) &&
          CloudySettingControlScope.inSlot(context));

  // The web's coarse-pointer block: on iOS and Android every size draws at
  // --ctl. Reads the theme's platform (not the ambient default), so a golden
  // or a test can pin a fine platform while the box reports coarse.
  bool _coarsePointer(BuildContext context) {
    final platform = Theme.of(context).platform;
    return platform == TargetPlatform.iOS || platform == TargetPlatform.android;
  }

  double get _baseHeight {
    return switch (widget.size) {
      CloudyButtonSize.sm => CloudyControls.sm,
      CloudyButtonSize.md => CloudyControls.md,
      CloudyButtonSize.lg => CloudyControls.lg,
    };
  }

  // A strip's action ([CloudyStripActions]): the ghost small button, drawn
  // under the touch floor with the small controls' ring.
  bool _ghost = false;

  CloudyButtonSize get _size => _ghost ? CloudyButtonSize.sm : widget.size;

  double _height(BuildContext context) => _ghost
      ? CloudyControls.sm
      : _coarsePointer(context)
      ? CloudyControls.md
      : _baseHeight;

  // A labelled button on a phone grows past --ctl for a text scale that
  // needs it; a desktop box keeps the ladder's exact height.
  bool _grows(BuildContext context) =>
      _wraps(context) || (_coarsePointer(context) && !_ghost && !_isIconOnly);

  double get _horizontalPadding => switch (_size) {
    CloudyButtonSize.sm => 12,
    CloudyButtonSize.md => 16,
    CloudyButtonSize.lg => 20,
  };

  /// The web label is `500 var(--t-N)/1.2 var(--font-sans)`.
  TextStyle get _labelStyle => switch (_size) {
    CloudyButtonSize.sm => CloudyType.sm.copyWith(
      fontWeight: CloudyType.w500,
      height: 1.2,
    ),
    CloudyButtonSize.md => CloudyType.base.copyWith(
      fontWeight: CloudyType.w500,
      height: 1.2,
    ),
    CloudyButtonSize.lg => CloudyType.md.copyWith(
      fontWeight: CloudyType.w500,
      height: 1.2,
    ),
  };

  CloudyButtonAppearance get _appearance => _isIconOnly
      ? CloudyButtonAppearance.icon
      : switch (widget.variant) {
          CloudyButtonVariant.primary => CloudyButtonAppearance.primary,
          CloudyButtonVariant.fill => CloudyButtonAppearance.fill,
          CloudyButtonVariant.secondary => CloudyButtonAppearance.secondary,
          CloudyButtonVariant.danger => CloudyButtonAppearance.danger,
        };

  /// The spinner ring: accentText on every variant but fill, where the fill's
  /// own on-colour keeps it visible (the web's `.btn-fill.btn-loading::after`).
  Color _spinnerColor(CloudyPalette p) =>
      widget.variant == CloudyButtonVariant.fill ? p.onAccent : p.accentText;

  @override
  void initState() {
    super.initState();
    _focusNode = widget.focusNode ?? FocusNode();
  }

  @override
  void didUpdateWidget(covariant CloudyButton oldWidget) {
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

  @override
  Widget build(BuildContext context) {
    _ghost = CloudyStripActions.holds(context);
    return CloudyNativeSwitchover(
      builder: (context, {required native}) => native
          ? _AppleButton(button: widget, focusNode: _focusNode, plain: _ghost)
          : _drawn(context),
    );
  }

  Widget _drawn(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final brightness = Theme.of(context).brightness;
    final height = _height(context);
    final isDisabled = widget.onPressed == null && !widget.loading;
    final grows = _grows(context);
    // Drawn under the 44 floor on a phone: the iOS ring keeps its tap area.
    return CloudySmallTargets(
      child: CloudyPress(
        onPressed: widget.onPressed,
        focusNode: _focusNode,
        autofocus: widget.autofocus,
        busy: widget.loading,
        semanticLabel: widget.semanticLabel ?? widget.label ?? '',
        builder:
            (context, {required hovered, required pressed, required focused}) {
              final colors = _ghost
                  ? _ghostColors(p, brightness, disabled: isDisabled)
                  : cloudyButtonColors(
                      p,
                      _appearance,
                      brightness: brightness,
                      hovered: hovered,
                      pressed: pressed,
                      disabled: isDisabled,
                    );
              return cloudyButtonFrame(
                p: p,
                colors: colors,
                focused: focused,
                height: height,
                // `.btn-icon { width: var(--ctl) }`, on every platform.
                width: _isIconOnly ? CloudyControls.md : null,
                padding: _isIconOnly
                    ? null
                    : EdgeInsets.symmetric(horizontal: _horizontalPadding),
                grows: grows,
                // `.btn`'s `color` transition, the glyph's `currentColor`
                // included.
                child: TweenAnimationBuilderPreserved<Color?>(
                  tween: ColorTween(end: colors.label),
                  duration: CloudyMotion.tint,
                  curve: CloudyMotion.standard,
                  builder: (context, label, _) => _isIconOnly
                      ? Center(
                          child: _iconOnlyContent(
                            p,
                            label ?? colors.label,
                            widget.loading,
                          ),
                        )
                      : _labeledContent(
                          p,
                          label ?? colors.label,
                          widget.loading,
                        ),
                ),
              );
            },
      ),
    );
  }

  // The content and its busy ring share one clock: `.btn-loading` fades the
  // label's colour out over `--dur-tint`, and the port fades the whole label
  // while bringing the ring up on the same frames, so neither swaps in one
  // frame. The ring stays mounted while its fade runs (`busy > 0`), so the
  // reverse fades it out instead of cutting it.
  Widget _busyContent(Widget content, CloudyPalette p, bool loading) {
    return TweenAnimationBuilderPreserved<double>(
      tween: Tween<double>(end: loading ? 1 : 0),
      duration: CloudyMotion.tint,
      curve: CloudyMotion.standard,
      builder: (context, busy, _) => Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Opacity(opacity: 1 - busy, child: content),
          // Out of the layout, as the web's absolute `.btn-loading::after` is:
          // a label narrower than the ring's 12px keeps its box.
          if (busy > 0)
            Positioned.fill(
              child: OverflowBox(
                minWidth: 0,
                minHeight: 0,
                maxWidth: double.infinity,
                maxHeight: double.infinity,
                child: Opacity(
                  opacity: busy,
                  child: CloudySpinner(
                    variant: CloudySpinnerVariant.button,
                    color: _spinnerColor(p),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _labeledContent(CloudyPalette p, Color label, bool loading) {
    return _busyContent(
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.icon != null) ...[
            _icon(label, 14),
            const SizedBox(width: CloudySpace.s2),
          ],
          if (_wraps(context))
            Flexible(
              child: _WrapLabel(
                line: MediaQuery.textScalerOf(context)
                    .scale(_labelStyle.fontSize! * _labelStyle.height!),
                // The web's coarse `.setting-control .btn:not(.btn-icon)`
                // pads its wrapped label 6px; the alert's own form keeps its
                // 8.
                pad: widget._wraps ? _WrapLabel.alertPad : _WrapLabel.rowPad,
                child: Text(
                  widget.label!,
                  textAlign: TextAlign.center,
                  style: _labelStyle.copyWith(color: label),
                ),
              ),
            )
          else
            Flexible(
              child: Text(
                widget.label!,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: _labelStyle.copyWith(color: label),
              ),
            ),
        ],
      ),
      p,
      loading,
    );
  }

  Widget _iconOnlyContent(CloudyPalette p, Color label, bool loading) {
    return _busyContent(_icon(label, 15), p, loading);
  }

  /// The glyph inherits the button's text colour and is sized to the web's
  /// contract (14 leading, 15 icon-only).
  Widget _icon(Color color, double size) {
    return IconTheme(
      data: IconThemeData(color: color, size: size),
      child: SizedBox(
        width: size,
        height: size,
        child: CloudyIcon(widget.icon!),
      ),
    );
  }
}

/// A wrapping label: one line sits as the single-line label does; past one
/// line it keeps its [pad] off the box's top and bottom edges.
class _WrapLabel extends SingleChildRenderObjectWidget {
  /// Constructs the label.
  // ignore: unnecessary_type_name_in_constructor
  const _WrapLabel({
    required this.line,
    required this.pad,
    required super.child,
  });

  /// The alert's block padding past one line.
  static const double alertPad = CloudySpace.s2;

  /// A settings row's block padding past one line, the web's
  /// `.setting-control .btn:not(.btn-icon)` coarse `padding-block: 6px`.
  static const double rowPad = 6;

  /// One line's height, scaled.
  final double line;

  /// The block padding past one line.
  final double pad;

  @override
  _RenderWrapLabel createRenderObject(BuildContext context) =>
      _RenderWrapLabel(line, pad);

  @override
  void updateRenderObject(BuildContext context, _RenderWrapLabel renderObject) {
    renderObject
      ..line = line
      ..pad = pad;
  }
}

class _RenderWrapLabel extends RenderShiftedBox {
  /// Constructs the render box.
  // ignore: unnecessary_type_name_in_constructor
  _RenderWrapLabel(this._line, this._pad) : super(null);

  double _line;
  double get line => _line;
  set line(double value) {
    if (value == _line) return;
    _line = value;
    markNeedsLayout();
  }

  double _pad;
  double get pad => _pad;
  set pad(double value) {
    if (value == _pad) return;
    _pad = value;
    markNeedsLayout();
  }

  // Half a line over one is a second line, whatever the rounding.
  double _padFor(double height) => height > _line * 1.5 ? _pad : 0;

  @override
  double computeMinIntrinsicWidth(double height) =>
      child?.getMinIntrinsicWidth(height) ?? 0;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      child?.getMaxIntrinsicWidth(height) ?? 0;

  double _height(double inner) => inner + 2 * _padFor(inner);

  @override
  double computeMinIntrinsicHeight(double width) =>
      _height(child?.getMinIntrinsicHeight(width) ?? 0);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _height(child?.getMaxIntrinsicHeight(width) ?? 0);

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final inner = child?.getDryLayout(constraints.loosen()) ?? Size.zero;
    return constraints.constrain(Size(inner.width, _height(inner.height)));
  }

  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) {
    final child = this.child;
    if (child == null) return null;
    final inner = constraints.loosen();
    final base = child.getDryBaseline(inner, baseline);
    return base == null
        ? null
        : base + _padFor(child.getDryLayout(inner).height);
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    child.layout(constraints.loosen(), parentUsesSize: true);
    final pad = _padFor(child.size.height);
    (child.parentData! as BoxParentData).offset = Offset(0, pad);
    size = constraints.constrain(
      Size(child.size.width, child.size.height + 2 * pad),
    );
  }
}

/// The button on iOS 26+: Apple's UIButton takes its own touches, and its own
/// Flutter node reads and presses it; the button keeps its place in the focus
/// order and the keys the drawn one answers, the ring drawn around what UIKit
/// draws.
class _AppleButton extends StatefulWidget {
  /// Constructs the native button.
  // ignore: unnecessary_type_name_in_constructor
  const _AppleButton({
    required this.button,
    required this.focusNode,
    required this.plain,
  });

  final CloudyButton button;
  final FocusNode focusNode;

  /// A strip's action: Apple's plain button at the small size, tinted the
  /// drawn ghost's label, with the small controls' ring around it.
  final bool plain;

  @override
  State<_AppleButton> createState() => _AppleButtonState();
}

class _AppleButtonState extends State<_AppleButton> {
  // Holds the app's first frame while the glyph renders, so the first frame
  // never shows the button without it.
  CloudyFirstFrameHold? _hold;
  // What native shows: the newest glyph rendered, or none. Once the view is
  // live ([_live]) a new icon still rendering keeps what it shows, so the
  // view stays; before it, [_icon] alone holds the shape while the first
  // glyph renders. [_failed]: the icon's glyph failed, so the button shows
  // no glyph and an icon-only one its name as the title.
  CloudyIcons? _icon;
  Uint8List? _glyph;
  bool _failed = false;
  bool _live = false;

  bool get _enabled =>
      widget.button.onPressed != null && !widget.button.loading;

  // The press container tracks its own ring on the drawn path.
  bool get _focused =>
      widget.focusNode.hasFocus &&
      FocusManager.instance.highlightMode == FocusHighlightMode.traditional;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addHighlightModeListener(_handleHighlightMode);
    _syncGlyph();
    _loadGlyph();
  }

  @override
  void didUpdateWidget(_AppleButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.button.icon == oldWidget.button.icon) return;
    _syncGlyph();
    _loadGlyph();
  }

  @override
  void dispose() {
    _hold?.release();
    FocusManager.instance.removeHighlightModeListener(_handleHighlightMode);
    super.dispose();
  }

  void _handleHighlightMode(FocusHighlightMode mode) {
    if (mounted) setState(() {});
  }

  void _loadGlyph() {
    final icon = widget.button.icon;
    if (icon == null || cloudyBarGlyphSettled(icon)) return;
    if (!WidgetsBinding.instance.firstFrameRasterized) {
      _hold ??= CloudyFirstFrameHold();
    }
    // A glyph that fails to render is reported there; the button then
    // shows its name instead.
    unawaited(
      cloudyBarGlyphs([icon]).then((_) {
        _hold?.release();
        _hold = null;
        if (mounted) setState(_syncGlyph);
      }),
    );
  }

  void _syncGlyph() {
    final icon = widget.button.icon;
    final glyph = icon == null ? null : cloudyBarGlyph(icon);
    if (icon == null || glyph != null || cloudyBarGlyphSettled(icon)) {
      _failed = icon != null && glyph == null;
      _icon = _failed ? null : icon;
      _glyph = glyph;
    } else if (!_live) {
      _icon = icon;
    }
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) =>
      cloudyActivationKey(
        event,
        takes: _enabled,
      ).apply(event, widget.button.onPressed);

  CloudyNativeButton _kind(BuildContext context) {
    final button = widget.button;
    final plain = widget.plain;
    return CloudyNativeButton(
      style: plain ? CloudyNativeButton.plain : button.variant.name,
      size: switch (plain ? CloudyButtonSize.sm : button.size) {
        CloudyButtonSize.sm => 'small',
        CloudyButtonSize.md => 'medium',
        CloudyButtonSize.lg => 'large',
      },
      title: button.label ?? (_failed ? button.semanticLabel : null),
      label: button.semanticLabel ?? button.label ?? '',
      icon: _icon,
      glyph: _glyph,
      enabled: button.onPressed != null,
      loading: button.loading,
      selected: button is CloudySelectableButton && button.selected,
      // A strip's action wears the drawn ghost's label: the light theme's
      // accent reads under 4.5:1 on the light strip tints (4.19 on danger,
      // measured 2026-11-22). The fill takes the light theme's deeper
      // sapphire in both themes: Apple's white title on the dark theme's accent
      // measured 2.06:1 on the iOS 27.0 simulator.
      tint: plain
          ? _ghostColors(
              CloudyTokens.of(context).palette,
              Theme.of(context).brightness,
              disabled: false,
            ).label
          : button.variant == CloudyButtonVariant.fill
          ? cloudyLatte.accentHover
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final button = widget.button;
    final kind = _kind(context);
    final Widget child;
    if (kind.icon != null && kind.glyph == null) {
      // The glyph renders first; the box already holds the button's size.
      final size = kind.measuredSize(MediaQuery.devicePixelRatioOf(context));
      child = SizedBox(width: size?.width ?? 0, height: size?.height ?? 0);
    } else {
      _live = true;
      child = CloudyNativeControl<Never>(
        kind: kind,
        onChanged: null,
        onPressed: _enabled ? button.onPressed : null,
        focused: _focused,
      );
    }
    return Focus(
      focusNode: widget.focusNode,
      autofocus: button.autofocus,
      canRequestFocus: _enabled,
      includeSemantics: false,
      onFocusChange: (_) => setState(() {}),
      onKeyEvent: _onKeyEvent,
      child: widget.plain ? _ring(child) : child,
    );
  }

  // A strip action's ring is Flutter's: a routed ring tap lands half a pixel
  // inside the area's box (hit_area.dart), so the 1px margin around the view
  // takes it here, while a touch on the view itself stays native's.
  Widget _ring(Widget view) => CloudyHitArea(
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: _enabled ? widget.button.onPressed : null,
      child: Padding(padding: const EdgeInsets.all(1), child: view),
    ),
  );
}
