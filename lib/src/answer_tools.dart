// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// What can be done with an answer that is through: hear it, copy it.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';

import 'package:cloudy_xui/src/ask_ground.dart' show CloudyAskInk;
import 'package:cloudy_xui/src/copy_beat.dart';
import 'package:cloudy_xui/src/fade.dart' show CloudyPresence;
import 'package:cloudy_xui/src/haptics.dart' show cloudySelectionTick;
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/steps_now.dart';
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
///       readAloud: voice.state,
///       onReadAloud: () => voice.toggle(answer.plain),
///       onCopy: () => Clipboard.setData(ClipboardData(text: answer.plain)),
///     ),
///   ],
/// )
/// ```
///
/// Put it there from the start and let [shown] tell when the answer is
/// through: it holds its room all the while, so the buttons come in without
/// moving a word of what is read. In a `CloudyChatView` they come once a
/// `CloudyArrivingText` over them has written its last letter, however early
/// [shown] is true; a screen reader finds them at once. A button without a
/// callback is not there.
class CloudyAnswerTools extends StatefulWidget {
  /// Constructs the buttons.
  const CloudyAnswerTools({
    super.key,
    this.shown = true,
    this.readAloud = CloudyReadAloudState.silent,
    this.onReadAloud,
    this.onCopy,
    this.words = const CloudyAnswerWords(),
  });

  /// Whether the answer is through.
  final bool shown;

  /// How far the voice is.
  final CloudyReadAloudState readAloud;

  /// Starts the voice, and stops it while it gets ready or reads.
  final VoidCallback? onReadAloud;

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

  // The app says that the answer is through, and its last letters may still be
  // on their way in the chat round it.
  CloudyStepsNow? _now;
  bool _waits = false;

  bool get _writes => _now?.writesOver(context) ?? false;

  void _look() {
    if (_writes != _waits) setState(() {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final now = CloudyStepsNowScope.maybeOf(context);
    if (identical(now, _now)) return;
    _now?.removeListener(_look);
    _now = now?..addListener(_look);
  }

  @override
  void dispose() {
    _now?.removeListener(_look);
    _beat.dispose();
    super.dispose();
  }

  // Drawn as low as a line of words with a mark; the finger reaches further.
  static const Size _box = Size(CloudyControls.button, CloudyControls.inRow);

  // Its place is held; the button in it grows out of its middle. Whoever
  // listens has it as soon as the app shows it, as they have the words.
  Widget _place(Widget button) => SizedBox.fromSize(
    size: _box,
    child: CloudySwap(
      alignment: Alignment.center,
      grows: true,
      child: widget.shown
          ? CloudyPresence(
              here: !_waits,
              grows: true,
              said: true,
              child: button,
            )
          : null,
    ),
  );

  Widget _button(String label, Widget mark, VoidCallback onPressed) =>
      CloudyPressable(
        onPressed: onPressed,
        semanticLabel: label,
        // Clear of the one beside it.
        groundInset: const EdgeInsets.symmetric(
          horizontal: CloudySpace.loose / 2,
        ),
        child: SizedBox.fromSize(
          size: _box,
          child: Center(child: mark),
        ),
      );

  @override
  Widget build(BuildContext context) {
    _waits = _writes;
    final p = CloudyTokens.of(context).palette;
    final CloudyAnswerTools(:readAloud, :onReadAloud, :onCopy, :words) = widget;
    return IconTheme.merge(
      data: const IconThemeData(size: CloudyControls.glyphInText),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (onReadAloud != null)
            _place(
              _button(
                readAloud == CloudyReadAloudState.silent
                    ? words.read
                    : words.stop,
                CloudySwap(
                  inTurn: true,
                  alignment: Alignment.center,
                  state: readAloud == CloudyReadAloudState.reading,
                  grows: true,
                  focus: false,
                  child: switch (readAloud) {
                    // Getting ready, the voice has the colour it reads in and
                    // the light that runs through whatever is at work.
                    CloudyReadAloudState.silent ||
                    CloudyReadAloudState.loading => CloudyLightSweep(
                      active: readAloud == CloudyReadAloudState.loading,
                      child: CloudyAskInk(
                        color: readAloud == CloudyReadAloudState.loading
                            ? p.accentText
                            : p.text3,
                        says: readAloud,
                        child: const CloudyIcon(CloudyIcons.speaker),
                      ),
                    ),
                    CloudyReadAloudState.reading => IconTheme.merge(
                      data: IconThemeData(color: p.accentText),
                      child: const CloudyIcon(CloudyIcons.stop),
                    ),
                  },
                ),
                onReadAloud,
              ),
            ),
          if (onCopy != null)
            _place(
              ListenableBuilder(
                listenable: _beat,
                builder: (context, _) => _button(
                  _beat.label(words.copy),
                  CloudyCopyGlyph(
                    state: _beat.state,
                    tone: CloudyIconTone.quiet,
                  ),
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
