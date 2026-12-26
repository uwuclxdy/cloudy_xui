// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// What the app knows: the sessions in the order the list shows them, the
// connection, the accounts, and what the person has set.
//
// PLACEHOLDER(copy): every word in this file.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/app/account.dart';
import 'package:cloudy_xui_example/app/agent.dart';
import 'package:cloudy_xui_example/app/archive.dart';
import 'package:cloudy_xui_example/app/content.dart';
import 'package:cloudy_xui_example/app/said.dart';
import 'package:cloudy_xui_example/app/session.dart';
import 'package:cloudy_xui_example/app/uploads.dart';
import 'package:flutter/widgets.dart';

/// The app's store. It tells the list; a session tells its own page.
class Studio extends ChangeNotifier {
  /// Opens with the sessions the computer has.
  Studio() : _sessions = firstSessions() {
    for (final (i, name) in const [
      'Check the release notes',
      'Update the screenshots',
      'Compare the two builds',
      'Trim the test logs',
      'Update the price list',
      'Check the export',
      'Test the new filters',
      'Remove old snapshots',
      'Sort the receipts',
    ].indexed) {
      _sessions.add(
        Session(
          SessionCard(
            id: Object(),
            name: name,
            account: 'home',
            folder: 'price-log',
            state: CloudyMarkState.ended,
            when: '${i + 2} d',
          ),
        ),
      );
    }
    folder.addListener(notifyListeners);
    _soon = [
      Timer(const Duration(seconds: 9), _imagesDone),
      Timer.periodic(const Duration(seconds: 2), _tick),
    ];
  }

  final math.Random _swing = math.Random(7);

  final List<Session> _sessions;
  late final Agent _agent = Agent(notifyListeners, _sendQueued);
  late final List<Timer> _soon;

  /// The accounts and which one is in use.
  final Accounts accounts = Accounts();

  /// Which model answers.
  final ValueNotifier<int> model = ValueNotifier(0);

  /// What waits for the person before it happens.
  final ValueNotifier<int> leave = ValueNotifier(0);

  /// Whether the computer answers.
  final ValueNotifier<bool> online = ValueNotifier(true);

  /// What is written into the box that starts a session, and the folder it will
  /// work in.
  final CloudyComposerController draft = CloudyComposerController();

  /// See [draft].
  final ValueNotifier<int> startIn = ValueNotifier(0);

  /// The account it will run on; null for the one in use.
  final ValueNotifier<String?> startOn = ValueNotifier(null);

  /// The folder the list is narrowed to; null for all.
  final ValueNotifier<String?> folder = ValueNotifier(null);

  static int _rank(SessionCard card) => switch (card.state) {
    CloudyMarkState.waiting => 0,
    CloudyMarkState.working => 1,
    CloudyMarkState.stopped => 2,
    CloudyMarkState.unread => 3,
    _ => 4,
  };

  /// What the list shows: who waits for the person first.
  List<SessionCard> get list {
    final shown =
        [
          for (final (i, session) in _sessions.indexed)
            if (folder.value case final only
                when _archive.shows(session) &&
                    (only == null || session.card.folder == only))
              (i, session),
        ]..sort((a, b) {
          final rank = _rank(a.$2.card).compareTo(_rank(b.$2.card));
          if (rank != 0) return rank;
          final turned = b.$2.turned.compareTo(a.$2.turned);
          return turned != 0 ? turned : a.$1.compareTo(b.$1);
        });
    return [for (final (_, session) in shown) session.card];
  }

  /// How many sessions the folder [name] has, null for all of them, and the one
  /// that calls loudest; nobody calls who is done.
  ({int count, SessionCard? calls}) inFolder(String? name) {
    final here = [
      for (final session in _sessions)
        if (_archive.shows(session) &&
            (name == null || session.card.folder == name))
          session.card,
    ];
    const loudest = [
      CloudyMarkState.waiting,
      CloudyMarkState.stopped,
      CloudyMarkState.working,
      CloudyMarkState.unread,
    ];
    return (
      count: here.length,
      calls: [
        for (final state in loudest)
          ...here.where((card) => card.state == state),
      ].firstOrNull,
    );
  }

  /// How many sessions wait for the person.
  int get waiting => _sessions
      .where((session) => session.card.state == CloudyMarkState.waiting)
      .length;

  /// The session [id].
  Session session(Object id) =>
      _sessions.firstWhere((session) => session.card.id == id);

  /// Reads the list anew; false without a connection.
  Future<bool> read() async {
    await Future<void>.delayed(const Duration(milliseconds: 1400));
    return online.value;
  }

  /// The page of [session] was opened: its answer is read.
  void see(Session session) {
    if (session.card.state != CloudyMarkState.unread) return;
    session.card = session.card.now(
      state: CloudyMarkState.done,
      when: session.card.when,
    );
    session.doing.value = (
      mood: CloudyCaretMood.done,
      words: null,
      spoken: null,
    );
    notifyListeners();
  }

  late final Archive<Session> _archive = Archive(notifyListeners, (gone) {
    _sessions.removeWhere(gone.contains);
    for (final session in gone) {
      session.dispose();
    }
  });

  /// Takes the session [id] out of sight while the toast offers to undo.
  void archive(BuildContext context, Object id) {
    final gone = session(id);
    if (gone.card.tone != null) return;
    _agent.stop(gone);
    _archive.hide(context, gone);
  }

  /// Starts a session that begins with [asked].
  Session start(
    Asked asked, {
    required String folder,
    required String account,
  }) {
    final session = Session(
      SessionCard(
        id: Object(),
        name: asked.text,
        account: account,
        folder: folder,
        state: CloudyMarkState.working,
        when: 'now',
        says: 'Reading',
      ),
      said: [asked],
    );
    _sessions.insert(0, session);
    _agent
      ..begin(session)
      ..answer(session);
    return session;
  }

  /// Sends [asked] to [session], or lets it wait until the agent is through.
  /// Without a connection it comes back.
  void send(Session session, Asked asked) {
    session.refusal.value = null;
    if (session.answering.value) {
      asked.state = CloudyMessageState.queued;
      session.said.add(asked);
      return;
    }
    // Work that broke off leaves the messages waiting that were sent into it.
    final waited = session.said.takeWaiting();
    asked.state = CloudyMessageState.sending;
    session.said.add(asked);
    _deliver(session, [...waited, asked]);
  }

  // How fast each one writes.
  void _tick(Timer _) {
    if (!online.value) return;
    var ticked = false;
    for (final session in _sessions) {
      final card = session.card;
      if (card.speed == 0) continue;
      ticked = true;
      session.card = card.now(
        ask: card.ask,
        when: card.when,
        speed: (card.speed + _swing.nextInt(13) - 6).clamp(18, 96),
      );
    }
    if (ticked) notifyListeners();
  }

  /// How fast all of them write together.
  int get speed =>
      _sessions.fold(0, (sum, session) => sum + session.card.speed);

  void _sendQueued(Session session) {
    final waited = session.said.takeWaiting();
    if (waited.isNotEmpty) _deliver(session, waited);
  }

  // All of [asked] goes at once and gets one answer. The page shows at once
  // that somebody is at work on it.
  void _deliver(Session session, List<Asked> asked) {
    final was = session.card;
    _agent
      ..begin(session)
      ..after(session, 1100, () {
        if (online.value) {
          for (final one in asked) {
            one.change(() => one.state = CloudyMessageState.sent);
          }
          _agent.answer(session);
        } else {
          _agent.giveUp(session, was);
          // What was sent meanwhile does not get through either.
          _giveBack(session, [...asked, ...session.said.takeWaiting()]);
        }
      });
  }

  // One goes into the box where that is empty. Else they stay in the chat, in
  // their order, and say why.
  void _giveBack(Session session, List<Asked> asked) {
    const why = 'studio-pc is unreachable.';
    if (asked case [final one]
        when session.uploads.files.isEmpty &&
            session.box.giveBack(one.text, id: one.id)) {
      session
        ..said.remove(one)
        ..uploads.giveBack(one.files)
        ..refusal.value = 'Not sent. $why';
      return;
    }
    for (final one in asked) {
      one.change(() {
        one
          ..state = CloudyMessageState.failed
          ..refusal = why;
      });
    }
  }

  /// Sends [asked] once more.
  void sendAgain(Session session, Asked asked) {
    asked
      ..heardAfter = null
      ..change(() => asked.refusal = null);
    session.said.remove(asked);
    send(session, asked);
  }

  /// Stops the agent in [session].
  void stop(Session session) => _agent.stop(session);

  /// Answers [question].
  void reply(Session session, Question question, List<CloudyAnswer> answers) =>
      _agent.hear(session, question, answers);

  /// Allows or denies [request], which stands in [did].
  void decide(
    Session session,
    Did did,
    Request request, {
    required bool allowed,
  }) => _agent.take(session, did, request, allowed: allowed);

  /// Answers the request a row of the list shows.
  void decideInList(Object id, {required bool allowed}) {
    final session = this.session(id);
    final did = session.said.all.whereType<Did>().last;
    if (did.waiting case final request?) {
      decide(session, did, request, allowed: allowed);
    }
  }

  /// Tries again what broke off.
  void retry(Session session, Broke broke) => _agent.again(session, broke);

  void _imagesDone() {
    final images = _sessions.where((s) => s.card.id == 'images').firstOrNull;
    // Somebody may have stopped it by then, or asked for something else.
    if (images == null || !_agent.isAtFirst(images)) return;
    images.card = images.card.now(done: 5);
    _agent.finish(
      images,
      'All 3,310 photos are in the new bucket. The shop shows them from there.',
    );
  }

  @override
  void dispose() {
    for (final timer in _soon) {
      timer.cancel();
    }
    _archive.dispose();
    _agent.dispose();
    for (final session in _sessions) {
      session.dispose();
    }
    accounts.dispose();
    online.dispose();
    folder.dispose();
    draft.dispose();
    startIn.dispose();
    startOn.dispose();
    model.dispose();
    leave.dispose();
    super.dispose();
  }
}

/// A file the person can pick; what the phone's own picker would answer.
Upload pickedFile({required bool photo, required int at}) => photo
    ? Upload('checkout-${at + 1}.jpg', 2.1, picture: at)
    : switch (at % 3) {
        0 => Upload('login-trace.txt', 0.048),
        1 => Upload('checkout.log', 1.2),
        _ => Upload('screen-recording.mp4', 48),
      };
