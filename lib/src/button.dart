// CloudyButton: the button family, one widget plus a variant enum (cloudy's
// ruling, docs/decisions.md 2026-10-07). Ports the web .btn family
// (components.css, "---- Buttons ----"): primary is outlined, fill is the one
// filled CTA, secondary and danger are outlined, and a label-less form is the
// .btn-icon square. Every colour, radius, height and duration comes from the
// token table; a color-mix the web writes is computed with the same
// alphaBlend / withValues route CloudyMix uses, never a raw hex.
import 'dart:math' as math;

import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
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

/// The control ladder. On iOS and Android every size collapses to the 44px
/// tap floor (the web's coarse-pointer block); padding and type size still
/// separate them.
enum CloudyButtonSize {
  /// `.btn-sm`: 30px.
  sm,

  /// `.btn`: 36px, the default.
  md,

  /// `.btn-lg`: 44px, the tap floor.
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
      : Color.alphaBlend(p.accent.withValues(alpha: 0.5), p.text);
  if (pressed) {
    return (
      fill: p.accent.withValues(alpha: 0.32),
      label: label,
      border: p.accent.withValues(alpha: 0.60),
    );
  }
  if (hovered) {
    return (
      fill: p.accent.withValues(alpha: 0.24),
      label: label,
      border: p.accent.withValues(alpha: 0.60),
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
      ? p.danger.withValues(alpha: 0.60)
      : p.danger.withValues(alpha: 0.40);
  if (pressed) {
    return (
      fill: p.danger.withValues(alpha: 0.24),
      label: p.danger,
      border: border,
    );
  }
  if (hovered) {
    return (
      fill: p.danger.withValues(alpha: 0.16),
      label: p.danger,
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
/// web's `.btn-icon` needs its `aria-label`): a square, icon-only control.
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
       );

  /// The visible label, sentence case. Null selects the icon-only form.
  final String? label;

  /// Invoked on a tap release, Enter, or Space. Null means disabled: no
  /// transform, no callback.
  final VoidCallback? onPressed;

  /// Which web button this is.
  final CloudyButtonVariant variant;

  /// The control-ladder height (ignored by the icon-only form, which is a
  /// fixed square like the web's `.btn-icon`).
  final CloudyButtonSize size;

  /// An optional leading icon (14px, inherits the label colour). The only
  /// content of the icon-only form (15px).
  final Widget? icon;

  /// The semantics label. Defaults to [label]; required for the icon-only form.
  final String? semanticLabel;

  /// Whether the busy cue replaces the label. Keeps the button's width and its
  /// enabled look; presses do nothing while loading.
  final bool loading;

  /// The focus node the button wires keyboard activation onto. One is created
  /// and disposed when null.
  final FocusNode? focusNode;

  /// Whether the button requests focus on mount.
  final bool autofocus;

  @override
  State<CloudyButton> createState() => _CloudyButtonState();
}

class _CloudyButtonState extends State<CloudyButton> {
  late FocusNode _focusNode;

  bool get _isIconOnly => widget.label == null;

  // The web's coarse-pointer block: on iOS and Android every size lands on the
  // 44px floor. Reads the theme's platform (not the ambient default), so a
  // golden or a test can pin a fine platform while the box reports coarse.
  bool _coarsePointer(BuildContext context) {
    final platform = Theme.of(context).platform;
    return platform == TargetPlatform.iOS || platform == TargetPlatform.android;
  }

  // The icon form ignores `size`: it is a fixed square like the web's
  // `.btn-icon` (`--ctl` on a fine pointer, the floor on a coarse one).
  double get _baseHeight {
    if (_isIconOnly) return CloudyControls.md;
    return switch (widget.size) {
      CloudyButtonSize.sm => CloudyControls.sm,
      CloudyButtonSize.md => CloudyControls.md,
      CloudyButtonSize.lg => CloudyControls.lg,
    };
  }

  double _height(BuildContext context) =>
      _coarsePointer(context) ? CloudyControls.minTarget : _baseHeight;

  double get _horizontalPadding => switch (widget.size) {
    CloudyButtonSize.sm => 12,
    CloudyButtonSize.md => 16,
    CloudyButtonSize.lg => 20,
  };

  /// The web label is `500 var(--t-N)/1.2 var(--font-sans)`.
  TextStyle get _labelStyle => switch (widget.size) {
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
    final p = CloudyTokens.of(context).palette;
    final brightness = Theme.of(context).brightness;
    final height = _height(context);
    final isDisabled = widget.onPressed == null && !widget.loading;
    final isEnabled = widget.onPressed != null && !widget.loading;
    return CloudyPress(
      onPressed: isEnabled ? widget.onPressed : null,
      focusNode: _focusNode,
      autofocus: widget.autofocus,
      semanticLabel: widget.semanticLabel ?? widget.label ?? '',
      builder:
          (context, {required hovered, required pressed, required focused}) {
            final colors = cloudyButtonColors(
              p,
              _appearance,
              brightness: brightness,
              hovered: hovered,
              pressed: pressed,
              disabled: isDisabled,
            );
            return _decorated(
              p,
              colors,
              focused: focused,
              loading: widget.loading,
              height: height,
            );
          },
    );
  }

  Widget _decorated(
    CloudyPalette p,
    CloudyButtonColors colors, {
    required bool focused,
    required bool loading,
    required double height,
  }) {
    final box = Container(
      key: const ValueKey('cloudyButtonBody'),
      height: height,
      width: _isIconOnly ? height : null,
      padding: _isIconOnly
          ? null
          : EdgeInsets.symmetric(horizontal: _horizontalPadding),
      decoration: BoxDecoration(
        color: colors.fill,
        border: Border.all(color: colors.border),
        borderRadius: CloudyRadii.all,
        // The focus keyline: the web's `box-shadow: 0 0 0 1px var(--bg)`,
        // which separates an accent ring from an accent fill.
        boxShadow: focused ? [BoxShadow(color: p.bg, spreadRadius: 1)] : null,
      ),
      child: _isIconOnly
          ? Center(child: _iconOnlyContent(p, colors.label, loading))
          : _labeledContent(p, colors.label, loading),
    );
    // The focus ring: 2px accent outline at 3px offset over the keyline (the
    // web's `:focus-visible`). The ring reserves its space so focus never
    // shifts the control's layout.
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        border: Border.all(
          color: focused ? p.accent : Colors.transparent,
          width: 2,
        ),
        borderRadius: BorderRadius.circular(CloudyRadii.r1 + 4),
      ),
      child: box,
    );
  }

  Widget _labeledContent(CloudyPalette p, Color label, bool loading) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Opacity(
          opacity: loading ? 0 : 1,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.icon != null) ...[
                _icon(label, 14),
                const SizedBox(width: CloudySpace.s2),
              ],
              Text(
                widget.label!,
                maxLines: 1,
                softWrap: false,
                style: _labelStyle.copyWith(color: label),
              ),
            ],
          ),
        ),
        if (loading) _CloudySpinner(_spinnerColor(p)),
      ],
    );
  }

  Widget _iconOnlyContent(CloudyPalette p, Color label, bool loading) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Opacity(opacity: loading ? 0 : 1, child: _icon(label, 15)),
        if (loading) _CloudySpinner(_spinnerColor(p)),
      ],
    );
  }

  /// The glyph inherits the button's text colour and is sized to the web's
  /// contract (14 leading, 15 icon-only).
  Widget _icon(Color color, double size) {
    return IconTheme(
      data: IconThemeData(color: color, size: size),
      child: SizedBox(width: size, height: size, child: widget.icon),
    );
  }
}

/// The `.btn-loading::after` ring: 12px, 2px stroke, top transparent, turning
/// a full 360° over the web's `spin 0.6s linear` keyframe. Under reduced
/// motion the ring rests (the web's `animation: none`) rather than dying with
/// the motion.
class _CloudySpinner extends StatefulWidget {
  /// Constructs the spinner with its ring [color].
  // ignore: unnecessary_type_name_in_constructor
  const _CloudySpinner(this.color);

  final Color color;

  @override
  State<_CloudySpinner> createState() => _CloudySpinnerState();
}

class _CloudySpinnerState extends State<_CloudySpinner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) => Transform.rotate(
        angle: _controller.value * 2 * math.pi,
        child: child,
      ),
      child: CustomPaint(
        size: const Size.square(12),
        painter: _RingPainter(widget.color),
      ),
    );
  }
}

/// The web's ring: a 2px circle with the top quarter transparent
/// (`border: 2px solid currentColor; border-top-color: transparent`).
class _RingPainter extends CustomPainter {
  /// Constructs the ring painter with its [color].
  // ignore: unnecessary_type_name_in_constructor
  const _RingPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = color;
    // The gap sits centred on the top (12 o'clock).
    final rect = (Offset.zero & size).deflate(1);
    canvas.drawArc(rect, -math.pi / 4, 3 * math.pi / 2, false, paint);
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) =>
      oldDelegate.color != color;
}
