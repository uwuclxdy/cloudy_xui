// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyPermissionCard: somebody allows something, or does not. Allow works
// only by the rule of seen.dart; what the card says is the app's. The same card
// stands at the lower end of a run of steps, where it turns into a step's row.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/ask.dart';
import 'package:cloudy_xui/src/ask_ground.dart';
import 'package:cloudy_xui/src/ask_motion.dart';
import 'package:cloudy_xui/src/ask_parts.dart';
import 'package:cloudy_xui/src/code_selection.dart' show cloudyCopiesDrawn;
import 'package:cloudy_xui/src/exact_signs.dart' show cloudyDrawnCode;
import 'package:cloudy_xui/src/haptics.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/keeper.dart';
import 'package:cloudy_xui/src/letters.dart';
import 'package:cloudy_xui/src/own_way.dart';
import 'package:cloudy_xui/src/seen.dart';
import 'package:cloudy_xui/src/steps_rail.dart' show CloudyStepsRail;
import 'package:cloudy_xui/src/steps_values.dart';
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/toggle.dart' show CloudyToggleTrack;
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:cloudy_xui/src/words_joined.dart' show CloudyApart;
import 'package:cloudy_xui/src/words_light.dart' show CloudyLightSweep;
import 'package:flutter/widgets.dart';

/// Asks for leave to do something: what, why, and the very thing in [body].
///
/// Allow takes a press only once everything the card says has been in sight,
/// with no gap, and card and button have then stood still for half a second. A
/// press before that never allows; while part of the card has not been in
/// sight the button says so and brings it there. A warning that comes late
/// takes Allow back until it has been seen; [CloudyRiskLevel.safe] takes
/// nothing back. Once answered the card folds into one line, and opens again
/// when the answer was refused.
///
/// An app that has something judge a request before the person decides says so
/// with [judging], or somebody quick allows it before the warning is there.
///
/// ```dart
/// CloudyPermissionCard(
///   id: request.id,
///   icon: const CloudyIcon(CloudyIcons.console),
///   title: 'Run a command',
///   purpose: 'Run the login tests',
///   body: CloudyExactText(request.command),
///   state: request.state,
///   allowed: request.allowed,
///   onAllow: ({required always}) => answer(request.id, always: always),
///   onDeny: () => refuse(request.id),
/// )
/// ```
///
/// It never scrolls inside itself: it stands in a list, on a page or in a
/// sheet, whose own scrolling shows it.
///
/// Among the steps of an agent the request belongs to its step instead, as the
/// `ask` of a `CloudyStep`: the card then hangs at the foot of the run.
class CloudyPermissionCard extends StatelessWidget {
  /// Constructs the card.
  const CloudyPermissionCard({
    required this.id,
    required this.title,
    required this.onAllow,
    required this.onDeny,
    super.key,
    this.icon,
    this.purpose,
    this.meta = const [],
    this.body,
    this.risk,
    this.judging = false,
    this.always,
    this.state = CloudyAskState.open,
    this.allowed,
    this.reason,
    this.line,
    this.readOnly = false,
    this.folded = false,
    this.onFold,
    this.words = const CloudyAskWords(),
  });

  /// What is asked, as the app names it. Another [id] is another request:
  /// everything has to be seen again. Give a [body] that shows another picture
  /// another [id] as well, because only its words are compared.
  final Object id;

  /// The drawing before the title.
  final Widget? icon;

  /// Who wants what.
  final String title;

  /// What it is for.
  final String? purpose;

  /// Short facts beside it: a time limit, a server's name.
  final List<String> meta;

  /// The thing itself, whole: a `CloudyExactText`, a change, fields.
  final Widget? body;

  /// What it can do, null while nobody has judged it. It can come at any time.
  final CloudyRisk? risk;

  /// Whether a judgement of it is still to come. Until this is false again
  /// nobody can allow it, whatever [risk] says by then; Deny works all the
  /// while.
  ///
  /// Hand in the [risk] and take this back in one build. When the judge fails,
  /// takes too long or has nothing to say, take it back without one: the card
  /// waits for as long as this is true, and Allow stays shut.
  final bool judging;

  /// What else the switch over the buttons would allow from now on, as
  /// `npm test ...`; null for no switch. There is none under a risk that
  /// cannot be undone.
  final String? always;

  /// Where the request stands.
  final CloudyAskState state;

  /// Which answer it got; null while there is none, or when nobody knows. While
  /// one is being sent the card remembers its own.
  final bool? allowed;

  /// Why the answer was refused.
  final String? reason;

  /// What the card says in its one line once it is answered; [title] when null.
  final String? line;

  /// Whether the reader may only look: no buttons.
  final bool readOnly;

  /// Hides the card in place. The switch stays as it was, but everything
  /// must be seen again before the request can be allowed.
  final bool folded;

  /// Shows an x while the request waits. Set [folded] and give the title
  /// to a `CloudyAskBar` to let the reader come back to it.
  final VoidCallback? onFold;

  /// Runs on an Allow that goes through, once per answer.
  final void Function({required bool always}) onAllow;

  /// Runs on Deny.
  final VoidCallback onDeny;

  /// The words the card says itself.
  final CloudyAskWords words;

  @override
  Widget build(BuildContext context) => CloudyApart(
    child: CloudyAsking(
      id: id,
      ask: CloudyStepAsk(
        title: title,
        purpose: purpose,
        meta: meta,
        body: body,
        risk: risk,
        always: always,
        state: state,
        allowed: allowed,
        reason: reason,
        readOnly: readOnly,
        onAllow: onAllow,
        onDeny: onDeny,
      ),
      judging: judging,
      folded: folded,
      onFold: onFold,
      words: words,
      icon: icon,
      line: line,
    ),
  );
}

/// A request and all that guards it: a card of its own, or with [row] one part
/// of a run of steps, which turns into that row where it stands. Internal.
class CloudyAsking extends StatefulWidget {
  /// Constructs the request.
  const CloudyAsking({
    required this.id,
    required this.ask,
    required this.words,
    super.key,
    this.judging = false,
    this.icon,
    this.line,
    this.row,
    this.whole = false,
    this.folded = false,
    this.onFold,
  });

  /// See [CloudyPermissionCard.folded].
  final bool folded;

  /// See [CloudyPermissionCard.onFold].
  final VoidCallback? onFold;

  /// See [CloudyPermissionCard.id].
  final Object id;

  /// What is asked.
  final CloudyStepAsk ask;

  /// See [CloudyPermissionCard.judging].
  final bool judging;

  /// The words it says itself.
  final CloudyAskWords words;

  /// The drawing before the title of a card of its own.
  final Widget? icon;

  /// See [CloudyPermissionCard.line].
  final String? line;

  /// The row it becomes in a run of steps, which draws the mark beside it and
  /// the ground under it.
  final Widget? row;

  /// Whether it stays as it is once it is answered, because the run takes all
  /// of it away.
  final bool whole;

  // Over a card's title, as in a card of its own.
  static const double _over = 10;

  /// How far under its top the middle of the drawing beside its title lies in a
  /// run of steps.
  static double markY(BuildContext context) =>
      _over +
      MediaQuery.textScalerOf(context).scale(CloudyType.name.fontSize!) *
          CloudyType.name.height! /
          2;

  @override
  State<CloudyAsking> createState() => _CloudyAskingState();
}

class _CloudyAskingState extends State<CloudyAsking>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => widget.folded || _fold != null;

  VoidCallback? get _fold => _closed ? null : widget.onFold;

  final CloudyAskOnce _once = CloudyAskOnce();
  bool _always = false;
  bool? _gave;

  // The switch as it was last seen.
  bool _shown = false;

  // How far the gate was while the card could still be answered.
  CloudySeen _looked = CloudySeen.settling;

  CloudyStepAsk get _ask => widget.ask;

  // Whether it takes no answer now.
  bool get _closed => _ask.state.settled;

  // Whether it stands no longer as a card. In a run it does until its answer
  // is through: only then is there something to say in its place.
  bool get _over =>
      !widget.whole &&
      (widget.row == null ? _closed : !cloudyAskStands(_ask.state));

  // Which answer it was given; null while there is none.
  bool? get _given => _closed ? _ask.allowed ?? _gave : null;
  bool get _final => _ask.risk?.level == CloudyRiskLevel.notUndone;

  @override
  void didUpdateWidget(CloudyAsking oldWidget) {
    super.didUpdateWidget(oldWidget);
    updateKeepAlive();
    if (oldWidget.id != widget.id) {
      _always = false;
      _gave = null;
      _once.told();
    }
    if (oldWidget.ask.state != _ask.state) _once.told();
    // What the switch covered is not what it would cover now.
    if (oldWidget.ask.always != _ask.always || _final) _always = false;
  }

  @override
  void dispose() {
    _once.dispose();
    super.dispose();
  }

  void _answer({required bool allow}) {
    if (widget.folded) return;
    CloudyOpenedByHand.tell(context);
    _once.run(() {
      _gave = allow;
      if (allow) {
        _ask.onAllow(always: _always);
      } else {
        _ask.onDeny();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final p = CloudyTokens.of(context).palette;
    // What folds away keeps its tone; only the ground under it turns.
    final tone = _final ? CloudyTone.stopped : CloudyTone.needsYou;
    final card = CloudySeenScope(
      id: (widget.id, widget.folded),
      holds: widget.judging || widget.folded,
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        // To the eye the pressed button says it.
        liveRegion: _sends,
        label: switch (_ask.state) {
          CloudyAskState.sending => widget.words.sending,
          CloudyAskState.slow => widget.words.slow,
          _ => null,
        },
        child: switch (widget.row) {
          null => _card(p, tone),
          final row => _part(p, tone, row),
        },
      ),
    );
    if (widget.row != null) return card;
    return CloudyAskFold(open: !widget.folded, child: card);
  }

  bool get _slow => _ask.state == CloudyAskState.slow;
  bool get _sends => _slow || _ask.state == CloudyAskState.sending;

  Widget _card(CloudyPalette p, CloudyTone tone) {
    final ground = _over ? CloudyTone.plain : tone;
    return CloudyAskGround(
      color: CloudyToneFills.of(ground, p, nested: false).rest,
      says: ground,
      child: CloudyGround(
        tone: tone,
        child: CloudyAskInset(
          onFold: _fold,
          label: widget.words.fold,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // A card of one line has as much room over it as under it.
              CloudyAskFold(
                open: _over,
                words: true,
                child: const SizedBox(height: _lineRoom),
              ),
              _top(p),
              CloudyAskFold(open: !_over, child: _middle(p, tone)),
            ],
          ),
        ),
      ),
    );
  }

  // The run draws the mark, so that it can travel to where the row's stands.
  // The ground of the run lies under this one, which fades off it.
  Widget _part(CloudyPalette p, CloudyTone tone, Widget row) {
    final fill = CloudyToneFills.of(tone, p, nested: false).rest;
    return CloudyAskGround(
      color: _over ? fill.withValues(alpha: 0) : fill,
      says: (tone, _over),
      corners: BorderRadius.zero,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CloudyAskPages(
            page: _over ? 1 : 0,
            cross: CloudyAskCross.lift,
            children: [
              CloudyGround(
                tone: tone,
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(
                    CloudyStepsRail.wordsAt,
                    CloudyAsking._over,
                    CloudySpace.inset,
                    4,
                  ),
                  child: CloudySeenTarget(child: _head(p)),
                ),
              ),
              row,
            ],
          ),
          CloudyAskFold(
            open: !_over,
            child: CloudyGround(
              tone: tone,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  CloudySpace.nested,
                  0,
                  CloudySpace.nested,
                  CloudySpace.nested,
                ),
                child: _middle(p, tone),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static const double _lineRoom = 3;

  // What is left once it is answered: words the card shows already, if the app
  // names the same.
  String get _left => widget.line ?? _ask.title;

  // The drawing stays, and what is asked turns into its line beside it.
  Widget _top(CloudyPalette p) => Padding(
    padding: const EdgeInsets.fromLTRB(6, 4, 6, 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.icon case final icon?)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 10),
            child: CloudyAskMark(
              // The line it turns into reads on a line as tall.
              beside: CloudyType.name,
              child: IconTheme(
                data: IconThemeData(color: p.text2, size: 16),
                child: icon,
              ),
            ),
          ),
        Expanded(
          child: CloudyAskPages(
            page: _over ? 1 : 0,
            cross: CloudyAskCross.lift,
            words: true,
            carries: _left == _ask.title || _left == _ask.purpose,
            children: [
              CloudySeenTarget(child: _head(p)),
              _line(p),
            ],
          ),
        ),
        if (_fold != null) const SizedBox(width: CloudyControls.inRow),
      ],
    ),
  );

  Widget _head(CloudyPalette p) {
    Widget words(String words, TextStyle style, Color color) {
      final text = Text(words, style: style.copyWith(color: color));
      return words == _left ? CloudyAskCore(style: style, child: text) : text;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: words(_ask.title, CloudyType.name, p.text),
        ),
        if (_ask.purpose case final purpose?)
          words(purpose, CloudyType.note, p.text3),
        if (_ask.meta.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [for (final fact in _ask.meta) _Fact(fact)],
            ),
          ),
      ],
    );
  }

  // Whether the answer was no, and whether a no is on its way that takes its
  // room under the line from the start of the fold.
  bool get _denied => cloudyAskDenied(_ask.state, _ask.allowed ?? _gave);
  bool get _denies => _sends && (_ask.allowed ?? _gave) == false;

  Widget _line(CloudyPalette p) => Padding(
    padding: const EdgeInsets.only(bottom: _lineRoom),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: CloudyLightSweep(
                active: _sends,
                child: CloudyAskCore(
                  style: CloudyType.reading,
                  child: Text(
                    _left,
                    style: CloudyType.reading.copyWith(color: p.text2),
                  ),
                ),
              ),
            ),
            CloudySwap(
              focus: false,
              room: CloudySwapRoom.widens,
              inTurn: true,
              state: _ask.state,
              child: switch (cloudyAskSign(
                _ask.state,
                widget.words,
                allowed: _ask.allowed,
              )) {
                null => null,
                (final icon, final says) => Padding(
                  padding: const EdgeInsetsDirectional.only(
                    start: CloudySpace.between,
                  ),
                  child: CloudyAskSign(icon, says: _slow ? null : says),
                ),
              },
            ),
          ],
        ),
        Visibility(
          visible: _denied,
          maintainSize: _denied || _denies,
          maintainAnimation: true,
          maintainState: true,
          child: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: CloudyAskLine(
              widget.words.denied,
              icon: CloudyAskSigns.denied,
            ),
          ),
        ),
      ],
    ),
  );

  // The word on a button, and a clock once the answer it gave takes long.
  Widget _pressed(Widget word, {required bool on}) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      CloudySwap(
        focus: false,
        room: CloudySwapRoom.widens,
        child: on && _slow
            ? const Padding(
                padding: EdgeInsetsDirectional.only(end: CloudySpace.nested),
                child: CloudyIcon(CloudyAskSigns.late),
              )
            : null,
      ),
      Flexible(child: word),
    ],
  );

  Widget _middle(CloudyPalette p, CloudyTone tone) {
    final words = widget.words;
    final always = _final || _ask.readOnly ? null : _ask.always;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_ask.body case final body?)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: CloudySeenTarget(child: body),
          ),
        // Null in it is a judgement that is still to come. One that is over
        // and brought none leaves with its room.
        CloudyAskLast<_Judged>(
          value: _ask.risk == null && !widget.judging ? null : (_ask.risk,),
          builder: (context, judged, now) {
            const around = EdgeInsets.fromLTRB(6, 10, 6, 2);
            // The light of something at work.
            final looks = now && widget.judging && !_closed;
            final (risk,) = judged;
            if (risk == null) {
              // As high as the line that will stand here, so that no button
              // moves when it comes.
              return Padding(
                padding: around,
                child: Semantics(
                  container: true,
                  liveRegion: true,
                  label: words.judging,
                  excludeSemantics: true,
                  child: CloudyLightSweep(
                    active: looks,
                    child: CloudyAskLine(
                      '',
                      icon: CloudyAskSigns.judging,
                      strong: '…',
                      color: p.text4,
                    ),
                  ),
                ),
              );
            }
            final (icon, word, color) = switch (risk.level) {
              CloudyRiskLevel.safe => (
                CloudyIcons.check,
                words.safe,
                p.success,
              ),
              CloudyRiskLevel.caution => (
                CloudyAskSigns.warning,
                words.caution,
                p.warning,
              ),
              CloudyRiskLevel.notUndone => (
                CloudyIcons.error,
                words.notUndone,
                p.dangerText,
              ),
            };
            final line = Padding(
              padding: around,
              child: CloudyLightSweep(
                active: looks,
                child: CloudyAskLine(
                  risk.reason,
                  icon: icon,
                  strong: word,
                  color: color,
                ),
              ),
            );
            // One that leaves is not waited for.
            return now && risk.level != CloudyRiskLevel.safe
                ? CloudySeenTarget(child: line)
                : line;
          },
        ),
        CloudyAskLast<String>(
          value: _ask.state == CloudyAskState.refused ? _ask.reason : null,
          builder: (context, reason, _) => Padding(
            padding: const EdgeInsets.fromLTRB(6, 10, 6, 0),
            child: CloudyAskLine(
              reason,
              icon: CloudyAskSigns.warning,
              color: p.dangerText,
              loud: true,
            ),
          ),
        ),
        CloudyAskLast<String>(
          value: always,
          swaps: false,
          builder: (context, covers, now) => Padding(
            padding: const EdgeInsets.only(top: 8),
            child: now
                ? CloudySeenTarget(
                    child: _switch(p, covers, on: _shown = _always),
                  )
                // One that leaves stays as it was set.
                : _switch(p, covers, on: _shown),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: _ask.readOnly
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(6, 2, 6, 4),
                  child: CloudyAskLine(
                    words.viewOnly,
                    icon: CloudyAskSigns.viewOnly,
                  ),
                )
              : _buttons(p, tone),
        ),
      ],
    );
  }

  Widget _switch(CloudyPalette p, String covers, {required bool on}) {
    return CloudySeenGate(
      sight: false,
      onPressed: _closed || _final
          ? null
          : () {
              cloudySelectionTick(context);
              setState(() => _always = !_always);
            },
      builder: (context, _, press) => CloudyAskTile(
        onPressed: press == null
            ? null
            : () {
                press();
                // Allow means more now, or less: it waits again.
                CloudySeenScope.restart(context);
              },
        semanticLabel: '${widget.words.always}, $covers',
        toggled: on,
        // There is none on a card that cannot be undone.
        tone: CloudyAskTones(p, CloudyTone.needsYou).tile,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: CloudySpace.inset,
            vertical: 7,
          ),
          child: Row(
            spacing: CloudySpace.inset,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.words.always,
                      style: CloudyType.row.copyWith(color: p.text),
                    ),
                    CloudyAskSwap<String>(
                      value: covers,
                      builder: (context, covers, _) {
                        final drawn = cloudyDrawnCode(covers);
                        return cloudyCopiesDrawn(
                          drawn,
                          CloudyOwnWay(
                            drawn,
                            style: CloudyType.note.copyWith(color: p.text4),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
              CloudyToggleTrack(value: on, enabled: true, focused: false),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buttons(CloudyPalette p, CloudyTone tone) {
    final tones = CloudyAskTones(p, tone);
    final words = widget.words;
    return Row(
      spacing: CloudySpace.nested,
      children: [
        Expanded(
          child: CloudySeenGate(
            sight: false,
            onPressed: _closed ? null : () => _answer(allow: false),
            builder: (context, _, press) => CloudyAskButton(
              // The answer that was given stands out from the other one.
              tone: _given ?? false ? tones.off : tones.tile,
              onPressed: press,
              semanticLabel: words.deny,
              child: _pressed(CloudyAskWord(words.deny), on: !(_given ?? true)),
            ),
          ),
        ),
        Expanded(
          child: CloudySeenGate(
            onPressed: _closed ? null : () => _answer(allow: true),
            builder: (context, seen, press) {
              // Once it is answered the button folds away as it was pressed.
              if (!_closed) _looked = seen;
              final unseen = _looked == CloudySeen.unseen;
              final says = unseen ? words.readOn : words.allow;
              // Nothing to press: neither a finger nor a key does anything.
              final shut = widget.judging && !unseen && !_closed;
              return CloudyAskButton(
                tone: switch (_looked) {
                  _ when !(_given ?? true) => tones.off,
                  CloudySeen.unseen => tones.tile,
                  CloudySeen.settling => tones.off,
                  CloudySeen.ready => _final ? tones.tile : tones.main,
                },
                onPressed: shut ? null : press,
                semanticLabel: shut ? '$says, ${words.judging}' : says,
                // Each in the middle of the button, not of the longer one.
                child: CloudyAskSwap<String>(
                  value: says,
                  builder: (context, says, _) => Center(
                    heightFactor: 1,
                    child: _pressed(CloudyAskWord(says), on: _given ?? false),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

typedef _Judged = (CloudyRisk? risk,);

/// A short fact in its own pill. Its words are never cut.
class _Fact extends StatelessWidget {
  const _Fact(this.words);

  final String words;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final tone = CloudyGround.maybeOf(context)?.tone ?? CloudyTone.plain;
    return CloudyAskGround(
      color: CloudyToneFills.of(tone, p, nested: true).rest,
      corners: const BorderRadius.all(Radius.circular(10)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
        child: CloudyLetters(
          style: CloudyType.word,
          child: Text(words, style: CloudyType.word.copyWith(color: p.text2)),
        ),
      ),
    );
  }
}
