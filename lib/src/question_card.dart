// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyQuestionCard: one question or several, answered where they stand. The
// answered card is the same one, turned: what was not picked folds away, and
// what was loses the look of something to press.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/ask.dart';
import 'package:cloudy_xui/src/ask_ground.dart';
import 'package:cloudy_xui/src/ask_motion.dart';
import 'package:cloudy_xui/src/ask_parts.dart';
import 'package:cloudy_xui/src/balanced_text.dart';
import 'package:cloudy_xui/src/block.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/haptics.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/input.dart';
import 'package:cloudy_xui/src/keeper.dart';
import 'package:cloudy_xui/src/moving.dart';
import 'package:cloudy_xui/src/own_way.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/question_draft.dart';
import 'package:cloudy_xui/src/seen.dart';
import 'package:cloudy_xui/src/steps_values.dart' show cloudyAskSign;
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:cloudy_xui/src/words_joined.dart' show CloudyApart;
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter/services.dart' show TextCapitalization;
import 'package:flutter/widgets.dart';

/// Asks one thing or several, with options to pick, a line for words of one's
/// own, and a note.
///
/// A single question sends at the tap or, for several picks or typed words,
/// by the arrow at its end. Several questions lead to a review: each answer
/// opens its question again, and only Send commits the answers. Once answered
/// the card turns: the rest folds away and the answer stays, on a
/// quiet block until something is said after it ([followed]), then as plain
/// text. With [reopen] it stays something to press, and a tap opens the card
/// again. A refused answer opens it by itself, the answer still picked.
///
/// ```dart
/// CloudyQuestionCard(
///   questions: const [
///     CloudyQuestion(
///       'Which cookie should win when both are set?',
///       options: [
///         CloudyQuestionOption('The newest one', note: 'Nobody logs in'),
///         CloudyQuestionOption('Neither, ask for a login'),
///       ],
///     ),
///   ],
///   state: ask.state,
///   answers: ask.answers,
///   onAnswer: (answers) => reply(ask.id, answers),
/// )
/// ```
///
/// [onAnswer] runs once per answer: the app says how it stands by [state], in
/// the same call or later. What is picked and typed is kept while the card
/// scrolls out of a lazy list; hold a [draft] to keep it longer.
class CloudyQuestionCard extends StatefulWidget {
  /// Constructs the card.
  const CloudyQuestionCard({
    required this.questions,
    required this.onAnswer,
    super.key,
    this.state = CloudyAskState.open,
    this.answers,
    this.reason,
    this.source,
    this.readOnly = false,
    this.folded = false,
    this.onFold,
    this.onSkip,
    this.reopen = false,
    this.followed = true,
    this.draft,
    this.words = const CloudyAskWords(),
  });

  /// What is asked. Other [CloudyQuestion.id]s are another ask: nothing picked
  /// or typed goes over to it.
  final List<CloudyQuestion> questions;

  /// Runs with one answer for each question, in their order; one left out is
  /// [CloudyAnswer.skipped].
  final ValueChanged<List<CloudyAnswer>> onAnswer;

  /// Where the ask stands.
  final CloudyAskState state;

  /// The answers it got, by this reader or somebody else; null shows the ones
  /// given here.
  final List<CloudyAnswer>? answers;

  /// Why the answer was refused.
  final String? reason;

  /// Who asks, under the question, when that is not plain.
  final String? source;

  /// Whether the reader may only look.
  final bool readOnly;

  /// Hides the card in place, keeping its page, preview and answers.
  final bool folded;

  /// Shows an x while an answer is pending. Set [folded] and give the
  /// question to a `CloudyAskBar` to let the reader come back to it.
  final VoidCallback? onFold;

  /// Runs when every question of several was skipped. Without it the card asks
  /// for at least one answer.
  final VoidCallback? onSkip;

  /// Whether an answered card opens again at a tap.
  final bool reopen;

  /// Whether something was said after it. An answered card stays a quiet block
  /// until then, and from then on it is text on the page: tell a card that it
  /// is the last thing in its chat.
  final bool followed;

  /// What is picked and typed, held by the app.
  final CloudyQuestionDraft? draft;

  /// The words the card says itself.
  final CloudyAskWords words;

  @override
  State<CloudyQuestionCard> createState() => _CloudyQuestionCardState();
}

class _CloudyQuestionCardState extends State<CloudyQuestionCard>
    with AutomaticKeepAliveClientMixin {
  // How long an answer has to be in sight before a tap picks it: long enough
  // that no finger on its way to what stood there before gives it.
  static const Duration _settles = Duration(milliseconds: 100);

  final CloudyAskOnce _once = CloudyAskOnce();
  CloudyQuestionDraft? _own;
  _Review? _review;
  List<CloudyAnswer>? _given;
  bool _opened = false;
  bool _missing = false;

  // The option whose preview is open, by question.
  final Map<Object, Object?> _preview = {};

  CloudyQuestionDraft get _draft =>
      widget.draft ?? (_own ??= CloudyQuestionDraft());

  bool get _open => !widget.state.settled || _opened;

  bool get _many => widget.questions.length > 1;
  bool get _reviewing => _many && _draft.reviewing;
  bool get _toReview => _draft.editing || _page == widget.questions.length - 1;

  @override
  bool get wantKeepAlive =>
      widget.folded ||
      _opened ||
      _open &&
          (widget.onFold != null ||
              widget.draft == null &&
                  (!_draft.isEmpty || _reviewing || _draft.editing)) ||
      _sends && _given != null && widget.answers == null;

  VoidCallback? get _fold => widget.state.settled ? null : widget.onFold;

  @override
  void initState() {
    super.initState();
    _draft.addListener(_drafted);
    _recall();
  }

  void _recall({bool now = false}) {
    // An app may keep one draft for a whole chat: it stays with the ask that is
    // open, whatever becomes of the cards above.
    if (!widget.state.settled) _draft.open(widget.questions);
    if (widget.state != CloudyAskState.refused) return;
    final draft = _draft;
    // A scroll back to an edit is not another refusal.
    final edits = draft.editing;
    if (draft.reviewing || edits && !now) return;
    final answers = widget.answers ?? _given;
    if (!edits &&
        draft.isEmpty &&
        answers != null &&
        (_many || widget.draft == null)) {
      draft.take(widget.questions, answers);
    }
    if (_many) draft.review(widget.questions.length - 1);
  }

  void _drafted() {
    setState(() => _missing = false);
    updateKeepAlive();
  }

  static bool _sameAsk(List<CloudyQuestion> a, List<CloudyQuestion> b) =>
      listEquals([for (final q in a) q.id], [for (final q in b) q.id]);

  @override
  void didUpdateWidget(CloudyQuestionCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.draft != widget.draft) {
      (oldWidget.draft ?? _own)?.removeListener(_drafted);
      _draft.addListener(_drafted);
    }
    final changed = !_sameAsk(oldWidget.questions, widget.questions);
    if (changed) {
      _given = null;
      _preview.clear();
      _review = null;
      _own?.clear();
    }
    if (changed || oldWidget.state != widget.state) {
      _once.told();
      _opened = _missing = false;
      _recall(now: oldWidget.state != widget.state);
    } else if (oldWidget.draft != widget.draft) {
      _recall();
    }
    if (!widget.reopen) _opened = false;
    updateKeepAlive();
  }

  @override
  void dispose() {
    _once.dispose();
    _draft.removeListener(_drafted);
    _own?.dispose();
    super.dispose();
  }

  int get _page => _draft.questionPage.clamp(0, widget.questions.length - 1);

  int _indexOf(CloudyQuestion question) =>
      widget.questions.indexWhere((q) => q.id == question.id);

  bool get _live => _open && !widget.folded && !widget.readOnly && !_once.out;

  bool _here(CloudyQuestion question) =>
      !_reviewing && _indexOf(question) == _page;

  void _pick(CloudyQuestion question, CloudyQuestionOption option) {
    if (!_live || !_here(question)) return;
    cloudySelectionTick(context);
    _draft.part(question).pick(option.id);
    if (!question.several) _next(question);
  }

  void _next(CloudyQuestion question, {bool skip = false}) {
    if (!_live || !_here(question)) return;
    if (!_many) return _send();
    if (skip) _draft.skip(question);
    CloudyOpenedByHand.tell(context);
    if (_toReview) {
      _draft.review(widget.questions.length - 1);
    } else {
      _draft.page = _page + 1;
    }
  }

  void _reopen(CloudyQuestion question) {
    if (widget.folded || !widget.reopen || _sends || _once.out) return;
    CloudyOpenedByHand.tell(context);
    _draft.open(widget.questions);
    final given = widget.answers ?? _given;
    if (given != null && !listEquals(given, _draft.answers(widget.questions))) {
      _draft.take(widget.questions, given);
    }
    if (_many) {
      _draft.review(widget.questions.length - 1);
    } else {
      _draft.page = _indexOf(question);
    }
    setState(() => _opened = true);
    updateKeepAlive();
  }

  void _show(CloudyQuestion question, CloudyQuestionOption option) {
    CloudyOpenedByHand.tell(context);
    setState(
      () => _preview[question.id] = _preview[question.id] == option.id
          ? null
          : option.id,
    );
  }

  void _send() {
    if (!_live || _many && !_reviewing) return;
    final answers = _draft.answers(widget.questions);
    if (answers.every((answer) => answer.skipped)) {
      if (_many && widget.onSkip != null) return _once.run(widget.onSkip!);
      return setState(() => _missing = true);
    }
    // Opened again and left as it was: nothing to send.
    if (_opened && listEquals(answers, widget.answers ?? _given)) {
      setState(() => _opened = false);
      return updateKeepAlive();
    }
    CloudyOpenedByHand.tell(context);
    _once.run(() {
      setState(() {
        _given = answers;
        _opened = false;
      });
      updateKeepAlive();
      widget.onAnswer(answers);
    });
  }

  CloudyAnswer? _answerTo(CloudyQuestion question) {
    if (_open) return null;
    final answers = widget.answers ?? _given;
    if (answers == null) return null;
    for (final answer in answers) {
      if (answer.question == question.id) return answer;
    }
    return null;
  }

  bool get _slow => widget.state == CloudyAskState.slow;
  bool get _sends => _slow || widget.state == CloudyAskState.sending;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final p = CloudyTokens.of(context).palette;
    final questions = widget.questions;
    final many = _many;
    // Keep the answers on the leaving page while an edit changes the draft.
    if (_open && _reviewing) {
      _review = _Review(card: this, answers: _draft.answers(questions));
    }
    // Answered and shut for good it lies on the page like any other text, but
    // no sooner than the answer has arrived and something follows it: a line
    // on a bare page, with nothing after it, would hang in the air.
    final plain = !_open && !widget.reopen && widget.followed && !_sends;
    final tone = _open ? CloudyTone.needsYou : CloudyTone.plain;
    final ground = CloudyToneFills.of(tone, p, nested: false).rest;
    final card = CloudySeenScope(
      after: _settles,
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        // Its look says that it was answered.
        liveRegion: _sends,
        label: switch (widget.state) {
          CloudyAskState.sending => widget.words.sending,
          CloudyAskState.slow => widget.words.slow,
          _ => null,
        },
        child: CloudyAskGround(
          color: plain ? ground.withValues(alpha: 0) : ground,
          says: (tone, plain),
          child: CloudyGround(
            tone: plain ? null : tone,
            child: CloudyAskInset(
              onFold: _fold,
              label: widget.words.fold,
              pages: many,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (many) CloudyAskFold(open: _open, child: _pager(p)),
                  CloudyAskPages(
                    page: _open && _reviewing ? 1 : 0,
                    children: [
                      CloudyAskPages(
                        key: ValueKey(_turn),
                        page: _page,
                        all: !_open,
                        gap: CloudySpace.part,
                        children: [
                          for (final question in questions)
                            _QuestionView(
                              key: ValueKey(question.id),
                              card: this,
                              question: question,
                              plain: plain,
                            ),
                        ],
                      ),
                      ?_review,
                    ],
                  ),
                  if (widget.readOnly)
                    CloudyAskFold(
                      open: _open,
                      words: true,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(6, 8, 6, 4),
                        child: CloudyAskLine(
                          widget.words.viewOnly,
                          icon: CloudyAskSigns.viewOnly,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return CloudyApart(
      child: CloudyAskFold(open: !widget.folded, child: card),
    );
  }

  // Start the pages behind the review on the chosen question, without
  // sliding through the ones in between.
  int _turn = 0;

  void _edit(int page) {
    if (!_reviewing || !_open || widget.folded || _once.out) return;
    CloudyOpenedByHand.tell(context);
    if (page != _page) _turn++;
    _draft.edit(page);
  }

  Widget _pager(CloudyPalette p) {
    final words = widget.words;
    // An ink covers, so the pale one is mixed with what it lies on.
    final pale = Color.alphaBlend(
      p.text4.withValues(alpha: 0.4),
      CloudyToneFills.of(CloudyTone.needsYou, p, nested: false).rest,
    );
    Widget step(CloudyIcons icon, String label, VoidCallback? go) =>
        CloudyPressable(
          onPressed: go,
          semanticLabel: label,
          child: SizedBox.square(
            dimension: CloudyControls.inRow,
            child: Center(
              child: CloudyAskInk(
                color: go == null ? pale : p.text2,
                child: CloudyIcon(icon, size: CloudyIconSize.text),
              ),
            ),
          ),
        );
    final at = _page;
    final last = widget.questions.length - 1;
    final ltr = Directionality.of(context) == TextDirection.ltr;
    final review = _reviewing;
    // The room of the longest page it can show, so the arrows stand still.
    final style = CloudyType.word.copyWith(
      color: p.text2,
      fontFeatures: CloudyType.tnum,
      fontWeight: MediaQuery.boldTextOf(context) ? FontWeight.bold : null,
    );
    final scaler = MediaQuery.textScalerOf(context);
    double measured(String place) => TextPainter.computeWidth(
      text: TextSpan(text: place, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    );
    final widest = [
      for (var i = 1; i <= widget.questions.length; i++)
        measured(words.place(i, widget.questions.length)),
      measured(words.review),
    ].reduce((a, b) => a > b ? a : b);
    return Row(
      children: [
        step(
          ltr ? CloudyIcons.chevronLeft : CloudyIcons.chevronRight,
          words.back,
          review
              ? () => _edit(last)
              : at == 0
              ? null
              : () => _draft.page = at - 1,
        ),
        Flexible(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: CloudySpace.between,
            ),
            child: SizedBox(
              width: widest,
              child: Semantics(
                liveRegion: !review,
                child: CloudyAskSwap<String>(
                  value: review ? words.review : words.place(at + 1, last + 1),
                  builder: (context, place, _) =>
                      CloudyOwnWay(place, style: style),
                ),
              ),
            ),
          ),
        ),
        step(
          ltr ? CloudyIcons.chevronRight : CloudyIcons.chevronLeft,
          !review && _toReview ? words.review : words.goOn,
          review || widget.readOnly && at == last
              ? null
              : widget.readOnly
              ? () => _draft.page = at + 1
              : () => _next(widget.questions[at]),
        ),
        if (_fold != null) const SizedBox(width: CloudyControls.hit),
      ],
    );
  }
}

class _Review extends StatelessWidget {
  const _Review({required this.card, required this.answers});

  final _CloudyQuestionCardState card;
  final List<CloudyAnswer> answers;

  @override
  Widget build(BuildContext context) {
    final ask = card.widget;
    final words = ask.words;
    final p = CloudyTokens.of(context).palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Reason(ask: ask),
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 4, 6, 10),
          child: Semantics(
            container: true,
            header: true,
            liveRegion: true,
            child: CloudyOwnWay(
              words.reviewTitle,
              style: CloudyType.name.copyWith(color: p.text),
            ),
          ),
        ),
        CloudyBlock(
          tone: CloudyTone.needsYou,
          children: [
            for (final (i, question) in ask.questions.indexed)
              _row(p, i, question, answers[i]),
          ],
        ),
        if (!ask.readOnly) ...[
          const SizedBox(height: CloudySpace.nested),
          // It gives all the answers at once and can come where the last option
          // was tapped: it waits longer than the second half of a double tap.
          CloudySeenScope(
            after: kDoubleTapTimeout,
            child: CloudySeenGate(
              sight: false,
              onPressed: card._send,
              builder: (context, _, press) => CloudyAskButton(
                tone: CloudyAskTones(p, CloudyTone.needsYou).main,
                onPressed: press,
                semanticLabel: words.send,
                child: CloudyAskWord(words.send, maxLines: null),
              ),
            ),
          ),
          CloudyAskFold(
            open: card._missing,
            words: true,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 8, 6, 4),
              child: CloudyAskLine(
                words.nothingAtAll,
                icon: CloudyAskSigns.warning,
                color: p.warning,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _row(
    CloudyPalette p,
    int index,
    CloudyQuestion question,
    CloudyAnswer answer,
  ) {
    final title = CloudyAskText(question.text);
    final lines = [
      if (answer.skipped) card.widget.words.skipped,
      if (answer.options.isNotEmpty)
        [
          for (final option in question.options)
            if (answer.options.contains(option.id))
              CloudyAskText(option.label).spoken,
        ].join(', '),
      if (answer.words.isNotEmpty) answer.words,
      if (answer.note.isNotEmpty) answer.note,
    ];
    return CloudyBlockRow.pressable(
      onPressed: () => card._edit(index),
      semanticLabel: [title.spoken, ...lines].join('\n'),
      minHeight: CloudyControls.rowAnswer,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CloudyOwnWay(
            title.spoken,
            style: CloudyType.note.copyWith(color: p.text3),
          ),
          for (final line in lines)
            CloudyOwnWay(line, style: CloudyType.row.copyWith(color: p.text)),
        ],
      ),
    );
  }
}

class _Reason extends StatelessWidget {
  const _Reason({required this.ask});

  final CloudyQuestionCard ask;

  @override
  Widget build(BuildContext context) => CloudyAskLast<String>(
    value: ask.state == CloudyAskState.refused ? ask.reason : null,
    builder: (context, reason, _) => Padding(
      padding: const EdgeInsets.fromLTRB(6, 8, 6, 0),
      child: CloudyAskLine(
        reason,
        icon: CloudyAskSigns.warning,
        color: CloudyTokens.of(context).palette.dangerText,
        loud: true,
      ),
    ),
  );
}

/// One question: its words, its options, and the row for words of one's own.
class _QuestionView extends StatefulWidget {
  const _QuestionView({
    required this.card,
    required this.question,
    required this.plain,
    super.key,
  });

  final _CloudyQuestionCardState card;
  final CloudyQuestion question;

  /// Whether the card lies on the page as text.
  final bool plain;

  @override
  State<_QuestionView> createState() => _QuestionViewState();
}

class _QuestionViewState extends State<_QuestionView> {
  final FocusNode _writing = FocusNode();
  final FocusNode _noting = FocusNode();
  bool _had = false;
  String _gave = '';

  @override
  void initState() {
    super.initState();
    _writing.addListener(_refocused);
  }

  void _refocused() => setState(() {});

  @override
  void dispose() {
    _writing.dispose();
    _noting.dispose();
    super.dispose();
  }

  _CloudyQuestionCardState get _card => widget.card;
  CloudyQuestionCard get _ask => _card.widget;
  CloudyQuestion get _question => widget.question;
  bool get _open => _card._open;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final question = _question;
    final part = _card._draft.part(question);
    final answer = _card._answerTo(question);
    final live = _open && !_ask.readOnly;
    final many = _ask.questions.length > 1;
    final hasRow =
        !_ask.readOnly && (question.ownWords || question.several || many);
    // Whoever writes an answer is not looking at the options.
    final faint =
        live && !question.several && (part.wrote && part.picked.isEmpty);
    final options = question.options;
    final sign = _card._indexOf(question) == 0
        ? CloudyAskMark(
            beside: CloudyType.name,
            child: SizedBox.square(dimension: 16, child: _sign()),
          )
        : null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 4, 6, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: CloudySpace.between,
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: CloudyBalancedText(
                        child: CloudyAskText(question.text)
                            .draw(CloudyType.name.copyWith(color: p.text)),
                      ),
                    ),
                  ),
                  // Its room is there from the start, so no sign that comes,
                  // or fold that goes, sets the question anew.
                  if (!many && _ask.onFold != null)
                    SizedBox(
                      width: CloudyControls.inRow,
                      child: _card._fold == null
                          ? Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: sign,
                            )
                          : null,
                    )
                  else
                    ?sign,
                ],
              ),
              if (_ask.source case final source?)
                Text(source, style: CloudyType.note.copyWith(color: p.text3)),
            ],
          ),
        ),
        _Reason(ask: _ask),
        const SizedBox(height: 10),
        for (final (i, option) in options.indexed)
          _Option(
            key: ValueKey(option.id),
            view: this,
            option: option,
            picked: _open
                ? part.picked.contains(option.id)
                : answer?.options.contains(option.id) ?? false,
            note: answer?.note ?? '',
            faint: faint,
            live: live,
            first: i == 0,
            last: i == options.length - 1 && !hasRow,
          ),
        if (hasRow) _row(p, part, live: live, words: answer?.words ?? ''),
        // Somebody else's words, on a card that never had a row for them.
        if (!hasRow)
          CloudyAskFold(
            open: !_open && (answer?.words.isNotEmpty ?? false),
            child: CloudyAskTrim(
              on: widget.plain,
              child: _said(p, answer?.words ?? ''),
            ),
          ),
        CloudyAskFold(
          open: !_open && (answer?.skipped ?? false),
          words: true,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
            // Where the tick of an answer would stand.
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              heightFactor: 1,
              child: CloudyAskSign(CloudyIcons.minus, says: _ask.words.skipped),
            ),
          ),
        ),
        if (many && !_ask.readOnly)
          CloudyAskFold(
            open: live && _card._draft.editing && _had,
            child: Padding(
              padding: const EdgeInsets.only(top: CloudySpace.nested),
              child: CloudyAskButton(
                tone: CloudyAskTones(p, CloudyTone.needsYou).tile,
                onPressed: () => _card._next(question, skip: true),
                semanticLabel: _ask.words.skip,
                child: CloudyAskWord(_ask.words.skip, maxLines: null),
              ),
            ),
          )
        else if (!many)
          CloudyAskFold(
            open: live && _card._missing,
            words: true,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 8, 6, 4),
              child: CloudyAskLine(
                _ask.words.nothing,
                icon: CloudyAskSigns.warning,
                color: p.warning,
              ),
            ),
          ),
      ],
    );
  }

  // How the ask stands, where its look does not say so already.
  Widget _sign() => CloudySwap(
    focus: false,
    inTurn: true,
    state: _ask.state,
    child: switch (cloudyAskSign(_ask.state, _ask.words, allowed: null)) {
      _ when _card._opened => null,
      null => null,
      (final icon, final says) => Semantics(
        container: true,
        // It can come while nobody touches the card.
        liveRegion: !_card._slow,
        child: CloudyAskSign(icon, says: _card._slow ? null : says),
      ),
    },
  );

  static const EdgeInsetsGeometry _aroundWords = EdgeInsetsDirectional.fromSTEB(
    CloudySpace.inset,
    6,
    6,
    6,
  );

  // Somebody's own words, being written or given: they stand at the very same
  // place and break in the same lines, so the one can become the other. One
  // line stands in the middle of the button beside it; more grow the row.
  Widget _words({required Widget mark, required Widget words, Widget? end}) =>
      Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: CloudyControls.button,
              ),
              child: Center(
                heightFactor: 1,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CloudyAskMark(
                      beside: CloudyType.reading,
                      child: SizedBox(
                        width: _Tick.size,
                        child: Center(child: mark),
                      ),
                    ),
                    const SizedBox(width: _Tick.gap),
                    Expanded(child: words),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          ?end,
        ],
      );

  Widget _said(CloudyPalette p, String given) {
    // They fade with their letters on them once the card opens again.
    if (given.isNotEmpty) _gave = given;
    final words = given.isEmpty ? _gave : given;
    final row = _words(
      mark: _Tick(on: true, plain: true, p: p),
      words: CloudyAskCore(
        style: CloudyType.reading,
        child: Text(words, style: CloudyType.reading.copyWith(color: p.text)),
      ),
      end: _OnwardRoom(skip: _ask.questions.length > 1 ? _ask.words.skip : ''),
    );
    if (!_ask.reopen) {
      final rest = CloudyToneFills.of(CloudyTone.plain, p, nested: true).rest;
      return CloudyAskGround(
        color: widget.plain ? rest.withValues(alpha: 0) : rest,
        corners: CloudyRadii.allNested,
        child: Padding(padding: _aroundWords, child: row),
      );
    }
    return CloudySlot(
      tone: CloudyTone.plain,
      nested: true,
      first: true,
      last: true,
      child: CloudySeenGate(
        sight: false,
        onPressed: _open ? null : () => _card._reopen(_question),
        builder: (context, _, press) => CloudyBlockRow.pressable(
          onPressed: press,
          semanticLabel: words,
          semanticValue: _ask.words.change,
          minHeight: CloudyControls.rowAnswer,
          padding: _aroundWords,
          child: row,
        ),
      ),
    );
  }

  Widget _row(
    CloudyPalette p,
    CloudyQuestionPart part, {
    required bool live,
    required String words,
  }) {
    final question = _question;
    final many = _ask.questions.length > 1;
    final fills = CloudyToneFills.of(CloudyTone.needsYou, p, nested: true);
    final says = !_open && words.isNotEmpty;
    // A tap that answers leads away by itself: its button stays as it was
    // while the question goes.
    final here = _open && _card._here(question);
    if (here) {
      _had = many || question.several
          ? !part.isEmpty
          : part.wrote && part.picked.isEmpty;
    }
    final has = _had;
    final end = TextFieldTapRegion(
      child: _onward(p, has: has, many: many),
    );
    return CloudyAskFold(
      open: live || says,
      turns: _open,
      child: Padding(
        padding: EdgeInsets.only(
          top: question.options.isEmpty ? 0 : CloudySpace.cut,
        ),
        child: CloudyAskTrim(
          on: widget.plain && says,
          child: CloudyAskPages(
            page: says ? 1 : 0,
            cross: CloudyAskCross.same,
            // The given words take the focus only while they can be pressed.
            words: true,
            children: [
              CloudyAskGround(
                color: _writing.hasFocus ? fills.up : fills.rest,
                corners: BorderRadius.vertical(
                  top: question.options.isEmpty
                      ? const Radius.circular(CloudyRadii.nested)
                      : Radius.zero,
                  bottom: const Radius.circular(CloudyRadii.nested),
                ),
                child: ExcludeFocus(
                  excluding: says,
                  child: Padding(
                    padding: _aroundWords,
                    child: question.ownWords
                        ? _words(
                            mark: const CloudyIcon(
                              CloudyIcons.edit,
                              size: CloudyIconSize.text,
                              tone: CloudyIconTone.faint,
                            ),
                            words: CloudyInput(
                              controller: part.words,
                              focusNode: _writing,
                              variant: CloudyInputVariant.multiline,
                              place: CloudyInputPlace.none,
                              minLines: 1,
                              maxLines: 5,
                              placeholder: _ask.words.somethingElse,
                              semanticLabel: _ask.words.somethingElse,
                              textCapitalization: TextCapitalization.sentences,
                              onSubmitted: (_) => _card._next(question),
                            ),
                            end: end,
                          )
                        : Align(
                            alignment: AlignmentDirectional.centerEnd,
                            heightFactor: 1,
                            child: end,
                          ),
                  ),
                ),
              ),
              _said(p, words),
            ],
          ),
        ),
      ),
    );
  }

  // Skip while there is no answer to one of several; else the arrow: to the
  // side it goes on, up it sends.
  Widget _onward(CloudyPalette p, {required bool has, required bool many}) {
    final words = _ask.words;
    final tones = CloudyAskTones(p, CloudyTone.needsYou);
    final arrow = CloudyAskButton(
      tone: has ? tones.main : tones.off,
      onPressed: () => _card._next(_question),
      semanticLabel: !many
          ? words.send
          : _card._toReview
          ? words.review
          : words.goOn,
      child: SizedBox.square(
        dimension: CloudyControls.button,
        child: Center(
          child: CloudyIcon(
            !many
                ? CloudyIcons.arrowUp
                : Directionality.of(context) == TextDirection.ltr
                ? CloudyIcons.arrowRight
                : CloudyIcons.arrowLeft,
          ),
        ),
      ),
    );
    if (!many && _question.several) return arrow;
    return IntrinsicWidth(
      child: CloudyAskPages(
        page: has ? 1 : 0,
        cross: CloudyAskCross.place,
        children: [
          if (many)
            CloudyAskButton(
              tone: tones.off,
              onPressed: () => _card._next(_question),
              semanticLabel: words.skip,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: CloudyAskWord(words.skip),
              ),
            )
          else
            const SizedBox.square(dimension: CloudyControls.button),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            heightFactor: 1,
            child: arrow,
          ),
        ],
      ),
    );
  }
}

/// The room the button at the end of a row of words takes, with nothing in it.
class _OnwardRoom extends StatelessWidget {
  const _OnwardRoom({required this.skip});

  /// The words the button may show in place of its arrow.
  final String skip;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minWidth: CloudyControls.button),
    child: skip.isEmpty
        ? null
        : ExcludeSemantics(
            child: Opacity(
              opacity: 0,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(skip, style: CloudyType.row, maxLines: 1),
              ),
            ),
          ),
  );
}

/// One option, and the preview that opens in it.
class _Option extends StatelessWidget {
  const _Option({
    required this.view,
    required this.option,
    required this.picked,
    required this.note,
    required this.faint,
    required this.live,
    required this.first,
    required this.last,
    super.key,
  });

  final _QuestionViewState view;
  final CloudyQuestionOption option;
  final bool picked;
  final String note;
  final bool faint;
  final bool live;
  final bool first;
  final bool last;

  static const Radius _round = Radius.circular(CloudyRadii.nested);

  void _press() {
    final card = view._card;
    final question = view._question;
    if (!card._open) return card._reopen(question);
    if (option.preview != null && !question.several) {
      return card._show(question, option);
    }
    card._pick(question, option);
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final card = view._card;
    final question = view._question;
    final open = card._open;
    final previews = option.preview != null && !question.several;
    final shows = open && previews && card._preview[question.id] == option.id;
    // Opened again only by the answer itself.
    final again = !open && card.widget.reopen && picked;
    final presses = live || again;
    final tone = open ? CloudyTone.needsYou : CloudyTone.plain;
    final fills = CloudyToneFills.of(tone, p, nested: true);
    // On a quiet card the answer keeps the tile it was picked on.
    final tiled = presses || !open && picked && !view.widget.plain;
    final fill = tiled ? fills.rest : fills.rest.withValues(alpha: 0);
    // An answer that is left alone has no neighbours to be cut from.
    final corners = !open && picked
        ? CloudyRadii.allNested
        : BorderRadius.vertical(
            top: first ? _round : Radius.zero,
            bottom: last && !shows ? _round : Radius.zero,
          );
    final plain = view.widget.plain;
    return CloudyAskFold(
      open: open || picked,
      faint: faint,
      turns: open,
      // An option that cannot be pressed takes no focus by itself.
      words: !previews,
      child: Padding(
        padding: EdgeInsets.only(top: first ? 0 : CloudySpace.cut),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CloudyAskTrim(
              // Text among text: what cannot be pressed takes no room for it.
              on: plain ? picked : open && !live,
              child: CloudySeenGate(
                sight: false,
                onPressed: presses ? _press : null,
                builder: (context, _, press) => CloudyAskGround.pressed(
                  color: fill,
                  corners: corners,
                  live: presses,
                  builder: (context, draws) => _part(
                    p,
                    tone: tone,
                    draws: draws,
                    press: press,
                    again: again,
                    previews: previews,
                    shows: shows,
                  ),
                ),
              ),
            ),
            if (previews) _previewed(p, shows: shows),
            if (question.note || note.isNotEmpty)
              CloudyAskLast<String>(
                value: !open && picked && note.isNotEmpty ? note : null,
                builder: (context, note, _) => Padding(
                  // Under the words of the option.
                  padding: EdgeInsetsDirectional.fromSTEB(
                    (plain ? 6 : CloudySpace.inset) + _Tick.size + _Tick.gap,
                    0,
                    12,
                    6,
                  ),
                  child: Text(
                    note,
                    style: CloudyType.note.copyWith(color: p.text3),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _part(
    CloudyPalette p, {
    required CloudyTone tone,
    required bool draws,
    required VoidCallback? press,
    required bool again,
    required bool previews,
    required bool shows,
  }) {
    final question = view._question;
    final words = view._ask.words;
    final open = view._open;
    final label = CloudyAskText(option.label);
    final detail = option.note == null ? null : CloudyAskText(option.note!);
    final says = detail == null
        ? label.spoken
        : '${label.spoken}, ${detail.spoken}';
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        label.draw(CloudyType.row.copyWith(color: p.text)),
        ?detail?.draw(CloudyType.note.copyWith(color: p.text4)),
      ],
    );
    final tick = CloudyAskMark(
      beside: CloudyType.row,
      child: _Tick(on: picked, plain: !question.several || !open, p: p),
    );
    final content = CloudyAskPressed(
      child: CloudyAskCore(
        style: CloudyType.row,
        child: Row(
          children: [
            Expanded(
              child: question.several
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: _Tick.gap,
                      children: [
                        tick,
                        Expanded(child: text),
                      ],
                    )
                  : CloudyAskShift(
                      on: picked,
                      by: _Tick.size + _Tick.gap,
                      mark: tick,
                      child: SizedBox(width: double.infinity, child: text),
                    ),
            ),
            if (previews)
              CloudyAskFold(
                open: open,
                words: true,
                beside: true,
                child: CloudyTurning(
                  turned: shows,
                  child: const IconTheme(
                    data: IconThemeData(size: 12),
                    child: CloudyIcon(
                      CloudyIcons.chevronDown,
                      tone: CloudyIconTone.faint,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    const padding = EdgeInsetsDirectional.fromSTEB(12, 7.5, 20, 7.5);
    // While its tile fades, a last give of the press keeps the tone it had.
    final ground = draws ? tone : CloudyTone.needsYou;
    final part = press == null && !again
        ? CloudyBlockRow.pressable(
            semanticLabel: says,
            minHeight: CloudyControls.rowAnswer,
            padding: padding,
            child: content,
          )
        : CloudyBlockRow.pressable(
            onPressed: press,
            semanticLabel: says,
            semanticValue: again ? words.change : null,
            checked: question.several ? picked : null,
            selected: question.several || previews ? null : picked,
            expanded: previews && open ? shows : null,
            minHeight: CloudyControls.rowAnswer,
            padding: padding,
            child: content,
          );
    return Semantics(
      container: true,
      // An answer that stays shut is text, not a button that is off.
      excludeSemantics: press == null,
      label: press == null ? says : null,
      selected: press == null && picked ? true : null,
      child: CloudyGround(
        tone: ground,
        nested: true,
        child: draws && press != null
            ? CloudySlot(
                tone: tone,
                nested: true,
                first: first || again,
                last: (last && !shows) || again,
                child: part,
              )
            : CloudySlot.none(child: part),
      ),
    );
  }

  Widget _previewed(CloudyPalette p, {required bool shows}) {
    final card = view._card;
    final question = view._question;
    final part = card._draft.part(question);
    final words = view._ask.words;
    final fills = CloudyToneFills.of(CloudyTone.needsYou, p, nested: true);
    // Built once somebody wants to look, and kept while it folds away.
    return CloudyAskGround(
      color: fills.rest.withValues(alpha: view._open ? 1 : 0),
      corners: BorderRadius.vertical(bottom: last ? _round : Radius.zero),
      under: last ? CloudyRadii.nested : 0,
      child: CloudyAskLast<WidgetBuilder>(
        value: shows ? option.preview : null,
        swaps: false,
        builder: (context, preview, _) => Padding(
          padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 6,
            children: [
              Builder(builder: preview),
              if (question.note && !view._ask.readOnly)
                CloudyInput(
                  controller: part.note,
                  focusNode: shows ? view._noting : null,
                  placeholder: words.note,
                  semanticLabel: words.note,
                  textCapitalization: TextCapitalization.sentences,
                ),
              if (!view._ask.readOnly)
                CloudySeenGate(
                  sight: false,
                  onPressed: live ? () => card._pick(question, option) : null,
                  builder: (context, _, press) => CloudyAskButton(
                    tone: CloudyAskTones(p, CloudyTone.needsYou).main,
                    onPressed: press,
                    semanticLabel: words.pick,
                    child: CloudyAskWord(words.pick, maxLines: null),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The mark of a picked option: a box that is inked in, or, [plain], the bare
/// check it turns into.
class _Tick extends StatefulWidget {
  const _Tick({required this.on, required this.plain, required this.p});

  final bool on;
  final bool plain;
  final CloudyPalette p;

  static const double size = 18;
  static const double gap = 8;

  @override
  State<_Tick> createState() => _TickState();
}

class _TickState extends State<_Tick> with TickerProviderStateMixin {
  late final CloudyGlide _on = CloudyGlide(
    vsync: this,
    value: widget.on ? 1 : 0,
  );
  late final CloudyGlide _plain = CloudyGlide(
    vsync: this,
    value: widget.plain ? 1 : 0,
  );

  @override
  void didUpdateWidget(_Tick oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.on != widget.on) {
      _on.go(context, widget.on ? 1 : 0, moves: false);
    }
    if (oldWidget.plain != widget.plain) {
      _plain.go(context, widget.plain ? 1 : 0, moves: false);
    }
  }

  @override
  void dispose() {
    _on.dispose();
    _plain.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size.square(_Tick.size),
    painter: _TickPainter(_on, _plain, widget.p),
  );
}

class _TickPainter extends CustomPainter {
  _TickPainter(this.on, this.plain, this.p)
    : super(repaint: Listenable.merge([on, plain]));

  final CloudyGlide on;
  final CloudyGlide plain;
  final CloudyPalette p;

  @override
  void paint(Canvas canvas, Size size) {
    final on = this.on.value.clamp(0.0, 1.0);
    final plain = this.plain.value.clamp(0.0, 1.0);
    final box = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(0.75),
      const Radius.circular(5),
    );
    if (plain < 1) {
      canvas
        ..drawRRect(
          box,
          Paint()..color = p.ink.withValues(alpha: on * (1 - plain)),
        )
        ..drawRRect(
          box,
          Paint()
            ..color = p.text4.withValues(alpha: (1 - on) * (1 - plain))
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
    }
    if (on == 0) return;
    // The check is drawn in from its short end.
    final check = Path()
      ..moveTo(size.width * 0.26, size.height * 0.52)
      ..lineTo(size.width * 0.43, size.height * 0.69)
      ..lineTo(size.width * 0.75, size.height * 0.33);
    final way = check.computeMetrics().first;
    canvas.drawPath(
      way.extractPath(0, way.length * on),
      Paint()
        ..color = Color.lerp(p.onInk, p.text2, plain)!
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_TickPainter oldDelegate) => oldDelegate.p != p;
}
