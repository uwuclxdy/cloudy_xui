// CloudyField: the field family (components.css "---- Inputs ----" `.field`,
// `.field-label`, `.field-hint`, `.field-error`). One widget that stacks a
// sentence-case label over a control, then a hint or an error, on the web's
// 8px gap. The control owns its own semantics; this is the visual scaffold.
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// One widget for the field family: label, control, then hint or error.
class CloudyField extends StatelessWidget {
  /// Constructs a [CloudyField].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyField({
    required this.child,
    super.key,
    this.label,
    this.hint,
    this.error,
    this.errorIcon,
  });

  /// The control the field labels (an input, a select trigger, any widget).
  final Widget child;

  /// The sentence-case label, 12px 500 text3.
  final String? label;

  /// The supporting hint under the control, 12px text4. Hidden when [error] is
  /// set (the web shows one line, and an error outranks a hint).
  final String? hint;

  /// The validation error, 12px danger, with [errorIcon] leading when set.
  final String? error;

  /// The 14px danger glyph before [error] (the web's `.field-error` icon slot).
  final Widget? errorIcon;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final label = this.label;
    final hint = this.hint;
    final error = this.error;
    // Merge so the label names the control and the hint/error describe it, as
    // the web's `<label for>` / `aria-describedby` pair does.
    return MergeSemantics(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (label != null) ...[
            Text(label, style: CloudyType.fieldLabel.copyWith(color: p.text3)),
            const SizedBox(height: CloudySpace.s2),
          ],
          child,
          if (error != null) ...[
            const SizedBox(height: CloudySpace.s2),
            _errorLine(p, error),
          ] else if (hint != null) ...[
            const SizedBox(height: CloudySpace.s2),
            Text(
              hint,
              style: CloudyType.sm.copyWith(color: p.text4, height: 1.55),
            ),
          ],
        ],
      ),
    );
  }

  Widget _errorLine(CloudyPalette p, String error) {
    final icon = errorIcon;
    return Row(
      children: [
        if (icon != null) ...[
          IconTheme(
            data: IconThemeData(color: p.danger, size: 14),
            child: SizedBox(width: 14, height: 14, child: icon),
          ),
          const SizedBox(width: CloudySpace.s1),
        ],
        Expanded(
          child: Text(
            error,
            style: CloudyType.sm.copyWith(color: p.danger, height: 1.55),
          ),
        ),
      ],
    );
  }
}
