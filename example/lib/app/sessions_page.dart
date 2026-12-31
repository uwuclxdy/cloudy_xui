// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The list of sessions: who needs the person first, each row growing into its
// chat, and a box under it that starts a new one.
//
// PLACEHOLDER(copy): every word in this file.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/app/archive.dart';
import 'package:cloudy_xui_example/app/chat_page.dart';
import 'package:cloudy_xui_example/app/said.dart';
import 'package:cloudy_xui_example/app/session.dart';
import 'package:cloudy_xui_example/app/studio.dart';
import 'package:material_ui/material_ui.dart';

/// The tab with the list.
class SessionsPage extends StatefulWidget {
  /// Constructs the page.
  const SessionsPage(this.studio, {super.key});

  /// The app's store.
  final Studio studio;

  @override
  State<SessionsPage> createState() => _SessionsPageState();
}

class _SessionsPageState extends State<SessionsPage> {
  Studio get studio => widget.studio;
  bool _ended = false;

  void _open(BuildContext context, Object id) {
    final session = studio.session(id);
    unawaited(
      Navigator.push(
        context,
        CloudyPageRoute<void>(
          from: id,
          builder: (_) => ChatPage(session, studio: studio),
        ),
      ),
    );
    studio.see(session);
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: studio.online,
    builder: (context, online, _) => CloudyScreen(
      head: ListenableBuilder(
        listenable: studio,
        builder: (context, _) => CloudyTopBar(
          title: studio.folder.value ?? 'Sessions',
          end: online && studio.speed > 0
              ? Text('${studio.speed} tok/s')
              : null,
        ),
      ),
      notice: online
          ? null
          : CloudyScreenNotice(
              'No connection. This is from 14:02.',
              lost: true,
              onRetry: () => studio.online.value = true,
            ),
      body: (context, padding) => CloudyPullToRefresh(
        onRefresh: studio.read,
        child: ListenableBuilder(
          listenable: studio,
          builder: (context, _) {
            final live = <SessionCard>[];
            final ended = <SessionCard>[];
            for (final card in studio.list) {
              (card.state == CloudyMarkState.ended ? ended : live).add(card);
            }
            Widget rows(List<SessionCard> cards) => CloudyGlideList.sliver(
              items: cards,
              idOf: (card) => card.id,
              toneOf: (card) => card.tone,
              same: identical,
              builder: (context, card) => SessionRow(
                card,
                studio: studio,
                onOpen: () => _open(context, card.id),
              ),
            );

            return CustomScrollView(
              slivers: [
                if (live.isEmpty && ended.isEmpty)
                  SliverPadding(
                    padding: padding,
                    sliver: SliverToBoxAdapter(
                      child: CloudyEmptyState(
                        icon: CloudyIcons.terminal,
                        title: studio.folder.value == null
                            ? 'No sessions yet'
                            : 'Nothing in ${studio.folder.value}',
                        lede: 'A session you start shows up here.',
                      ),
                    ),
                  )
                else ...[
                  SliverPadding(
                    padding: padding.copyWith(bottom: 0),
                    sliver: rows(live),
                  ),
                  if (ended.isNotEmpty)
                    SliverPadding(
                      padding: padding.copyWith(top: 0, bottom: 0),
                      sliver: SliverToBoxAdapter(
                        child: CloudyFoldHeading(
                          title: 'Ended sessions',
                          value: '${ended.length}',
                          open: _ended,
                          onChanged: (open) => setState(() => _ended = open),
                        ),
                      ),
                    ),
                  SliverPadding(
                    padding: padding.copyWith(top: 0),
                    sliver: rows(_ended ? ended : const []),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    ),
  );
}

/// The row of a session.
class SessionRow extends StatelessWidget {
  /// Constructs the row of [card].
  const SessionRow(
    this.card, {
    required this.studio,
    required this.onOpen,
    super.key,
  });

  /// What it shows.
  final SessionCard card;

  /// The app's store.
  final Studio studio;

  /// Opens the chat.
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: studio.online,
    builder: (context, online, _) => _row(context, online: online),
  );

  // Without a connection nothing in it looks as if it were from now, and
  // nothing in it can be answered.
  Widget _row(BuildContext context, {required bool online}) {
    final SessionCard(:id, :state, :ask, :says, :speed) = card;
    // One of many that rest says all it has in one line under its name.
    final rests = card.tone == null;
    final note = rests || ask != null || speed > 0 ? null : says;
    final row = CloudyListRow(
      id: id,
      mark: CloudyStateMark(state, stale: !online),
      title: card.name,
      time: card.when,
      note: note,
      noteLines: 2,
      ask: ask == null ? null : _asked(ask, online: online),
      figure: online && speed > 0 ? '$speed tok/s' : null,
      meta: CloudyMetaLine(
        owner: card.account,
        place: card.folder,
        detail: rests ? null : card.branch,
        said: rests ? says : null,
        count: rests ? 0 : card.steps,
        done: card.done,
        stale: !online,
        fill: card.memory,
      ).parts,
      semanticLabel: [
        card.name,
        card.stateName,
        if (ask != null)
          '${ask.command}. ${ask.risk?.reason ?? ''}'
        else if (rests)
          ?says
        else
          ?note,
        if (online && speed > 0) '$speed tok/s',
        card.account,
        card.folder,
        card.when,
      ].join(', '),
      onPressed: onOpen,
    );
    // The widgets round a row stay the same ones whatever its state, so that it
    // turns from one into the other.
    return CloudySwipeActions(
      end: [
        if (card.tone == null)
          Archive.action(() => studio.archive(context, id)),
      ],
      child: row,
    );
  }

  CloudyRowAsk _asked(Request ask, {required bool online}) => CloudyRowAsk(
    id: ask.id,
    tool: 'Bash',
    what: ask.command,
    others: card.id == 'docs' ? 2 : 0,
    risk: ask.risk,
    judging: ask.judging,
    state: ask.state,
    allowed: ask.allowed,
    onAnswer: online
        ? ({required allowed}) => studio.decideInList(card.id, allowed: allowed)
        : null,
  );
}
