// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The list of sessions: who needs the person first, each row growing into its
// chat, and a box under it that starts a new one.
//
// PLACEHOLDER(copy): every word in this file.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/app/chat_page.dart';
import 'package:cloudy_xui_example/app/said.dart';
import 'package:cloudy_xui_example/app/session.dart';
import 'package:cloudy_xui_example/app/studio.dart';
import 'package:material_ui/material_ui.dart';

/// The tab with the list.
class SessionsPage extends StatelessWidget {
  /// Constructs the page.
  const SessionsPage(this.studio, {super.key, this.onLeave});

  /// The app's store.
  final Studio studio;

  /// Leaves the app, where another one opened it.
  final VoidCallback? onLeave;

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
          onBack: onLeave,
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
          builder: (context, _) => CloudyGlideList<SessionCard>(
            padding: padding,
            items: studio.list,
            idOf: (card) => card.id,
            toneOf: (card) => card.tone,
            same: identical,
            builder: (context, card) => SessionRow(
              card,
              studio: studio,
              onOpen: () => _open(context, card.id),
            ),
          ),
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
    builder: (context, online, _) => _row(online: online),
  );

  // Without a connection nothing in it looks as if it were from now, and
  // nothing in it can be answered.
  Widget _row({required bool online}) {
    final SessionCard(:id, :state, :ask, :says, :speed) = card;
    // One of many that rest says all it has in one line under its name.
    final rests = card.tone == null;
    final row = CloudyListRow(
      id: id,
      mark: CloudyStateMark(state, stale: !online),
      title: card.name,
      time: card.when,
      note: rests || ask != null ? null : says,
      noteLines: 2,
      ask: ask == null ? null : _asked(ask, online: online),
      figure: online && speed > 0 ? '$speed tok/s' : null,
      facts: CloudyMetaLine(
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
        ask == null ? says : '${ask.command}. ${ask.risk?.reason ?? ''}',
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
          CloudySwipeAction(
            icon: CloudyIcons.folder,
            label: 'Archive',
            onPressed: () => studio.archive(id),
          ),
      ],
      child: row,
    );
  }

  CloudyRowAsk _asked(Request ask, {required bool online}) => CloudyRowAsk(
    id: ask.id,
    tool: 'Bash',
    what: ask.command,
    risk: ask.risk,
    judging: ask.judging,
    state: ask.state,
    allowed: ask.allowed,
    onAnswer: online
        ? ({required allowed}) => studio.decideInList(card.id, allowed: allowed)
        : null,
  );
}
