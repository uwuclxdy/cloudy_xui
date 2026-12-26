// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySteps: what was done between two things that were said, as one quiet
// line that unfolds, with the requests in it at its lower end. What a step is
// stands in steps_values.dart; the rail that joins them is steps_rail.dart, the
// whole list steps_page.dart.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show BoxHeightStyle;

import 'package:cloudy_xui/src/ask.dart';
import 'package:cloudy_xui/src/ask_parts.dart' show CloudyAskSign;
import 'package:cloudy_xui/src/block.dart' show CloudySlot;
import 'package:cloudy_xui/src/code_selection.dart' show cloudyCopiesDrawn;
import 'package:cloudy_xui/src/cut_side.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/keeper.dart';
import 'package:cloudy_xui/src/kept.dart';
import 'package:cloudy_xui/src/now_line.dart' show CloudyNowRow;
import 'package:cloudy_xui/src/own_way.dart';
import 'package:cloudy_xui/src/permission_card.dart' show CloudyAsking;
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/sheet.dart';
import 'package:cloudy_xui/src/step_marks.dart';
import 'package:cloudy_xui/src/steps_now.dart';
import 'package:cloudy_xui/src/steps_page.dart';
import 'package:cloudy_xui/src/steps_rail.dart';
import 'package:cloudy_xui/src/steps_turn.dart';
import 'package:cloudy_xui/src/steps_values.dart';
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:cloudy_xui/src/words.dart';
import 'package:cloudy_xui/src/words_light.dart';
import 'package:cloudy_xui/src/words_turn.dart' show CloudyTurning;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Where the steps of a [CloudySteps] open.
enum CloudyStepsOpen {
  /// A few lines unfold in place; anything longer shows its first lines there
  /// and opens whole in a sheet.
  both,

  /// Everything unfolds in place, whatever its length.
  inPlace,

  /// The line opens the whole run in a sheet.
  inSheet,
}

/// What an agent does between two things that are said: one group, the requests
/// for leave in it included.
///
/// The group holds what is over. Folded it is one line: each kind of drawing
/// once, in the order in which they came, what the steps came to, a small dot
/// for each of them, and how many failed. A tap unfolds the rows under that
/// line, which stays as it is. Folding the group folds every step in it, so it
/// always unfolds to its rows alone.
///
/// The step at work stands under the group, plain, with three dots at its end
/// and a light running through its words. In a `CloudyChatView` with a
/// `CloudyNowLine` below, that line says it. Once it is through, the step is in
/// the group.
///
/// ```dart
/// CloudySteps(
///   steps: [
///     for (final call in work.calls)
///       CloudyStep(
///         id: call.id,
///         kind: CloudyStepKind.command,
///         words: call.words,
///         state: call.state,
///         ask: call.needsLeave ? askFor(call) : null,
///         details: (context) => CallOutput(call),
///       ),
///   ],
/// )
/// ```
///
/// A step whose [CloudyStep.ask] has no answer yet is a card at the lower end,
/// in sight while the line is folded too, and so it stays until the answer is
/// through. Allowed, it folds away and the step is at work; denied, it turns
/// into a row that says so.
///
/// A chat hands it everything that is done until somebody says something, a
/// question to the person included, and begins another one after that. What is
/// unfolded it keeps itself; in a `CloudyChatView` also while it is out of
/// reach.
class CloudySteps extends StatefulWidget {
  /// A run of [steps], first to last.
  const CloudySteps({
    required this.steps,
    super.key,
    this.title,
    this.opens = CloudyStepsOpen.both,
    this.onOpen,
    this.words = const CloudyStepsWords(),
  });

  /// The steps, whatever their state: which of them stand in the group and
  /// which is at work follows from that.
  final List<CloudyStep> steps;

  /// What the whole run came to, in place of the title it writes itself from
  /// the kinds of its [steps]: "Edited a file, ran 2 commands". A run of one
  /// step is named by that step.
  final String? title;

  /// Where the steps open.
  final CloudyStepsOpen opens;

  /// Opens the whole run, at the step with an id or at its list, in place of
  /// the package's sheet: an app with a page of its own puts a
  /// [CloudyStepsPage] there.
  final void Function(Object? step)? onOpen;

  /// The words the line says by itself.
  final CloudyStepsWords words;

  @override
  State<CloudySteps> createState() => _CloudyStepsState();
}

class _CloudyStepsState extends State<CloudySteps>
    with AutomaticKeepAliveClientMixin {
  static const CloudyKept<Set<Object>> _kept = CloudyKept('steps');

  // Stands in the kept set for the line itself.
  static const Object _line = #line;

  late final Set<Object> _open = {...?_kept.read(context)};

  // The steps that are over, in the order they ended, as their rows show them;
  // those at work; and those that are still a card.
  List<CloudyStep> _done = const [];
  List<CloudyStep> _running = const [];
  List<CloudyStep> _waiting = const [];
  List<Object> _order = const [];

  // The requests of the steps: an app may let go of one once it is answered.
  final Map<Object, CloudyStepAsk> _asks = {};
  final Map<Object, bool> _gave = {};

  // Those whose card folds away instead of turning into their row: they were
  // allowed and run first, a card over theirs still waits, or the line is
  // folded and says itself what their rows would.
  final Set<Object> _taken = {};

  // When each step at work was first seen so.
  final Map<Object, DateTime> _began = {};

  // What an open sheet shows; it goes on hearing of new steps.
  late final ValueNotifier<_Whole> _whole = ValueNotifier((widget, _all));
  bool _telling = false;

  // What the line under the chat shares with the runs in it, and what this run
  // has for itself where there is none.
  CloudyStepsNow? _chat;
  final CloudyStepsNow _own = CloudyStepsNow();
  bool get _lined => _chat?.lined.value ?? false;

  List<CloudyStep> get _all => [..._done, ..._running];

  // The line goes on saying what runs or waits here.
  @override
  bool get wantKeepAlive => _running.isNotEmpty || _waiting.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _sort();
    // One that was open by itself has got company while nobody saw it.
    if (_done.length > 1 && !_unfolded) _open.clear();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final chat = CloudyStepsNowScope.maybeOf(context);
    if (!identical(chat, _chat)) {
      _chat?.lined.removeListener(_relined);
      _chat?.tell(this, null);
      _chat = chat?..lined.addListener(_relined);
    }
    _tell();
  }

  void _relined() => setState(_tell);

  @override
  void didUpdateWidget(CloudySteps oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.opens != widget.opens) _open.clear();
    final only = _done.length == 1 ? _done.single.id : null;
    _sort();
    // One step that was open goes on open as the first of several.
    if (_done.length > 1 && _open.contains(only) && _open.add(_line)) {
      _kept.write(context, {..._open});
    }
    _tell();
    updateKeepAlive();
    if (_telling) return;
    _telling = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _telling = false;
      if (mounted) _whole.value = (widget, _all);
    });
  }

  @override
  void dispose() {
    _chat?.lined.removeListener(_relined);
    _chat?.tell(this, null);
    _own.dispose();
    _whole.dispose();
    super.dispose();
  }

  void _sort() {
    final known = {
      for (final step in _running) step.id,
      for (final step in _waiting) step.id,
    };
    final cards = {for (final step in _waiting) step.id};
    final done = <Object, CloudyStep>{};
    final running = <CloudyStep>[];
    final waiting = <CloudyStep>[];
    for (final step in widget.steps) {
      final id = step.id;
      if (step.ask case final ask?) _asks[id] = ask;
      if (cloudyStepWaits(step)) {
        // Sent back: whatever was answered is not.
        if (!cards.contains(id)) _gave.remove(id);
        _taken.remove(id);
        waiting.add(step);
        continue;
      }
      final shown = cloudyStepAnswered(step, widget.words.ask, gave: _gave[id]);
      final runs = shown.state == CloudyStepState.running;
      if (cards.contains(id) && (runs || waiting.isNotEmpty)) _taken.add(id);
      runs ? running.add(shown) : done[id] = shown;
    }
    if (done.length > 1 && !_unfolded) {
      _taken.addAll(cards.where(done.containsKey));
    }
    // One that ends stands under those that ended before it; one the app only
    // now tells of stands where the app has it.
    final order = [
      for (final id in _order)
        if (done.containsKey(id)) id,
    ];
    final placed = {...order};
    Object? before;
    for (final id in done.keys) {
      if (placed.add(id)) {
        known.contains(id)
            ? order.add(id)
            : order.insert(before == null ? 0 : order.indexOf(before) + 1, id);
      }
      before = id;
    }
    _order = order;
    _done = [for (final id in order) done[id]!];
    _running = running;
    _waiting = waiting;
  }

  void _tell() {
    final (now, rest) = _lined ? (_chat!, _own) : (_own, _chat);
    rest?.tell(this, null);
    final step = _running.lastOrNull;
    _began.removeWhere((id, _) => _running.every((step) => step.id != id));
    for (final step in _running) {
      _began[step.id] ??= DateTime.now();
    }
    final asks = _waiting.any((step) => _isOpen(step.ask!));
    if (step == null) return now.tell(this, null, asks: asks);
    final words = widget.words;
    final others = _running.length - 1;
    now.tell(
      this,
      CloudyStepNow(
        id: step.id,
        words: step.drawnWords,
        since: step.since ?? _began[step.id]!,
        note: switch ([?step.drawnNote, if (others > 0) '+$others']) {
          [] => null,
          final said => said.join('  '),
        },
        label: [
          words.describe(step),
          if (others > 0) words.more(others),
        ].join(', '),
        from: (this, 'now'),
        onPressed: step.details == null
            ? null
            : () => _openWhole((this, 'now'), step.id),
      ),
      asks: asks,
    );
  }

  // Whether the reader is the one it waits for: not while an answer is on its
  // way, and not where they may only look.
  static bool _isOpen(CloudyStepAsk ask) =>
      !ask.readOnly &&
      (ask.state == CloudyAskState.open || ask.state == CloudyAskState.refused);

  bool get _unfolded =>
      widget.opens != CloudyStepsOpen.inSheet && _open.contains(_line);

  void _toggle(Object id) {
    CloudyOpenedByHand.tell(context);
    setState(() {
      final shuts = _open.remove(id);
      if (!shuts) _open.add(id);
      if (id != _line) return;
      _lone = null;
      _folding = {if (shuts) ..._open};
      if (shuts) _open.clear();
    });
    _kept.write(context, {..._open});
  }

  // What was open in a group that shuts goes with it as it stands: the group
  // is one movement. Nothing of it is there once the group opens again.
  Set<Object> _folding = const {};

  // The sheet grows out of what was pressed.
  void _openWhole(Object from, [Object? step]) {
    if (widget.onOpen case final open?) return open(step);
    final whole = _whole;
    unawaited(
      showCloudySheet<void>(
        context: context,
        from: from,
        fits: true,
        builder: (context, scroll) => ValueListenableBuilder(
          valueListenable: whole,
          builder: (context, whole, _) => CloudyStepsPage(
            steps: whole.$2,
            title: whole.$1.title,
            first: step,
            words: whole.$1.words,
            controller: scroll,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final ground = CloudyGround.maybeOf(context);
    final nested = ground != null;
    final tone = ground?.tone ?? CloudyTone.plain;
    final p = CloudyTokens.of(context).palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CloudyOpaqueGround(
          kind: CloudyGroundKind.card,
          child: CloudySlot.none(
            child: CloudyGround(
              tone: tone,
              nested: nested,
              child: _rail(context, (
                fill: CloudyToneFills.of(tone, p, nested: nested).rest,
                corners: nested ? CloudyRadii.allNested : CloudyRadii.allBlock,
              )),
            ),
          ),
        ),
        if (!_lined)
          CloudySwap(
            room: CloudySwapRoom.glides,
            state: #now,
            child: _running.isEmpty
                ? null
                : Padding(
                    // As far from the block as the line under a chat.
                    padding: const EdgeInsets.only(top: CloudySpace.part),
                    child: CloudyNowRow(now: _own),
                  ),
          ),
      ],
    );
  }

  // The step that stood for the whole run, shut: its row leaves its words to
  // the line, where they turn into the line's own.
  CloudyStep? _lone;

  Widget _rail(BuildContext context, CloudyRailGround ground) {
    final steps = _done;
    final words = widget.words;
    final failed = steps
        .where((step) => step.state == CloudyStepState.failed)
        .length;
    final denied = steps
        .where((step) => step.state == CloudyStepState.denied)
        .length;
    // One step is its own line, and so is a request that comes first.
    final headed = steps.length > 1;
    final inSheet = widget.opens == CloudyStepsOpen.inSheet;
    final open = headed && _unfolded;
    final shown = _shown(steps);
    final title = widget.title ?? words.titleOf(steps);
    if (!headed) {
      final only = steps.singleOrNull;
      _lone = only == null || _open.contains(only.id) ? null : only;
    }
    final drawings = [
      ...{for (final step in steps) step.icon ?? step.kind.icon},
    ];
    return CloudyStepsRail(
      ground: ground,
      iconY: CloudyStepRow.iconY(context),
      waitsY: CloudyAsking.markY(context),
      headed: headed,
      open: open || !headed,
      lead: CloudyStepDrawings([...drawings.take(1)]),
      leadStays: steps.firstOrNull?.state != CloudyStepState.failed,
      endStays: steps.firstOrNull?.details != null,
      press: headed
          ? CloudyPressable(
              id: (this, 'line'),
              onPressed: () =>
                  inSheet ? _openWhole((this, 'line')) : _toggle(_line),
              semanticLabel: [
                title ?? steps.last.words,
                if (failed > 0) words.failures(failed),
                if (denied > 0) words.denied(denied),
              ].join(', '),
              expanded: inSheet ? null : open,
              corners: cloudyLooseCorners(context),
              groundInset: const EdgeInsets.all(CloudySpace.loose),
              child: const SizedBox.expand(),
            )
          : null,
      end: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Failures(failed),
          CloudyStepEnd(null, opens: true, open: open, sideways: inSheet),
        ],
      ),
      head: CloudyStepDots(
        [if (headed) ...steps.map((step) => step.state)],
        child: _Head(
          name: headed ? title ?? steps.last.drawnWords : null,
          stood: _lone?.drawnWords,
          drawings: headed ? drawings.sublist(1) : const [],
          // Nothing was done: the line says what became of it.
          note: headed && title == null ? steps.last.drawnNote : null,
        ),
      ),
      rows: [
        for (final step in shown)
          CloudyRailRow(
            id: _taken.contains(step.id) ? (#taken, step.id) : step.id,
            icon: CloudyStepIcon(step),
            running: false,
            body: (context) => _body(
              step,
              alone: !headed,
              wordless: headed && !open && step.id == _lone?.id,
              last: step == steps.last && shown.length == steps.length,
            ),
          ),
        for (final step in widget.steps)
          if (_waits(step.id) || _taken.contains(step.id))
            CloudyRailRow(
              id: step.id,
              icon: CloudyStepIcon(step, waits: true),
              running: false,
              waits: true,
              leaves: !_waits(step.id),
              body: (context) => _asking(step),
            ),
      ],
      foot: shown.length == steps.length
          ? null
          : _WholeRow(
              words.allSteps(steps.length),
              id: (this, 'all'),
              onPressed: () => _openWhole((this, 'all')),
              inset: CloudyStepsRail.wordsAt,
            ),
    );
  }

  // In place of a long run its telling steps: what failed, what was changed,
  // then the newest, in the order they ended.
  List<CloudyStep> _shown(List<CloudyStep> steps) {
    const most = 5;
    if (widget.opens != CloudyStepsOpen.both || steps.length <= most) {
      return steps;
    }
    int rank(CloudyStep step) => step.state == CloudyStepState.failed
        ? 0
        : step.kind == CloudyStepKind.change
        ? 1
        : 2;
    final order = [for (final (i, step) in steps.indexed) (i, rank(step))]
      ..sort((a, b) => a.$2 != b.$2 ? a.$2 - b.$2 : b.$1 - a.$1);
    final picked = {for (final (i, _) in order.take(most)) i};
    return [
      for (final (i, step) in steps.indexed)
        if (picked.contains(i)) step,
    ];
  }

  // The row of a step that is over. One that was a card until then is the same
  // widget as that card, so that it turns into the row where it stands.
  Widget _body(
    CloudyStep step, {
    required bool alone,
    required bool wordless,
    required bool last,
  }) {
    final row = _row(step, alone: alone, wordless: wordless, last: last);
    return _asks.containsKey(step.id) && !_taken.contains(step.id)
        ? _asking(step, row: row)
        : row;
  }

  // With no row to turn into it stays the card it is.
  Widget _asking(CloudyStep step, {Widget? row}) => CloudyAsking(
    id: step.id,
    ask: _heard(step.id, _asks[step.id]!),
    judging: _asks[step.id]!.judging,
    words: widget.words.ask,
    row: row ?? const SizedBox.shrink(),
    whole: row == null,
  );

  // Whether the step [id] is still a card, as the app says it.
  bool _waits(Object id) => _waiting.any((step) => step.id == id);

  // The request as its card shows it. It hears here first what is answered,
  // and a card that is on its way out is not asked any more.
  CloudyStepAsk _heard(Object id, CloudyStepAsk ask) => CloudyStepAsk(
    title: ask.title,
    purpose: ask.purpose,
    meta: ask.meta,
    body: ask.body,
    risk: ask.risk,
    always: ask.always,
    state: !_waits(id) && cloudyAskStands(ask.state)
        ? CloudyAskState.answered
        : ask.state,
    allowed: ask.allowed,
    reason: ask.reason,
    readOnly: ask.readOnly,
    onAllow: ({required always}) {
      if (!_waits(id)) return;
      _gave[id] = true;
      ask.onAllow(always: always);
    },
    onDeny: () {
      if (!_waits(id)) return;
      _gave[id] = false;
      ask.onDeny();
    },
  );

  // The only step there is stands for the whole run.
  Widget _row(
    CloudyStep step, {
    required bool alone,
    required bool wordless,
    required bool last,
  }) {
    final sideways = alone && widget.opens == CloudyStepsOpen.inSheet;
    final id = (this, 'line');
    return CloudyStepRow(
      step: step,
      words: widget.words,
      id: sideways ? id : null,
      wordless: wordless,
      open: _open.contains(step.id) || !alone && _folding.contains(step.id),
      sideways: sideways,
      onPressed: step.details == null
          ? null
          : () => sideways
                ? _openWhole(id, _running.isEmpty ? step.id : null)
                : _toggle(step.id),
      details: () => _details(step, last: last),
    );
  }

  Widget _details(CloudyStep step, {required bool last}) {
    final details = Builder(key: ValueKey(step.id), builder: step.details!);
    // It stands as clear of its own line as of the next one: two grounds need
    // more air between them than two lines of words.
    return CloudyGlideBuilder(
      // The next row brings room of its own; the edge of the block does not.
      to: last ? CloudySpace.inset : CloudySpace.nested,
      builder: (context, under, details) => Padding(
        padding: EdgeInsetsDirectional.fromSTEB(
          CloudyStepsRail.wordsAt,
          CloudySpace.nested,
          CloudySpace.inset,
          under,
        ),
        child: details,
      ),
      child: widget.opens == CloudyStepsOpen.inPlace
          ? details
          : _FirstLines(
              fromEnd: step.state == CloudyStepState.failed,
              more: _WholeRow(
                widget.words.whole,
                id: (this, step.id),
                onPressed: () => _openWhole((this, step.id), step.id),
              ),
              child: details,
            ),
    );
  }
}

/// What the sheet of a run shows: the run, and its steps as their rows show
/// them, those at work last.
typedef _Whole = (CloudySteps run, List<CloudyStep> steps);

/// The words of the line, folded or open. They change half a beat after those
/// of the line under the chat, in the same way.
class _Head extends StatelessWidget {
  const _Head({
    required this.name,
    required this.stood,
    required this.drawings,
    required this.note,
  });

  /// Null while one row stands for all of them.
  final String? name;

  /// What that row said.
  final String? stood;

  /// Those that stand after the rail's own one.
  final List<CloudyIcons> drawings;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final note = this.note;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: CloudyStepsRail.over),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          CloudyTurningWords(
            name,
            stood: name == null ? null : stood,
            late: CloudyTurning.later,
            style: CloudyType.reading.copyWith(color: p.text2),
            beforeState: drawings.length,
            before: CloudyStepDrawings(drawings, joined: true),
          ),
          CloudySwap(
            focus: false,
            room: CloudySwapRoom.glides,
            inTurn: true,
            state: note,
            child: note == null
                ? null
                : cloudyCopiesDrawn(
                    note,
                    CloudyOwnWay(
                      note,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CloudyType.note.copyWith(color: p.text4),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// The sign of a failure, and how many there were where it was more than one.
/// Nothing stands beside them that would have to make room, so theirs is there
/// at once and they come in it whole.
class _Failures extends StatelessWidget {
  const _Failures(this.count);

  final int count;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      CloudySwap(
        focus: false,
        grows: true,
        alignment: Alignment.center,
        child: count == 0 ? null : const CloudyFailedStone(),
      ),
      CloudySwap(
        focus: false,
        inTurn: true,
        state: count,
        child: count < 2
            ? null
            : Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: CloudySpace.nested,
                ),
                child: Text(
                  '$count',
                  style: CloudyType.note.copyWith(
                    color: CloudyTokens.of(context).palette.text3,
                  ),
                ),
              ),
      ),
    ],
  );
}

/// What stands at the end of a step's line: how much it changed, that it
/// failed, and where it leads. Whatever joins or leaves makes its own room, and
/// the arrow stands still. Internal.
class CloudyStepEnd extends StatefulWidget {
  /// Constructs the end of [step]'s line; null for a line of several steps.
  const CloudyStepEnd(
    this.step, {
    required this.opens,
    required this.open,
    super.key,
    this.sideways = false,
  });

  /// The step.
  final CloudyStep? step;

  /// Whether the line opens anything.
  final bool opens;

  /// Whether what it opens is open.
  final bool open;

  /// Whether it leads to a page.
  final bool sideways;

  @override
  State<CloudyStepEnd> createState() => _CloudyStepEndState();
}

class _CloudyStepEndState extends State<CloudyStepEnd> {
  final CloudyPlaces _fold = CloudyPlaces();

  Widget? _joining(Object place, Widget? child) => _fold(
    place,
    focus: false,
    room: CloudySwapRoom.widens,
    inTurn: true,
    alignment: AlignmentDirectional.centerEnd,
    child == null
        ? null
        : Padding(
            padding: const EdgeInsetsDirectional.only(
              start: CloudySpace.between,
            ),
            child: child,
          ),
  );

  @override
  Widget build(BuildContext context) {
    final step = widget.step;
    final counts = step?.added != null || step?.removed != null;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ?_joining(#counts, counts ? CloudyStepCounts(step!) : null),
        ?_joining(#sign, switch (step) {
          CloudyAnsweredStep(:final sign?) => CloudyAskSign(sign),
          _ => null,
        }),
        ?_joining(
          #failed,
          step?.state == CloudyStepState.failed
              ? const CloudyFailedStone()
              : null,
        ),
        ?_joining(
          #arrow,
          widget.opens
              ? CloudyStepArrow(open: widget.open, sideways: widget.sideways)
              : null,
        ),
      ],
    );
  }
}

/// The arrow at a row's end: down, up once it is open, or on to a page.
/// Internal.
class CloudyStepArrow extends StatelessWidget {
  /// Constructs the arrow.
  const CloudyStepArrow({required this.open, super.key, this.sideways = false});

  /// Whether what it opens is open.
  final bool open;

  /// Whether it leads to a page.
  final bool sideways;

  @override
  Widget build(BuildContext context) {
    final icon = IconTheme(
      data: IconThemeData(
        color: CloudyTokens.of(context).palette.text4,
        size: 12,
      ),
      child: CloudyIcon(
        !sideways
            ? CloudyIcons.chevronDown
            : Directionality.of(context) == TextDirection.ltr
            ? CloudyIcons.chevronRight
            : CloudyIcons.chevronLeft,
      ),
    );
    if (sideways) return icon;
    return CloudyGlideBuilder(
      to: open ? 1 : 0,
      builder: (context, open, child) =>
          Transform.scale(scaleY: 1 - 2 * open, child: child),
      child: icon,
    );
  }
}

/// How many lines a step added and removed. Internal.
class CloudyStepCounts extends StatelessWidget {
  /// Constructs the counts of [step].
  const CloudyStepCounts(this.step, {super.key});

  /// The step.
  final CloudyStep step;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final style = CloudyType.codeLines.copyWith(fontWeight: CloudyType.w500);
    return Row(
      mainAxisSize: MainAxisSize.min,
      // The sign stands before its number in every script.
      textDirection: TextDirection.ltr,
      children: [
        _count('+', step.added, style.copyWith(color: p.success)),
        _count(
          '-',
          step.removed,
          style.copyWith(color: p.dangerText),
          gap: step.added == null ? 0 : CloudySpace.nested,
        ),
      ],
    );
  }

  static Widget _count(
    String sign,
    int? lines,
    TextStyle style, {
    double gap = 0,
  }) => CloudySwap(
    focus: false,
    room: CloudySwapRoom.widens,
    inTurn: true,
    alignment: AlignmentDirectional.centerEnd,
    state: lines,
    child: lines == null
        ? null
        : Padding(
            padding: EdgeInsets.only(left: gap),
            child: Text(
              '$sign$lines',
              textDirection: TextDirection.ltr,
              style: style,
            ),
          ),
  );
}

/// A step's row, its drawing left out: the rail draws that. Internal.
class CloudyStepRow extends StatefulWidget {
  /// Constructs the row.
  const CloudyStepRow({
    required this.step,
    required this.words,
    required this.onPressed,
    super.key,
    this.open = false,
    this.details,
    this.sideways = false,
    this.wordless = false,
    this.id,
  });

  /// The step.
  final CloudyStep step;

  /// What a page finds its line by.
  final Object? id;

  /// What it says to a screen reader.
  final CloudyStepsWords words;

  /// Opens it; null for one that holds nothing.
  final VoidCallback? onPressed;

  /// Whether its [details] are unfolded.
  final bool open;

  /// Builds what unfolds under it.
  final ValueGetter<Widget>? details;

  /// Whether it leads to a page.
  final bool sideways;

  /// Whether something else draws its words where they stand.
  final bool wordless;

  static double _line(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(CloudyType.reading.fontSize!) *
      CloudyType.reading.height!;

  /// The middle of a row's first line.
  static double iconY(BuildContext context) =>
      CloudyStepsRail.over + _line(context) / 2;

  @override
  State<CloudyStepRow> createState() => _CloudyStepRowState();
}

class _CloudyStepRowState extends State<CloudyStepRow> {
  // A step gains what it holds as it ends: its line goes on changing while it
  // becomes a button.
  final GlobalKey _line = GlobalKey(debugLabel: 'CloudyStepRow line');
  final CloudyPlaces _fold = CloudyPlaces();

  static const double _picture = 32;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final step = widget.step;
    final onPressed = widget.onPressed;
    final words = step.drawnWords;
    final note = step.drawnNote;
    final runs = step.state == CloudyStepState.running;
    final style = CloudyType.reading.copyWith(
      // One that did nothing says so quietly.
      color: step.state == CloudyStepState.denied ? p.text3 : p.text2,
    );
    // All of it stands on the first line, whatever comes under that.
    Widget onLine(Widget child) => SizedBox(
      height: CloudyStepRow._line(context),
      child: Align(widthFactor: 1, child: child),
    );
    final line = Padding(
      key: _line,
      padding: const EdgeInsetsDirectional.fromSTEB(
        CloudyStepsRail.wordsAt,
        CloudyStepsRail.over,
        CloudySpace.inset + 4,
        CloudyStepsRail.over,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Opacity(
                  opacity: widget.wordless ? 0 : 1,
                  child: CloudyLightSweep(
                    active: runs,
                    child: CloudySwap(
                      focus: false,
                      inTurn: true,
                      state: cloudyWords(step.words),
                      child: CloudyClock(
                        builder: (context, vsync) => CloudyWords(
                          runs ? cloudyGoesOn(words) : words,
                          vsync: vsync,
                          glidesHeight: false,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: style,
                        ),
                      ),
                    ),
                  ),
                ),
                ?_fold(
                  #note,
                  focus: false,
                  state: note,
                  inTurn: true,
                  note == null
                      ? null
                      : cloudyCopiesDrawn(
                          note,
                          CloudyOwnWay(
                            note,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: CloudyType.note.copyWith(color: p.text4),
                          ),
                        ),
                ),
              ],
            ),
          ),
          if (_fold(
                #picture,
                focus: false,
                room: CloudySwapRoom.widens,
                inTurn: true,
                alignment: AlignmentDirectional.centerEnd,
                step.picture == null ? null : _framed(step.picture!, p),
              )
              case final picture?)
            onLine(picture),
          onLine(
            CloudyStepEnd(
              step,
              opens: onPressed != null,
              open: widget.open,
              sideways: widget.sideways,
            ),
          ),
        ],
      ),
    );
    final row = onPressed == null
        ? Semantics(
            container: true,
            label: widget.words.describe(step),
            child: ExcludeSemantics(child: line),
          )
        : CloudyPressable(
            id: widget.id,
            onPressed: onPressed,
            semanticLabel: widget.words.describe(step),
            expanded: widget.sideways ? null : widget.open,
            corners: cloudyLooseCorners(context),
            groundInset: const EdgeInsets.all(CloudySpace.loose),
            child: line,
          );
    if (widget.details == null) return row;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [row, ?_fold(#details, widget.open ? widget.details!() : null)],
    );
  }

  // A picture is higher than a line and must not make its row so.
  static Widget _framed(Widget picture, CloudyPalette p) => Padding(
    padding: const EdgeInsetsDirectional.only(start: CloudySpace.between),
    child: SizedBox(
      width: _picture,
      height: 0,
      child: OverflowBox(
        maxHeight: _picture,
        child: ClipRRect(
          borderRadius: const BorderRadius.all(
            Radius.circular(CloudySpace.nested),
          ),
          child: SizedBox.square(
            dimension: _picture,
            child: ColoredBox(
              color: p.surface2,
              child: FittedBox(
                fit: BoxFit.cover,
                clipBehavior: Clip.hardEdge,
                child: picture,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The row that leads to all of something.
class _WholeRow extends StatelessWidget {
  const _WholeRow(
    this.words, {
    required this.id,
    required this.onPressed,
    this.inset,
  });

  final String words;
  final Object id;
  final VoidCallback onPressed;
  final double? inset;

  @override
  Widget build(BuildContext context) => CloudyBlockRow.pressable(
    id: id,
    onPressed: onPressed,
    semanticLabel: words,
    padding: EdgeInsetsDirectional.fromSTEB(
      inset ?? CloudySpace.inset,
      CloudySpace.between,
      inset == null ? CloudySpace.inset : CloudySpace.inset + 4,
      CloudySpace.between,
    ),
    child: Row(
      children: [
        Expanded(
          child: CloudyClock(
            builder: (context, vsync) => CloudyWords(
              words,
              vsync: vsync,
              style: CloudyType.word.copyWith(
                color: CloudyTokens.of(context).palette.text,
              ),
            ),
          ),
        ),
        const CloudyStepArrow(open: false, sideways: true),
      ],
    ),
  );
}

/// [child] whole when it is short; else its first lines, or with [fromEnd] its
/// last, cut between two of them, and [more] under it.
class _FirstLines extends SlottedMultiChildRenderObjectWidget<bool, RenderBox> {
  const _FirstLines({
    required this.child,
    required this.more,
    required this.fromEnd,
  });

  final Widget child;
  final Widget more;
  final bool fromEnd;

  @override
  Iterable<bool> get slots => const [false, true];

  @override
  Widget? childForSlot(bool slot) => slot ? more : child;

  @override
  _RenderFirstLines createRenderObject(BuildContext context) =>
      _RenderFirstLines()..fromEnd = fromEnd;

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderFirstLines renderObject,
  ) => renderObject.fromEnd = fromEnd;
}

class _RenderFirstLines extends RenderBox
    with SlottedContainerRenderObjectMixin<bool, RenderBox> {
  // About eight lines of code under a line of its own.
  static const double _room = 208;

  // Something hardly longer than that is shown whole.
  static const double _spare = 44;

  bool _fromEnd = false;
  // Written by the widget alone, which never reads it back.
  // ignore: avoid_setters_without_getters
  set fromEnd(bool value) {
    if (value == _fromEnd) return;
    _fromEnd = value;
    markNeedsLayout();
  }

  RenderBox get _all => childForSlot(false)!;
  RenderBox get _more => childForSlot(true)!;

  // Whether it is cut, and where it shows and from where.
  bool _cut = false;
  double _shown = 0;
  double _from = 0;

  @override
  void performLayout() {
    final across = BoxConstraints.tightFor(width: constraints.maxWidth);
    _all.layout(across, parentUsesSize: true);
    // Also while it is not shown: a part without a size trips whoever walks
    // the tree.
    _more.layout(across, parentUsesSize: true);
    final height = _all.size.height;
    _cut = height > _room + _spare;
    if (!_cut) {
      _from = 0;
      _shown = height;
      size = constraints.constrain(Size(constraints.maxWidth, height));
      return;
    }
    if (_fromEnd) {
      _from = _between(height - _room, up: false);
      _shown = height - _from;
    } else {
      _from = 0;
      _shown = _between(_room, up: true);
    }
    (_all.parentData! as BoxParentData).offset = Offset(0, -_from);
    (_more.parentData! as BoxParentData).offset = Offset(0, _shown);
    size = constraints.constrain(
      Size(constraints.maxWidth, _shown + _more.size.height),
    );
  }

  // The place next to [y] that runs through no line of text.
  double _between(double y, {required bool up}) {
    final lines = <(double, double)>[];
    void look(RenderObject at, double top) {
      var here = top;
      if (at.parentData case BoxParentData(:final offset)) here += offset.dy;
      if (at is RenderParagraph) {
        final near = y - here;
        final from = at.getPositionForOffset(Offset(0, near - 40)).offset;
        final to = at.getPositionForOffset(Offset(0, near + 40)).offset;
        for (final box in at.getBoxesForSelection(
          TextSelection(baseOffset: from, extentOffset: math.max(from, to)),
          boxHeightStyle: BoxHeightStyle.max,
        )) {
          lines.add((here + box.top, here + box.bottom));
        }
      }
      at.visitChildren((child) => look(child, here));
    }

    // Its own offset is what this is about to set.
    _all.visitChildren((child) => look(child, 0));
    var cut = y;
    for (var i = 0; i < 8; i++) {
      final through = lines.where(
        (line) => line.$1 < cut - 0.5 && line.$2 > cut + 0.5,
      );
      if (through.isEmpty) break;
      cut = up
          ? through.map((line) => line.$1).reduce(math.min)
          : through.map((line) => line.$2).reduce(math.max);
    }
    return cut;
  }

  final LayerHandle<ClipRRectLayer> _clip = LayerHandle<ClipRRectLayer>();

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }

  Rect get _window => Rect.fromLTWH(0, 0, size.width, _shown);

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_cut) {
      _clip.layer = null;
      context.paintChild(_all, offset);
      return;
    }
    _clip.layer = context.pushClipRRect(
      needsCompositing,
      offset,
      _window,
      cloudyCutOutline(CloudyRadii.allNested, _window.size, (
        left: 0,
        top: _from,
        right: 0,
        bottom: _all.size.height - _from - _shown,
      )),
      (context, offset) => context.paintChild(_all, offset + Offset(0, -_from)),
      oldLayer: _clip.layer,
    );
    context.paintChild(_more, offset + Offset(0, _shown));
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    if (_cut &&
        result.addWithPaintOffset(
          offset: Offset(0, _shown),
          position: position,
          hitTest: (result, at) => _more.hitTest(result, position: at),
        )) {
      return true;
    }
    if (!_window.contains(position)) return false;
    return result.addWithPaintOffset(
      offset: Offset(0, -_from),
      position: position,
      hitTest: (result, at) => _all.hitTest(result, position: at),
    );
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    visitor(_all);
    if (_cut) visitor(_more);
  }

  @override
  Rect? describeApproximatePaintClip(RenderObject child) =>
      _cut && identical(child, _all) ? _window : null;

  @override
  bool paintsChild(RenderBox child) => _cut || identical(child, _all);
}
