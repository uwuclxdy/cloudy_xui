// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// CloudyCopyRow: a row of a block whose value is there to be copied, drawn as a
// fact of an info table. The whole row is one press, and its sign says how the
// copy went.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';

import 'package:cloudy_xui/src/copy_beat.dart';
import 'package:cloudy_xui/src/glued_text.dart';
import 'package:cloudy_xui/src/haptics.dart';
import 'package:cloudy_xui/src/info_table.dart' show CloudyFactLine;
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/widgets.dart';

/// A machine value at the end of its row, or under its name where it has no
/// room there, copied by a tap anywhere on the row: an address in the settings,
/// a commit.
///
/// ```dart
/// CloudyCopyRow(
///   'Address',
///   value: 'box.example.ts.net:8443',
///   onCopy: () => Clipboard.setData(
///     const ClipboardData(text: 'box.example.ts.net:8443'),
///   ),
/// )
/// ```
///
/// It stands in a `CloudyGroup` or a `CloudyBlock`. A value on its own, in the
/// middle of a text or a page, is a `CloudyCopyChip`.
class CloudyCopyRow extends StatefulWidget {
  /// The row of [value], named [label].
  const CloudyCopyRow(
    this.label, {
    required this.value,
    required this.onCopy,
    super.key,
    this.copyLabel = 'Copy',
  });

  /// What it is, sentence case.
  final String label;

  /// The value, in the letters of code. It breaks only after a dot.
  final String value;

  /// The clipboard write, as `CloudyCopyChip.onCopy`: the sign becomes a check,
  /// or an error sign when it throws. Null switches the row off.
  final FutureOr<void> Function()? onCopy;

  /// What a screen reader calls the press, before [label]; it says `Copied`
  /// once that is so.
  final String copyLabel;

  @override
  State<CloudyCopyRow> createState() => _CloudyCopyRowState();
}

class _CloudyCopyRowState extends State<CloudyCopyRow>
    with TickerProviderStateMixin {
  final CloudyCopyBeat _beat = CloudyCopyBeat(
    logName: 'cloudy_xui.CloudyCopyRow',
  );

  @override
  void dispose() {
    _beat.dispose();
    super.dispose();
  }

  void _copy() {
    cloudySelectionTick(context);
    _beat.copy(widget.onCopy);
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final on = widget.onCopy != null;
    final line = CloudyFactLine(
      widget.label,
      vsync: this,
      ink: on ? p.text3 : p.textDisabled,
      value: CloudyMachineValue(
        widget.value,
        color: on ? p.text : p.textDisabled,
        style: CloudyFactLine.machine,
      ),
    );
    return ListenableBuilder(
      listenable: _beat,
      child: line,
      builder: (context, line) => CloudyBlockRow.pressable(
        onPressed: on ? _copy : null,
        drawsIn: false,
        semanticLabel: _beat.state == CloudyCopyBeatState.rest
            ? '${widget.copyLabel} ${widget.label}'
            : _beat.label(widget.copyLabel),
        semanticValue: widget.value,
        child: Row(
          spacing: CloudySpace.beside,
          children: [
            Expanded(child: line!),
            IconTheme(
              data: IconThemeData(
                color: on ? p.text3 : p.textDisabled,
                size: CloudyControls.glyphInText,
              ),
              child: CloudyCopyGlyph(state: _beat.state),
            ),
          ],
        ),
      ),
    );
  }
}
