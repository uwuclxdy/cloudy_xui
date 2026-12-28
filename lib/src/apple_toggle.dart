// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The switch on iOS 26+: Apple's UISwitch (native_control.dart). Internal.
import 'package:cloudy_xui/src/haptics.dart';
import 'package:cloudy_xui/src/native_control.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/toggle.dart';
import 'package:flutter/widgets.dart';

/// The toggle on iOS 26+: Apple's switch takes its own touches, and its own
/// Flutter node reads its label and state and flips it; the toggle keeps its
/// place in the focus order and the keys the drawn one answers.
class CloudyAppleToggle extends StatefulWidget {
  /// Constructs the native toggle.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyAppleToggle({
    required this.toggle,
    required this.focusNode,
    super.key,
  });

  /// What it shows.
  final CloudyToggle toggle;

  /// The toggle's own.
  final FocusNode focusNode;

  @override
  State<CloudyAppleToggle> createState() => _CloudyAppleToggleState();
}

class _CloudyAppleToggleState extends State<CloudyAppleToggle> {
  // A busy switch keeps its stop and its keys, and flips nothing.
  bool get _enabled => widget.toggle.onChanged != null || widget.toggle.busy;

  bool get _live => widget.toggle.onChanged != null && !widget.toggle.busy;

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
      cloudyActivationKey(
        event,
        takes: _enabled,
      ).apply(event, _live ? _flip : null);

  @override
  Widget build(BuildContext context) {
    final toggle = widget.toggle;
    return Focus(
      focusNode: widget.focusNode,
      autofocus: toggle.autofocus,
      canRequestFocus: _enabled,
      includeSemantics: false,
      onFocusChange: (_) => setState(() {}),
      onKeyEvent: _onKeyEvent,
      child: CloudyNativeControl<bool>(
        kind: CloudyNativeSwitch(
          value: toggle.value,
          enabled: _enabled,
          busy: toggle.busy,
          label: toggle.semanticLabel,
        ),
        // No Dart tick: Apple documents its switch playing its own haptic
        // (https://developer.apple.com/design/human-interface-guidelines/playing-haptics);
        // unmeasured on a device. A flip native reports while busy reaches
        // no app callback, and the control is set back to [toggle]'s value.
        onChanged: _live ? toggle.onChanged : null,
        focused: _focused,
      ),
    );
  }
}

/// A switch the user flips through its own press: the selection tick, then
/// the next value. One [felt] already ticks no more.
void cloudyToggleFlip(
  BuildContext context,
  ValueChanged<bool> onChanged, {
  required bool value,
  bool felt = false,
}) {
  if (!felt) cloudySelectionTick(context);
  onChanged(!value);
}
