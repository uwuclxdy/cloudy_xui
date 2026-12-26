// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// CloudyCopyChip: a value that is there to be copied, on the tone code lies on.
// All of it is one press; its sign says how the copy went.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';

import 'package:cloudy_xui/src/copy_beat.dart';
import 'package:cloudy_xui/src/glued_text.dart';
import 'package:cloudy_xui/src/haptics.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart' show cloudySunkUp;
import 'package:flutter/widgets.dart';

/// A machine value (a host, a commit, a token) that a tap copies. [onCopy] is
/// the app's clipboard write; the chip shows how it went.
///
/// ```dart
/// CloudyCopyChip(value: 'box.example.ts.net:8443', onCopy: copyHost)
/// ```
///
/// The value breaks only after a dot, so an address reads piece by piece; a
/// piece wider than the line breaks inside itself and loses nothing. A value
/// with a name of its own, in the settings, is a `CloudyCopyRow`.
class CloudyCopyChip extends StatefulWidget {
  /// Constructs a [CloudyCopyChip].
  const CloudyCopyChip({
    required this.value,
    required this.onCopy,
    super.key,
    this.copyLabel = 'Copy',
  });

  /// The value the chip shows and a screen reader reads as the chip's value.
  final String value;

  /// The clipboard write, run once per press.
  ///
  /// The chip awaits a returned future and shows the outcome for
  /// [CloudyMotion.copied]: a check, which a screen reader hears as `Copied`,
  /// when the write returns or completes normally; an error sign and
  /// `Couldn't copy` when it throws or completes with an error. That error goes
  /// to the developer log, never to `FlutterError.onError`; a write that
  /// catches its own error reads as copied. A press while a write is pending
  /// runs nothing. Null disables the chip.
  ///
  /// ```dart
  /// CloudyCopyChip(
  ///   value: 'box.example.ts.net:8443',
  ///   onCopy: () => Clipboard.setData(
  ///     const ClipboardData(text: 'box.example.ts.net:8443'),
  ///   ),
  /// )
  /// ```
  final FutureOr<void> Function()? onCopy;

  /// The chip's accessible name, `Copy` by default; it reads `Copied` for
  /// the hold after a successful copy and `Couldn't copy` after a failed one.
  final String copyLabel;

  @override
  State<CloudyCopyChip> createState() => _CloudyCopyChipState();
}

class _CloudyCopyChipState extends State<CloudyCopyChip> {
  final CloudyCopyBeat _beat = CloudyCopyBeat(
    logName: 'cloudy_xui.CloudyCopyChip',
  );

  @override
  void dispose() {
    _beat.dispose();
    super.dispose();
  }

  void _press() {
    cloudySelectionTick(context);
    _beat.copy(widget.onCopy);
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final on = widget.onCopy != null;
    return ListenableBuilder(
      listenable: _beat,
      builder: (context, value) => CloudyPressable(
        onPressed: on ? _press : null,
        semanticLabel: _beat.label(widget.copyLabel),
        semanticValue: widget.value,
        fill: p.well,
        pressedFill: cloudySunkUp(context, p.well, p),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: CloudyControls.inRow),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: CloudySpace.inset,
              vertical: CloudySpace.line,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: CloudySpace.beside,
              children: [
                Flexible(child: value!),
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
        ),
      ),
      child: CloudyMachineValue(
        widget.value,
        color: on ? p.text2 : p.textDisabled,
      ),
    );
  }
}
