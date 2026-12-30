// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyDictation: what a text field shows while somebody speaks into it. The
// words come up letter by letter where they will stay, a line moves with the
// voice, and three buttons end it. It writes nothing anywhere: the field under
// it keeps its draft untouched until the words are added. That and everything
// round it is in dictation_controller.dart; spoken_words.dart draws the words
// and voice_line.dart the line.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/composer_paint.dart' show CloudyFadeBy;
import 'package:cloudy_xui/src/control_paint.dart' show CloudyFollow;
import 'package:cloudy_xui/src/dictation_row.dart';
import 'package:cloudy_xui/src/field_box.dart' show CloudyTextLine;
import 'package:cloudy_xui/src/growing.dart';
import 'package:cloudy_xui/src/haptics.dart';
import 'package:cloudy_xui/src/list_end.dart';
import 'package:cloudy_xui/src/scroll_fade.dart';
import 'package:cloudy_xui/src/spoken_words.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// How far a dictation is.
enum CloudyDictationState {
  /// The microphone is being switched on.
  starting,

  /// It listens.
  listening,

  /// The person has finished and the words are being put right.
  checking,

  /// The words are right: they grow firm where they stand, for as long as
  /// [CloudyMotion.settled]. They are in the field by then, and the dictation
  /// goes.
  settled,
}

/// Which button ended a dictation.
enum CloudyDictationEnd {
  /// The check: the words stay in the field.
  keep,

  /// The arrow: they are sent.
  send,
}

/// The words of a [CloudyDictation], and of all that a
/// `CloudyDictationController` says round it.
@immutable
class CloudyDictationWords {
  /// Constructs the words.
  const CloudyDictationWords({
    // PLACEHOLDER(copy)
    this.speak = 'Speak now',
    // PLACEHOLDER(copy)
    this.checking = 'Correcting the text',
    // PLACEHOLDER(copy)
    this.keep = 'Done',
    // PLACEHOLDER(copy)
    this.drop = 'Discard',
    // PLACEHOLDER(copy)
    this.send = 'Send',
    // PLACEHOLDER(copy)
    this.microphone = 'Speak',
    // PLACEHOLDER(copy)
    this.silent = 'Nothing heard yet',
    // PLACEHOLDER(copy)
    this.tooQuiet = 'Too quiet to hear',
    // PLACEHOLDER(copy)
    this.refused = 'No permission to use the microphone.',
    // PLACEHOLDER(copy)
    this.allow = 'Allow',
    // PLACEHOLDER(copy)
    this.taken = 'Another app is using the microphone.',
    // PLACEHOLDER(copy)
    this.broken = 'The microphone did not start.',
    // PLACEHOLDER(copy)
    this.again = 'Try again',
    // PLACEHOLDER(copy)
    this.interrupted = 'Dictation was interrupted.',
    // PLACEHOLDER(copy)
    this.rested = 'Dictation stopped after a long silence.',
    // PLACEHOLDER(copy)
    this.goOn = 'Continue',
    // PLACEHOLDER(copy)
    this.dropped = 'Dictation discarded.',
    // PLACEHOLDER(copy)
    this.undo = 'Undo',
    // PLACEHOLDER(copy)
    this.models = 'Voice models',
    // PLACEHOLDER(copy)
    this.needsModel = 'Dictation needs a voice model. It runs on this phone.',
    // PLACEHOLDER(copy)
    this.modelReady = 'Voice model ready.',
    // PLACEHOLDER(copy)
    this.modelFailed = 'The voice model did not load.',
  });

  /// In place of the words while none have come.
  final String speak;

  /// In place of the line while they are put right.
  final String checking;

  /// What a screen reader calls the check.
  final String keep;

  /// What a screen reader calls the cross.
  final String drop;

  /// What a screen reader calls the arrow.
  final String send;

  /// What a screen reader calls the microphone.
  final String microphone;

  /// In place of the line when it has listened for a while and no sound came.
  final String silent;

  /// In place of the line when a voice is there and no word can be made out.
  final String tooQuiet;

  /// Over the box when the microphone may not be used, before [allow].
  final String refused;

  /// The word that asks for the microphone.
  final String allow;

  /// Over the box when another app holds the microphone, before [again].
  final String taken;

  /// Over the box when the microphone failed, before [again].
  final String broken;

  /// The word that tries once more.
  final String again;

  /// Over the box when something else ended the dictation, before [goOn].
  final String interrupted;

  /// Over the box when nothing was said for so long that it ended.
  final String rested;

  /// The word that listens again.
  final String goOn;

  /// Once the words were thrown away, before [undo].
  final String dropped;

  /// The word that brings them back.
  final String undo;

  /// Over the list of voice models.
  final String models;

  /// Under [models]: why the list is there.
  final String needsModel;

  /// Once a model is there and the box shows something else.
  final String modelReady;

  /// When a model did not load and the list is shut, before [again].
  final String modelFailed;
}

/// Somebody speaks, and this shows what is understood.
///
/// A typing box gets one from a `CloudyDictationController`, which also asks
/// for the microphone, keeps the words safe and offers them back. By itself it
/// only shows what it is given and says which button was pressed:
///
/// ```dart
/// CloudyDictation(
///   state: speech.state,
///   level: speech.level,
///   heard: speech.heard,
///   onDrop: speech.cancel,
///   onKeep: speech.finish,
/// )
/// ```
///
/// Lay it over or in place of a field: it draws no ground of its own. The app
/// records, understands and adds the words. An app that drops them keeps them
/// for an undo.
class CloudyDictation extends StatefulWidget {
  /// Constructs the view of a dictation.
  const CloudyDictation({
    required this.state,
    required this.level,
    required this.onKeep,
    required this.onDrop,
    super.key,
    this.heard = '',
    this.before,
    this.after = '',
    this.onSend,
    this.ending,
    this.note,
    this.onGone,
    this.words = const CloudyDictationWords(),
  });

  /// How far it is.
  final CloudyDictationState state;

  /// How loud the voice is now, 0 for a quiet room to 1. It may change as
  /// often as it likes: nothing is built for it. In a silence the line rests.
  final ValueListenable<double> level;

  /// What was understood so far. Earlier words may change as later ones come:
  /// the new ones cross with the old ones where they stand.
  final String heard;

  /// The draft the words are added to, shown before them; null takes that of
  /// the typing box around this.
  final String? before;

  /// The draft that goes on after them, when they are spoken into its middle.
  final String after;

  /// Ends it and keeps the words in the field.
  final VoidCallback onKeep;

  /// Ends it and throws the words away.
  final VoidCallback onDrop;

  /// Ends it and sends the words; null shows no arrow, and leaves that of a
  /// typing box quiet. It is quiet too, and takes no press, until there is a
  /// word to send.
  final VoidCallback? onSend;

  /// What becomes of the words once they are checked. Given, the other button
  /// still takes a press meanwhile, for a mind that changes; null knows it from
  /// the button pressed, and lets no other one be pressed.
  final CloudyDictationEnd? ending;

  /// A few words in place of the line: why nothing is understood. While the
  /// words are checked that says so by itself.
  final String? note;

  /// It has left the page while it was not over: the page is gone.
  final VoidCallback? onGone;

  /// Its words.
  final CloudyDictationWords words;

  @override
  State<CloudyDictation> createState() => _CloudyDictationState();
}

/// How long the words take to settle: [sent], they are on their way sooner.
/// Internal.
Duration cloudySettles({required bool sent}) =>
    CloudyMotion.settled * (sent ? 0.5 : 1);

/// The typing box around a dictation. In one a dictation shows its words alone:
/// the box draws the rest with its own buttons and gives the words the field's
/// place. Internal.
class CloudyDictationScope extends InheritedWidget {
  /// Tells the dictation in [child] about the box.
  const CloudyDictationScope({
    required this.before,
    required this.pressed,
    required this.leaves,
    required super.child,
    super.key,
  });

  /// The draft.
  final String before;

  /// The button that ended it.
  final CloudyDictationPress? pressed;

  /// Whether the field has its place back and shows the draft itself, as the
  /// box is on its way.
  final bool leaves;

  @override
  bool updateShouldNotify(CloudyDictationScope oldWidget) =>
      before != oldWidget.before ||
      pressed != oldWidget.pressed ||
      leaves != oldWidget.leaves;
}

class _CloudyDictationState extends State<CloudyDictation> {
  // Which button ended it, in no typing box.
  CloudyDictationPress? _pressed;

  // The box round it.
  CloudyDictationScope? _box;

  bool get _leaves => _box?.leaves ?? false;
  bool get _listens => CloudyDictationHand.isOpen(widget.state);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _box = context.dependOnInheritedWidgetOfExactType<CloudyDictationScope>();
  }

  @override
  void didUpdateWidget(CloudyDictation oldWidget) {
    super.didUpdateWidget(oldWidget);
    final (was, now) = (oldWidget.state, widget.state);
    if (was == now) return;
    if (now == CloudyDictationState.listening) cloudyStopImpact(context);
    if (CloudyDictationHand.isAnew(was, now)) _pressed = null;
  }

  @override
  void dispose() {
    if (!_leaves) widget.onGone?.call();
    super.dispose();
  }

  // As many lines as a field shows, on a small screen fewer.
  static const int _mostLines = 10;
  static const int _leastLines = 2;

  static int _linesOf(BuildContext context, double line) {
    final tall =
        MediaQuery.sizeOf(context).height -
        MediaQuery.viewInsetsOf(context).bottom -
        MediaQuery.paddingOf(context).vertical;
    return (tall / 2 / line).floor().clamp(_leastLines, _mostLines);
  }

  @override
  Widget build(BuildContext context) => TextFieldTapRegion(
    child: _box != null
        ? _said(context)
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  CloudySpace.inset,
                  CloudySpace.inset,
                  CloudySpace.inset,
                  CloudySpace.nested,
                ),
                child: _said(context),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  CloudySpace.nested,
                  0,
                  CloudySpace.nested,
                  CloudySpace.nested,
                ),
                child: _row(),
              ),
            ],
          ),
  );

  // ---- the words ----

  Widget _said(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final CloudyDictation(:state, :words) = widget;
    const style = CloudyType.reading;
    final line = CloudyTextLine.of(context, style).height;
    final before = widget.before ?? _box?.before ?? '';
    final pressed = _box == null ? _pressed : _box!.pressed;
    final sends =
        pressed != CloudyDictationPress.drop &&
        CloudyDictationHand.endingOf(widget, pressed) ==
            CloudyDictationPress.send;
    // As the box shuts, words that are not in its field are nowhere: they go.
    final heard = _leaves && state != CloudyDictationState.settled
        ? ''
        : widget.heard;
    final empty = '$before$heard${widget.after}'.trim().isEmpty;
    final room = Stack(
      children: [
        ClipRect(
          clipper: const _Beside(),
          child: CloudyScrollFade(
            axis: Axis.vertical,
            // Its end is what matters: the newest line stays in sight and a
            // finger pulls the older ones down.
            child: CloudyListEnds(
              ends: CloudyEnds.none,
              child: SingleChildScrollView(
                reverse: true,
                primary: false,
                clipBehavior: Clip.none,
                child: _Rising(
                  child: CloudySpokenWords(
                    before: before,
                    heard: heard,
                    after: widget.after,
                    phase: switch (state) {
                      CloudyDictationState.checking =>
                        CloudySpokenPhase.checked,
                      CloudyDictationState.settled => CloudySpokenPhase.settled,
                      _ => CloudySpokenPhase.heard,
                    },
                    level: widget.level,
                    caret: _listens && !_leaves,
                    lent: _leaves,
                    gone: _leaves && sends,
                    settles: cloudySettles(sent: sends),
                  ),
                ),
              ),
            ),
          ),
        ),
        // Beside the caret. In a typing box the box's own hint says it.
        if (_box == null)
          Positioned.directional(
            textDirection: Directionality.of(context),
            start: CloudySpace.between,
            end: 0,
            top: 0,
            child: CloudySpeakHint(
              here: empty && _listens,
              child: Semantics(
                // Said once it does listen.
                liveRegion: state == CloudyDictationState.listening,
                child: Text(
                  words.speak,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: style.copyWith(color: p.textDisabled),
                ),
              ),
            ),
          ),
      ],
    );
    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: line,
        // A hair less than the field takes, which would hold itself for closed
        // over them and go back to its first line.
        maxHeight: line * _linesOf(context, line) - 0.01,
      ),
      child: room,
    );
  }

  // ---- the row under them ----

  Widget _row() {
    final hand = CloudyDictationHand(
      widget,
      pressed: _pressed,
      drafted: '${widget.before ?? ''}${widget.after}'.trim().isNotEmpty,
      onPress: (by) => setState(() => _pressed = by),
    );
    return Row(
      spacing: CloudySpace.between,
      children: [
        CloudyDictationCross(hand),
        Expanded(child: CloudyDictationLine(hand)),
        CloudyDictationTile.keep(hand),
        if (widget.onSend != null) CloudyDictationTile.send(hand),
      ],
    );
  }
}

/// What stands in place of the words while none have come: gone before the
/// first letter takes its place. Internal.
class CloudySpeakHint extends StatelessWidget {
  /// Shows [child] while it is [here].
  const CloudySpeakHint({required this.here, required this.child, super.key});

  /// Whether there is no word yet.
  final bool here;

  /// The hint.
  final Widget child;

  @override
  Widget build(BuildContext context) => CloudyFollow(
    to: here ? 1 : 0,
    moves: false,
    builder: (context, shown) => CloudyFadeBy(
      glide: shown,
      over: here ? const (0.2, 0.7) : const (0.5, 1),
      child: child,
    ),
  );
}

/// The words' window with room at its sides, where the caret of a full line
/// stands.
class _Beside extends CustomClipper<Rect> {
  const _Beside();

  @override
  Rect getClip(Size size) => Rect.fromLTRB(
    -CloudySpace.between,
    0,
    size.width + CloudySpace.between,
    size.height,
  );

  @override
  bool shouldReclip(_Beside oldClipper) => false;
}

/// A height that follows its content, which hangs on its upper edge: the box
/// grows upward, so a new line comes out from under the ones over it as they
/// rise.
class _Rising extends StatefulWidget {
  const _Rising({required this.child});

  final Widget child;

  @override
  State<_Rising> createState() => _RisingState();
}

class _RisingState extends State<_Rising> with SingleTickerProviderStateMixin {
  late final CloudyGrowth _growth = CloudyGrowth(context: context, vsync: this);

  @override
  void dispose() {
    _growth.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _RisingBox(growth: _growth, child: widget.child);
}

class _RisingBox extends SingleChildRenderObjectWidget {
  const _RisingBox({required this.growth, required super.child});

  final CloudyGrowth growth;

  @override
  _RenderRising createRenderObject(BuildContext context) =>
      _RenderRising(growth);
}

class _RenderRising extends RenderShiftedBox {
  _RenderRising(this._growth) : super(null);

  final CloudyGrowth _growth;
  bool _placed = false;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _growth.join(this);
  }

  @override
  void detach() {
    _growth.leave(this);
    super.detach();
  }

  final LayerHandle<ClipRectLayer> _clip = LayerHandle<ClipRectLayer>();

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }

  @override
  void performLayout() {
    final child = this.child!
      ..layout(_inner(constraints), parentUsesSize: true);
    final full = child.size.height;
    if (!_placed) {
      _placed = true;
      _growth.land(full);
    } else if ((full - _growth.goal).abs() > precisionErrorTolerance) {
      _growth.send(full);
    }
    final tall = _growth.moving ? math.max<double>(0, _growth.extent) : full;
    size = constraints.constrain(Size(child.size.width, tall));
  }

  // As wide as there is room, whatever the words are: what leaves the last line
  // still shows in it.
  static BoxConstraints _inner(BoxConstraints constraints) =>
      constraints.copyWith(
        minWidth: constraints.hasBoundedWidth ? constraints.maxWidth : null,
        minHeight: 0,
      );

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrain(child!.getDryLayout(_inner(constraints)));

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child!.size.height <= size.height) {
      _clip.layer = null;
      return super.paint(context, offset);
    }
    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      // The caret of a full line stands beside it.
      const _Beside().getClip(size),
      super.paint,
      oldLayer: _clip.layer,
    );
  }
}
