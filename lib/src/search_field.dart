// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySearchField: a CloudyInput with a magnifier at its start and a button
// that clears it at its end.
import 'package:cloudy_xui/src/fade.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/input.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/setting_row.dart' show CloudySettingControlScope;
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';

/// A field to search with, for any place: over a list, in a page's head or
/// foot, in a sheet.
///
/// ```dart
/// CloudySearchField(
///   placeholder: 'Search notes',
///   onChanged: (words) => setState(() => _words = words),
/// )
/// ```
///
/// Once it holds something a button at its end clears it; the field keeps its
/// focus and the keyboard. The app decides what is found.
class CloudySearchField extends StatefulWidget {
  /// Constructs a [CloudySearchField].
  // ignore: unnecessary_type_name_in_constructor
  const CloudySearchField({
    super.key,
    this.controller,
    this.focusNode,
    this.onChanged,
    this.onSubmitted,
    // PLACEHOLDER(copy)
    this.placeholder = 'Search',
    this.semanticLabel,
    // PLACEHOLDER(copy)
    this.clearLabel = 'Clear',
    this.autofocus = false,
    this.place,
    this.trailing,
  });

  /// The words. One is created and disposed when null.
  final TextEditingController? controller;

  /// The focus node. One is created and disposed when null.
  final FocusNode? focusNode;

  /// Runs with the words on every edit, and with none when they are cleared.
  final ValueChanged<String>? onChanged;

  /// Runs with the words on the keyboard's own search key.
  final ValueChanged<String>? onSubmitted;

  /// What stands in it while it is empty.
  final String placeholder;

  /// What a screen reader calls it; [placeholder] when null.
  final String? semanticLabel;

  /// What a screen reader calls the button that clears it.
  final String clearLabel;

  /// Whether it takes focus when it appears.
  final bool autofocus;

  /// See [CloudyInput.place].
  final CloudyInputPlace? place;

  /// A control after the clear button: a microphone.
  final Widget? trailing;

  @override
  State<CloudySearchField> createState() => _CloudySearchFieldState();
}

class _CloudySearchFieldState extends State<CloudySearchField> {
  late TextEditingController _words;
  late bool _holds;

  @override
  void initState() {
    super.initState();
    _words = widget.controller ?? TextEditingController();
    _words.addListener(_onWords);
    _holds = _words.text.isNotEmpty;
  }

  @override
  void didUpdateWidget(CloudySearchField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller == widget.controller) return;
    final words = _words.value;
    _words.removeListener(_onWords);
    if (oldWidget.controller == null) _words.dispose();
    _words = widget.controller ?? TextEditingController.fromValue(words);
    _words.addListener(_onWords);
    _holds = _words.text.isNotEmpty;
  }

  @override
  void dispose() {
    _words.removeListener(_onWords);
    if (widget.controller == null) _words.dispose();
    super.dispose();
  }

  void _onWords() {
    final holds = _words.text.isNotEmpty;
    if (holds != _holds) setState(() => _holds = holds);
  }

  void _clear() {
    _words.clear();
    widget.onChanged?.call('');
  }

  @override
  Widget build(BuildContext context) {
    final low =
        widget.place == CloudyInputPlace.inRow ||
        widget.place == null && CloudySettingControlScope.inSlot(context);
    final clear = CloudyPresence(
      here: _holds,
      child: CloudyPressable(
        onPressed: _holds ? _clear : null,
        semanticLabel: widget.clearLabel,
        corners: low ? CloudyRadii.allNested : CloudyRadii.allCell,
        groundInset: const EdgeInsets.all(CloudySpace.loose),
        child: SizedBox.square(
          dimension: low ? CloudyControls.inRow : CloudyControls.button,
          child: Center(
            child: IconTheme(
              data: IconThemeData(
                color: CloudyTokens.of(context).palette.text4,
                size: 16,
              ),
              child: const CloudyIcon(CloudyIcons.x),
            ),
          ),
        ),
      ),
    );
    final trailing = widget.trailing;
    return CloudyInput(
      controller: _words,
      focusNode: widget.focusNode,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      textInputAction: TextInputAction.search,
      placeholder: widget.placeholder,
      semanticLabel: widget.semanticLabel ?? widget.placeholder,
      autofocus: widget.autofocus,
      place: widget.place,
      leading: const CloudyIcon(CloudyIcons.search),
      trailing: trailing == null
          ? clear
          : Row(mainAxisSize: MainAxisSize.min, children: [clear, trailing]),
    );
  }
}
