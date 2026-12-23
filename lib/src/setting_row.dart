// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySettingRow + CloudySettingsCard: the setting row family
// (components.css "---- Setting rows ----"). A row is a label over a
// description with a control beside them; a row whose control is a switch is
// one target and draws the switch itself (Apple's UISwitch on iOS 26+, which
// takes no touch of its own). The web's card drops its padding
// for the rows because CSS can see a card's children; a Flutter row cannot see
// its siblings, so the settings card owns the flush layout, the dividers and
// the edge rows' corners.
import 'dart:math' as math;

import 'package:cloudy_xui/src/card.dart';
import 'package:cloudy_xui/src/native_control.dart';
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/slider.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/toggle.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Theme;

// A phone row beside its text: 7 above and below a line of label and one of
// description, and 56 tall at least.
const double _touchPad = 7;
const double _touchMin = 56;

// The band behind a row whose text field holds the keyboard focus: 12 in from
// the card edges or header and footer the row faces (the row's own box edge
// where the card's padding lies between), its corner the card's minus 12,
// never under 8, and 46 tall at the least: where 12 in leaves less, the gap
// goes to the edge the row faces (shared when it faces both) and every row
// line it faces still meets the band.
const double _bandInset = CloudySpace.s3;
const double _bandMinHeight = 46;
const double _bandRadius = CloudyRadii.r2 - _bandInset < 8
    ? 8
    : CloudyRadii.r2 - _bandInset;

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
              bandTop: i == 0,
              bandBottom: i == rows.length - 1,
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
    this.content,
  });

  /// Whether the control sits beside the text: over 768px, and a switch at
  /// every width.
  final bool beside;

  /// What the slot's controls join it as ([CloudySettingSlotContent]).
  final CloudySettingSlotContent? content;

  /// [width] in a row's control slot beside the text, null anywhere else.
  static double? widthOf(BuildContext context, double width) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<CloudySettingControlScope>();
    return scope != null && scope.beside ? width : null;
  }

  /// Whether a control at [context] sits in a row's control slot.
  static bool inSlot(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CloudySettingControlScope>() !=
      null;

  @override
  bool updateShouldNotify(CloudySettingControlScope oldWidget) =>
      beside != oldWidget.beside;
}

/// What a row's control slot holds, as its controls join it while they build:
/// a field, the code field or a joined control needs the row's whole width,
/// and a native control keeps the width native measured for it. A phone row
/// reads it in its own layout and lays the slot under its text while a
/// control needs the width or a native one is wider than the slot, as the
/// web's `:has()` rule does; every change of what it holds lays the row out
/// again. A text field taking or losing the keyboard focus ([typing]) lights
/// or dims the row's band and lays nothing out. Internal.
class CloudySettingSlotContent extends ChangeNotifier {
  final Map<Object, ({bool wide, double? nativeWidth})> _controls = {};

  // The text fields in the slot that hold the keyboard focus. Apart from the
  // layout listeners: a field gaining focus lights the row, never lays it out.
  final Set<Object> _typists = {};
  final ValueNotifier<bool> _typing = ValueNotifier(false);

  /// Whether a text field in the slot holds the keyboard focus.
  ValueListenable<bool> get typing => _typing;

  void _type(Object token, {required bool typing}) {
    if (typing) {
      _typists.add(token);
    } else {
      _typists.remove(token);
    }
    _typing.value = _typists.isNotEmpty;
  }

  @override
  void dispose() {
    _typing.dispose();
    super.dispose();
  }

  /// Whether a control in the slot needs the row's whole width.
  bool get stacks => _controls.values.any((control) => control.wide);

  /// The widest width native measured for a control in the slot, null with
  /// none measured.
  double? get nativeWidth {
    double? widest;
    for (final control in _controls.values) {
      final width = control.nativeWidth;
      if (width != null && (widest == null || width > widest)) widest = width;
    }
    return widest;
  }

  void _join(Object token, ({bool wide, double? nativeWidth}) control) {
    if (_controls[token] == control) return;
    _controls[token] = control;
    notifyListeners();
  }

  void _leave(Object token) {
    _type(token, typing: false);
    if (_controls.remove(token) != null) notifyListeners();
  }
}

/// Joins the control [token] at [context] to the slot of the row that holds
/// it, as one that needs the row's whole width ([wide]) or one native
/// measured at [nativeWidth], and as a text field holding the keyboard focus
/// when [typing], leaving the slot it joined before ([joined]); returns the
/// slot it joined, null outside a row or inside an [OverlayPortal]'s overlay
/// child opened from one. Its owner calls it whenever any of them may change
/// (`didChangeDependencies`, `activate`, a new measurement, a focus change)
/// and leaves through [cloudyLeaveSlot] in `deactivate`. Internal.
CloudySettingSlotContent? cloudyJoinSlot(
  BuildContext context,
  Object token,
  CloudySettingSlotContent? joined, {
  bool wide = false,
  double? nativeWidth,
  bool typing = false,
}) {
  CloudySettingSlotContent? content;
  // An overlay child (a popover, a menu, a select panel or the command
  // palette opened from the slot) inherits the row's scope from where its
  // portal sits: it is no row's own. The portal element holds two children,
  // the regular one with no slot and the overlay child slotted at its
  // overlay location.
  var below = context as Element;
  Element? twoBelow;
  context.visitAncestorElements((element) {
    final widget = element.widget;
    if (widget is CloudySettingControlScope) {
      content = widget.content;
      return false;
    }
    if (widget is OverlayPortal && twoBelow?.slot != null) return false;
    twoBelow = below;
    below = element;
    return true;
  });
  final slot = content;
  if (!identical(slot, joined)) joined?._leave(token);
  slot?._join(token, (wide: wide, nativeWidth: nativeWidth));
  slot?._type(token, typing: typing);
  return slot;
}

/// Takes the control [token] out of the slot it [joined]. Called from
/// `deactivate`, before the frame that drops the control lays the row out
/// again. Internal.
void cloudyLeaveSlot(Object token, CloudySettingSlotContent? joined) =>
    joined?._leave(token);

/// Where a row sits in its card: which card corners it takes, which card
/// edges or header and footer its typing band faces, and whether a divider
/// parts it from the row above (the web's `:first-child`, `:last-child` and
/// `.setting-row + .setting-row`).
class _CloudySettingSlot extends InheritedWidget {
  /// Constructs the slot a settings card hands one row.
  // ignore: unnecessary_type_name_in_constructor
  const _CloudySettingSlot({
    required this.top,
    required this.bottom,
    required this.bandTop,
    required this.bandBottom,
    required this.divider,
    required super.child,
    super.key,
  });

  /// Whether the row takes the card's top corner.
  final bool top;

  /// Whether the row takes the card's bottom corner.
  final bool bottom;

  /// Whether the row sits at the top of the rows: its band is inset from the
  /// card's top edge or the header above it.
  final bool bandTop;

  /// Whether the row sits at the bottom of the rows: its band is inset from
  /// the card's bottom edge or the footer under it.
  final bool bandBottom;

  final bool divider;

  static _CloudySettingSlot? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_CloudySettingSlot>();

  @override
  bool updateShouldNotify(_CloudySettingSlot oldWidget) =>
      top != oldWidget.top ||
      bottom != oldWidget.bottom ||
      bandTop != oldWidget.bandTop ||
      bandBottom != oldWidget.bandBottom ||
      divider != oldWidget.divider;
}

/// One setting: a [label] over an optional [description], and with them
/// exactly one of the row's own switch ([value] + [onChanged]), a [slider] or
/// a [control].
///
/// A switch row is one target: a tap anywhere on it, Enter or Space flips the
/// switch, and it announces one switch node naming both lines; `onChanged:
/// null` disables it. The switch sits at the row's trailing end on every
/// width, centred on the text, as a phone's own settings list draws it. On
/// iOS and Android a row beside its text is 56 tall for one line each of
/// label and description, and wrapped text or a text scale grows it.
///
/// A slider row draws the slider's value at the label line's trailing end on
/// a phone, when the slider draws one (its [CloudySlider.showValue]), and the
/// track under the text. Over 768px the slider takes a 200px slot beside the
/// text and draws its value beside its own track, so the label keeps the
/// whole text column.
///
/// A [slider] or [control] row hands taps to its control and reads [enabled]
/// for its text; a slider turned off on its own ([CloudySlider.enabled])
/// reads as a disabled row too, and takes the row's [enabled] through the
/// scope.
///
/// While a text field in a [control] row (a `CloudyInput`, a composer or a
/// `CloudyCodeField`, through any widgets the app wraps around it) holds the
/// keyboard focus, the row lights a lighter band behind its whole width:
/// 12 in from the row's sides and from each card edge the row faces (the
/// card's top and bottom on its edge rows, a [CloudySettingsCard]'s header
/// and footer counting as those edges, and the row's own top or bottom
/// standing for the card's edge where the card's padding lies between; line
/// to line in a middle row), its corner the card's minus 12 but never under
/// 8, and the band never under 46 tall:
/// where 12 in leaves less, the gap to the edge gives way (shared when the
/// row faces both) and every row line it faces still meets the band. The
/// band is the page's `bg` in light and `surface2` in dark, fades on the
/// same clock as the hover fill, which gives way to it, and moves nothing in
/// the row. A switch, slider, select or button row shows none and keeps its
/// focus ring; a field shown in an overlay (a popover, menu, sheet or modal)
/// joins no row.
class CloudySettingRow extends StatefulWidget {
  /// Constructs a [CloudySettingRow].
  // ignore: unnecessary_type_name_in_constructor
  const CloudySettingRow({
    required this.label,
    super.key,
    this.description,
    this.value,
    this.onChanged,
    this.slider,
    this.control,
    this.enabled = true,
    this.focusNode,
    this.autofocus = false,
    this.busy = false,
  }) : assert(
         (value == null ? 0 : 1) +
                 (slider == null ? 0 : 1) +
                 (control == null ? 0 : 1) ==
             1,
         'CloudySettingRow: a row takes exactly one of a switch value, a '
         'slider or a control',
       ),
       assert(
         control is! CloudySlider,
         'CloudySettingRow: a slider goes in the slider slot, which draws its '
         'value on the label line and sizes its track',
       ),
       assert(
         value == null || enabled,
         'CloudySettingRow: a switch row disables through onChanged: null',
       ),
       assert(
         !busy || value != null,
         "CloudySettingRow: busy is a switch row's; a slider or control row "
         'holds its own',
       );

  /// The setting's name, sentence case.
  final String label;

  /// One line on what the setting does.
  final String? description;

  /// The switch state of a switch row. Null selects a [slider] or [control]
  /// row.
  final bool? value;

  /// Invoked with the flipped value on a switch row. Null disables the row,
  /// unless [busy].
  final ValueChanged<bool>? onChanged;

  /// The slider of a slider row. Its value, through its own
  /// [CloudySlider.format] and [CloudySlider.showValue], draws once: at the
  /// label line's trailing end on a phone, beside its track over 768px.
  final CloudySlider? slider;

  /// The control of a non-switch row: a `CloudyInput` takes the web's 160px
  /// floor, a `CloudySelect` 200px (more for a longer option), wrapped or
  /// not; any other control keeps its own size. On iOS and Android every
  /// control passed here sits beside the text at every width, at most what
  /// leaves the text half the row, in a row 56 tall for one line each of
  /// label and description, through the widgets the app wraps around it; a
  /// field, the code field and a joined control need the width, so a row
  /// holding one stacks under 768 and hands it the whole row. On iOS 26+ a
  /// native control keeps its measured width: at the slot's trailing end
  /// beside the text, under the label at its start when one wider than the
  /// slot stacks the row.
  final Widget? control;

  /// Whether a [slider] or [control] row's control can act. Off drops the
  /// hover, steps the row's text to `textDisabled` and turns a hosted
  /// [slider] off ([CloudySlider.enabled]). A slider off on its own reads the
  /// row as off too.
  final bool enabled;

  /// The focus node a switch row wires keyboard activation onto. One is
  /// created and disposed when null.
  final FocusNode? focusNode;

  /// Whether a switch row requests focus on mount.
  final bool autofocus;

  /// Whether a switch row's request is still running, as
  /// [CloudyToggle.busy]: a tap anywhere on the row, Enter, Space and a
  /// screen reader's tap flip nothing, while the row keeps its Tab stop, its
  /// focus, its enabled colours (the switch, the label and the description)
  /// and an enabled node. A switch row's alone. Outranks a null [onChanged].
  final bool busy;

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
  // What the slot's controls join it as: the row's shape on a phone.
  final CloudySettingSlotContent _content = CloudySettingSlotContent();

  bool get _switch => widget.value != null;

  // A busy switch row looks and reads enabled, as a busy button does.
  bool get _enabled => _switch
      ? widget.onChanged != null || widget.busy
      : widget.enabled && (widget.slider?.enabled ?? true);

  FocusNode get _focusNode => widget.focusNode ?? (_ownNode ??= FocusNode());

  @override
  void initState() {
    super.initState();
    _content.typing.addListener(_typingChanged);
  }

  @override
  void dispose() {
    _content.typing.removeListener(_typingChanged);
    _content.dispose();
    _ownNode?.dispose();
    super.dispose();
  }

  // A field joins and leaves the slot while the row's own tree builds (a
  // reshape moves it, a control swap drops it): the row reads the slot again
  // once that frame ends.
  void _typingChanged() {
    final binding = SchedulerBinding.instance;
    if (binding.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      binding.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
      return;
    }
    setState(() {});
  }

  void _setHovered(bool value) {
    if (_hovered != value) setState(() => _hovered = value);
  }

  // The web's `pointer: coarse`, read off the theme's platform as the
  // controls read it.
  static bool _coarse(BuildContext context) {
    final platform = Theme.of(context).platform;
    return platform == TargetPlatform.iOS || platform == TargetPlatform.android;
  }

  // The web's `@media (max-width: 768px)`, inclusive: over it a row sits
  // beside its text at every width.
  static bool _wide(BuildContext context) =>
      MediaQuery.sizeOf(context).width > 768;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final slot = _CloudySettingSlot.maybeOf(context);
    if (!_switch) {
      // The web's `:has()`: on a phone a control row pairs with its text
      // unless its slot holds a control that needs the width or a native
      // one wider than the pair's cap, which only the row's own layout
      // knows. A slider row stacks on its own.
      final coarse = _coarse(context);
      // The band is the row's lit state while its field holds focus: the
      // hover fill gives way to it.
      final typing = _content.typing.value;
      final row = _RowShape(
        content: _content,
        coarse: coarse,
        decides: coarse && widget.control != null,
        divider: slot?.divider ?? false,
        builder: ({required pairs, required animate}) => _body(
          context,
          p,
          slot,
          hovered: _hovered && _enabled && !typing,
          pairs: pairs,
          animate: animate,
          band: typing,
        ),
      );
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
    final onChanged = widget.onChanged;
    return CloudyNativeSwitchover(
      builder: (context, {required native}) => CloudyPress(
        onPressed: onChanged == null
            ? null
            : () => cloudyToggleFlip(context, onChanged, value: widget.value!),
        busy: widget.busy,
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
                  // A switch sits beside its text at every width, the touch
                  // pair on a phone.
                  pairs: _coarse(context),
                  animate: true,
                  fadeText: true,
                  // Apple's switch shows the row's state; the row stays the
                  // one target and the one screen-reader element, so the
                  // switch takes no touch of its own.
                  control: native
                      ? IgnorePointer(
                          child: CloudyNativeControl<bool>(
                            kind: CloudyNativeSwitch(
                              value: widget.value!,
                              enabled: _enabled,
                              busy: widget.busy,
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
    required bool pairs,
    required bool animate,
    bool? band,
    bool fadeText = false,
    Widget? control,
  }) {
    // The web's `@media (max-width: 768px)`, inclusive. A switch is as
    // narrow on a phone as beside the text, so it trails there too, and on a
    // phone so does every control but the ones that need the width ([pairs],
    // the web's touch grid): the label keeps at least half the row and the
    // control trails 12 from it. A field, the code field, a joined control
    // and a slider keep the stack.
    final coarse = _coarse(context);
    final beside = _switch || pairs || _wide(context);
    // A phone's row beside its text is 56 tall for one line of label and
    // one of description, 7 above and below; wrapped text grows it.
    final touchRow = coarse && beside;
    final slider = widget.slider;
    final description = widget.description;
    // One screen-reader element per row, as a switch row: the slider's own
    // node names both lines, so the row's texts stay out of the tree.
    final slotted = CloudySettingControlScope(
      key: _control,
      beside: beside,
      content: _content,
      child:
          control ??
          (slider == null
              ? widget.control!
              : CloudySliderRowScope(
                  name: description == null
                      ? widget.label
                      : '${widget.label}\n$description',
                  drawsValue: !beside,
                  enabled: widget.enabled,
                  child: slider,
                )),
    );
    // One tone for every line when off: size and weight already carry the
    // hierarchy, so the colour says only "off".
    final labelStyle = CloudyType.base.copyWith(
      height: 1.3,
      color: _enabled ? p.text2 : p.textDisabled,
    );
    // A switch row's state change fades every colour it moves; a control or
    // slider row keeps its lines as the web draws them.
    Widget line(String text, TextStyle style) => fadeText
        ? _TintText(
            colour: style.color!,
            builder: (colour) =>
                Text(text, style: style.copyWith(color: colour)),
          )
        : Text(text, style: style);
    final name = ExcludeSemantics(
      excluding: slider != null,
      child: line(
        widget.label,
        labelStyle.copyWith(fontWeight: CloudyType.w500),
      ),
    );
    // On a phone the value takes the label line's trailing end. A line too
    // narrow for both (a long formatter at a large text scale) drops the
    // value to its own line under the label instead of overflowing, still
    // ending on the content's trailing edge. Over 768px the slider draws the
    // value beside its own track and the label line is the label alone.
    final value = slider == null || !slider.showValue
        ? null
        : CloudySliderValue(
            slider: slider,
            textKey: const ValueKey('cloudySettingValue'),
            style: labelStyle.copyWith(fontFeatures: CloudyType.tnum),
          );
    final label = value == null || beside
        ? name
        : _SliderLabelLine(
            spacing: CloudySpace.s3,
            runSpacing: CloudySpace.s1,
            textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
            children: [name, value],
          );
    final desc = description == null
        ? null
        : ExcludeSemantics(
            excluding: slider != null,
            child: line(
              description,
              CloudyType.sm.copyWith(
                height: 1.55,
                color: _enabled ? p.text3 : p.textDisabled,
              ),
            ),
          );
    final Widget content;
    if (!beside) {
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
      final text = Column(
        key: const ValueKey('cloudySettingText'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          label,
          if (desc != null) ...[const SizedBox(height: CloudySpace.s1), desc],
        ],
      );
      content = pairs
          ? _TouchPair(
              textDirection:
                  Directionality.maybeOf(context) ?? TextDirection.ltr,
              hasDescription: desc != null,
              children: [text, slotted],
            )
          : Row(
              children: [
                Expanded(child: text),
                const SizedBox(width: CloudySpace.s6),
                // A slider fills what it is given, so beside the text it
                // takes the select's slot: a defined track, the rest left to
                // the text.
                if (slider == null)
                  slotted
                else
                  SizedBox(width: 200, child: slotted),
              ],
            );
    }
    const r = Radius.circular(CloudyRadii.r2);
    final top = slot?.top ?? false ? r : Radius.zero;
    final bottom = slot?.bottom ?? false ? r : Radius.zero;
    final surface = AnimatedContainerPreserved(
      key: const ValueKey('cloudySettingSurface'),
      // A shape settled before the row's first paint lands at once: nothing
      // on screen moves.
      duration: animate ? CloudyMotion.tint : Duration.zero,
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
      constraints: touchRow ? const BoxConstraints(minHeight: _touchMin) : null,
      padding: EdgeInsets.symmetric(
        vertical: touchRow ? _touchPad : CloudySpace.s4,
        horizontal: CloudySpace.s5,
      ),
      child: content,
    );
    // One parent with or without the divider, so a row that gains or loses
    // it keeps the surface's clock.
    return _RowBody(
      children: [
        if (slot?.divider ?? false)
          ColoredBox(
            key: const ValueKey('cloudySettingDivider'),
            color: p.lineSoft,
            child: const SizedBox(height: 1),
          ),
        if (band == null)
          surface
        else
          _TypingBand(
            colour: Theme.of(context).brightness == Brightness.dark
                ? p.surface2
                : p.bg,
            lit: band,
            top: slot?.bandTop ?? false,
            bottom: slot?.bandBottom ?? false,
            child: surface,
          ),
      ],
    );
  }
}

/// The lighter band behind a control row while a text field in it holds the
/// keyboard focus: painted under the surface, 12 in from the row's sides and
/// from the card edge or header and footer the row faces ([top], [bottom]),
/// line to line otherwise, never under 46 tall, with the gap to an edge
/// giving way where 12 in leaves less. It takes no layout, so nothing in the
/// row moves as it fades on the tint clock, which reduced motion keeps.
class _TypingBand extends StatelessWidget {
  /// Constructs the band around the row's [child] surface.
  // ignore: unnecessary_type_name_in_constructor
  const _TypingBand({
    required this.colour,
    required this.lit,
    required this.top,
    required this.bottom,
    required this.child,
  });

  /// The band's fill once lit.
  final Color colour;

  /// Whether the band shows.
  final bool lit;

  /// Whether the row faces the card's top edge or its header.
  final bool top;

  /// Whether the row faces the card's bottom edge or its footer.
  final bool bottom;

  /// The row's surface.
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilderPreserved<Color?>(
    tween: ColorTween(end: lit ? colour : colour.withValues(alpha: 0)),
    duration: CloudyMotion.tint,
    curve: CloudyMotion.standard,
    builder: (context, value, child) => CustomPaint(
      key: const ValueKey('cloudySettingBand'),
      painter: _BandPainter(value!, top: top, bottom: bottom),
      child: child,
    ),
    child: child,
  );
}

class _BandPainter extends CustomPainter {
  /// Constructs the painter of a band in [colour] on a row that faces the
  /// card's [top] and [bottom] edges, or its header and footer.
  // ignore: unnecessary_type_name_in_constructor
  const _BandPainter(this.colour, {required this.top, required this.bottom});

  final Color colour;
  final bool top;
  final bool bottom;

  @override
  void paint(Canvas canvas, Size size) {
    if (colour.a == 0 || size.width <= 2 * _bandInset) return;
    final topInset = top ? _bandInset : 0.0;
    final bottomInset = bottom ? _bandInset : 0.0;
    var height = size.height - topInset - bottomInset;
    var y = topInset;
    if (height < _bandMinHeight) {
      height = math.min(size.height, _bandMinHeight);
      // The height left goes to the card edges the row faces, shared when
      // it faces both: a side on a row line keeps meeting it.
      final spare = size.height - height;
      y = top == bottom ? spare / 2 : (top ? spare : 0);
    }
    if (height <= 0) return;
    canvas.drawRRect(
      RRect.fromLTRBR(
        _bandInset,
        y,
        size.width - _bandInset,
        y + height,
        const Radius.circular(_bandRadius),
      ),
      Paint()..color = colour,
    );
  }

  @override
  bool shouldRepaint(_BandPainter oldDelegate) =>
      oldDelegate.colour != colour ||
      oldDelegate.top != top ||
      oldDelegate.bottom != bottom;

  // A paint only: taps pass to the row and its control as without it.
  @override
  bool hitTest(Offset position) => false;
}

/// The row's body, the divider over the surface. A bare row passes its
/// parent's constraints to the surface, so in a parent that bounds no width
/// (a row beside a sibling in a horizontal row or a scroller) it draws at
/// its own width, where a stretch column would force an infinite one. A row
/// with a divider sits in the card's stretched column, which bounds the
/// width, and the divider and the surface both take that width.
class _RowBody extends MultiChildRenderObjectWidget {
  /// Constructs the body: the divider, when the row takes one, over the
  /// surface.
  // ignore: unnecessary_type_name_in_constructor
  const _RowBody({required super.children});

  @override
  _RenderRowBody createRenderObject(BuildContext context) => _RenderRowBody();
}

class _RowBodyParentData extends ContainerBoxParentData<RenderBox>;

class _RenderRowBody extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _RowBodyParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _RowBodyParentData> {
  RenderBox get _surface => lastChild!;

  // The line above the surface, empty on a card's first row.
  RenderBox? get _line => childCount > 1 ? firstChild : null;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _RowBodyParentData) {
      child.parentData = _RowBodyParentData();
    }
  }

  @override
  void performLayout() {
    final surface = _surface;
    final line = _line;
    if (line == null) {
      surface.layout(constraints, parentUsesSize: true);
      (surface.parentData! as _RowBodyParentData).offset = Offset.zero;
      size = constraints.constrain(surface.size);
      return;
    }
    final childConstraints = _childConstraints(constraints);
    line.layout(childConstraints, parentUsesSize: true);
    surface.layout(childConstraints, parentUsesSize: true);
    (line.parentData! as _RowBodyParentData).offset = Offset.zero;
    (surface.parentData! as _RowBodyParentData).offset = Offset(
      0,
      line.size.height,
    );
    size = constraints.constrain(
      Size(
        math.max(line.size.width, surface.size.width),
        line.size.height + surface.size.height,
      ),
    );
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final surface = _surface;
    final line = _line;
    if (line == null) {
      return constraints.constrain(surface.getDryLayout(constraints));
    }
    final childConstraints = _childConstraints(constraints);
    final lineSize = line.getDryLayout(childConstraints);
    final surfaceSize = surface.getDryLayout(childConstraints);
    return constraints.constrain(
      Size(
        math.max(lineSize.width, surfaceSize.width),
        lineSize.height + surfaceSize.height,
      ),
    );
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      defaultComputeDistanceToFirstActualBaseline(baseline);

  @override
  double? computeDryBaseline(
    covariant BoxConstraints constraints,
    TextBaseline baseline,
  ) {
    final surface = _surface;
    final line = _line;
    if (line == null) return surface.getDryBaseline(constraints, baseline);
    final childConstraints = _childConstraints(constraints);
    final distance = surface.getDryBaseline(childConstraints, baseline);
    if (distance == null) return null;
    return line.getDryLayout(childConstraints).height + distance;
  }

  // A row with a divider takes the width the card's column bounds.
  static BoxConstraints _childConstraints(BoxConstraints constraints) =>
      BoxConstraints(
        minWidth: constraints.maxWidth,
        maxWidth: constraints.maxWidth,
        maxHeight: constraints.maxHeight,
      );

  double _intrinsicHeight(double width, double Function(RenderBox, double) of) {
    final line = _line;
    return (line == null ? 0.0 : of(line, width)) + of(_surface, width);
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      _intrinsicHeight(width, (child, w) => child.getMinIntrinsicHeight(w));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _intrinsicHeight(width, (child, w) => child.getMaxIntrinsicHeight(w));

  @override
  double computeMinIntrinsicWidth(double height) {
    final line = _line;
    return math.max(
      line == null ? 0.0 : line.getMinIntrinsicWidth(height),
      _surface.getMinIntrinsicWidth(height),
    );
  }

  @override
  double computeMaxIntrinsicWidth(double height) {
    final line = _line;
    return math.max(
      line == null ? 0.0 : line.getMaxIntrinsicWidth(height),
      _surface.getMaxIntrinsicWidth(height),
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}

/// A row's line colour on the tint clock: a state change that moves the line
/// (disabled to enabled, or across a busy spell) fades as the track's fill
/// does, never cutting.
class _TintText extends StatelessWidget {
  /// Constructs the fade: [builder] receives the colour this frame holds.
  // ignore: unnecessary_type_name_in_constructor
  const _TintText({required this.colour, required this.builder});

  /// The colour the line rests at once the fade lands.
  final Color colour;

  /// Builds the line in the colour this frame holds.
  final Widget Function(Color colour) builder;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilderPreserved<Color?>(
    tween: ColorTween(end: colour),
    duration: CloudyMotion.tint,
    curve: CloudyMotion.standard,
    builder: (context, value, _) => builder(value!),
  );
}

/// A control row's shape, beside its text or stacked under it, settled
/// before the row's first paint from what decides it: what the control slot
/// holds ([CloudySettingSlotContent]) and, for a native control, the width
/// the row lays out at. The element builds the row's tree in the shape that
/// is known when it builds, and again in the same pass when the controls
/// that joined the slot as the tree mounted ask for the other; the render
/// object weighs the shape once more in its own layout, where the width is
/// known, and rebuilds the tree there in a layout callback, as a
/// [LayoutBuilder] does. Any later change of the slot's content lays the row
/// out again, so a native control that narrows to fit pairs again. The tree
/// exists before layout, unlike a [LayoutBuilder]'s, so the golden groups can
/// size the row by its intrinsics.
class _RowShape extends RenderObjectWidget {
  /// Constructs the shape.
  // ignore: unnecessary_type_name_in_constructor
  const _RowShape({
    required this.content,
    required this.coarse,
    required this.decides,
    required this.divider,
    required this.builder,
  });

  /// What the row's control slot holds.
  final CloudySettingSlotContent content;

  /// Whether the row takes a phone's sizes: the web's `pointer: coarse`.
  final bool coarse;

  /// Whether [content] picks the shape: a control row on a phone. Any other
  /// row never takes the touch pair here.
  final bool decides;

  /// Whether the row draws a divider line above its surface.
  final bool divider;

  /// Builds the row beside its text when `pairs`, and with a change of shape
  /// on the tint clock when `animate`: once the row has painted.
  final Widget Function({required bool pairs, required bool animate}) builder;

  @override
  RenderObjectElement createElement() => _RowShapeElement(this);

  @override
  _RenderRowShape createRenderObject(BuildContext context) => _RenderRowShape();
}

class _RowShapeElement extends RenderObjectElement {
  /// Constructs the element.
  // ignore: unnecessary_type_name_in_constructor
  _RowShapeElement(_RowShape super.widget);

  @override
  _RenderRowShape get renderObject => super.renderObject as _RenderRowShape;

  _RowShape get _config => widget as _RowShape;

  Element? _child;

  // The shape the row's tree was last built in.
  bool _pairs = false;

  // Whether this element is building the row's tree: the slot's controls
  // join and leave it as they mount and move, and the build weighs the shape
  // after them.
  bool _building = false;

  // Whether the row pairs at [width], the width of its last layout: null
  // before it, when a native control's width cannot be weighed yet.
  bool _pairsAt(double? width) {
    final config = _config;
    if (!config.decides) return false;
    final content = config.content;
    if (content.stacks) return false;
    final native = content.nativeWidth;
    if (native == null || width == null || !width.isFinite) return true;
    return native <= _RenderTouchPair._cap(width - 2 * CloudySpace.s5);
  }

  // The touch pair this row built beside its text, found down the render
  // tree: past the body's divider and surface, down the surface's padding
  // and decoration. Null while the row is stacked or beside its text on a
  // desktop row. Read off the render tree, never off a key, which can name
  // an element the last rebuild left inactive.
  _RenderTouchPair? get _pair {
    RenderObject? node = renderObject.child;
    if (node is _RenderRowBody) node = node.lastChild;
    while (node != null) {
      final current = node;
      if (current is RenderProxyBox) {
        node = current.child;
      } else if (current is RenderShiftedBox) {
        node = current.child;
      } else {
        return current is _RenderTouchPair ? current : null;
      }
    }
    return null;
  }

  void _contentChanged() {
    if (_building) return;
    final row = renderObject;
    // The row weighs the shape again after laying out the child it built
    // during this layout.
    if (row._layingOut) return;
    if (row.owner?.debugDoingLayout ?? false) {
      // A control the app builds during layout joins the slot while another
      // box lays out, a relayout boundary between the two: take the mark
      // once the frame ends, so the row lays out again with it.
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) row.markNeedsLayout();
      });
      return;
    }
    row.markNeedsLayout();
  }

  void _build() {
    _building = true;
    try {
      _buildIn(pairs: _pairsAt(renderObject._width));
      final settled = _pairsAt(renderObject._width);
      if (settled != _pairs) _buildIn(pairs: settled);
    } finally {
      _building = false;
    }
  }

  void _buildIn({required bool pairs}) {
    _pairs = pairs;
    _child = updateChild(
      _child,
      _config.builder(pairs: pairs, animate: renderObject._painted),
      null,
    );
  }

  // Run in the render object's layout once its width asks for the other
  // shape.
  void _settle() => owner!.buildScope(this, _build);

  @override
  void mount(Element? parent, Object? newSlot) {
    super.mount(parent, newSlot);
    renderObject._element = this;
    _config.content.addListener(_contentChanged);
    _build();
  }

  @override
  void update(_RowShape newWidget) {
    final old = _config;
    super.update(newWidget);
    if (!identical(old.content, newWidget.content)) {
      old.content.removeListener(_contentChanged);
      newWidget.content.addListener(_contentChanged);
    }
    _build();
  }

  @override
  void performRebuild() {
    super.performRebuild();
    _build();
  }

  @override
  void unmount() {
    _config.content.removeListener(_contentChanged);
    renderObject._element = null;
    super.unmount();
  }

  @override
  void visitChildren(ElementVisitor visitor) {
    if (_child case final child?) visitor(child);
  }

  @override
  void forgetChild(Element child) {
    assert(child == _child, 'the row has one child');
    _child = null;
    super.forgetChild(child);
  }

  @override
  void insertRenderObjectChild(RenderBox child, Object? slot) {
    renderObject.child = child;
  }

  @override
  void moveRenderObjectChild(
    RenderObject child,
    Object? oldSlot,
    Object? newSlot,
  ) {
    assert(false, 'the row has one child, which never moves');
  }

  @override
  void removeRenderObjectChild(RenderObject child, Object? slot) {
    renderObject.child = null;
  }
}

class _RenderRowShape extends RenderProxyBox {
  _RowShapeElement? _element;

  // The width of the row's last layout.
  double? _width;

  // Whether the row has painted: a change of shape moves on the tint clock
  // from then on.
  bool _painted = false;

  // Whether the row is laying its own child out: a control built during that
  // layout joins the slot only now, and the row weighs the shape again after
  // it.
  bool _layingOut = false;

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    _width = width;
    final element = _element;
    _layingOut = true;
    try {
      if (element != null && element._pairsAt(width) != element._pairs) {
        invokeLayoutCallback<BoxConstraints>((_) => element._settle());
      }
      super.performLayout();
      // A control the app builds during this layout (a LayoutBuilder in the
      // slot) joins the slot only now: weigh the shape again before paint.
      if (element != null && element._pairsAt(width) != element._pairs) {
        invokeLayoutCallback<BoxConstraints>((_) => element._settle());
        super.performLayout();
      }
    } finally {
      _layingOut = false;
    }
  }

  // The height the row takes at [width] in the shape it takes there, from
  // the touch pair's children when it built one. The built shape can trail
  // the asked one: a control the app builds during layout joins the slot
  // only as the row lays out, and until then the row's child is the pair.
  double? _heightAt(double width, double Function(RenderBox, double) of) {
    final element = _element;
    final pair = element?._pair;
    if (element == null || pair == null || !width.isFinite) return null;
    final double content = math.max(0, width - 2 * CloudySpace.s5);
    // A divider row lays its 1px line above the surface.
    final line = element._config.divider ? 1.0 : 0.0;
    if (element._pairsAt(width)) {
      return line +
          math.max(_touchMin, 2 * _touchPad + pair._height(content, of));
    }
    return line + 2 * CloudySpace.s4 + pair.stackedHeight(content, of);
  }

  double _intrinsicHeight(
    double width,
    double Function(RenderBox, double) of,
    double Function(double) fallback,
  ) => _heightAt(width, of) ?? fallback(width);

  @override
  double computeMinIntrinsicHeight(double width) => _intrinsicHeight(
    width,
    (child, w) => child.getMinIntrinsicHeight(w),
    super.computeMinIntrinsicHeight,
  );

  @override
  double computeMaxIntrinsicHeight(double width) => _intrinsicHeight(
    width,
    (child, w) => child.getMaxIntrinsicHeight(w),
    super.computeMaxIntrinsicHeight,
  );

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final element = _element;
    final width = constraints.maxWidth;
    if (element == null || !element._config.coarse || !width.isFinite) {
      return super.computeDryLayout(constraints);
    }
    // From the height the row takes at this width: a control that draws
    // during layout need not answer a dry size of its own.
    return constraints.constrain(Size(width, computeMaxIntrinsicHeight(width)));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    _painted = true;
    super.paint(context, offset);
  }
}

/// A phone's row beside its text, the web's touch grid
/// (`minmax(calc(50% + 20px), 1fr) minmax(0, auto)`, a 12px gap): the
/// control trails at its own width up to what leaves the text half the row
/// plus the row's 20px padding, the text takes the rest, and each centres on
/// the taller. A render object rather than a [Row], whose flex cannot cap a
/// child by its parent's width, and rather than a `LayoutBuilder`, because
/// the golden groups size a scenario by its intrinsics.
class _TouchPair extends MultiChildRenderObjectWidget {
  /// Constructs the pair: the text, then the control.
  // ignore: unnecessary_type_name_in_constructor
  const _TouchPair({
    required this.textDirection,
    required this.hasDescription,
    required super.children,
  });

  /// Which visual end the text leads at: the control takes the other.
  final TextDirection textDirection;

  /// Whether the text column holds a description under its label.
  final bool hasDescription;

  @override
  _RenderTouchPair createRenderObject(BuildContext context) =>
      _RenderTouchPair(textDirection, hasDescription: hasDescription);

  @override
  void updateRenderObject(BuildContext context, _RenderTouchPair renderObject) {
    renderObject
      ..textDirection = textDirection
      ..hasDescription = hasDescription;
  }
}

class _TouchPairParentData extends ContainerBoxParentData<RenderBox>;

class _RenderTouchPair extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _TouchPairParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _TouchPairParentData> {
  /// Constructs the pair.
  // ignore: unnecessary_type_name_in_constructor
  _RenderTouchPair(this._textDirection, {required bool hasDescription})
    // A named parameter cannot be an underscore field's initializing formal.
    // ignore: prefer_initializing_formals
    : _hasDescription = hasDescription;

  static const double _gap = CloudySpace.s3;

  // What the text keeps past half the row: the row's own inline padding.
  static const double _textExtra = CloudySpace.s5;

  TextDirection _textDirection;

  TextDirection get textDirection => _textDirection;

  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  // Whether the text column holds a description under its label: the
  // stacked shape parts the lines by the row's own gaps, which the column's
  // own build spells out, so their heights are read back from it.
  bool _hasDescription;

  bool get hasDescription => _hasDescription;

  set hasDescription(bool value) {
    if (value == _hasDescription) return;
    _hasDescription = value;
    markNeedsLayout();
  }

  /// The height of the row's stacked shape at a content width [width]: the
  /// text's lines at the full width, then the control under them at its own.
  double stackedHeight(double width, double Function(RenderBox, double) of) {
    final lines = of(_text, width);
    final textAndDescription = _hasDescription
        ? lines - CloudySpace.s1 + 2 * _gap
        : lines + _gap;
    return textAndDescription + of(_control, width);
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _TouchPairParentData) {
      child.parentData = _TouchPairParentData();
    }
  }

  RenderBox get _text => firstChild!;

  RenderBox get _control => lastChild!;

  // The widest the control may be in a pair [width] wide: a native control
  // keeps its measured width, so one wider than this stacks the row
  // ([_RowShape]) rather than lay out narrower.
  static double _cap(double width) =>
      math.max(0, width - _gap - (width / 2 + _textExtra));

  double _controlWidth(double width) => width.isFinite
      ? math.min(_control.getMaxIntrinsicWidth(double.infinity), _cap(width))
      : _control.getMaxIntrinsicWidth(double.infinity);

  double _textWidth(double width, double control) =>
      width.isFinite ? math.max(0, width - _gap - control) : double.infinity;

  double _height(double width, double Function(RenderBox, double) of) {
    final control = _controlWidth(width);
    return math.max(
      of(_text, _textWidth(width, control)),
      of(_control, control),
    );
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      _text.getMinIntrinsicWidth(height) +
      _gap +
      _control.getMinIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _text.getMaxIntrinsicWidth(height) +
      _gap +
      _control.getMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) =>
      _height(width, (child, w) => child.getMinIntrinsicHeight(w));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _height(width, (child, w) => child.getMaxIntrinsicHeight(w));

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final width = constraints.maxWidth;
    final height = _height(width, (child, w) => child.getMaxIntrinsicHeight(w));
    return constraints.constrain(
      Size(width.isFinite ? width : computeMaxIntrinsicWidth(height), height),
    );
  }

  // The pair's baseline is its text's, where the layout centres it, so a
  // baseline-aligned parent lines up on the setting's name.
  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    final text = _text;
    final distance = text.getDistanceToActualBaseline(baseline);
    if (distance == null) return null;
    return distance + (text.parentData! as _TouchPairParentData).offset.dy;
  }

  @override
  double? computeDryBaseline(
    covariant BoxConstraints constraints,
    TextBaseline baseline,
  ) {
    final width = constraints.maxWidth;
    final textWidth = _textWidth(width, _controlWidth(width));
    final textConstraints = textWidth.isFinite
        ? BoxConstraints.tightFor(width: textWidth)
        : const BoxConstraints();
    final distance = _text.getDryBaseline(textConstraints, baseline);
    if (distance == null) return null;
    final height = getDryLayout(constraints).height;
    return distance + (height - _text.getDryLayout(textConstraints).height) / 2;
  }

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final ltr = _textDirection == TextDirection.ltr;
    final control = _control
      ..layout(
        BoxConstraints(
          maxWidth: width.isFinite ? _cap(width) : double.infinity,
          maxHeight: constraints.maxHeight,
        ),
        parentUsesSize: true,
      );
    final textWidth = _textWidth(width, control.size.width);
    final text = _text
      ..layout(
        textWidth.isFinite
            ? BoxConstraints.tightFor(width: textWidth)
            : const BoxConstraints(),
        parentUsesSize: true,
      );
    size = constraints.constrain(
      Size(
        width.isFinite ? width : text.size.width + _gap + control.size.width,
        math.max(text.size.height, control.size.height),
      ),
    );
    (text.parentData! as _TouchPairParentData).offset = Offset(
      ltr ? 0 : size.width - text.size.width,
      (size.height - text.size.height) / 2,
    );
    (control.parentData! as _TouchPairParentData).offset = Offset(
      ltr ? size.width - control.size.width : 0,
      (size.height - control.size.height) / 2,
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}

/// A phone slider row's label line: the label at the leading end and the
/// value at the trailing one while both fit on a line; a value too wide to
/// sit beside the label drops under it and keeps the trailing end, where a
/// [Wrap] would start a lone run at the leading one. A render object rather
/// than a [Wrap] for that placement, and rather than a [Row] because the
/// golden groups size a scenario by its intrinsics.
class _SliderLabelLine extends MultiChildRenderObjectWidget {
  /// Constructs the line: the label, then the value.
  // ignore: unnecessary_type_name_in_constructor
  const _SliderLabelLine({
    required this.spacing,
    required this.runSpacing,
    required this.textDirection,
    required super.children,
  });

  /// The gap between the label and the value on one line.
  final double spacing;

  /// The gap between the two lines a dropped value takes.
  final double runSpacing;

  /// Which visual end the label leads at: the value takes the other.
  final TextDirection textDirection;

  @override
  _RenderSliderLabelLine createRenderObject(BuildContext context) =>
      _RenderSliderLabelLine(spacing, runSpacing, textDirection);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSliderLabelLine renderObject,
  ) {
    renderObject
      ..spacing = spacing
      ..runSpacing = runSpacing
      ..textDirection = textDirection;
  }
}

class _SliderLabelLineParentData extends ContainerBoxParentData<RenderBox>;

class _RenderSliderLabelLine extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _SliderLabelLineParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _SliderLabelLineParentData> {
  /// Constructs the line.
  // ignore: unnecessary_type_name_in_constructor
  _RenderSliderLabelLine(this._spacing, this._runSpacing, this._textDirection);

  double _spacing;
  double _runSpacing;
  TextDirection _textDirection;

  double get spacing => _spacing;

  set spacing(double value) {
    if (value == _spacing) return;
    _spacing = value;
    markNeedsLayout();
  }

  double get runSpacing => _runSpacing;

  set runSpacing(double value) {
    if (value == _runSpacing) return;
    _runSpacing = value;
    markNeedsLayout();
  }

  TextDirection get textDirection => _textDirection;

  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _SliderLabelLineParentData) {
      child.parentData = _SliderLabelLineParentData();
    }
  }

  RenderBox get _name => firstChild!;

  RenderBox get _value => lastChild!;

  @override
  double computeMinIntrinsicWidth(double height) => math.max(
    _name.getMinIntrinsicWidth(height),
    _value.getMinIntrinsicWidth(height),
  );

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _name.getMaxIntrinsicWidth(height) +
      _spacing +
      _value.getMaxIntrinsicWidth(height);

  // Whether the value sits on the label's line at [width], as the Wrap put
  // its runs: the label's and the value's natural widths, the value no wider
  // than the line.
  bool _beside(double width) =>
      _name.getMaxIntrinsicWidth(double.infinity) +
          _spacing +
          math.min(_value.getMaxIntrinsicWidth(double.infinity), width) <=
      width;

  double _intrinsicHeight(double width, double Function(RenderBox, double) of) {
    if (!width.isFinite || _beside(width)) {
      return math.max(of(_name, width), of(_value, width));
    }
    return of(_name, width) + _runSpacing + of(_value, width);
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      _intrinsicHeight(width, (child, w) => child.getMinIntrinsicHeight(w));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _intrinsicHeight(width, (child, w) => child.getMaxIntrinsicHeight(w));

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final width = constraints.maxWidth;
    // A shrink-wrapping parent leaves no width to fill: the runs sit beside
    // each other at their natural size, as `performLayout` lays them there.
    if (!width.isFinite) {
      return constraints.constrain(
        Size(
          _name.getMaxIntrinsicWidth(double.infinity) +
              _spacing +
              _value.getMaxIntrinsicWidth(double.infinity),
          math.max(
            _name.getMaxIntrinsicHeight(double.infinity),
            _value.getMaxIntrinsicHeight(double.infinity),
          ),
        ),
      );
    }
    return constraints.constrain(
      Size(
        width,
        _intrinsicHeight(width, (child, w) => child.getMaxIntrinsicHeight(w)),
      ),
    );
  }

  // The line's baseline is its label's, at the place the layout put it, so a
  // baseline-aligned parent lines up on the setting's name.
  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    final name = _name;
    final distance = name.getDistanceToActualBaseline(baseline);
    if (distance == null) return null;
    return distance +
        (name.parentData! as _SliderLabelLineParentData).offset.dy;
  }

  @override
  double? computeDryBaseline(
    covariant BoxConstraints constraints,
    TextBaseline baseline,
  ) {
    final name = _name;
    final width = constraints.maxWidth;
    final nameBaseline = name.getDryBaseline(
      width.isFinite
          ? BoxConstraints(maxWidth: width, maxHeight: constraints.maxHeight)
          : BoxConstraints(maxHeight: constraints.maxHeight),
      baseline,
    );
    if (nameBaseline == null) return null;
    if (width.isFinite && !_beside(width)) return nameBaseline;
    final nameHeight = name.getMaxIntrinsicHeight(width);
    final height = math.max(nameHeight, _value.getMaxIntrinsicHeight(width));
    return nameBaseline + (height - nameHeight) / 2;
  }

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final name = _name;
    final value = _value;
    final ltr = _textDirection == TextDirection.ltr;
    // A shrink-wrapping parent leaves no width to fill: the runs sit beside
    // each other and the line is their width.
    if (!width.isFinite) {
      name.layout(constraints.loosen(), parentUsesSize: true);
      value.layout(constraints.loosen(), parentUsesSize: true);
      size = constraints.constrain(
        Size(
          name.size.width + _spacing + value.size.width,
          math.max(name.size.height, value.size.height),
        ),
      );
      (name.parentData! as _SliderLabelLineParentData).offset = Offset(
        ltr ? 0 : size.width - name.size.width,
        (size.height - name.size.height) / 2,
      );
      (value.parentData! as _SliderLabelLineParentData).offset = Offset(
        ltr ? size.width - value.size.width : 0,
        (size.height - value.size.height) / 2,
      );
      return;
    }
    value.layout(
      BoxConstraints(maxWidth: width, maxHeight: constraints.maxHeight),
      parentUsesSize: true,
    );
    name.layout(
      BoxConstraints(maxWidth: width, maxHeight: constraints.maxHeight),
      parentUsesSize: true,
    );
    final beside = name.size.width + _spacing + value.size.width <= width;
    final height = beside
        ? math.max(name.size.height, value.size.height)
        : name.size.height + _runSpacing + value.size.height;
    size = constraints.constrain(Size(width, height));
    (name.parentData! as _SliderLabelLineParentData).offset = Offset(
      ltr ? 0 : size.width - name.size.width,
      beside ? (size.height - name.size.height) / 2 : 0,
    );
    (value.parentData! as _SliderLabelLineParentData).offset = Offset(
      ltr ? size.width - value.size.width : 0,
      beside
          ? (size.height - value.size.height) / 2
          : name.size.height + _runSpacing,
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}
