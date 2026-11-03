// CloudySettingRow + CloudySettingsCard: the setting row family
// (components.css "---- Setting rows ----"). A row is a label over a
// description with a control beside them; a row whose control is a switch is
// one target and draws the switch itself (Apple's UISwitch on iOS 26+, which
// takes no touch of its own). The web's card drops its padding
// for the rows because CSS can see a card's children; a Flutter row cannot see
// its siblings, so the settings card owns the flush layout, the dividers and
// the edge rows' corners.
import 'package:cloudy_xui/src/card.dart';
import 'package:cloudy_xui/src/native_control.dart';
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/toggle.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/widgets.dart';

/// A card holding setting rows flush: no inline padding, a `lineSoft` divider
/// between rows, and the edge rows on the card's corners. A [header] or
/// [footer] keeps the card's 20px gutter, and with either present the card
/// keeps its 20px block padding:
///
/// ```dart
/// CloudySettingsCard(
///   header: const Text('Scaling'),
///   rows: [
///     CloudySettingRow(
///       label: 'Auto-scale instances',
///       description: 'Add workers when queue depth passes 100.',
///       value: autoscale,
///       onChanged: setAutoscale,
///     ),
///   ],
/// )
/// ```
class CloudySettingsCard extends StatelessWidget {
  /// Constructs a [CloudySettingsCard].
  // ignore: unnecessary_type_name_in_constructor
  const CloudySettingsCard({
    required this.rows,
    super.key,
    this.header,
    this.footer,
  });

  /// The rows, top to bottom.
  final List<CloudySettingRow> rows;

  /// Content above the rows (a title), on the card's gutter.
  final Widget? header;

  /// Content under the rows (a save row), on the card's gutter.
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final header = this.header;
    final footer = this.footer;
    const gutter = EdgeInsets.symmetric(horizontal: CloudySpace.s5);
    return CloudyCard(
      padding: header != null || footer != null
          ? const EdgeInsets.symmetric(vertical: CloudySpace.s5)
          : EdgeInsets.zero,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (header != null) Padding(padding: gutter, child: header),
          for (var i = 0; i < rows.length; i++)
            _CloudySettingSlot(
              // The card's list matches the app's row keys, so a keyed row
              // moving to a new place keeps its state.
              key: switch (rows[i].key) {
                final Key key => ValueKey<Key>(key),
                null => null,
              },
              top: header == null && i == 0,
              bottom: footer == null && i == rows.length - 1,
              divider: i > 0,
              child: rows[i],
            ),
          if (footer != null) Padding(padding: gutter, child: footer),
        ],
      ),
    );
  }
}

/// A setting row's control slot, the web's `.setting-control .input` and
/// `.setting-control .select`. The input and the select read it themselves, as
/// the css descendant selectors do, so a wrapper around either keeps the rule;
/// stacked, the column hands the control the full row instead. Internal: the
/// package exports the families, never this scope.
class CloudySettingControlScope extends InheritedWidget {
  /// Constructs a [CloudySettingControlScope].
  // ignore: unnecessary_type_name_in_constructor
  const CloudySettingControlScope({
    required this.beside,
    required super.child,
    super.key,
  });

  /// Whether the control sits beside the text (over 768px).
  final bool beside;

  /// [width] in a row's control slot beside the text, null anywhere else.
  static double? widthOf(BuildContext context, double width) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<CloudySettingControlScope>();
    return scope != null && scope.beside ? width : null;
  }

  @override
  bool updateShouldNotify(CloudySettingControlScope oldWidget) =>
      beside != oldWidget.beside;
}

/// Where a row sits in its card: which card corners it takes and whether a
/// divider parts it from the row above (the web's `:first-child`,
/// `:last-child` and `.setting-row + .setting-row`).
class _CloudySettingSlot extends InheritedWidget {
  /// Constructs the slot a settings card hands one row.
  // ignore: unnecessary_type_name_in_constructor
  const _CloudySettingSlot({
    required this.top,
    required this.bottom,
    required this.divider,
    required super.child,
    super.key,
  });

  final bool top;
  final bool bottom;
  final bool divider;

  static _CloudySettingSlot? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_CloudySettingSlot>();

  @override
  bool updateShouldNotify(_CloudySettingSlot oldWidget) =>
      top != oldWidget.top ||
      bottom != oldWidget.bottom ||
      divider != oldWidget.divider;
}

/// One setting: a [label] over an optional [description], and beside them
/// either the row's own switch ([value] + [onChanged]) or a [control].
///
/// A switch row is one target: a tap anywhere on it, Enter or Space flips the
/// switch, and it announces one switch node naming both lines; `onChanged:
/// null` disables it. A [control] row hands taps to its control and reads
/// [enabled] for its text, since the row cannot see a passed widget's state.
class CloudySettingRow extends StatefulWidget {
  /// Constructs a [CloudySettingRow].
  // ignore: unnecessary_type_name_in_constructor
  const CloudySettingRow({
    required this.label,
    super.key,
    this.description,
    this.value,
    this.onChanged,
    this.control,
    this.enabled = true,
    this.focusNode,
    this.autofocus = false,
  }) : assert(
         (value == null) != (control == null),
         'CloudySettingRow: a row takes a switch value or a control, '
         'never both or neither',
       ),
       assert(
         value == null || enabled,
         'CloudySettingRow: a switch row disables through onChanged: null',
       );

  /// The setting's name, sentence case.
  final String label;

  /// One line on what the setting does.
  final String? description;

  /// The switch state of a switch row. Null selects a [control] row.
  final bool? value;

  /// Invoked with the flipped value on a switch row. Null disables the row.
  final ValueChanged<bool>? onChanged;

  /// The control of a non-switch row: a `CloudyInput` takes the web's 160px
  /// floor, a `CloudySelect` 200px (more for a longer option), wrapped or
  /// not; any other control keeps its own size. Under 768px an input or a
  /// drawn select fills the row. On iOS 26+ the select is Apple's button at
  /// its own width: at the 200px slot's trailing end beside the text, under
  /// the label at its start stacked.
  final Widget? control;

  /// Whether a [control] row's control can act. Off drops the hover and steps
  /// both lines to `textDisabled`.
  final bool enabled;

  /// The focus node a switch row wires keyboard activation onto. One is
  /// created and disposed when null.
  final FocusNode? focusNode;

  /// Whether a switch row requests focus on mount.
  final bool autofocus;

  @override
  State<CloudySettingRow> createState() => _CloudySettingRowState();
}

class _CloudySettingRowState extends State<CloudySettingRow> {
  FocusNode? _ownNode;
  bool _hovered = false;
  // The row reshapes around its control (beside the text or stacked, under a
  // divider or not); the key carries the control's state, an input's text and
  // focus, across each reshape, as the web's one DOM node does.
  final GlobalKey _control = GlobalKey();

  bool get _switch => widget.value != null;

  bool get _enabled => _switch ? widget.onChanged != null : widget.enabled;

  FocusNode get _focusNode => widget.focusNode ?? (_ownNode ??= FocusNode());

  @override
  void dispose() {
    _ownNode?.dispose();
    super.dispose();
  }

  void _setHovered(bool value) {
    if (_hovered != value) setState(() => _hovered = value);
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final slot = _CloudySettingSlot.maybeOf(context);
    if (!_switch) {
      final row = _body(context, p, slot, hovered: _hovered && _enabled);
      if (!_enabled) return row;
      return MouseRegion(
        onEnter: (_) => _setHovered(true),
        onExit: (_) => _setHovered(false),
        child: row,
      );
    }
    final description = widget.description;
    final semanticLabel = description == null
        ? widget.label
        : '${widget.label}\n$description';
    return CloudyNativeSwitchover(
      builder: (context, {required native}) => CloudyPress(
        onPressed: _enabled
            ? () => cloudyToggleFlip(
                context,
                widget.onChanged!,
                value: widget.value!,
              )
            : null,
        focusNode: _focusNode,
        autofocus: widget.autofocus,
        semanticLabel: semanticLabel,
        // The web's press block names .btn and .tab-box only: the row gets no
        // jelly press, and it announces the switch's state, not a button.
        squash: false,
        button: false,
        toggled: widget.value,
        builder:
            (context, {required hovered, required pressed, required focused}) =>
                _body(
                  context,
                  p,
                  slot,
                  hovered: hovered,
                  // Apple's switch shows the row's state; the row stays the
                  // one target and the one screen-reader element, so the
                  // switch takes no touch of its own.
                  control: native
                      ? IgnorePointer(
                          child: CloudyNativeControl<bool>(
                            kind: CloudyNativeSwitch(
                              value: widget.value!,
                              enabled: _enabled,
                              label: semanticLabel,
                            ),
                            onChanged: null,
                            focused: focused,
                          ),
                        )
                      : CloudyToggleTrack(
                          value: widget.value!,
                          enabled: _enabled,
                          focused: focused,
                        ),
                ),
      ),
    );
  }

  Widget _body(
    BuildContext context,
    CloudyPalette p,
    _CloudySettingSlot? slot, {
    required bool hovered,
    Widget? control,
  }) {
    // The web's `@media (max-width: 768px)`, inclusive.
    final stacked = MediaQuery.sizeOf(context).width <= 768;
    final slotted = CloudySettingControlScope(
      key: _control,
      beside: !stacked,
      child: control ?? widget.control!,
    );
    // One tone for both lines when off: size and weight already carry the
    // hierarchy, so the colour says only "off".
    final label = Text(
      widget.label,
      style: CloudyType.base.copyWith(
        fontWeight: CloudyType.w500,
        height: 1.3,
        color: _enabled ? p.text2 : p.textDisabled,
      ),
    );
    final description = widget.description;
    final desc = description == null
        ? null
        : Text(
            description,
            style: CloudyType.sm.copyWith(
              height: 1.55,
              color: _enabled ? p.text3 : p.textDisabled,
            ),
          );
    final Widget content;
    if (stacked) {
      content = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          label,
          if (desc != null) ...[const SizedBox(height: CloudySpace.s3), desc],
          const SizedBox(height: CloudySpace.s3),
          slotted,
        ],
      );
    } else {
      content = Row(
        children: [
          Expanded(
            child: Column(
              key: const ValueKey('cloudySettingText'),
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                label,
                if (desc != null) ...[
                  const SizedBox(height: CloudySpace.s1),
                  desc,
                ],
              ],
            ),
          ),
          const SizedBox(width: CloudySpace.s6),
          slotted,
        ],
      );
    }
    const r = Radius.circular(CloudyRadii.r2);
    final top = slot?.top ?? false ? r : Radius.zero;
    final bottom = slot?.bottom ?? false ? r : Radius.zero;
    final surface = AnimatedContainerPreserved(
      key: const ValueKey('cloudySettingSurface'),
      duration: CloudyMotion.tint,
      curve: CloudyMotion.standard,
      decoration: BoxDecoration(
        color: hovered ? p.surface2 : const Color(0x00000000),
        borderRadius: BorderRadius.only(
          topLeft: top,
          topRight: top,
          bottomLeft: bottom,
          bottomRight: bottom,
        ),
      ),
      padding: const EdgeInsets.symmetric(
        vertical: CloudySpace.s4,
        horizontal: CloudySpace.s5,
      ),
      child: content,
    );
    if (!(slot?.divider ?? false)) return surface;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ColoredBox(
          key: const ValueKey('cloudySettingDivider'),
          color: p.lineSoft,
          child: const SizedBox(height: 1),
        ),
        surface,
      ],
    );
  }
}
