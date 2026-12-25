// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The parts under the words of a dictation: the cross, the line of the voice,
// and the check. A dictation by itself sets them in a row; a typing box draws
// each of them in the place of the button it was. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/composer_paint.dart' show CloudyFadeBy;
import 'package:cloudy_xui/src/composer_sign.dart';
import 'package:cloudy_xui/src/control_paint.dart';
import 'package:cloudy_xui/src/dictation.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/haptics.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:cloudy_xui/src/voice_line.dart';
import 'package:cloudy_xui/src/words_light.dart';
import 'package:flutter/widgets.dart';

/// A button that ends a dictation.
enum CloudyDictationPress {
  /// The cross.
  drop,

  /// The check.
  keep,

  /// The arrow.
  send,
}

/// What the buttons of a dictation do now.
@immutable
class CloudyDictationHand {
  /// Reads [view], of which [pressed] was the last button and which stands in a
  /// draft when [drafted].
  const CloudyDictationHand(
    this.view, {
    required this.pressed,
    required this.drafted,
    required this.onPress,
  });

  /// The dictation.
  final CloudyDictation view;

  /// The button that ended it, as far as whoever holds this knows.
  final CloudyDictationPress? pressed;

  /// Whether there is a draft round the words.
  final bool drafted;

  /// Hears which button is pressed, before the app does.
  final ValueChanged<CloudyDictationPress> onPress;

  /// Whether [state] is one the microphone is open in, or on its way.
  static bool isOpen(CloudyDictationState state) =>
      state == CloudyDictationState.starting ||
      state == CloudyDictationState.listening;

  /// Whether it listens again at [now], having been over at [was].
  static bool isAnew(CloudyDictationState was, CloudyDictationState now) =>
      isOpen(now) && (!isOpen(was) || now == CloudyDictationState.starting);

  /// Whether it listens.
  bool get listens => isOpen(view.state);

  bool get _checking => view.state == CloudyDictationState.checking;

  /// Whether it says that the words are being put right: of those that are
  /// sent, until they leave.
  bool get checks =>
      _checking ||
      (view.state == CloudyDictationState.settled &&
          ending == CloudyDictationPress.send);

  /// What becomes of the words.
  CloudyDictationPress? get ending => endingOf(view, pressed);

  /// See [ending].
  static CloudyDictationPress? endingOf(
    CloudyDictation view,
    CloudyDictationPress? pressed,
  ) => switch (view.ending) {
    CloudyDictationEnd.keep => CloudyDictationPress.keep,
    CloudyDictationEnd.send => CloudyDictationPress.send,
    null => pressed,
  };

  /// Whether the arrow has something to send.
  bool get sendable => drafted || view.heard.trim().isNotEmpty;

  /// Whether [by] is the button that shows that the words are put right.
  bool busy(CloudyDictationPress by) => checks && ending == by;

  // Pressed again, the button that ended it does nothing.
  bool _takes(CloudyDictationPress by) => switch (by) {
    CloudyDictationPress.drop => true,
    CloudyDictationPress.keep => listens || (_turns && ending != by),
    CloudyDictationPress.send =>
      view.onSend != null &&
          ((listens && sendable) || (_turns && ending != by)),
  };

  bool get _turns => _checking && view.ending != null;

  /// What a press on [by] does; null while it takes none.
  VoidCallback? press(BuildContext context, CloudyDictationPress by) =>
      !_takes(by)
      ? null
      : () {
          cloudySelectionTick(context);
          onPress(by);
          switch (by) {
            case CloudyDictationPress.drop:
              view.onDrop();
            case CloudyDictationPress.keep:
              view.onKeep();
            case CloudyDictationPress.send:
              view.onSend!();
          }
        };
}

/// The cross.
class CloudyDictationCross extends StatelessWidget {
  /// Constructs the cross of [hand].
  const CloudyDictationCross(this.hand, {super.key, this.way});

  /// What it does.
  final CloudyDictationHand hand;

  /// How it comes out of another button's sign; null when it does not.
  final CloudySignTurn? way;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return CloudyPressable(
      onPressed: hand.press(context, CloudyDictationPress.drop),
      semanticLabel: hand.view.words.drop,
      child: SizedBox.square(
        dimension: CloudyControls.button,
        child: switch (way) {
          final way? => CloudyTurningSign(
            way: way,
            to: CloudyIcons.x,
            inks: (p.text, p.text),
            grounds: null,
            declared: p.declared,
          ),
          null => Center(child: _sign(CloudyIcons.x, p.text)),
        },
      ),
    );
  }
}

Widget _sign(CloudyIcons icon, Color ink) => IconTheme(
  data: IconThemeData(color: ink, size: CloudyControls.glyph),
  child: CloudyIcon(icon),
);

/// One of the two buttons that end it with the words.
class CloudyDictationTile extends StatefulWidget {
  /// The check.
  const CloudyDictationTile.keep(this.hand, {super.key, this.way})
    : by = CloudyDictationPress.keep;

  /// The arrow of a dictation that stands in no typing box.
  const CloudyDictationTile.send(this.hand, {super.key})
    : by = CloudyDictationPress.send,
      way = null;

  /// What it does.
  final CloudyDictationHand hand;

  /// Which one it is.
  final CloudyDictationPress by;

  /// See [CloudyDictationCross.way].
  final CloudySignTurn? way;

  @override
  State<CloudyDictationTile> createState() => _CloudyDictationTileState();
}

class _CloudyDictationTileState extends State<CloudyDictationTile> {
  // Whether the tile is all there. Until then its picture is drawn on its way;
  // from then on it is the press's own, which sinks and changes its tone.
  late bool _lies = _there;

  bool get _there => (widget.way?.turn.value ?? 1) >= 1;

  void _look() {
    if (_there != _lies) setState(() => _lies = _there);
  }

  @override
  void initState() {
    super.initState();
    widget.way?.turn.addListener(_look);
  }

  @override
  void didUpdateWidget(CloudyDictationTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    oldWidget.way?.turn.removeListener(_look);
    widget.way?.turn.addListener(_look);
    _lies = _there;
  }

  @override
  void dispose() {
    widget.way?.turn.removeListener(_look);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final CloudyDictationTile(:hand, :by) = widget;
    final keeps = by == CloudyDictationPress.keep;
    // With nothing to do yet it is quiet.
    final ready = keeps || hand.sendable;
    final quiet =
        (CloudyGround.maybeOf(context)?.fills(p) ??
                CloudyToneFills.of(CloudyTone.plain, p, nested: false))
            .up;
    final (fill, mark) = switch ((ready, keeps)) {
      (false, _) => (quiet, p.text4),
      (_, true) => (p.ink, p.onInk),
      (_, false) => (p.eye, p.inkOnEye),
    };
    final busy = hand.busy(by);
    return CloudyPressable(
      onPressed: hand.press(context, by),
      busy: busy,
      semanticLabel: keeps ? hand.view.words.keep : hand.view.words.send,
      fill: _lies ? fill : null,
      pressedFill: CloudyMix.tint(mark, 0.08, fill, p),
      child: switch (widget.way) {
        final way? when !_lies => CloudyTurningSign(
          way: way,
          to: CloudyIcons.check,
          inks: (p.text, mark),
          grounds: (quiet, fill),
          declared: p.declared,
        ),
        _ => CloudyToneFade(
          state: ready,
          tone: (fill: fill, ink: mark),
          corners: CloudyRadii.allNested,
          child: SizedBox.square(
            dimension: CloudyControls.button,
            child: Center(
              child: CloudyBusyMark(
                busy: busy,
                ink: mark,
                child: _sign(
                  keeps ? CloudyIcons.check : CloudyIcons.arrowUp,
                  mark,
                ),
              ),
            ),
          ),
        ),
      },
    );
  }
}

/// The line of the voice, and the few words that take its place.
class CloudyDictationLine extends StatelessWidget {
  /// Constructs the line of [hand].
  const CloudyDictationLine(this.hand, {super.key, this.turn});

  /// What it shows.
  final CloudyDictationHand hand;

  /// How far it is drawn out of the check; null for all of it.
  final CloudyGlide? turn;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final CloudyDictation(:level, :words, :note) = hand.view;
    final checks = hand.checks;
    final says = hand.listens ? note : null;
    final still = cloudyReduceMotion(context);
    final turn = this.turn;
    final said = CloudySwap(
      inTurn: true,
      alignment: Alignment.center,
      focus: false,
      child: says == null
          ? (checks ? _Checking(words.checking) : null)
          : Semantics(
              key: ValueKey(says),
              liveRegion: true,
              // A few words between the buttons: larger ones fill the room and
              // are never cut.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  says,
                  maxLines: 1,
                  style: CloudyType.note.copyWith(color: p.text4),
                ),
              ),
            ),
    );
    final line = CloudyFollow(
      // Settled, there is no more to hear and nothing more to say.
      to: hand.listens && says == null ? 0 : 1,
      moves: false,
      builder: (context, away) => Stack(
        alignment: Alignment.center,
        children: [
          CloudyVoiceLine(
            level: level,
            runs: hand.listens && (turn == null || turn.goal == 1),
            out: still ? null : turn,
            away: away,
          ),
          if (turn == null || still)
            said
          else
            CloudyFadeBy(glide: turn, over: const (0.5, 1), child: said),
        ],
      ),
    );
    return still && turn != null
        ? CloudyFadeBy(glide: turn, child: line)
        : line;
  }
}

/// What was heard is being put right: a light runs along the line the voice
/// drew, which is still. A screen reader hears [says].
class _Checking extends StatelessWidget {
  const _Checking(this.says);

  final String says;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    label: says,
    child: CloudyLightSweep(
      active: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: CloudyTokens.of(context).palette.text4.withValues(alpha: 0.4),
          borderRadius: CloudyRadii.pillAll,
        ),
        child: const SizedBox(width: 96, height: 3),
      ),
    ),
  );
}
