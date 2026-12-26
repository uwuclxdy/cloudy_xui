// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyUnsaved: the mark on a field whose words are not saved yet, which is
// also the way back to the saved ones.
import 'package:cloudy_xui/src/fade.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// The mark of a field that holds something else than what is saved. A press
/// puts the saved words back. It stands at a field's end:
///
/// ```dart
/// CloudyInput(
///   controller: limit,
///   variant: CloudyInputVariant.number,
///   trailing: CloudyUnsaved(controller: limit, saved: account.limit),
/// )
/// ```
///
/// It shows by itself while the words differ from [saved], and keeps its place
/// when it does not. When [saved] changes, as when another device saves, a
/// field nobody has changed takes the new words; what somebody has typed is
/// never overwritten.
class CloudyUnsaved extends StatefulWidget {
  /// Constructs a [CloudyUnsaved].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyUnsaved({
    required this.controller,
    required this.saved,
    super.key,
    this.onUndo,
    // PLACEHOLDER(copy)
    this.semanticLabel = 'Not saved. Undo',
  });

  /// The field's text, the one the field was given.
  final TextEditingController controller;

  /// What is saved.
  final String saved;

  /// Runs once the saved words are back. An edit the field itself did not
  /// make runs no `onChanged` there.
  final VoidCallback? onUndo;

  /// What a screen reader calls it: that the words are not saved, and what a
  /// press does.
  final String semanticLabel;

  @override
  State<CloudyUnsaved> createState() => _CloudyUnsavedState();
}

class _CloudyUnsavedState extends State<CloudyUnsaved> {
  // The last saved words the field held: a field that still holds them has
  // not been changed by anybody.
  String? _held;
  bool _differs = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onWords);
    _differs = widget.controller.text != widget.saved;
    if (!_differs) _held = widget.saved;
  }

  @override
  void didUpdateWidget(CloudyUnsaved oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onWords);
      widget.controller.addListener(_onWords);
      _held = null;
    }
    final words = widget.controller.text;
    if (words == widget.saved) {
      _held = words;
    } else if (words == _held) {
      // The field may be building now: it takes the words after the frame.
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (!mounted || widget.controller.text != _held) return;
        _put(widget.saved);
      });
      return;
    }
    _differs = words != widget.saved;
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onWords);
    super.dispose();
  }

  void _onWords() {
    final words = widget.controller.text;
    if (words == widget.saved) _held = words;
    final differs = words != widget.saved;
    if (differs != _differs) setState(() => _differs = differs);
  }

  void _put(String words) => widget.controller.value = TextEditingValue(
    text: words,
    selection: TextSelection.collapsed(offset: words.length),
  );

  void _undo() {
    _put(widget.saved);
    widget.onUndo?.call();
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return CloudyPresence(
      here: _differs,
      child: CloudyPressable(
        onPressed: _differs ? _undo : null,
        semanticLabel: widget.semanticLabel,
        groundInset: const EdgeInsets.all(CloudySpace.loose),
        child: Container(
          height: CloudyControls.inRow,
          // Clear of the round end of a box in a row.
          padding: const EdgeInsets.symmetric(horizontal: CloudySpace.inset),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: CloudySpace.line,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: p.warning,
                  shape: BoxShape.circle,
                ),
                child: const SizedBox.square(dimension: _dot),
              ),
              IconTheme(
                data: IconThemeData(color: p.text3, size: 16),
                child: const CloudyIcon(CloudyIcons.undo),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static const double _dot = 6;
}
