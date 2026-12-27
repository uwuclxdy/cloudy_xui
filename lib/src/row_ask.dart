// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// What a row of a list asks leave for, and the two answers that stand in it
// for as long as the row itself shows all there is to know.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/ask.dart';
import 'package:cloudy_xui/src/ask_parts.dart'
    show CloudyAskOnce, CloudyAskSigns;
import 'package:cloudy_xui/src/button.dart';
import 'package:cloudy_xui/src/code_selection.dart' show cloudyCopiesDrawn;
import 'package:cloudy_xui/src/exact_signs.dart';
import 'package:cloudy_xui/src/glued_text.dart' show cloudyCodeFeatures;
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/press.dart' show cloudyKeyFiring;
import 'package:cloudy_xui/src/seen.dart' show cloudyBuildPends;
import 'package:cloudy_xui/src/tap_guard.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// A request for leave, as the row of a list shows it.
///
/// ```dart
/// CloudyListRow(
///   title: session.name,
///   ask: CloudyRowAsk(
///     id: request.id,
///     tool: 'Bash',
///     what: request.command,
///     risk: request.risk,
///     onAnswer: ({required allowed}) => answer(request, allowed: allowed),
///   ),
///   onPressed: () => open(session),
/// )
/// ```
///
/// The row offers its answers only where nobody can be fooled: [what] stands
/// whole in its two lines, hides no sign, is not turned round by [tool], and no
/// [risk] warns of it. In every other case the row leads to the page with the
/// whole request, and offers none. While something is still [judging] it, only
/// the refusal can be given.
///
/// A finger or a key allows it once all of [what] has been in sight, with the
/// row at rest, for half a second. A press before that brings the row into
/// sight and shows on the button that it waits. A screen reader has read [what]
/// out where the row's label holds it, and waits only for the button to rest.
@immutable
class CloudyRowAsk {
  /// Constructs the request.
  const CloudyRowAsk({
    required this.id,
    required this.what,
    required this.onAnswer,
    this.tool,
    this.others = 0,
    this.risk,
    this.judging = false,
    this.state = CloudyAskState.open,
    this.allowed,
    this.words = const CloudyAskWords(),
  }) : assert(others >= 0, 'The number of other requests cannot be negative');

  /// The request's own id, never the session's: a new request must not take a
  /// tap meant for the last one, even when both ask for the same command.
  final Object id;

  /// How many other requests wait behind this one.
  final int others;

  /// What does it: 'Bash'.
  final String? tool;

  /// The very thing that would happen: a command, the name of a file.
  final String what;

  /// What it can do, as far as somebody has judged it.
  final CloudyRisk? risk;

  /// Whether a judgement of it is still to come. Until this is false again
  /// nobody can allow it, whatever [risk] says by then; Deny works all the
  /// while.
  ///
  /// Hand in the [risk] and take this back in one build. When the judge fails,
  /// takes too long or has nothing to say, take it back without one: the row
  /// waits for as long as this is true, and Allow stays shut.
  final bool judging;

  /// Where it stands.
  final CloudyAskState state;

  /// The answer on its way or taken; null for none.
  final bool? allowed;

  /// Hears the answer. Null shows the request and offers nothing, for somebody
  /// who may only look.
  final void Function({required bool allowed})? onAnswer;

  /// The words of the two answers, for a screen reader.
  final CloudyAskWords words;

  /// Whether the row may offer the answers, if there is the room to show all of
  /// [what] beside them. Internal.
  bool get offers =>
      onAnswer != null &&
      (risk == null || risk!.level == CloudyRiskLevel.safe) &&
      !_hides;

  bool get _hides {
    final lines = cloudyExactLines(what);
    // The tool stands on the line before it, and can turn it round as well.
    return cloudyTurns(tool ?? '') ||
        lines.every((line) => line.runs.isEmpty) ||
        lines.any((line) => line.runs.any((run) => run.written));
  }
}

/// The two answers of [ask]. Internal.
class CloudyRowAnswers extends StatefulWidget {
  /// Constructs the answers.
  CloudyRowAnswers(
    this.ask, {
    required this.asked,
    required this.spoken,
    required this.onEarly,
  }) : super(key: ValueKey<(Object, String)>((ask.id, ask.what)));

  /// What they answer.
  final CloudyRowAsk ask;

  /// Where that is drawn.
  final CloudyTapGuardWords asked;

  /// Whether a screen reader hears all of it in the row.
  final bool spoken;

  /// Runs on a press that came before the row could be answered: some of it may
  /// be out of sight.
  final VoidCallback onEarly;

  @override
  State<CloudyRowAnswers> createState() => _CloudyRowAnswersState();
}

class _CloudyRowAnswersState extends State<CloudyRowAnswers> {
  // Whether somebody has pressed Allow before it could be.
  bool _early = false;

  // One for each button: whoever has pressed the wrong one can press the other.
  final CloudyAskOnce _allows = CloudyAskOnce();
  final CloudyAskOnce _denies = CloudyAskOnce();

  @override
  void didUpdateWidget(CloudyRowAnswers oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.ask.state == widget.ask.state) return;
    _allows.told();
    _denies.told();
  }

  @override
  void dispose() {
    _allows.dispose();
    _denies.dispose();
    super.dispose();
  }

  void _answer({required bool allowed}) => (allowed ? _allows : _denies).run(
    () => widget.ask.onAnswer?.call(allowed: allowed),
  );

  @override
  Widget build(BuildContext context) {
    final ask = widget.ask;
    final CloudyRowAsk(:words, :judging) = ask;
    final answered = ask.state.settled;
    final shut = judging && !answered;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: CloudySpace.nested,
      children: [
        CloudyTapGuard(
          child: CloudyButton(
            semanticLabel: words.deny,
            icon: CloudyIcons.x,
            loading: answered && ask.allowed == false,
            onPressed: answered ? null : () => _answer(allowed: false),
          ),
        ),
        // A wait of its own: a judgement that comes holds back no refusal.
        CloudyTapGuard.telling(
          holds: judging,
          words: widget.asked,
          onEarly: (early) {
            setState(() => _early = early);
            if (early) widget.onEarly();
          },
          child: _RowAllow(
            ask: ask,
            spoken: widget.spoken,
            onAllow: () => _answer(allowed: true),
            builder: (context, press) => CloudyButton(
              semanticLabel: shut
                  ? '${words.allow}, ${words.judging}'
                  : words.allow,
              icon: shut
                  ? CloudyAskSigns.judging
                  : _early
                  ? CloudyAskSigns.late
                  : CloudyIcons.check,
              loading: answered && (ask.allowed ?? false),
              onPressed: answered || judging ? null : press,
            ),
          ),
        ),
      ],
    );
  }
}

/// Lets a press on Allow through only once the button has stood still for a
/// while, a key's and a screen reader's as well: nobody can take it back.
class _RowAllow extends StatefulWidget {
  const _RowAllow({
    required this.ask,
    required this.spoken,
    required this.onAllow,
    required this.builder,
  });

  final CloudyRowAsk ask;
  final bool spoken;
  final VoidCallback onAllow;
  final Widget Function(BuildContext context, VoidCallback press) builder;

  @override
  State<_RowAllow> createState() => _RowAllowState();
}

class _RowAllowState extends State<_RowAllow> {
  bool _waits = false;

  void _press() {
    final key = cloudyKeyFiring;
    if (!cloudyBuildPends(context)) return _allow(key: key);
    // What the app has just said is not drawn yet, and may be a warning.
    if (_waits) return;
    _waits = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _waits = false;
      if (mounted) _allow(key: key);
    });
  }

  void _allow({required bool key}) {
    final ask = widget.ask;
    if (ask.judging || ask.state.settled) return;
    // A finger was let through to the button by what was in sight. Whoever
    // heard the command needs no sight of it.
    final knows = widget.spoken && !key;
    if (knows
        ? !CloudyTapGuard.stands(context)
        : !CloudyTapGuard.takes(context)) {
      return;
    }
    widget.onAllow();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _press);
}

/// What [ask] is about, in two lines at the most. Internal.
class CloudyRowAsked extends StatelessWidget {
  /// Constructs the lines.
  const CloudyRowAsked(this.ask, {super.key});

  /// The request.
  final CloudyRowAsk ask;

  /// How many lines a row gives it.
  static const int lines = 2;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final tool = cloudyDrawnCode(ask.tool ?? '');
    final what = cloudyDrawnCode(ask.what);
    final text = Text.rich(
      TextSpan(
        children: [
          if (ask.tool != null)
            TextSpan(
              text: '$tool  ',
              style: CloudyType.group.copyWith(color: p.text3),
            ),
          TextSpan(
            text: what,
            style: CloudyType.codeLines.copyWith(
              color: p.text2,
              fontFeatures: cloudyCodeFeatures,
              // As high as any other note.
              height: _high / CloudyType.codeLines.fontSize!,
            ),
          ),
        ],
      ),
      // A command reads from left to right in every language.
      textDirection: TextDirection.ltr,
      maxLines: lines,
      overflow: TextOverflow.ellipsis,
    );
    return cloudyCopiesDrawn('$tool$what', text);
  }

  static final double _high =
      CloudyType.note.height! * CloudyType.note.fontSize!;
}

/// Whether the text under it had to be cut. Internal.
class CloudyCutSeen extends SingleChildRenderObjectWidget {
  /// Watches [child], a single text, and says to [words] where it stands.
  const CloudyCutSeen({required this.words, required super.child, super.key});

  /// What the answers know it by, the same one for as long as it stands.
  final CloudyTapGuardWords words;

  @override
  RenderCloudyCutSeen createRenderObject(BuildContext context) =>
      RenderCloudyCutSeen(words);
}

/// The box behind [CloudyCutSeen]. Internal.
class RenderCloudyCutSeen extends RenderProxyBox {
  /// Says to [_words] where it stands.
  RenderCloudyCutSeen(this._words);

  final CloudyTapGuardWords _words;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _words.enter(this);
  }

  @override
  void detach() {
    _words.leave(this);
    super.detach();
  }

  /// Whether it ends in dots as it was laid out last.
  bool get cut {
    var cut = false;
    void look(RenderObject at) {
      if (at is RenderParagraph) cut = cut || at.didExceedMaxLines;
      at.visitChildren(look);
    }

    visitChildren(look);
    return cut;
  }
}
