// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The line at the end of a chat with a machine: Caret, and what he does now.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';

import 'package:cloudy_xui/src/caret.dart';
import 'package:cloudy_xui/src/caret_eye.dart';
import 'package:cloudy_xui/src/caret_pose.dart';
import 'package:cloudy_xui/src/mascot.dart'
    show CloudyMascot, CloudyMascotChoice;
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/steps_now.dart';
import 'package:cloudy_xui/src/steps_turn.dart';
import 'package:cloudy_xui/src/steps_values.dart' show cloudyGoesOn;
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/words.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Says what the one on the other side of a chat does now, with Caret in front:
/// the one cat of the page, who stands for it and its state.
///
/// ```dart
/// CloudyChatView(
///   itemCount: messages.length,
///   idAt: (i) => messages[i].id,
///   itemBuilder: (context, i) => messageRow(messages[i]),
///   below: CloudyNowLine(
///     mood: agent.works ? CloudyCaretMood.working : CloudyCaretMood.done,
///     words: agent.works ? 'Thinking' : null,
///   ),
/// )
/// ```
///
/// While a step of a `CloudySteps` in the same chat is at work, the line says
/// that step in place of [words], and a press opens it once it has something to
/// show. An app hands the step to the `CloudySteps` alone. While a question or
/// a request in the chat waits for the person, the line says that by itself;
/// the words for it are those of the `CloudyChatView`.
///
/// While an answer comes into a `CloudyArrivingText` of the chat, the line is
/// empty. Caret goes one of the [CloudyMascot.ways] and comes back round his
/// eye once the answer is through. His eye narrows and fades with the pace of
/// the words. Where no cursor shows he fades in place instead. A screen reader
/// hears from the line that an answer comes.
///
/// What goes on ends in three dots, which the line sets, and has a light
/// running through it; from three seconds on its time stands behind it. What
/// waits for the person has none of these.
///
/// Keep it there for as long as the chat has messages: he turns from one mood
/// into the next where he sits, and rests without words once nothing is left to
/// say. Set his mood in the moment something is sent, before anybody has
/// answered, so that the person sees that it was heard.
///
/// Give him words only for what he does and nothing else shows: none for what
/// the person sends. His mood says that, and [semanticLabel] a screen reader.
/// Where a `CloudyMascot` turns him off the line stands there without him.
class CloudyNowLine extends StatelessWidget {
  /// Constructs the line.
  const CloudyNowLine({
    super.key,
    this.mood = CloudyCaretMood.working,
    this.words,
    this.since,
    this.semanticLabel,
  });

  /// How he feels.
  final CloudyCaretMood mood;

  /// What he does while no step is at work, in a word or two and without dots:
  /// 'Thinking'. Null leaves him alone on the line.
  final String? words;

  /// When [words] began to hold, for an app that knows. Else the line counts
  /// from the moment it says them; beside a step it counts that step. The
  /// figure, `0:12`, comes after three seconds.
  final DateTime? since;

  /// What a screen reader says while there are no [words].
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) => CloudyNowRow(
    now: CloudyStepsNowScope.maybeOf(context),
    mood: CloudyMascotChoice.maybeOf(context)?.small ?? true ? mood : null,
    words: words,
    works: mood == CloudyCaretMood.working || mood == CloudyCaretMood.tool,
    since: since,
    semanticLabel: semanticLabel,
  );
}

/// The line itself, which a run of steps shows without Caret where no
/// [CloudyNowLine] stands under it. Internal.
class CloudyNowRow extends StatefulWidget {
  /// Constructs the line.
  const CloudyNowRow({
    required this.now,
    super.key,
    this.mood,
    this.words,
    this.works = false,
    this.since,
    this.semanticLabel,
  });

  /// The step at work; null outside a chat.
  final CloudyStepsNow? now;

  /// How Caret feels; null leaves him out.
  final CloudyCaretMood? mood;

  /// What it says while no step is at work.
  final String? words;

  /// Whether [words] name something at work.
  final bool works;

  /// See [CloudyNowLine.since].
  final DateTime? since;

  /// See [CloudyNowLine.semanticLabel].
  final String? semanticLabel;

  @override
  State<CloudyNowRow> createState() => _CloudyNowRowState();
}

/// What the line says at one time.
typedef _Said = ({
  // Another one takes the place of the line; with the same one it just changes.
  Object state,
  String words,
  bool goesOn,
  String? note,
  DateTime? since,
});

class _CloudyNowRowState extends State<CloudyNowRow> {
  // It goes on as it is while it becomes something to press.
  final GlobalKey _line = GlobalKey(debugLabel: 'CloudyNowRow line');

  CloudyStepNow? _step;
  _Said? _said;

  // What only a screen reader hears.
  String? _spoken;

  @override
  void initState() {
    super.initState();
    _join(widget.now);
    _take();
  }

  void _join(CloudyStepsNow? now) => now
    ?..join()
    ..addListener(_heard);

  void _leave(CloudyStepsNow? now) => now
    ?..leave()
    ..removeListener(_heard);

  void _heard() => setState(_take);

  // Counts the app's words where no chat does.
  late final CloudyStepsNow _clock = CloudyStepsNow();

  void _take() {
    final now = widget.now;
    final step = _step = now?.step;
    // Only a chat has words for it: the steps show no line of their own while
    // one of them just waits.
    final wordsOf = now?.wordsOf;
    final asks = step == null && wordsOf != null ? now!.says : null;
    // An answer that comes in is seen to be written: only a screen reader is
    // told, and what the app says here is over.
    final writes = asks == CloudyNowSays.writes;
    _spoken = writes ? wordsOf!(asks!) : null;
    final says = writes ? null : asks;
    // He may still hear how fast they come.
    final eye = now?.eye;
    final written = eye != null && (eye.isGone || eye.writer != null);
    final own = step == null && says == null && !written ? widget.words : null;
    // Only what somebody is at takes time.
    final since = (now ?? _clock).sinceOf(
      own == null || !widget.works ? null : cloudyWords(own),
    );
    _said = switch ((step, says)) {
      (final step?, _) => (
        state: (step.id, cloudyWords(step.words)),
        words: step.words,
        goesOn: true,
        note: step.note,
        since: step.since,
      ),
      (_, final says?) => (
        state: says,
        words: wordsOf!(says),
        goesOn: false,
        note: null,
        since: null,
      ),
      _ when own != null => (
        state: cloudyWords(own),
        words: own,
        goesOn: widget.works,
        note: null,
        since: widget.since ?? since,
      ),
      _ => null,
    };
  }

  @override
  void didUpdateWidget(CloudyNowRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.now, widget.now)) {
      _leave(oldWidget.now);
      _join(widget.now);
    }
    _take();
    // What an app tells the line goes with what it does to the rows.
    widget.now?.onChanged?.call();
  }

  @override
  void dispose() {
    _leave(widget.now);
    _clock.dispose();
    super.dispose();
  }

  // The step's note, and how long it has been going on.
  static Widget _after(_Said said, CloudyPalette p) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      CloudySwap(
        focus: false,
        room: CloudySwapRoom.widens,
        inTurn: true,
        state: switch (said.note) {
          null => null,
          final note => cloudyWords(note),
        },
        child: switch (said.note) {
          null => null,
          final note => CloudyClock(
            builder: (context, vsync) => CloudyWords(
              '  $note',
              vsync: vsync,
              glidesHeight: false,
              glidesWidth: true,
              maxLines: 1,
              softWrap: false,
              style: CloudyType.note.copyWith(color: p.text4),
            ),
          ),
        },
      ),
      _Since(said.since),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final step = _step;
    final said = _said;
    final mood = widget.mood;
    // As high without words as with them.
    final lineHigh =
        MediaQuery.textScalerOf(context).scale(CloudyType.reading.fontSize!) *
        CloudyType.reading.height!;
    final line = Padding(
      key: _line,
      padding: const EdgeInsets.symmetric(
        horizontal: CloudySpace.inset,
        vertical: CloudySpace.nested,
      ),
      child: SizedBox(
        height: lineHigh,
        child: Row(
          children: [
            if (mood != null)
              Padding(
                padding: const EdgeInsetsDirectional.only(
                  end: CloudySpace.between,
                ),
                child: CloudyCaret.writes(
                  mood: mood,
                  size: _cat,
                  eye: widget.now?.eye,
                ),
              ),
            Expanded(
              child: _Stays(
                eye: widget.now?.eye,
                child: CloudyTurningWords(
                  said == null
                      ? null
                      : said.goesOn
                      ? cloudyGoesOn(said.words)
                      : said.words,
                  state: said?.state,
                  light: said?.goesOn ?? false,
                  style: CloudyType.reading.copyWith(color: p.text2),
                  after: said == null ? null : _after(said, p),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    final label = step?.label ?? _spoken ?? said?.words ?? widget.semanticLabel;
    return Semantics(
      container: true,
      liveRegion: true,
      label: step?.onPressed == null ? label : null,
      child: step?.onPressed == null
          ? ExcludeSemantics(child: line)
          : CloudyPressable(
              id: step!.from,
              semanticLabel: label,
              corners: CloudyRadii.allLoose,
              // The line is two px lower than what is pressed in a row.
              groundInset: const EdgeInsets.fromLTRB(
                CloudySpace.loose,
                -1,
                CloudySpace.loose,
                -1,
              ),
              onPressed: () => _step?.onPressed?.call(),
              child: line,
            ),
    );
  }

  // As high as a line of the text above it.
  static const double _cat = 20;
}

/// Keeps the words of the line where they are on the screen while they go out
/// for an answer: the line itself makes room for it.
class _Stays extends SingleChildRenderObjectWidget {
  const _Stays({required this.eye, required super.child});

  final CloudyCaretEye? eye;

  @override
  _RenderStays createRenderObject(BuildContext context) => _RenderStays(eye);

  @override
  void updateRenderObject(BuildContext context, _RenderStays renderObject) =>
      renderObject.take(eye);
}

class _RenderStays extends RenderProxyBox {
  _RenderStays(this._eye);

  CloudyCaretEye? _eye;
  void take(CloudyCaretEye? eye) {
    if (identical(eye, _eye)) return;
    if (attached) {
      _eye?.goes.removeListener(markNeedsPaint);
      eye?.goes.addListener(markNeedsPaint);
    }
    _eye = eye;
  }

  // Where they stood when he set out.
  Offset? _stood;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _eye?.goes.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _eye?.goes.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  bool get isRepaintBoundary => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    // The outgoing words keep their height until the turn is over. After
    // that there is no line to hold in place while he finishes leaving.
    if (size.isEmpty) {
      _stood = null;
      return;
    }
    if (!(_eye?.goes.value ?? false)) {
      _stood = null;
      return super.paint(context, offset);
    }
    final stood = _stood ??= localToGlobal(Offset.zero);
    super.paint(context, offset + globalToLocal(stood));
  }
}

/// The seconds since a moment, counted while somebody can see them.
class _Since extends StatefulWidget {
  const _Since(this.since);

  final DateTime? since;

  @override
  State<_Since> createState() => _SinceState();
}

class _SinceState extends State<_Since> with TickerProviderStateMixin {
  Timer? _next;

  // What is over sooner needs no clock.
  static const Duration _soon = Duration(seconds: 3);

  Duration? get _gone => switch (widget.since) {
    final since? => DateTime.now().difference(since),
    null => null,
  };

  @override
  void didUpdateWidget(_Since oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.since == widget.since) return;
    _next?.cancel();
    _next = null;
  }

  @override
  void dispose() {
    _next?.cancel();
    super.dispose();
  }

  // The next whole second, or the first one that shows.
  void _wait(Duration? gone) {
    if (gone == null || !TickerMode.valuesOf(context).enabled) {
      _next?.cancel();
      _next = null;
      return;
    }
    if (_next?.isActive ?? false) return;
    final wait = gone < _soon
        ? _soon - gone
        : Duration(
            microseconds:
                Duration.microsecondsPerSecond -
                gone.inMicroseconds % Duration.microsecondsPerSecond,
          );
    _next = Timer(wait, () => setState(() {}));
  }

  @override
  Widget build(BuildContext context) {
    final gone = _gone;
    _wait(gone);
    final seconds = gone == null || gone < _soon ? null : gone.inSeconds;
    return CloudyWords(
      seconds == null
          ? null
          : '  ${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}',
      vsync: this,
      glidesHeight: false,
      maxLines: 1,
      softWrap: false,
      style: CloudyType.note.copyWith(
        color: CloudyTokens.of(context).palette.text4,
        fontFeatures: CloudyType.tnum,
      ),
    );
  }
}
