// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// What can be done with an answer that is through: hear it, copy it.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';

import 'package:cloudy_xui/src/ask_ground.dart' show CloudyAskInk;
import 'package:cloudy_xui/src/copy_beat.dart';
import 'package:cloudy_xui/src/haptics.dart' show cloudySelectionTick;
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/words_light.dart' show CloudyLightSweep;
import 'package:flutter/widgets.dart';

/// How far the voice of a [CloudyAnswerTools] is.
enum CloudyReadAloudState {
  /// It says nothing.
  silent,

  /// It gets ready for its first word.
  loading,

  /// It reads.
  reading,
}

/// The words a [CloudyAnswerTools] says to a screen reader.
@immutable
class CloudyAnswerWords {
  /// Constructs the words.
  const CloudyAnswerWords({
    // PLACEHOLDER(copy)
    this.read = 'Read aloud',
    // PLACEHOLDER(copy)
    this.stop = 'Stop reading',
    // PLACEHOLDER(copy)
    this.copy = 'Copy the answer',
  });

  /// The button that starts the voice.
  final String read;

  /// The same button while the voice gets ready or reads.
  final String stop;

  /// The button that copies.
  final String copy;
}

/// The buttons under an answer that is through: one reads it aloud, one copies
/// it.
///
/// ```dart
/// Row(
///   children: [
///     Expanded(child: CloudyNowLine(mood: agent.mood, words: agent.doing)),
///     CloudyAnswerTools(
///       shown: !agent.works,
///       aloud: voice.state,
///       onAloud: () => voice.toggle(answer.plain),
///       onCopy: () => Clipboard.setData(ClipboardData(text: answer.plain)),
///     ),
///   ],
/// )
/// ```
///
/// Put it there from the start and let [shown] tell when the answer is
/// through: it holds its room all the while, so the buttons come in without
/// moving a word of what is read. A button without a callback is not there.
class CloudyAnswerTools extends StatefulWidget {
  /// Constructs the buttons.
  const CloudyAnswerTools({
    super.key,
    this.shown = true,
    this.aloud = CloudyReadAloudState.silent,
    this.onAloud,
    this.onCopy,
    this.words = const CloudyAnswerWords(),
  });

  /// Whether the answer is through.
  final bool shown;

  /// How far the voice is.
  final CloudyReadAloudState aloud;

  /// Starts the voice, and stops it while it gets ready or reads.
  final VoidCallback? onAloud;

  /// The clipboard write, run once per press. The button shows how it went,
  /// as that of a `CloudyCodeBlock` does.
  final FutureOr<void> Function()? onCopy;

  /// The words a screen reader gets.
  final CloudyAnswerWords words;

  @override
  State<CloudyAnswerTools> createState() => _CloudyAnswerToolsState();
}

class _CloudyAnswerToolsState extends State<CloudyAnswerTools> {
  final CloudyCopyBeat _beat = CloudyCopyBeat(
    logName: 'cloudy_xui.CloudyAnswerTools',
  );

  @override
  void dispose() {
    _beat.dispose();
    super.dispose();
  }

  // Drawn as low as a line of words with a mark; the finger reaches further.
  static const Size _box = Size(CloudyControls.button, CloudyControls.inRow);
  static const EdgeInsets _reach = EdgeInsets.symmetric(
    horizontal: (CloudyControls.hit - CloudyControls.button) / 2,
    vertical: (CloudyControls.hit - CloudyControls.inRow) / 2,
  );

  // Its place is held; the button in it grows out of its middle.
  Widget _place(Widget? button) => SizedBox.fromSize(
    size: _box,
    child: CloudySwap(
      alignment: Alignment.center,
      grows: true,
      child: widget.shown ? button : null,
    ),
  );

  Widget _button(String label, Widget mark, VoidCallback onPressed) =>
      CloudyPressable(
        onPressed: onPressed,
        semanticLabel: label,
        touchBand: _reach,
        child: SizedBox.fromSize(
          size: _box,
          child: Center(child: mark),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final CloudyAnswerTools(:aloud, :onAloud, :onCopy, :words) = widget;
    return IconTheme.merge(
      data: IconThemeData(color: p.text3, size: CloudyControls.glyphInText),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (onAloud != null)
            _place(
              _button(
                aloud == CloudyReadAloudState.silent ? words.read : words.stop,
                CloudySwap(
                  inTurn: true,
                  alignment: Alignment.center,
                  state: aloud == CloudyReadAloudState.reading,
                  grows: true,
                  focus: false,
                  child: switch (aloud) {
                    // Getting ready, the voice has the colour it reads in and
                    // the light that runs through whatever is at work.
                    CloudyReadAloudState.silent ||
                    CloudyReadAloudState.loading => CloudyLightSweep(
                      active: aloud == CloudyReadAloudState.loading,
                      child: CloudyAskInk(
                        color: aloud == CloudyReadAloudState.loading
                            ? p.accentText
                            : p.text3,
                        says: aloud,
                        child: const CloudyIcon(CloudyIcons.speaker),
                      ),
                    ),
                    CloudyReadAloudState.reading => IconTheme.merge(
                      data: IconThemeData(color: p.accentText),
                      child: const CloudyIcon(CloudyIcons.stop),
                    ),
                  },
                ),
                onAloud,
              ),
            ),
          if (onCopy != null)
            _place(
              ListenableBuilder(
                listenable: _beat,
                builder: (context, _) => _button(
                  _beat.label(words.copy),
                  CloudyCopyGlyph(state: _beat.state),
                  () {
                    cloudySelectionTick(context);
                    _beat.copy(widget.onCopy);
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}
