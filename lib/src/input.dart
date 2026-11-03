// CloudyInput: the input family (components.css "---- Inputs ----" `.input`,
// `textarea.input`, `.input[type="number"]`, `.input-wrap.has-icon` +
// `.input-icon`). One widget for the single-line, multiline and number forms
// plus a leading icon, on the web's well fill, 1px line border, r1 corners and
// the 3px accent halo on focus. Every colour, height and radius comes from the
// token table; the invalid halo is the web's `color-mix(in srgb, danger 30%,
// transparent)` read as `danger` at 30 percent.
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/setting_row.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The web input forms. `.input` and `textarea.input` differ by the multiline
/// costume; `.input[type="number"]` adds the mono tabular digits.
enum CloudyInputVariant {
  /// `.input`: single line.
  text,

  /// `textarea.input`: 80px minimum, grows, 1.55 line height.
  multiline,

  /// `.input[type="number"]`: mono, tabular figures.
  number,
}

/// The resolved input costume for one state. `border` and `value` are opaque;
/// `halo` is the focus ring (null at rest, hover, invalid and disabled).
typedef CloudyInputColors = ({
  Color border,
  Color? halo,
  Color value,
  Color hint,
});

/// Resolves an input's (border, halo, value, hint) for a state, with the CSS
/// cascade precedence: disabled outranks everything, focus turns the border
/// accent and lifts the 3px halo, invalid turns both danger (the halo
/// `danger` at 30 percent), hover steps the border to surface3 only when
/// neither focused nor invalid.
CloudyInputColors cloudyInputColors(
  CloudyPalette p, {
  required bool focused,
  required bool hovered,
  required bool invalid,
  required bool disabled,
}) {
  if (disabled) {
    return (
      border: p.line,
      halo: null,
      value: p.textDisabled,
      hint: p.textDisabled,
    );
  }
  final halo = focused
      ? (invalid
            ? CloudyMix.tint(p.danger, 0.30, p.glassGround, p)
            : p.accentLine)
      : null;
  final Color border;
  if (focused) {
    border = invalid ? p.danger : p.accent;
  } else if (invalid) {
    border = p.danger;
  } else if (hovered) {
    border = p.surface3;
  } else {
    border = p.line;
  }
  return (border: border, halo: halo, value: p.text, hint: p.textPlaceholder);
}

/// One widget for the input family.
class CloudyInput extends StatefulWidget {
  /// Constructs a [CloudyInput].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyInput({
    super.key,
    this.controller,
    this.onChanged,
    this.placeholder,
    this.variant = CloudyInputVariant.text,
    this.leading,
    this.invalid = false,
    this.enabled = true,
    this.focusNode,
    this.autofocus = false,
    this.semanticLabel,
  });

  /// The text controller. One is created and disposed when null.
  final TextEditingController? controller;

  /// Invoked on every edit.
  final ValueChanged<String>? onChanged;

  /// The hint text inside the control, `textPlaceholder` (or `textDisabled`
  /// when disabled).
  final String? placeholder;

  /// Which web input this is.
  final CloudyInputVariant variant;

  /// A leading glyph (14px, `text4`), the web's `.input-icon`.
  final Widget? leading;

  /// Whether the field is invalid (`aria-invalid`): a danger border, and the
  /// danger halo on focus.
  final bool invalid;

  /// Whether the field is editable. Off dims the value and placeholder only.
  final bool enabled;

  /// The focus node. One is created and disposed when null.
  final FocusNode? focusNode;

  /// Whether the input requests focus on mount.
  final bool autofocus;

  /// The accessible name announced for the field.
  final String? semanticLabel;

  @override
  State<CloudyInput> createState() => _CloudyInputState();
}

class _CloudyInputState extends State<CloudyInput> {
  late TextEditingController _controller;
  late FocusNode _focusNode;
  bool _hovered = false;

  bool get _multiline => widget.variant == CloudyInputVariant.multiline;
  bool get _number => widget.variant == CloudyInputVariant.number;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? TextEditingController();
    _focusNode = widget.focusNode ?? FocusNode();
    _focusNode.addListener(_handleFocusChange);
  }

  @override
  void didUpdateWidget(covariant CloudyInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      _focusNode.removeListener(_handleFocusChange);
      if (oldWidget.focusNode == null) _focusNode.dispose();
      _focusNode = widget.focusNode ?? FocusNode();
      _focusNode.addListener(_handleFocusChange);
    }
    if (oldWidget.controller != widget.controller) {
      if (oldWidget.controller == null) _controller.dispose();
      _controller = widget.controller ?? TextEditingController();
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_handleFocusChange);
    if (widget.focusNode == null) _focusNode.dispose();
    if (widget.controller == null) _controller.dispose();
    super.dispose();
  }

  void _handleFocusChange() {
    if (mounted) setState(() {});
  }

  void _setHovered(bool value) {
    if (_hovered != value) setState(() => _hovered = value);
  }

  bool _coarsePointer(BuildContext context) {
    final platform = Theme.of(context).platform;
    return platform == TargetPlatform.iOS || platform == TargetPlatform.android;
  }

  TextStyle _valueStyle(CloudyPalette p) {
    final color = widget.enabled ? p.text : p.textDisabled;
    final base = _multiline
        ? CloudyType.base
        : CloudyType.base.copyWith(height: 1.4);
    final resolved = base.copyWith(color: color);
    if (_number) {
      return resolved.copyWith(
        fontFamily: CloudyType.monoFamily,
        fontFeatures: CloudyType.tnum,
      );
    }
    return resolved;
  }

  TextStyle _hintStyle(CloudyPalette p) {
    final color = widget.enabled ? p.textPlaceholder : p.textDisabled;
    final base = _multiline
        ? CloudyType.base
        : CloudyType.base.copyWith(height: 1.4);
    final resolved = base.copyWith(color: color);
    if (_number) {
      return resolved.copyWith(
        fontFamily: CloudyType.monoFamily,
        fontFeatures: CloudyType.tnum,
      );
    }
    return resolved;
  }

  @override
  Widget build(BuildContext context) =>
      CloudyOpaqueGround(child: Builder(builder: _buildOnGround));

  // Everything the opaque ground holds mixes its tints onto that ground.
  Widget _buildOnGround(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final coarse = _coarsePointer(context);
    final height = _multiline
        ? 80.0
        : (coarse ? CloudyControls.minTarget : CloudyControls.md);
    final colors = cloudyInputColors(
      p,
      focused: _focusNode.hasFocus,
      hovered: _hovered,
      invalid: widget.invalid,
      disabled: !widget.enabled,
    );

    // The leading icon shifts the text 32px: the web's `.input-icon` at 10px
    // plus its 14px glyph plus the 8px gap.
    final textInset = widget.leading == null ? CloudySpace.s3 : CloudySpace.s8;
    final EdgeInsets contentPadding;
    if (_multiline) {
      contentPadding = EdgeInsets.symmetric(
        horizontal: textInset,
        vertical: 10,
      );
    } else {
      // Centre the single line with padding: the InputDecorator's own centring
      // targets Material's 48px, wider than the 44px floor. 1.4 is the web's
      // `/1.4` line height; the scaler keeps the line centred at 1.3x too.
      final scaled = MediaQuery.textScalerOf(context)
          .scale(CloudyType.base.fontSize!);
      final vertical = ((height - scaled * 1.4) / 2).clamp(
        0.0,
        double.infinity,
      );
      contentPadding = EdgeInsets.symmetric(
        horizontal: textInset,
        vertical: vertical,
      );
    }

    final field = TextField(
      controller: _controller,
      focusNode: _focusNode,
      enabled: widget.enabled,
      // The field's own text cursor; disabled, `.input:disabled` takes
      // `pointer-events: none`, so the cursor is whatever sits beneath.
      mouseCursor: widget.enabled ? SystemMouseCursors.text : MouseCursor.defer,
      onChanged: widget.onChanged,
      autofocus: widget.autofocus,
      minLines: _multiline ? null : 1,
      maxLines: _multiline ? null : 1,
      keyboardType: _number
          ? TextInputType.number
          : (_multiline ? TextInputType.multiline : TextInputType.text),
      style: _valueStyle(p),
      decoration: InputDecoration(
        // The box paints the well, border, radius and halo; the inner field
        // contributes the text editing only. Every border slot is none and the
        // fill is off, so the theme's filled outline never paints a second box.
        filled: false,
        isDense: true,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        disabledBorder: InputBorder.none,
        errorBorder: InputBorder.none,
        focusedErrorBorder: InputBorder.none,
        contentPadding: contentPadding,
        hintText: widget.placeholder,
        hintStyle: _hintStyle(p),
      ),
    );

    // A single line is the exact ladder height; a textarea starts at 80px and
    // grows.
    final boxConstraints = _multiline
        ? BoxConstraints(minHeight: height)
        : BoxConstraints.tightFor(height: height);

    Widget box = AnimatedContainerPreserved(
      key: const ValueKey('cloudyInputBox'),
      duration: CloudyMotion.tint,
      curve: CloudyMotion.standard,
      constraints: boxConstraints,
      // The well, radius and halo live here; the child is clipped to the
      // radius, and the border is a foreground so it does not inset the field
      // (the field must fill the 44px tap target, not 42 inside a 1px border).
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: p.well,
        borderRadius: CloudyRadii.all,
        boxShadow: colors.halo == null
            ? null
            : [BoxShadow(color: colors.halo!, spreadRadius: 3)],
      ),
      child: AnimatedContainerPreserved(
        key: const ValueKey('cloudyInputBorder'),
        duration: CloudyMotion.tint,
        curve: CloudyMotion.standard,
        foregroundDecoration: BoxDecoration(
          border: Border.all(color: colors.border),
          borderRadius: CloudyRadii.all,
        ),
        child: field,
      ),
    );

    final leading = widget.leading;
    if (leading != null) {
      box = Stack(
        children: [
          box,
          Positioned(
            left: 10,
            top: 0,
            bottom: 0,
            child: Center(
              child: IconTheme(
                data: IconThemeData(color: p.text4, size: 14),
                child: SizedBox(width: 14, height: 14, child: leading),
              ),
            ),
          ),
        ],
      );
    }

    final label = widget.semanticLabel;
    // The TextField is a Material widget; a transparent sheet gives it the
    // ancestor it requires without painting over the well the box draws.
    final input = Material(
      type: MaterialType.transparency,
      child: MouseRegion(
        onEnter: widget.enabled ? (_) => _setHovered(true) : null,
        onExit: widget.enabled ? (_) => _setHovered(false) : null,
        child: label == null ? box : Semantics(label: label, child: box),
      ),
    );
    // In a setting row the input takes the web's 160px floor beside the text.
    final slot = CloudySettingControlScope.widthOf(context, 160);
    return CloudyHitArea(
      child: slot == null ? input : SizedBox(width: slot, child: input),
    );
  }
}
