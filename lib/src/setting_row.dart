// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySettingRow: a row of a block with a control in it. A switch row is one
// target and draws the switch itself (Apple's UISwitch on iOS 26+, which takes
// no touch of its own); a slider lies under its label; any other control
// stands at the row's end, or under the label where it has no room beside it.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/apple_toggle.dart' show cloudyToggleFlip;
import 'package:cloudy_xui/src/block.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/grown.dart' show CloudyPanelHost;
import 'package:cloudy_xui/src/native_control.dart';
import 'package:cloudy_xui/src/pair.dart';
import 'package:cloudy_xui/src/panel_rows.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/row.dart' show cloudyRowLeast;
import 'package:cloudy_xui/src/slider.dart';
import 'package:cloudy_xui/src/slider_value.dart';
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/toggle.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:cloudy_xui/src/words.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// One setting: a [label] over an optional [description], and with them
/// exactly one of the row's own switch ([value] and [onChanged]), a [slider]
/// or a [control].
///
/// ```dart
/// CloudyGroup(
///   'Scaling',
///   children: [
///     CloudySettingRow(
///       label: 'Add workers by itself',
///       description: 'When more than 100 jobs wait',
///       value: _scales,
///       onChanged: (on) => setState(() => _scales = on),
///     ),
///     CloudySettingRow(
///       label: 'At most',
///       slider: CloudySlider(value: _most, max: 20, onChanged: _setMost),
///     ),
///   ],
/// )
/// ```
///
/// It stands in a `CloudyGroup` or a `CloudyBlock`, or straight in a list.
///
/// A switch row is one target: a tap anywhere on it, Enter or Space flips the
/// switch, and a screen reader hears one switch that names both lines;
/// `onChanged: null` switches it off. A `CloudyToggle` given as [control] is
/// the same switch row: either the row or the switch can turn it off or busy.
///
/// A slider row draws the slider's value at the end of the label's line (its
/// [CloudySlider.showValue]) and the slider under both.
///
/// A [slider] or a [control] takes its own taps, and the row reads [enabled]
/// for its text; a slider that is off by itself ([CloudySlider.enabled]) reads
/// as a row that is off. While a text field in the row holds the keyboard the
/// row goes half a tone up, so it is plain which setting is being typed.
class CloudySettingRow extends StatefulWidget {
  /// A setting named [label].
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
         !busy || value != null || control is CloudyToggle,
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

  /// Hears the flipped value on a switch row. Null switches the row off,
  /// unless [busy].
  final ValueChanged<bool>? onChanged;

  /// The slider of a slider row. Its value, through its own
  /// [CloudySlider.format] and [CloudySlider.showValue], is drawn once, at the
  /// end of the label's line.
  final CloudySlider? slider;

  /// Any other control: a pick, a field, a button. It stands at the row's end
  /// at its own width while the label keeps its line or half the row; past
  /// that it goes under the label, still at the row's end, where a field, a
  /// code field and a select take the whole row.
  final Widget? control;

  /// Whether a [slider] or [control] row's control can act: off, the row's
  /// text goes pale and a [slider] is switched off with it. A [control] is the
  /// app's to switch off.
  final bool enabled;

  /// The focus node of a switch row; it makes its own when null.
  final FocusNode? focusNode;

  /// Whether a switch row takes focus when it appears.
  final bool autofocus;

  /// Whether a switch row's request is still running, as
  /// [CloudyToggle.busy]: a tap, Enter, Space and a screen reader's tap flip
  /// nothing, while the row keeps its Tab stop, its focus and its enabled
  /// look. A switch row's alone. Outranks a null [onChanged].
  final bool busy;

  @override
  State<CloudySettingRow> createState() => _CloudySettingRowState();
}

class _CloudySettingRowState extends State<CloudySettingRow>
    with TickerProviderStateMixin {
  final CloudySettingSlotContent _content = CloudySettingSlotContent();
  late final CloudySliderPlace _knob = CloudySliderPlace();
  final GlobalKey<CloudyToggleTrackState> _track = GlobalKey();

  @override
  void dispose() {
    _knob.dispose();
    _content.dispose();
    super.dispose();
  }

  bool get _enabled {
    if (widget.value != null) {
      // A busy switch row looks and reads enabled, as a busy button does.
      return widget.onChanged != null || widget.busy;
    }
    if (widget.control case final CloudyToggle toggle) {
      return widget.enabled &&
          (toggle.onChanged != null || toggle.busy || widget.busy);
    }
    return widget.enabled && (widget.slider?.enabled ?? true);
  }

  // The row's two lines with [end] at the end of them, in a part that keeps
  // [around] px over and under them.
  CloudyPair _line(
    CloudyPalette p, {
    required Widget? end,
    ValueGetter<CloudyUnder>? under,
    double underGap = CloudySpace.nested,
    double? around = 16,
    bool inPanel = false,
    bool spoken = true,
    bool moves = false,
  }) {
    final colour = _enabled ? p.text : p.textDisabled;
    final note = _enabled ? p.text4 : p.textDisabled;
    Widget said(Widget words) =>
        spoken ? words : ExcludeSemantics(child: words);
    return CloudyPair(
      row: (
        vsync: this,
        of: widget.label,
        colour: colour,
        least: inPanel
            ? CloudyPanelRoom.least(noted: widget.description != null)
            : around == null
            ? 0
            : cloudyRowLeast(noted: widget.description != null, around: around),
      ),
      text: said(
        Text(widget.label, style: CloudyType.row.copyWith(color: colour)),
      ),
      note: said(
        CloudyWords(
          widget.description,
          key: ValueKey(widget.label),
          vsync: this,
          style: CloudyType.note.copyWith(color: note),
        ),
      ),
      end: end,
      under: under,
      underGap: underGap,
      moves: moves,
    );
  }

  // Both lines, as the one node that stands for the row says them.
  String get _spoken => widget.description == null
      ? widget.label
      : '${widget.label}\n${widget.description}';

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final toggle = switch (widget.control) {
      final CloudyToggle toggle => toggle,
      _ => null,
    };
    if (widget.value != null || toggle != null) {
      return _switch(p, toggle: toggle);
    }
    final slider = widget.slider;
    return _Lit(
      lit: _content.typing,
      child: slider == null
          // A pick in it opens the whole row.
          ? CloudyPanelHost(corners: _cornersOf(context), child: _control(p))
          : _slider(p, slider),
    );
  }

  // A switch row, whether its switch is the row's own or a CloudyToggle
  // handed in as its control.
  Widget _switch(CloudyPalette p, {CloudyToggle? toggle}) {
    final value = toggle?.value ?? widget.value!;
    final onChanged = toggle?.onChanged ?? widget.onChanged;
    final busy = toggle == null
        ? widget.busy
        : widget.enabled && (toggle.busy || widget.busy);
    final inPanel = CloudyPanelRows.around(context) != null;
    return CloudyNativeSwitchover(
      builder: (context, {required native}) => CloudyBlockRow.pressable(
        onPressed: onChanged == null || !_enabled
            ? null
            : native
            ? () => cloudyToggleFlip(
                context,
                onChanged,
                value: value,
                felt: CloudyPanelRows.felt,
              )
            : () => _track.currentState!.flip(felt: CloudyPanelRows.felt),
        busy: busy,
        focusNode: widget.focusNode ?? toggle?.focusNode,
        autofocus: widget.autofocus || (toggle?.autofocus ?? false),
        semanticLabel: _spoken,
        toggled: value,
        listed: (
          what: widget.key ?? widget.label,
          noted: widget.description != null,
          leads: false,
        ),
        child: _line(
          p,
          inPanel: inPanel,
          under: () => CloudyUnder.end,
          // Apple's switch shows the row's state; the row stays the one
          // target and the one thing a screen reader meets, so the switch
          // takes no touch of its own.
          end: native
              ? IgnorePointer(
                  child: CloudyNativeControl<bool>(
                    kind: CloudyNativeSwitch(
                      value: value,
                      enabled: _enabled,
                      busy: busy,
                      label: _spoken,
                    ),
                    onChanged: null,
                  ),
                )
              : CloudyToggleTrack(
                  key: _track,
                  value: value,
                  enabled: _enabled,
                  focused: false,
                  busy: busy,
                  onChanged: _enabled ? onChanged : null,
                ),
        ),
      ),
    );
  }

  Widget _slider(CloudyPalette p, CloudySlider slider) {
    return CloudyBlockRow(
      padding: const EdgeInsets.fromLTRB(
        CloudySpace.inset,
        8,
        CloudySpace.inset,
        0,
      ),
      child: CloudyPanelRows.beside(
        context,
        leads: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // The slider's own node says both lines and the value.
            _line(
              p,
              around: null,
              spoken: false,
              underGap: 2,
              under: () => CloudyUnder.end,
              end: !slider.showValue
                  ? null
                  : CloudySliderValue(
                      slider: slider,
                      place: _knob,
                      textKey: const ValueKey('cloudySettingValue'),
                      style: CloudyType.note.copyWith(
                        color: _enabled ? p.text4 : p.textDisabled,
                        fontFeatures: CloudyType.tnum,
                      ),
                    ),
            ),
            const SizedBox(height: 4),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: CloudyControls.hit),
              child: Center(
                heightFactor: 1,
                child: CloudySettingControlScope(
                  beside: false,
                  content: _content,
                  child: CloudySliderRowScope(
                    name: _spoken,
                    drawsValue: true,
                    enabled: widget.enabled,
                    place: _knob,
                    child: slider,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _control(CloudyPalette p) => CloudyBlockRow(
    padding: const EdgeInsetsDirectional.fromSTEB(
      CloudySpace.inset,
      CloudySpace.nested,
      CloudySpace.nested,
      CloudySpace.nested,
    ),
    child: CloudyPanelRows.beside(
      context,
      leads: false,
      child: CloudySwap(
        room: CloudySwapRoom.glides,
        late: false,
        child: _line(
          p,
          around: 2 * CloudySpace.nested,
          under: () => _content.stacks ? CloudyUnder.full : CloudyUnder.end,
          moves: true,
          end: CloudySettingControlScope(
            beside: true,
            content: _content,
            child: widget.control!,
          ),
        ),
      ),
    ),
  );
}

// The corners of the row at [context]: those of its place in the block.
BorderRadius _cornersOf(BuildContext context) {
  final slot = CloudySlot.maybeOf(context);
  final inside = slot == null
      ? CloudyGround.maybeOf(context) != null
      : slot.nested || slot.inTray;
  final round = inside ? CloudyRadii.nested : CloudyRadii.block;
  return BorderRadius.vertical(
    top: Radius.circular(slot?.first ?? true ? round : 0),
    bottom: Radius.circular(slot?.last ?? true ? round : 0),
  );
}

/// Lifts a row by half a tone while [lit]: a veil over all of it, in its
/// place's corners.
class _Lit extends StatefulWidget {
  const _Lit({required this.lit, required this.child});

  final ValueListenable<bool> lit;
  final Widget child;

  @override
  State<_Lit> createState() => _LitState();
}

class _LitState extends State<_Lit> with SingleTickerProviderStateMixin {
  late final CloudyGlide _share = CloudyGlide(
    vsync: this,
    value: widget.lit.value ? 1 : 0,
  );

  @override
  void initState() {
    super.initState();
    widget.lit.addListener(_changed);
  }

  @override
  void dispose() {
    widget.lit.removeListener(_changed);
    _share.dispose();
    super.dispose();
  }

  // A field joins and leaves the row while the tree builds.
  void _changed() {
    final binding = SchedulerBinding.instance;
    if (binding.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      binding.addPostFrameCallback((_) => _go());
    } else {
      _go();
    }
  }

  void _go() {
    if (!mounted) return;
    _share.go(context, widget.lit.value ? 1 : 0, moves: false);
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return CustomPaint(
      foregroundPainter: _LitPainter(
        _share,
        p.ink.withValues(alpha: _tone),
        _cornersOf(context),
      ),
      child: widget.child,
    );
  }

  // Half of the tenth a status tone takes under a finger.
  static const double _tone = 0.05;
}

class _LitPainter extends CustomPainter {
  const _LitPainter(this.share, this.colour, this.corners)
    : super(repaint: share);

  final ValueListenable<double> share;
  final Color colour;
  final BorderRadius corners;

  @override
  void paint(Canvas canvas, Size size) {
    final alpha = colour.a * share.value.clamp(0.0, 1.0);
    if (alpha == 0) return;
    canvas.drawRRect(
      corners.toRRect(Offset.zero & size),
      Paint()..color = colour.withValues(alpha: alpha),
    );
  }

  @override
  bool shouldRepaint(_LitPainter oldDelegate) =>
      oldDelegate.colour != colour || oldDelegate.corners != corners;

  @override
  bool hitTest(Offset position) => false;
}

/// A setting row's control slot. An input and a select read it themselves, so
/// a wrapper an app puts round either keeps the rule. Internal: the package
/// exports the families, never this scope.
class CloudySettingControlScope extends InheritedWidget {
  /// Constructs a [CloudySettingControlScope].
  const CloudySettingControlScope({
    required this.beside,
    required super.child,
    super.key,
    this.content,
  });

  /// Whether the control may stand beside the row's text; a slider lies under
  /// it.
  final bool beside;

  /// What the slot's controls join it as ([CloudySettingSlotContent]).
  final CloudySettingSlotContent? content;

  /// [width] in a row's control slot, null anywhere else: how wide a control
  /// with no width of its own stands beside the text. Under it the row hands
  /// such a control the whole width, which outranks this one.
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
/// whether one of them fills the row once it stands under the label, and
/// whether a text field among them holds the keyboard. Internal.
class CloudySettingSlotContent {
  final Set<Object> _wide = {};
  final Set<Object> _typists = {};
  final ValueNotifier<bool> _typing = ValueNotifier(false);

  /// Whether a text field in the slot holds the keyboard focus.
  ValueListenable<bool> get typing => _typing;

  /// Whether a control in the slot fills the row once it stands under the
  /// label.
  bool get stacks => _wide.isNotEmpty;

  void _join(Object token, {required bool wide, required bool typing}) {
    wide ? _wide.add(token) : _wide.remove(token);
    typing ? _typists.add(token) : _typists.remove(token);
    _typing.value = _typists.isNotEmpty;
  }

  /// Lets go of its listeners.
  void dispose() => _typing.dispose();
}

/// Joins the control [token] at [context] to the slot of the row that holds
/// it: as one that fills the row under the label ([wide]), and as a text field
/// holding the keyboard focus ([typing]). It leaves the slot it joined before
/// ([joined]); returns the slot it joined, null outside a row or inside an
/// [OverlayPortal]'s overlay child opened from one. Its owner calls it
/// whenever any of them may change and leaves through [cloudyLeaveSlot] in
/// `deactivate`. [nativeWidth] is what native measured for a control: the row
/// reads it off the control's own layout. Internal.
CloudySettingSlotContent? cloudyJoinSlot(
  BuildContext context,
  Object token,
  CloudySettingSlotContent? joined, {
  bool wide = false,
  double? nativeWidth,
  bool typing = false,
}) {
  CloudySettingSlotContent? slot;
  // An overlay child (a menu, a select's panel opened from the
  // slot) inherits the row's scope from where its portal sits: it is no
  // row's own. The portal element holds two children, the regular one with
  // no slot and the overlay child slotted at its overlay location.
  var below = context as Element;
  Element? twoBelow;
  context.visitAncestorElements((element) {
    final widget = element.widget;
    if (widget is CloudySettingControlScope) {
      slot = widget.content;
      return false;
    }
    if (widget is OverlayPortal && twoBelow?.slot != null) return false;
    twoBelow = below;
    below = element;
    return true;
  });
  if (!identical(slot, joined)) cloudyLeaveSlot(token, joined);
  slot?._join(token, wide: wide, typing: typing);
  return slot;
}

/// Takes the control [token] out of the slot it [joined]. Called from
/// `deactivate`. Internal.
void cloudyLeaveSlot(Object token, CloudySettingSlotContent? joined) =>
    joined?._join(token, wide: false, typing: false);
