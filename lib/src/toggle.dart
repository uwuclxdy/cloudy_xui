// CloudyToggle: the toggle family (components.css "---- Toggle ----"): a
// `.toggle-wrap` of a `.toggle` track and an optional `.toggle-label`, the wrap
// one target. On iOS 26+ the track is Apple's UISwitch (native_control.dart).
import 'package:cloudy_xui/src/haptics.dart';
import 'package:cloudy_xui/src/native_control.dart';
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/spring.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The resolved costume for one state: the track fill and the knob colour.
typedef CloudyToggleColors = ({Color track, Color knob});

/// Resolves a toggle's (track, knob) for a state. Disabled moves the FILLS one
/// step quieter (`.toggle:disabled`: off surface3 -> surface2, on accent ->
/// accentQuiet) and the knob to text4 (the web comment measures it 3:1 against
/// both tracks). Enabled: off surface3 / on accent, knob text.
CloudyToggleColors cloudyToggleColors(
  CloudyPalette p, {
  required bool on,
  required bool disabled,
}) {
  if (disabled) {
    return (track: on ? p.accentQuiet : p.surface2, knob: p.text4);
  }
  return (track: on ? p.accent : p.surface3, knob: p.text);
}

/// One widget for the toggle family. A labelled toggle is a `.toggle-wrap`
/// whose whole row is the target; a label-less toggle names itself through
/// [semanticLabel] (the web's bare `.toggle` takes its `aria-label`).
class CloudyToggle extends StatefulWidget {
  /// Constructs a [CloudyToggle].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyToggle({
    required this.value,
    required this.onChanged,
    super.key,
    this.label,
    this.semanticLabel,
    this.focusNode,
    this.autofocus = false,
  }) : assert(
         label != null || semanticLabel != null,
         'CloudyToggle: an unlabelled toggle needs a semanticLabel',
       );

  /// The switch state: true = on.
  final bool value;

  /// Invoked with the toggled value on a tap, Enter, or Space. Null means
  /// disabled.
  final ValueChanged<bool>? onChanged;

  /// The optional visible label, sentence case, beside the track. A label
  /// longer than the width the toggle is given wraps, the track centred on
  /// the wrapped lines; straight in a `Row`, which gives its children no
  /// width limit, wrap the toggle in `Flexible` for that (`Expanded` would
  /// stretch it to the row).
  final String? label;

  /// The semantics label. Defaults to [label]; required for the bare form.
  final String? semanticLabel;

  /// The focus node the toggle wires keyboard activation onto. One is created
  /// and disposed when null.
  final FocusNode? focusNode;

  /// Whether the toggle requests focus on mount.
  final bool autofocus;

  @override
  State<CloudyToggle> createState() => _CloudyToggleState();
}

class _CloudyToggleState extends State<CloudyToggle> {
  late FocusNode _focusNode;

  bool get _enabled => widget.onChanged != null;

  @override
  void initState() {
    super.initState();
    _focusNode = widget.focusNode ?? FocusNode();
  }

  @override
  void didUpdateWidget(covariant CloudyToggle oldWidget) {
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
  Widget build(BuildContext context) => CloudyNativeSwitchover(
    builder: (context, {required native}) => native
        ? _AppleToggle(toggle: widget, focusNode: _focusNode)
        : _drawn(context),
  );

  Widget _drawn(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final coarse = cloudyToggleCoarse(context);
    return CloudyPress(
      onPressed: _enabled
          ? () => cloudyToggleFlip(
              context,
              widget.onChanged!,
              value: widget.value,
            )
          : null,
      focusNode: _focusNode,
      autofocus: widget.autofocus,
      semanticLabel: widget.semanticLabel ?? widget.label ?? '',
      // The web's press block names .btn and .tab-box only, so a switch gets no
      // jelly press; it announces its own state instead of a button role.
      squash: false,
      button: false,
      toggled: widget.value,
      builder:
          (context, {required hovered, required pressed, required focused}) {
            final track = CloudyToggleTrack(
              value: widget.value,
              enabled: _enabled,
              focused: focused,
            );
            final label = widget.label;
            if (label == null) return track;
            // A loose fit, as the web's anonymous flex item: a long label
            // wraps beside the track, a short one still hugs its text.
            final row = Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                track,
                const SizedBox(width: CloudySpace.s3),
                Flexible(
                  child: Text(
                    label,
                    style: CloudyType.base.copyWith(color: p.text2),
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
}

/// The toggle on iOS 26+: Apple's switch takes its own touches, and its own
/// Flutter node reads its label and state and flips it; the toggle keeps its
/// place in the focus order, the keys the drawn one answers, and its label
/// inside the drawn row's coarse 44px floor as the rest of the target.
class _AppleToggle extends StatefulWidget {
  /// Constructs the native toggle.
  // ignore: unnecessary_type_name_in_constructor
  const _AppleToggle({required this.toggle, required this.focusNode});

  final CloudyToggle toggle;
  final FocusNode focusNode;

  @override
  State<_AppleToggle> createState() => _AppleToggleState();
}

class _AppleToggleState extends State<_AppleToggle> {
  bool get _enabled => widget.toggle.onChanged != null;

  // The press container tracks its own ring on the drawn path.
  bool get _focused =>
      widget.focusNode.hasFocus &&
      FocusManager.instance.highlightMode == FocusHighlightMode.traditional;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addHighlightModeListener(_handleHighlightMode);
  }

  @override
  void dispose() {
    FocusManager.instance.removeHighlightModeListener(_handleHighlightMode);
    super.dispose();
  }

  void _handleHighlightMode(FocusHighlightMode mode) {
    if (mounted) setState(() {});
  }

  void _flip() => cloudyToggleFlip(
    context,
    widget.toggle.onChanged!,
    value: widget.toggle.value,
  );

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) =>
      cloudyActivationKey(event, takes: _enabled).apply(event, _flip);

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final toggle = widget.toggle;
    final label = toggle.label;
    final control = CloudyNativeControl<bool>(
      kind: CloudyNativeSwitch(
        value: toggle.value,
        enabled: _enabled,
        label: toggle.semanticLabel ?? label ?? '',
      ),
      // No Dart tick: Apple documents its switch playing its own haptic
      // (https://developer.apple.com/design/human-interface-guidelines/playing-haptics);
      // unmeasured on a device.
      onChanged: toggle.onChanged,
      focused: _focused,
    );
    return Focus(
      focusNode: widget.focusNode,
      autofocus: toggle.autofocus,
      canRequestFocus: _enabled,
      includeSemantics: false,
      onFocusChange: (_) => setState(() {}),
      onKeyEvent: _onKeyEvent,
      child: label == null
          ? control
          // A tap on the switch is Apple's: the platform view joins the
          // gesture arena first and wins it; a tap anywhere else in the row
          // flips through Dart.
          : GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTap: _enabled ? _flip : null,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: cloudyToggleCoarse(context)
                      ? CloudyControls.minTarget
                      : 0,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    control,
                    const SizedBox(width: CloudySpace.s3),
                    Flexible(
                      child: ExcludeSemantics(
                        child: Text(
                          label,
                          style: CloudyType.base.copyWith(color: p.text2),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

/// A switch the user flips through its own press: the selection tick, then
/// the next value. The toggle and a setting row's own switch both flip here.
void cloudyToggleFlip(
  BuildContext context,
  ValueChanged<bool> onChanged, {
  required bool value,
}) {
  cloudySelectionTick(context);
  onChanged(!value);
}

/// The web's coarse-pointer block (`@media (pointer: coarse)`): on iOS and
/// Android the track grows to 44x26 (its proportions kept) and the row carries
/// the 44px floor. Reads the theme's platform, as the button does.
bool cloudyToggleCoarse(BuildContext context) {
  final platform = Theme.of(context).platform;
  return platform == TargetPlatform.iOS || platform == TargetPlatform.android;
}

/// The switch's track and knob, drawn for a control that owns the press: the
/// toggle's own wrap, or a setting row that is one target. Internal: the
/// package exports the families, never this piece.
class CloudyToggleTrack extends StatelessWidget {
  /// Constructs a [CloudyToggleTrack].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyToggleTrack({
    required this.value,
    required this.enabled,
    required this.focused,
    super.key,
  });

  /// The switch state: true = on.
  final bool value;

  /// Whether the owning control can act; off steps the fills quieter.
  final bool enabled;

  /// Whether the owning control holds keyboard focus: the ring and keyline.
  final bool focused;

  // The track: 38x22 fine / 44x26 coarse, radius pill, the knob 16px fine /
  // 20px coarse at a 3px inset. The track colour rides --dur-tint / --ease, the
  // knob's slide --dur-near / --ease, on Android the fast spring (reduced
  // motion snaps the slide and keeps the track fade, the web's "fades stay,
  // transforms go").
  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final coarse = cloudyToggleCoarse(context);
    final reduce = cloudyReduceMotion(context);
    final colors = cloudyToggleColors(p, on: value, disabled: !enabled);
    final trackW = coarse ? 44.0 : 38.0;
    final trackH = coarse ? 26.0 : 22.0;
    final knob = coarse ? 20.0 : 16.0;
    final slide = cloudyMove(
      Theme.of(context).platform,
      CloudyMotion.near,
      CloudyMotion.standard,
    );
    final box = AnimatedContainerPreserved(
      key: const ValueKey('cloudyToggleTrack'),
      width: trackW,
      height: trackH,
      duration: CloudyMotion.tint,
      curve: CloudyMotion.standard,
      decoration: BoxDecoration(
        color: colors.track,
        borderRadius: CloudyRadii.pillAll,
      ),
      child: AnimatedAlignPreserved(
        alignment: value ? Alignment.centerRight : Alignment.centerLeft,
        duration: reduce ? Duration.zero : slide.duration,
        curve: slide.move,
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: Container(
            key: const ValueKey('cloudyToggleKnob'),
            width: knob,
            height: knob,
            decoration: BoxDecoration(
              color: colors.knob,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ),
    );
    return cloudyFocusRing(
      focused: focused,
      accent: p.accent,
      radius: CloudyRadii.pill,
      // The web's `box-shadow: 0 0 0 1px var(--bg)` separating an accent
      // track from the accent ring.
      keyline: p.bg,
      child: box,
    );
  }
}
