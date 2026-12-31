// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// CloudyCopyChip: a value that is there to be copied: a pill to press, in the
// letters of code. All of it is one press; its sign says how the copy went.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';

import 'package:cloudy_xui/src/copy_beat.dart';
import 'package:cloudy_xui/src/glued_text.dart';
import 'package:cloudy_xui/src/haptics.dart';
import 'package:cloudy_xui/src/letters.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/tag.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/widgets.dart';

/// The ground of a pill to press; of one that is off, half of it. Internal.
Color cloudyCopyChipGround(CloudyPalette p, {required bool on}) {
  final fill = cloudyTagColors(p, CloudyTagVariant.standard).fill;
  return on ? fill : fill.withValues(alpha: fill.a / 2);
}

/// A machine value (a host, a commit, a token) that a tap copies. [onCopy] is
/// the app's clipboard write; the chip shows how it went.
///
/// ```dart
/// CloudyCopyChip(value: 'box.example.ts.net:8443', onCopy: copyHost)
/// ```
///
/// The value breaks only after a dot, so an address reads piece by piece; a
/// piece wider than the line breaks inside itself and loses nothing. A value
/// with a name of its own, in the settings, is a `CloudyInfoRow(onCopy:)` of a
/// `CloudyInfoTable`.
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
    final fill = cloudyCopyChipGround(p, on: on);
    // The sign grows with the value it stands beside.
    final letters = CloudyType.codeLines.fontSize!;
    final glyph =
        CloudyControls.glyphInText *
        MediaQuery.textScalerOf(context).scale(letters) /
        letters;
    return ListenableBuilder(
      listenable: _beat,
      builder: (context, value) => CloudyPressable(
        onPressed: on ? _press : null,
        semanticLabel: _beat.label(widget.copyLabel),
        semanticValue: widget.value,
        fill: fill,
        // A pill while it is one line; one of several has the same corners.
        corners: CloudyRadii.allLoose,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: CloudyControls.pillPressed,
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              CloudySpace.inset,
              CloudySpace.nested,
              CloudySpace.beside,
              CloudySpace.nested,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: CloudySpace.beside,
              children: [
                Flexible(child: value!),
                IconTheme(
                  data: IconThemeData(
                    color: on ? p.text3 : p.textDisabled,
                    size: glyph,
                  ),
                  child: CloudyCopyGlyph(state: _beat.state),
                ),
              ],
            ),
          ),
        ),
      ),
      child: CloudyLetters(
        style: CloudyType.codeLines,
        child: CloudyMachineValue(
          widget.value,
          // Off it is still there to be read.
          color: on ? p.text : p.text4,
        ),
      ),
    );
  }
}
