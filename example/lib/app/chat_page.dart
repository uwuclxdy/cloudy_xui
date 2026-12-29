// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// A session's chat: its head with what it knows about itself, everything said
// in it, and the box.
//
// PLACEHOLDER(copy): every word in this file.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/app/account.dart';
import 'package:cloudy_xui_example/app/chat_box.dart';
import 'package:cloudy_xui_example/app/now.dart';
import 'package:cloudy_xui_example/app/said.dart';
import 'package:cloudy_xui_example/app/said_row.dart';
import 'package:cloudy_xui_example/app/session.dart';
import 'package:cloudy_xui_example/app/studio.dart';
import 'package:material_ui/material_ui.dart';

// The room between two meters side by side, in px.
const double _meterGap = 24;

/// The page of one session.
class ChatPage extends StatefulWidget {
  /// Constructs the page of [session].
  const ChatPage(this.session, {required this.studio, super.key});

  /// The session.
  final Session session;

  /// The app's store.
  final Studio studio;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final CloudyChatController _chat = CloudyChatController();

  Session get _session => widget.session;

  final ValueNotifier<Set<Question>> _folded = ValueNotifier({});

  late final Widget _foot = CloudyJumpRow(
    controller: _chat,
    child: ValueListenableBuilder(
      valueListenable: _folded,
      child: ChatBox(_session, studio: widget.studio, onSent: _chat.sent),
      builder: (context, folded, box) {
        final first = folded.firstOrNull;
        return CloudyAskBar(
          title: first?.questions.first.text,
          others: first == null ? 0 : folded.length - 1,
          marks: true,
          onOpen: () {
            if (first == null) return;
            _folded.value = {...folded}..remove(first);
            _chat.show(first.id);
          },
          child: box!,
        );
      },
    ),
  );

  late final Widget _now = SessionNow(_session, studio: widget.studio);

  // Each row listens to what it shows, so it is made once.
  final Map<Said, Widget> _made = {};

  Widget _row(Said said) => _made[said] ??= said is Question
      ? ValueListenableBuilder(
          valueListenable: _folded,
          builder: (context, folded, _) => SaidRow(
            said,
            session: _session,
            studio: widget.studio,
            folded: folded.contains(said),
            onFold: () => _folded.value = {..._folded.value, said},
          ),
        )
      : SaidRow(said, session: _session, studio: widget.studio);

  @override
  void initState() {
    super.initState();
    _session.looked = true;
    // A session that has just been started: its first message still flies.
    if (_session.said.all case [final Asked first]) _chat.sent(first.id);
  }

  @override
  void dispose() {
    _session.looked = false;
    _folded.dispose();
    _chat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: widget.studio.online,
    builder: (context, online, _) => CloudyScreen(
      head: ValueListenableBuilder(
        valueListenable: _session.cards,
        builder: (context, card, _) => _head(context, card, online: online),
      ),
      notice: online
          ? null
          : CloudyScreenNotice(
              'No connection. This is from 14:02.',
              lost: true,
              onRetry: () => widget.studio.online.value = true,
            ),
      body: (context, padding) => ListenableBuilder(
        listenable: _session.said,
        builder: (context, _) => _rows(padding),
      ),
      foot: _foot,
    ),
  );

  Widget _head(BuildContext context, SessionCard card, {required bool online}) {
    return CloudyTopBar(
      title: card.name,
      titleTag: 'name',
      meta: CloudyMetaLine(
        owner: card.account,
        place: card.folder,
        // A plan that is through says nothing more.
        count: card.tone == null ? 0 : card.steps,
        done: card.done,
        tone: card.tone,
        stale: !online,
        figure: online && card.speed > 0 ? '${card.speed} tok/s' : null,
      ),
      spokenMeta: [
        card.stateName,
        card.account,
        card.folder,
        if (card.steps > 0) '${card.done} of ${card.steps} steps',
      ].join(', '),
      end: CloudyRing(
        value: card.memory,
        size: CloudyRingSize.head,
        semanticLabel: 'Context',
      ),
      details: _About(card, limits: widget.studio.accounts.of(card.account)),
    );
  }

  Widget _rows(EdgeInsets padding) {
    final said = _session.said.all;
    return CloudyChatView(
      controller: _chat,
      padding: padding,
      itemCount: said.length,
      idAt: (i) => said[i].id,
      startAt: said.whereType<Fresh>().firstOrNull?.id,
      gapBefore: (i, over) => said[i] is Asked || said[over] is Asked
          ? CloudySpace.speaker
          : CloudySpace.part,
      waits: (i) => SaidList.waits(said[i]),
      heardAfter: (i) => switch (said[i]) {
        Asked(:final heardAfter) => heardAfter,
        _ => null,
      },
      itemBuilder: (context, i) => _row(said[i]),
      empty: const CloudyEmptyState(
        icon: CloudyIcons.terminal,
        title: 'No messages yet',
        lede: 'What you write starts the work.',
      ),
      below: said.isEmpty ? null : _now,
    );
  }
}

/// What the head has no room for: how much of everything is used up, and where
/// the work goes.
class _About extends StatelessWidget {
  const _About(this.card, {required this.limits});

  final SessionCard card;
  final List<Limit> limits;

  // The ink of the ring over it: only what runs out has a colour here.
  static CloudyMeterVariant _level(double used) =>
      used > 0.9 ? CloudyMeterVariant.warn : CloudyMeterVariant.quiet;

  static String _percent(double share) => '${(share * 100).round()}%';

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final of = [
      for (final (:name, :used, :back) in limits)
        CloudyMeter(
          label: name,
          value: used,
          valueText: '${_percent(used)} used',
          variant: _level(used),
          hint: 'Back $back',
        ),
    ];
    // Two of them share a line for as long as their words have room on a half.
    final large = MediaQuery.textScalerOf(context).scale(10) > 12;
    return Padding(
      padding: const EdgeInsets.all(CloudySpace.inset),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: CloudySpace.speaker,
        children: [
          CloudyMeter(
            label: 'Context',
            value: card.memory,
            valueText: '${_percent(card.memory)} full',
            variant: _level(card.memory),
          ),
          if (large)
            ...of
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: _meterGap,
              children: [for (final meter in of) Expanded(child: meter)],
            ),
          if (card.branch case final branch?)
            Text.rich(
              TextSpan(
                text: 'Branch  ',
                style: TextStyle(color: p.text4),
                children: [
                  TextSpan(
                    text: branch,
                    style: TextStyle(color: p.text),
                  ),
                ],
              ),
              style: CloudyType.note,
            ),
        ],
      ),
    );
  }
}
