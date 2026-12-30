// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyMessage: the block of what somebody wrote. CloudyChatDivider: the line
// between two messages.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/src/chat_view.dart' show CloudyChatNote;
import 'package:cloudy_xui/src/code_selection.dart' show cloudyCopiesDrawn;
import 'package:cloudy_xui/src/endless.dart';
import 'package:cloudy_xui/src/exact_signs.dart' show cloudyDrawnCode;
import 'package:cloudy_xui/src/fade.dart';
import 'package:cloudy_xui/src/flight.dart'
    show
        CloudyFlightBeside,
        CloudyFlightCorner,
        CloudyFlightGround,
        CloudyFlightNews,
        CloudyFlightWords;
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/keeper.dart' show CloudyRests;
import 'package:cloudy_xui/src/last_seen.dart';
import 'package:cloudy_xui/src/marks.dart' show CloudyMarkable;
import 'package:cloudy_xui/src/oklab.dart';
import 'package:cloudy_xui/src/plain_marks.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/state_mark.dart';
import 'package:cloudy_xui/src/steps_now.dart'
    show cloudyChatRowIdOf, cloudyChatRowOf;
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:cloudy_xui/src/typing_bubble.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Who wrote a message.
enum CloudyMessageSide {
  /// The person holding the phone: it stands at the end side.
  own,

  /// Somebody else: it stands at the start side, on the tone of a block.
  other,
}

/// How far a message has come. It is seen, not read: no state writes a word.
enum CloudyMessageState {
  /// On its way: faded. After [CloudyMotion.sending] it breathes slowly, or
  /// under reduced motion wears three small dots at its corner.
  sending,

  /// Waiting for its turn, or for a connection: faded, with a small clock at
  /// its corner.
  queued,

  /// Taken: it fills to full strength in one move.
  sent,

  /// Arrived on the other side, which has not read it yet: it stands as one
  /// that was [sent], and a screen reader says so.
  delivered,

  /// Read by the other side. Under one's own a blue check is written; in a
  /// `CloudyChatView` only the last one that was read wears it, so an app may
  /// give this to all that were.
  seen,

  /// Not taken: it stays faded, with a red mark beside it, the button of
  /// [CloudyMessage.onSendAgain] and the [CloudyMessage.reason].
  failed,
}

/// What a screen reader says of a message's state.
@immutable
class CloudyMessageWords {
  /// Constructs the words.
  const CloudyMessageWords({
    // PLACEHOLDER(copy)
    this.sending = 'Sending',
    // PLACEHOLDER(copy)
    this.queued = 'Queued',
    // PLACEHOLDER(copy)
    this.delivered = 'Delivered',
    // PLACEHOLDER(copy)
    this.seen = 'Seen',
    // PLACEHOLDER(copy)
    this.failed = 'Not sent',
    // PLACEHOLDER(copy)
    this.sendAgain = 'Send again',
  });

  /// Of one on its way.
  final String sending;

  /// Of one that waits.
  final String queued;

  /// Of one that has arrived and was not read yet.
  final String delivered;

  /// Of one that was read.
  final String seen;

  /// Of one that was not taken.
  final String failed;

  /// The button that sends one again, which shows no word.
  final String sendAgain;

  String? _of(CloudyMessageState state) => switch (state) {
    CloudyMessageState.sending => sending,
    CloudyMessageState.queued => queued,
    CloudyMessageState.sent => null,
    CloudyMessageState.delivered => delivered,
    CloudyMessageState.seen => seen,
    CloudyMessageState.failed => failed,
  };
}

/// What somebody wrote, as a block at their side of the chat.
///
/// ```dart
/// CloudyMessage(
///   text: message.text,
///   state: message.state,
///   reason: message.refusal,
///   onSendAgain: () => send(message),
/// )
/// ```
///
/// Its [state] shows in how strong it stands, in a small sign at its corner,
/// under it and beside it. None of them moves a word or another message; only a
/// [reason] takes a line, and in a chat the check a little room where nothing
/// stands [below].
///
/// A machine's answer that fills the page is no message: it stands in the chat
/// as plain text.
class CloudyMessage extends StatefulWidget {
  /// A message holding [text] or [child].
  const CloudyMessage({
    super.key,
    this.text,
    this.child,
    this.side = CloudyMessageSide.own,
    this.state = CloudyMessageState.sent,
    this.reason,
    this.onSendAgain,
    this.action,
    this.attachments = const [],
    this.above,
    this.below,
    this.code = false,
    this.joinsAbove = false,
    this.joinsBelow = false,
    this.words = const CloudyMessageWords(),
  }) : assert(
         text == null || child == null,
         'CloudyMessage: give it a text or a child, not both',
       );

  /// Its words. With neither [text] nor [child] only its [attachments] show.
  final String? text;

  /// Its content where words alone are not enough.
  final Widget? child;

  /// Who wrote it.
  final CloudyMessageSide side;

  /// How far it has come.
  final CloudyMessageState state;

  /// One short line under it, for what no sign can say: why it was not taken,
  /// red with [CloudyMessageState.failed].
  final String? reason;

  /// Sends it once more: the round button beside one that
  /// [CloudyMessageState.failed]. Null shows none.
  final VoidCallback? onSendAgain;

  /// Another way out, under [reason]: one button. [onSendAgain] has its own.
  final Widget? action;

  /// Files and pictures over it, at its side.
  final List<Widget> attachments;

  /// What stands over it: a name.
  final Widget? above;

  /// What stands under it: a time.
  final Widget? below;

  /// Whether [text] is a command: it wears the code face, its first word the
  /// accent.
  final bool code;

  /// Whether the message over it is by the same person and belongs to it.
  final bool joinsAbove;

  /// Whether the message under it is by the same person and belongs to it.
  final bool joinsBelow;

  /// What a screen reader says of [state], which shows none of it.
  final CloudyMessageWords words;

  @override
  State<CloudyMessage> createState() => _CloudyMessageState();
}

enum _Place { above, reason, action, below }

class _CloudyMessageState extends State<CloudyMessage>
    with TickerProviderStateMixin {
  final CloudyPlaces _fold = CloudyPlaces();

  // The palest it stands, at which its words still have 4.5:1 on it. A file's
  // note is quieter than a message's words and bears less.
  static const double _faded = 0.62;
  static const double _fadedFiles = 0.8;

  // How strong it stands: 0 faded, 1 whole.
  late final CloudyGlide _strong;
  final _Breath _breath = _Breath();
  bool _stuck = false;
  Timer? _slow;

  // The chat it stands in, and which of its rows it is.
  CloudyLastSeen? _chat;
  Object? _row;

  // Whether it has come far enough to wear the check one day.
  bool _arrives = false;

  bool get _own => widget.side == CloudyMessageSide.own;
  bool get _isSeen => _own && widget.state == CloudyMessageState.seen;

  // Whether it wears the check. Those that stand there hear of a change all in
  // the same frame, so the check goes from one to the other in one move.
  bool _checked = false;
  bool get _isLast => _isSeen && (_chat == null || _chat!.last == _row);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final row = cloudyChatRowIdOf(cloudyChatRowOf(context));
    final chat = row == null ? null : CloudyLastSeenScope.maybeOf(context);
    if (row != _row || !identical(chat, _chat)) {
      _chat?.removeListener(_look);
      _row = row;
      _chat = chat?..addListener(_look);
      _tell();
    }
    _checked = _isLast;
  }

  void _look() {
    if (_checked != _isLast) setState(() => _checked = _isLast);
  }

  void _tell() {
    if (_row case final row?) _chat?.tell(row, seen: _isSeen);
  }

  @override
  void initState() {
    super.initState();
    _strong = CloudyGlide(vsync: this, value: _waits ? 0 : 1);
    _count();
  }

  @override
  void didUpdateWidget(CloudyMessage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state == widget.state) return;
    _tell();
    if (_chat == null || !_isSeen) _checked = _isLast;
    // It goes on from the breath it is in.
    _strong.hold(_strength);
    _count();
    _strong.go(context, _stands, moves: false);
  }

  // Whether it is on its way out of the typing box. It flies over other words,
  // which would show through a faded one.
  bool _flies = false;

  double get _stands => _waits && !_flies ? 0 : 1;

  void _comes(bool flies) {
    _flies = flies;
    flies ? _strong.hold(1) : _strong.go(context, _stands, moves: false);
  }

  @override
  void dispose() {
    _chat?.removeListener(_look);
    _slow?.cancel();
    _breath.dispose();
    _strong.dispose();
    super.dispose();
  }

  void _count() {
    _stuck = false;
    _breath.rest();
    _slow?.cancel();
    if (widget.state != CloudyMessageState.sending) return;
    _slow = Timer(CloudyMotion.sending, () => setState(() => _stuck = true));
  }

  bool get _waits => switch (widget.state) {
    CloudyMessageState.sent ||
    CloudyMessageState.delivered ||
    CloudyMessageState.seen => false,
    CloudyMessageState.sending ||
    CloudyMessageState.queued ||
    CloudyMessageState.failed => true,
  };

  double get _strength => (_strong.value + _breath.value).clamp(0.0, 1.0);

  CloudyIcons? _sign({required bool still}) => switch (widget.state) {
    CloudyMessageState.queued => CloudyIcons.clock,
    CloudyMessageState.sending when _stuck && still => CloudyIcons.more,
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final CloudyMessage(:above, :below, :reason, :action) = widget;
    final own = _own;
    final failed = widget.state == CloudyMessageState.failed;
    _arrives =
        _arrives ||
        _isSeen ||
        own && widget.state == CloudyMessageState.delivered;
    final line = _fold(
      _Place.below,
      below == null
          ? null
          : Padding(
              padding: const EdgeInsets.fromLTRB(
                CloudySpace.inset,
                CloudySpace.joined,
                CloudySpace.inset,
                0,
              ),
              child: DefaultTextStyle.merge(
                style: CloudyType.note.copyWith(color: p.text4),
                child: _beside(below),
              ),
            ),
    );
    final across = own ? CrossAxisAlignment.end : CrossAxisAlignment.start;
    final side = own
        ? AlignmentDirectional.centerEnd
        : AlignmentDirectional.centerStart;
    final still = cloudyReduceMotion(context);
    _breath.runs = _stuck && !still && TickerMode.valuesOf(context).enabled;
    return FractionallySizedBox(
      alignment: side,
      // What stands beside one's own needs all of the row.
      widthFactor: own ? 1 : CloudyLayout.message,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: across,
        children: [
          ?_fold(
            _Place.above,
            above == null
                ? null
                : Padding(
                    padding: const EdgeInsets.fromLTRB(
                      CloudySpace.inset,
                      0,
                      CloudySpace.inset,
                      CloudySpace.joined,
                    ),
                    child: DefaultTextStyle.merge(
                      style: CloudyType.group.copyWith(color: p.text3),
                      child: _beside(above),
                    ),
                  ),
          ),
          _NotTaken(
            key: const ValueKey('block'),
            failed: failed,
            own: own,
            label: widget.words.sendAgain,
            onSendAgain: widget.onSendAgain,
            reason: _fold(
              _Place.reason,
              state: (reason, failed),
              focus: false,
              inTurn: true,
              // As wide as the message may be, so another reason starts or ends
              // where this one does.
              reason == null
                  ? null
                  : Align(
                      alignment: side,
                      heightFactor: 1,
                      child: _Reason(reason, failed: failed),
                    ),
            ),
            child: _body(context, p, across, _sign(still: still)),
          ),
          ?_fold(
            _Place.action,
            action == null
                ? null
                : Padding(
                    padding: const EdgeInsets.only(top: CloudySpace.nested),
                    child: action,
                  ),
          ),
          if (_arrives)
            CloudyUnderMessage(
              seen: _checked,
              // In a chat, with no line under it the check stands below the
              // message, so it needs its room whatever the gap to what comes
              // next.
              opens: below == null && (_chat != null || widget.joinsBelow),
              beside: below != null,
              line: line,
            )
          else
            ?line,
        ],
      ),
    );
  }

  // What stands over or under it comes when it is there itself, whether it flew
  // there or grew out of a bubble.
  Widget _beside(Widget line) =>
      _own ? CloudyFlightBeside(child: line) : CloudyBesideTyping(child: line);

  Widget _body(
    BuildContext context,
    CloudyPalette p,
    CrossAxisAlignment across,
    CloudyIcons? sign,
  ) {
    final block = _block(context, p);
    final files = widget.attachments;
    final own = widget.side == CloudyMessageSide.own;
    Widget faded(String key, double least, Widget child) => CloudyFade(
      key: ValueKey(key),
      on: Listenable.merge([_strong, _breath]),
      shows: () => least + (1 - least) * _strength,
      child: child,
    );
    final body = Stack(
      clipBehavior: Clip.none,
      children: [
        CustomPaint(
          painter: _BreathPainter(_breath),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: across,
            spacing: CloudySpace.nested,
            children: [
              if (files.isNotEmpty)
                faded(
                  'files',
                  _fadedFiles,
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: across,
                    spacing: CloudySpace.nested,
                    children: files,
                  ),
                ),
              if (block != null) faded('words', _faded, block),
            ],
          ),
        ),
        if (block != null || files.isNotEmpty)
          PositionedDirectional(
            start: own ? null : -_Seal.over,
            end: own ? -_Seal.over : null,
            bottom: -_Seal.over,
            child: CloudyFlightCorner(child: _Seal(sign)),
          ),
      ],
    );
    // Files alone: there are no words that would say how they stand.
    final said = block != null
        ? body
        : Semantics(
            container: true,
            explicitChildNodes: true,
            label: widget.words._of(widget.state),
            child: body,
          );
    if (own) return CloudyFlightNews(comes: _comes, child: said);
    return CloudyOutOfTyping(joined: widget.joinsAbove, child: said);
  }

  Widget? _block(BuildContext context, CloudyPalette p) {
    final CloudyMessage(
      :side,
      :code,
      :text,
      :child,
      :state,
      :words,
      :reason,
      :joinsAbove,
      :joinsBelow,
    ) = widget;
    final own = side == CloudyMessageSide.own;
    final ground = own ? p.said : p.surface1;
    const round = Radius.circular(CloudyRadii.message);
    BorderRadiusDirectional corners(double joined) {
      final near = Radius.circular(CloudyRadii.message * (1 - joined));
      return own
          ? BorderRadiusDirectional.only(
              topStart: round,
              topEnd: near,
              bottomStart: round,
            )
          : BorderRadiusDirectional.only(
              topStart: near,
              topEnd: round,
              bottomEnd: round,
            );
    }

    final style = (code ? CloudyType.codeLines : CloudyType.reading).copyWith(
      color: p.text,
      fontSize: code ? CloudyType.note.fontSize : null,
      height: code
          ? CloudyType.reading.fontSize! *
                CloudyType.reading.height! /
                CloudyType.note.fontSize!
          : null,
    );
    final content = switch (text) {
      null => child,
      // Faded, the accent would lose the contrast a word needs.
      final text when code => CloudyGlideBuilder(
        to: _waits ? 0 : 1,
        moves: false,
        builder: (context, lit, _) {
          final drawn = cloudyDrawnCode(text);
          return cloudyCopiesDrawn(
            drawn,
            CloudyFlightWords(
              ground: ground,
              child: Text.rich(
                _command(drawn, p, lit.clamp(0, 1)),
                style: style,
              ),
            ),
          );
        },
      ),
      final text => CloudyFlightWords(
        ground: ground,
        child: Text(text, style: style),
      ),
    };
    if (content == null) return null;
    // Toward the next message of a group, and at the last one toward the
    // person, its corner is square: the group stands as one piece.
    return Semantics(
      container: true,
      value: words._of(state),
      liveRegion: state == CloudyMessageState.failed && reason == null,
      child: CloudyGlideBuilder(
        to: joinsAbove ? 1 : 0,
        builder: (context, joined, child) => CloudyFlightGround(
          decoration: BoxDecoration(
            color: ground,
            borderRadius: corners(joined.clamp(0, 1)),
          ),
          cut: joinsAbove || joinsBelow ? _cut(joinsAbove, joinsBelow) : null,
          child: child,
        ),
        child: CloudyGround(
          tone: own ? CloudyTone.chosen : CloudyTone.plain,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: CloudySpace.inset + 1,
              vertical: CloudySpace.between,
            ),
            child: DefaultTextStyle.merge(
              style: style,
              child: CloudyMarkable(child: content),
            ),
          ),
        ),
      ),
    );
  }

  // The ground's corners where a pull has opened the cut above and below, by
  // as much as each opens, up to the message's own radius.
  static BorderRadius Function(BorderRadius, double, double) _cut(
    bool above,
    bool below,
  ) => (base, over, under) {
    final r = base.bottomRight == Radius.zero;
    Radius opens(Radius was, double gap) =>
        Radius.circular(math.max(was.x, math.min(gap, CloudyRadii.message)));
    final top = opens(r ? base.topRight : base.topLeft, above ? over : 0);
    final bottom = opens(
      r ? base.bottomRight : base.bottomLeft,
      below ? under : 0,
    );
    return BorderRadius.only(
      topLeft: r ? base.topLeft : top,
      topRight: r ? top : base.topRight,
      bottomLeft: r ? base.bottomLeft : bottom,
      bottomRight: r ? bottom : base.bottomRight,
    );
  };

  static TextSpan _command(String text, CloudyPalette p, double lit) {
    final space = text.indexOf(RegExp(r'\s'));
    final first = space < 0 ? text.length : space;
    return TextSpan(
      children: [
        TextSpan(
          text: text.substring(0, first),
          style: TextStyle(
            color: cloudyOklabLerp(p.text, p.accentText, lit, p.declared),
          ),
        ),
        TextSpan(text: text.substring(first)),
      ],
    );
  }
}

/// How much stronger than faded a message stands that is on its way for long.
/// It is the clock's, so all of them breathe as one.
class _Breath extends CloudyEndlessPicture {
  static const double _long = 2800;
  static const double _most = 0.7;

  // The least change of it an eye finds.
  static const double _unseen = 0.025;

  // When it was painted first; it comes up from there.
  double? _from;

  void rest() {
    runs = false;
    _from = null;
  }

  double _at(double ms) {
    final from = _from;
    if (from == null) return 0;
    final comes = ((ms - from) / _long).clamp(0.0, 1.0);
    return _most * comes * (1 - math.cos(2 * math.pi * ms / _long)) / 2;
  }

  double get value => _at(runs ? CloudyEndlessClock.now : shown);

  @override
  double painted() {
    if (runs) _from ??= CloudyEndlessClock.now;
    return super.painted();
  }

  @override
  bool get isQuick => false;

  @override
  double wayTo(double at) => (_at(at) - _at(shown)).abs() / _unseen;
}

// Draws nothing: it is painted with the message, which keeps the breath going
// for as long as somebody can see it.
class _BreathPainter extends CustomPainter {
  _BreathPainter(this.breath) : super(repaint: breath);

  final _Breath breath;

  @override
  void paint(Canvas canvas, Size size) => breath.painted();

  @override
  bool shouldRepaint(_BreathPainter oldDelegate) => false;
}

/// The small sign on a message's square corner. It lies in the edge round the
/// words and outside, so it takes no room and covers none of them.
class _Seal extends StatefulWidget {
  const _Seal(this.sign);

  final CloudyIcons? sign;

  /// How far it stands out over the message.
  static const double over = 4;

  static const double _edge = 16;
  static const double _ring = 2;

  @override
  State<_Seal> createState() => _SealState();
}

class _SealState extends State<_Seal> with SingleTickerProviderStateMixin {
  late final CloudyGlide _here;
  CloudyIcons? _last;

  @override
  void initState() {
    super.initState();
    _last = widget.sign;
    _here = CloudyGlide(vsync: this, value: _last == null ? 0 : 1);
  }

  @override
  void didUpdateWidget(_Seal oldWidget) {
    super.didUpdateWidget(oldWidget);
    _last = widget.sign ?? _last;
    final to = widget.sign == null ? 0.0 : 1.0;
    if (_here.goal != to) _here.go(context, to, moves: false);
  }

  @override
  void dispose() {
    _here.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_last == null) return const SizedBox.shrink();
    final p = CloudyTokens.of(context).palette;
    return CloudyFade(
      on: _here,
      shows: () => _here.value,
      scale: cloudyReduceMotion(context) ? null : () => 0.4 + 0.6 * _here.value,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: p.said,
          shape: BoxShape.circle,
          border: Border.all(
            color: CloudyGround.under(context, p),
            width: _Seal._ring,
            strokeAlign: BorderSide.strokeAlignOutside,
          ),
        ),
        child: SizedBox.square(
          dimension: _Seal._edge,
          child: Center(
            child: CloudySwap(
              state: _last,
              alignment: Alignment.center,
              inTurn: true,
              grows: true,
              focus: false,
              child: IconTheme(
                data: const IconThemeData(size: 11),
                child: RotatedBox(
                  // The set's three dots stand over each other.
                  quarterTurns: _last == CloudyIcons.more ? 1 : 0,
                  child: CloudyIcon(_last!, tone: CloudyIconTone.quiet),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A message, and what stands beside it once it was not taken: a red mark and
/// the button that sends it again. A message too wide to leave them room has
/// them in the line of its [reason].
class _NotTaken extends StatefulWidget {
  const _NotTaken({
    required this.failed,
    required this.own,
    required this.label,
    required this.onSendAgain,
    required this.reason,
    required this.child,
    super.key,
  });

  final bool failed;
  final bool own;
  final String label;
  final VoidCallback? onSendAgain;
  final Widget? reason;
  final Widget child;

  @override
  State<_NotTaken> createState() => _NotTakenState();
}

class _NotTakenState extends State<_NotTaken> with TickerProviderStateMixin {
  // What stays free beside the longest of one's own messages: it stands at its
  // side, and a long one is still told from what the page says.
  static const double _free = 32;

  // How much of the two shows, and how much room they have where they need one.
  late final CloudyGlide _shown;
  late final CloudyGlide _room;

  // Most messages never need them.
  late bool _used;

  // The button stays on its way out, whatever the app hands over by then.
  VoidCallback? _again;

  @override
  void initState() {
    super.initState();
    _used = widget.failed;
    _again = widget.onSendAgain;
    final at = widget.failed ? 1.0 : 0.0;
    _shown = CloudyGlide(vsync: this, value: at);
    _room = CloudyGlide(vsync: this, value: at);
  }

  @override
  void didUpdateWidget(_NotTaken oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.failed) _again = widget.onSendAgain;
    if (oldWidget.failed == widget.failed) return;
    _used = true;
    _shown.go(context, widget.failed ? 1 : 0, moves: false);
    _room.go(context, widget.failed ? 1 : 0);
  }

  @override
  void dispose() {
    _shown.dispose();
    _room.dispose();
    super.dispose();
  }

  Widget _signs(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    const mark = SizedBox.square(
      dimension: 20,
      child: CloudyPlainMark(CloudyMarkState.stopped),
    );
    final again = _again == null
        ? null
        : CloudyPressable(
            onPressed: widget.failed ? _again : () {},
            semanticLabel: widget.label,
            fill: p.surface2,
            pressedFill: p.surface3,
            corners: CloudyRadii.allPill,
            child: SizedBox.square(
              dimension: CloudyControls.inRow,
              child: Center(
                child: IconTheme(
                  data: IconThemeData(color: p.text, size: 18),
                  child: const CloudyIcon(CloudyIcons.refresh),
                ),
              ),
            ),
          );
    return CloudyFade(
      on: _shown,
      // With the reason, once there is room for them.
      shows: () => 2 * _shown.value - 1,
      scale: cloudyReduceMotion(context)
          ? null
          : () => 0.7 + 0.3 * _shown.value,
      there: () => widget.failed,
      child: ExcludeFocus(
        excluding: !widget.failed,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: CloudyControls.inRow),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: CloudySpace.between,
            children: widget.own ? [?again, mark] : [mark, ?again],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => _Beside(
    room: _room,
    free: widget.own ? _free : 0,
    atRight: widget.own == (Directionality.of(context) == TextDirection.ltr),
    signs: _used ? _signs(context) : null,
    reason: widget.reason,
    body: widget.child,
  );
}

enum _BesidePart { body, signs, reason }

class _Beside
    extends SlottedMultiChildRenderObjectWidget<_BesidePart, RenderBox> {
  const _Beside({
    required this.room,
    required this.free,
    required this.atRight,
    required this.signs,
    required this.reason,
    required this.body,
  });

  final CloudyGlide room;
  final double free;
  final bool atRight;
  final Widget? signs;
  final Widget? reason;
  final Widget body;

  @override
  Iterable<_BesidePart> get slots => _BesidePart.values;

  @override
  Widget? childForSlot(_BesidePart slot) => switch (slot) {
    _BesidePart.body => body,
    _BesidePart.signs => signs,
    _BesidePart.reason => reason,
  };

  @override
  _RenderBeside createRenderObject(BuildContext context) =>
      _RenderBeside(room, free: free, atRight: atRight);

  @override
  void updateRenderObject(BuildContext context, _RenderBeside renderObject) =>
      renderObject.take(free: free, atRight: atRight);
}

class _RenderBeside extends RenderBox
    with SlottedContainerRenderObjectMixin<_BesidePart, RenderBox>
    implements CloudyRests {
  _RenderBeside(this._room, {required this._free, required this._atRight});

  final CloudyGlide _room;

  // How much of the row the message leaves free, and which side it stands at.
  double _free;
  bool _atRight;

  void take({required double free, required bool atRight}) {
    if (free == _free && atRight == _atRight) return;
    _free = free;
    _atRight = atRight;
    markNeedsLayout();
  }

  RenderBox get _body => childForSlot(_BesidePart.body)!;
  RenderBox? get _signs => childForSlot(_BesidePart.signs);
  RenderBox? get _reason => childForSlot(_BesidePart.reason);

  // Whether the signs stand in a line of their own, which opens and shuts.
  bool _lined = false;

  void _onRoom() {
    if (_lined) markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _room.addListener(_onRoom);
  }

  @override
  void detach() {
    _room.removeListener(_onRoom);
    super.detach();
  }

  static const double _gap = CloudySpace.between;
  static const double _over = CloudySpace.nested;

  // The places are from the message's own side: how far in, and how far down.
  ({Size size, bool lined, Offset signs, Offset reason}) _lay(
    BoxConstraints constraints,
    ChildLayouter layout,
  ) {
    final wide = constraints.maxWidth;
    final body = layout(
      _body,
      BoxConstraints(maxWidth: math.max(0, wide - _free)),
    );
    final signs = switch (_signs) {
      null => Size.zero,
      final signs => layout(signs, const BoxConstraints()),
    };
    final lined = _signs != null && body.width + _gap + signs.width > wide;
    final share = lined ? _room.value.clamp(0.0, 1.0) : 0.0;
    // The same all the way, or its words would be set anew in every picture.
    final into = share > 0 || lined && _room.goal == 1
        ? signs.width + _gap
        : 0.0;
    final reason = switch (_reason) {
      null => Size.zero,
      final reason => layout(reason, BoxConstraints(maxWidth: wide - into)),
    };
    final line = math.max(reason.height, (_over + signs.height) * share);
    return (
      size: constraints.constrain(
        Size(
          math.max(
            math.max(body.width, reason.width + into),
            lined || _signs == null ? 0 : body.width + _gap + signs.width,
          ),
          body.height + line,
        ),
      ),
      lined: lined,
      signs: lined
          ? Offset(0, body.height + _over)
          : Offset(body.width + _gap, body.height - signs.height),
      // Its own space over it is a part of it.
      reason: Offset(
        _room.goal == 1 ? into : into * share,
        body.height + (line - reason.height) * share / 2,
      ),
    );
  }

  void _put(RenderBox? child, Offset from) {
    if (child == null) return;
    (child.parentData! as BoxParentData).offset = Offset(
      _atRight ? size.width - from.dx - child.size.width : from.dx,
      from.dy,
    );
  }

  @override
  void performLayout() {
    final laid = _lay(constraints, ChildLayoutHelper.layoutChild);
    size = laid.size;
    _lined = laid.lined;
    _put(_body, Offset.zero);
    _put(_signs, laid.signs);
    _put(_reason, laid.reason);
  }

  @override
  double restsAt(double Function(RenderBox child) of) {
    final (body, signs, reason) = (_body, _signs, _reason);
    final line = _lined && signs != null
        ? (_over + of(signs)) * _room.goal
        : 0.0;
    return of(body) + math.max(line, reason == null ? 0 : of(reason));
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _lay(constraints, ChildLayoutHelper.dryLayoutChild).size;

  @override
  double computeMinIntrinsicWidth(double height) =>
      _body.getMinIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) => math.max(
    _body.getMaxIntrinsicWidth(height),
    _reason?.getMaxIntrinsicWidth(height) ?? 0,
  );

  @override
  double computeMinIntrinsicHeight(double width) =>
      getDryLayout(BoxConstraints(maxWidth: width)).height;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      _body.getDistanceToActualBaseline(baseline);

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in children) {
      context.paintChild(
        child,
        offset + (child.parentData! as BoxParentData).offset,
      );
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final child in children) {
      final hit = result.addWithPaintOffset(
        offset: (child.parentData! as BoxParentData).offset,
        position: position,
        hitTest: (result, at) => child.hitTest(result, position: at),
      );
      if (hit) return true;
    }
    return false;
  }
}

class _Reason extends StatelessWidget {
  const _Reason(this.reason, {required this.failed});

  final String reason;
  final bool failed;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return Semantics(
      liveRegion: failed,
      child: Padding(
        padding: const EdgeInsets.only(top: CloudySpace.nested),
        child: Text(
          reason,
          style: CloudyType.note.copyWith(
            color: failed ? p.dangerText : p.text4,
          ),
        ),
      ),
    );
  }
}

/// What stands between two messages: "New", a day, or that something is
/// missing here, with a button that brings it.
///
/// ```dart
/// CloudyChatDivider('Messages were skipped here.',
///     action: 'Load them', onAction: loadSkipped)
/// ```
class CloudyChatDivider extends StatelessWidget {
  /// A divider saying [label].
  const CloudyChatDivider(
    this.label, {
    super.key,
    this.fresh = false,
    this.action,
    this.onAction,
    this.busy = false,
  });

  /// Its words: a word or two, or with an [action] one sentence.
  final String label;

  /// Whether what follows is new to the reader: it wears the accent.
  final bool fresh;

  /// The word on its button; null has none.
  final String? action;

  /// Runs on a press of the button.
  final FutureOr<void> Function()? onAction;

  /// Whether the button's work goes on.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    if (action case final action?) {
      return CloudyChatNote(
        label,
        action: action,
        onAction: onAction,
        busy: busy,
      );
    }
    return CloudyGlideBuilder(
      to: fresh ? 1 : 0,
      moves: false,
      builder: (context, fresh, _) => _between(context, fresh.clamp(0, 1)),
    );
  }

  Widget _between(BuildContext context, double fresh) {
    final p = CloudyTokens.of(context).palette;
    final color = cloudyOklabLerp(p.text4, p.accentText, fresh, const {});
    final side = Expanded(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: cloudyOklabLerp(p.surface1, p.accentQuiet, fresh, const {}),
          borderRadius: CloudyRadii.allPill,
        ),
        child: const SizedBox(height: CloudySpace.cut),
      ),
    );
    return Semantics(
      container: true,
      header: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: CloudySpace.inset),
        child: Row(
          spacing: CloudySpace.inset,
          children: [
            side,
            CloudySwap(
              room: CloudySwapRoom.widens,
              inTurn: true,
              state: label,
              focus: false,
              child: Text(label, style: CloudyType.word.copyWith(color: color)),
            ),
            side,
          ],
        ),
      ),
    );
  }
}
