// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// Apple's side of CloudySelect: on iOS 26+ (Liquid Glass, Reduce Transparency
// or not) it is Apple's pop-up menu button, a `select` kind of the native
// control host (native_control.dart), its menu hanging off that UIButton
// itself.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/native_control.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/select.dart' show CloudySelect;
import 'package:cloudy_xui/src/setting_row.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The select on iOS 26+: Apple's button in its own platform view, the options
/// as data. It takes its own touches, draws its menu off itself and checks the
/// picked row, and its own Flutter node reads it and opens the menu; the select
/// keeps its one place in the focus order, and Enter, Space or ArrowDown on it
/// open Apple's menu. Internal.
class CloudyAppleSelect<T> extends StatefulWidget {
  /// Apple's button for [select], its keys on [focusNode].
  const CloudyAppleSelect({
    required this.select,
    required this.focusNode,
    super.key,
  });

  /// What it stands for.
  final CloudySelect<T> select;

  /// The select's one Tab stop.
  final FocusNode focusNode;

  @override
  State<CloudyAppleSelect<T>> createState() => _CloudyAppleSelectState<T>();
}

class _CloudyAppleSelectState<T> extends State<CloudyAppleSelect<T>> {
  final CloudyNativePrimaryAction _open = CloudyNativePrimaryAction();

  bool get _enabled => widget.select.onChanged != null;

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

  // Before the view exists a key is left to whatever else wants it, an
  // Enter or Space press with its repeats: only a kept press holds its key.
  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    // ArrowDown opens on its press, held as an Enter press is, so its
    // repeats never reach directional focus behind Apple's menu.
    if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
      return _enabled && event is KeyDownEvent && _open.run()
          ? CloudyKeyVerdict.fire.apply(event, null)
          : KeyEventResult.ignored;
    }
    final verdict = cloudyActivationKey(event, takes: _enabled);
    if (verdict == CloudyKeyVerdict.fire && !_open.run()) {
      return KeyEventResult.ignored;
    }
    return verdict.apply(event, null);
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final select = widget.select;
    final options = select.options;
    final picked = select.pickedIndex;
    // Apple's button always shows one of its rows. While none is picked that is
    // one more, over the others, which says so and takes no pick.
    final first = picked < 0 ? 1 : 0;
    // In a setting row the select keeps at least a 200px slot beside the text,
    // Apple's button at its own width at the row's end, as UIKit's own rows set
    // it; stacked or outside a row, at its own width at the start. One
    // structure either way, so crossing the 768 rule keeps Apple's button
    // rather than building a new one.
    final slot = CloudySettingControlScope.widthOf(context, 200);
    return ConstrainedBox(
      constraints: BoxConstraints(minWidth: slot ?? 0),
      child: Align(
        alignment: slot == null
            ? AlignmentDirectional.centerStart
            : AlignmentDirectional.centerEnd,
        widthFactor: 1,
        heightFactor: 1,
        // Disabled vetoes focus as an ancestor, so the app's own node keeps the
        // `canRequestFocus` the app gave it, read live.
        child: ExcludeFocus(
          excluding: !_enabled,
          child: Focus(
            focusNode: widget.focusNode,
            autofocus: select.autofocus,
            includeSemantics: false,
            onFocusChange: (_) => setState(() {}),
            onKeyEvent: _onKeyEvent,
            child: CloudyNativeControl<int>(
              kind: CloudyNativeSelect(
                options: [
                  if (first > 0) select.placeholder,
                  for (final option in options) option.label,
                ],
                optionsEnabled: [
                  if (first > 0) false,
                  for (final option in options) option.enabled,
                ],
                value: picked + first,
                enabled: _enabled,
                label: select.semanticLabel,
                // Apple's glass title keeps its label colour; invalid turns the
                // title and the chevrons the danger text a glass surface takes:
                // Apple's capsule is glass. Its ground stays native's, so the
                // token is read here and not through cloudyGlassPalette.
                invalid: select.error != null,
                tint: select.error != null ? p.glassDangerText : null,
              ),
              onChanged: _enabled
                  ? (row) => widget.select.onChanged?.call(
                      options[row - first].value,
                    )
                  : null,
              focused: _focused,
              primaryAction: _open,
            ),
          ),
        ),
      ),
    );
  }
}
