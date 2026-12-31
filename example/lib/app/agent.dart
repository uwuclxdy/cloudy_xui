// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The other side of every chat: an agent that answers with made-up words. It
// works in the same small beats a real one does, so what the pages do with them
// is the real thing.
//
// PLACEHOLDER(copy): every word in this file.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/app/said.dart';
import 'package:cloudy_xui_example/app/session.dart';
import 'package:cloudy_xui_example/app/step_details.dart';
import 'package:flutter/foundation.dart';

/// Answers what is said in the sessions.
class Agent {
  /// An agent that tells [_onChange] when the row of a session changes, and
  /// [_onRest] when it is through with one.
  Agent(this._onChange, this._onRest);

  final VoidCallback _onChange;
  final ValueChanged<Session> _onRest;
  final Set<Timer> _timers = {};
  final Map<Session, int> _turns = {};

  // The run each session is in. What was begun in an older one is over.
  final Map<Session, Object> _runs = {};

  /// Stops everything it does.
  void dispose() {
    for (final timer in _timers) {
      timer.cancel();
    }
  }

  /// Runs [run] in a while, unless [session] has been stopped by then.
  void after(Session session, int milliseconds, VoidCallback run) {
    final its = _runs[session];
    _later(milliseconds, () {
      if (identical(_runs[session], its)) run();
    });
  }

  void _later(int milliseconds, VoidCallback run) {
    late final Timer timer;
    timer = Timer(Duration(milliseconds: milliseconds), () {
      _timers.remove(timer);
      run();
    });
    _timers.add(timer);
  }

  int _turned = 0;

  void _show(Session session, SessionCard card) {
    if (card.state != session.card.state) session.turned = ++_turned;
    session.card = card;
    _onChange();
  }

  void _feel(
    Session session,
    CloudyCaretMood mood, {
    String? words,
    String? spoken,
  }) => session.doing.value = (mood: mood, words: words, spoken: spoken);

  /// Begins to work on [session]: from the moment something is sent, before
  /// the computer has it.
  void begin(Session session) {
    _runs[session] = Object();
    session
      ..answering.value = true
      ..doing.value = (
        mood: CloudyCaretMood.working,
        // The message itself shows that it is being sent.
        words: null,
        spoken: 'Sending',
      );
    _show(session, session.card.now(state: CloudyMarkState.working));
  }

  // Nothing of the last run goes on.
  void _end(Session session, SessionCard card) {
    _runs[session] = Object();
    session
      ..answering.value = false
      ..doing.value = (
        mood: Session.moodOf(card.state),
        words: null,
        spoken: null,
      );
    _show(session, card);
  }

  /// Stops at work on [session].
  void stop(Session session) {
    if (!session.answering.value) return;
    for (final one in session.said.all) {
      switch (one) {
        case Did():
          _finish(one, stopped: true);
        case Told(arriving: true):
          one.change(() => one.text = one.text.substring(0, one.shown));
        case Asked(state: CloudyMessageState.sending):
          // It gets there all the same.
          one.change(() => one.state = CloudyMessageState.sent);
        case _:
      }
    }
    _end(
      session,
      session.card.now(state: CloudyMarkState.done, says: 'Stopped', speed: 0),
    );
    _onRest(session);
  }

  /// Gives up on [session], whose message did not get through: it is as it was
  /// at [card].
  void giveUp(Session session, SessionCard card) => _end(session, card);

  /// Answers what was just said in [session]: with steps and a change the first
  /// time, then with a question, a request, and a piece of work that fails.
  void answer(Session session) {
    final turn = _turns.update(session, (n) => n + 1, ifAbsent: () => 0);
    _feel(session, CloudyCaretMood.working, words: 'Thinking');
    _show(
      session,
      session.card.now(
        state: CloudyMarkState.working,
        says: 'Reading',
        speed: 48,
      ),
    );
    switch (turn % 4) {
      case 0:
        _change(session);
      case 1:
        _ask(session);
      case 2:
        _request(session);
      case _:
        _fail(session);
    }
  }

  // Everything it does until somebody says something is one piece of work.
  Did _join(Session session, Work next) {
    if (session.said.last case final Did did) {
      did.change(() => did.work = [...did.work, next]);
      return did;
    }
    final did = Did(const [])..work = [next];
    session.said.add(did);
    return did;
  }

  // One step after the other, then [then].
  void _steps(
    Session session,
    List<(CloudyStep running, CloudyStep done)> work, {
    required VoidCallback then,
  }) {
    late final Did did;
    after(session, 700, () {
      did = _join(session, Took(work.first.$1));
      _feel(session, CloudyCaretMood.tool, words: 'Thinking');
      _show(
        session,
        session.card.now(
          says: work.first.$1.words,
          steps: work.length,
          done: 0,
        ),
      );
    });
    for (final (i, (_, done)) in work.indexed) {
      after(session, 700 + 1300 * (i + 1), () {
        did.change(() {
          did.work = [
            ...did.work.take(did.work.length - 1),
            Took(done),
            if (i + 1 < work.length) Took(work[i + 1].$1),
          ];
        });
        _show(
          session,
          session.card.now(
            says: i + 1 < work.length ? work[i + 1].$1.words : done.words,
            steps: work.length,
            done: i + 1,
          ),
        );
        if (i + 1 == work.length) then();
      });
    }
  }

  static CloudyStep _was(CloudyStep done, String words) => CloudyStep(
    id: done.id,
    kind: done.kind,
    words: words,
    file: done.file,
    state: CloudyStepState.running,
  );

  void _finish(Did did, {bool stopped = false}) => did.change(() {
    did.work = [
      for (final work in did.work)
        switch (work) {
          Took(:final step) when step.state == CloudyStepState.running => Took(
            CloudyStep(
              id: step.id,
              kind: step.kind,
              words: step.words,
              file: step.file,
              note: stopped ? 'Stopped' : null,
            ),
          ),
          Request() when work.state.settled =>
            work..step = CloudyStepState.done,
          _ => work,
        },
    ];
  });

  // How many letters come together, and how many milliseconds after them the
  // next ones do: the rhythm of a real answer, measured 2026-12-25.
  static const List<(int, int)> _pieces = [
    (14, 33),
    (11, 33),
    (13, 33),
    (12, 32),
    (10, 34),
    (13, 34),
    (18, 40),
    (26, 38),
    (11, 40),
    (25, 39),
    (21, 39),
    (17, 39),
    (26, 36),
    (23, 36),
    (20, 36),
    (29, 37),
    (26, 57),
    (21, 25),
    (23, 29),
    (18, 47),
    (22, 25),
    (20, 53),
    (18, 24),
    (21, 30),
  ];

  void _tell(Session session, String text, {VoidCallback? then}) {
    final told = Told(text, arrives: true);
    session.said.add(told);
    _feel(session, CloudyCaretMood.working);
    _show(session, session.card.now(says: 'Writing'));
    var piece = 0;
    void more() {
      final (letters, pause) = _pieces[piece++ % _pieces.length];
      told.change(
        () => told.shown = math.min(text.length, told.shown + letters),
      );
      if (told.arriving) return after(session, pause, more);
      if (then != null) return then();
      _rest(session);
    }

    more();
  }

  void _rest(Session session) {
    _end(
      session,
      session.card.now(
        state: session.looked ? CloudyMarkState.done : CloudyMarkState.unread,
        says: _firstLine(session),
        memory: math.min(0.95, session.card.memory + 0.06),
        speed: 0,
      ),
    );
    _onRest(session);
  }

  // The first line of the last answer, without its marks.
  static String _firstLine(Session session) => session.said.all
      .whereType<Told>()
      .last
      .text
      .split('\n')
      .first
      .replaceAll(RegExp('[*`]'), '');

  /// Whether [session] is still at the work that was going on when the app
  /// opened.
  bool isAtFirst(Session session) => !_runs.containsKey(session);

  /// Is through with work that was going on when the app opened, and says
  /// [text].
  void finish(Session session, String text) {
    for (final did in session.said.all.whereType<Did>()) {
      _finish(did);
    }
    _runs[session] = Object();
    _tell(session, text);
  }

  // The person's turn.
  void _wait(Session session, SessionCard card) {
    session
      ..answering.value = false
      ..doing.value = (
        mood: CloudyCaretMood.waiting,
        words: null,
        spoken: null,
      );
    _show(session, card);
  }

  /// Asks for leave to go on in [session]. What [judged] says of it comes a
  /// little later, as it does when somebody has to think about it.
  void ask(Session session, Request request, {CloudyRisk? judged}) {
    request.judging = judged != null;
    final did = _join(session, request);
    SessionCard card() => session.card.now(
      state: CloudyMarkState.waiting,
      says: request.purpose,
      ask: request,
      speed: 0,
    );
    _wait(session, card());
    if (judged == null) return;
    final its = _runs[session];
    // Allow waits for this, so it comes whatever becomes of the session.
    _later(1500, () {
      did.change(
        () => request
          ..risk = judged
          ..judging = false,
      );
      if (request.state == CloudyAskState.open &&
          identical(_runs[session], its)) {
        _show(session, card());
      }
    });
  }

  void _change(Session session) {
    final read = readStep('Read session.ts', 'auth/session.ts', sessionCode);
    final edit = changeStep(
      'Edited session.ts',
      'auth/session.ts',
      sessionChange,
    );
    final test = shellStep(
      'Ran the login tests',
      'npm test -- login',
      testLog(196),
    );
    _steps(
      session,
      [
        (_was(read, 'Reading session.ts'), read),
        (_was(edit, 'Editing session.ts'), edit),
        (_was(test, 'Running the login tests'), test),
      ],
      then: () => _tell(
        session,
        'Done, and all **196 tests** pass. The part that matters:\n\n'
        '```auth/session.ts\n'
        'export function login(res, user) {\n'
        "  res.clearCookie('sid', { path: '/checkout' });\n"
        "  res.cookie('sid', sign(user), cookieOptions);\n"
        '}\n'
        '```\n\n'
        'What it means for people in the shop:\n\n'
        '- Whoever logs in from now on has one cookie\n'
        '- Whoever is logged in keeps both until `sid` runs out\n'
        '- Nobody has to do anything\n\n'
        'If the old cookie should be gone sooner, the shop can clear it on the '
        'next page each person opens. That is one line in the same file, and '
        'it can go again after a month. I left it out for now, because every '
        'page would then send one more header to everybody.\n\n'
        'I also looked at the page for a lost password. It sets a cookie of '
        'its own with the same name. That one is only there for a minute and '
        'does no harm today, but whoever changes the login next will trip '
        'over it. A name of its own would settle that.\n\n'
        'The tests now cover all four cases: only the old cookie, only the '
        'new one, both of them, and none. Before the change, the first one '
        'sent people in a circle between the login page and the checkout.',
      ),
    );
  }

  void _ask(Session session) {
    final look = shellStep(
      'Counted the old cookies',
      'node count.js',
      '1912 people have both cookies',
    );
    _steps(
      session,
      [(_was(look, 'Counting the old cookies'), look)],
      then: () {
        session.said.add(
          Question([
            const CloudyQuestion(
              'About 1,900 people have both cookies. What should happen to '
              'the old one?',
              options: [
                CloudyQuestionOption(
                  'Clear it on their next page',
                  note: 'Nobody notices',
                ),
                CloudyQuestionOption(
                  'Let it run out',
                  note: 'Takes up to 30 days',
                ),
                CloudyQuestionOption('Log everybody out once'),
              ],
            ),
          ]),
        );
        _wait(
          session,
          session.card.now(
            state: CloudyMarkState.waiting,
            says: 'What should happen to the old cookie?',
            speed: 0,
          ),
        );
      },
    );
  }

  void _request(Session session) => after(
    session,
    900,
    () => ask(
      session,
      Request(
        purpose: 'Put the fix on the test server',
        runs: 'Putting the fix on the test server',
        ran: 'Put the fix on the test server',
        command: 'git push test fix/login-cookies && ssh test restart shop',
        always: 'git push test ...',
      ),
      judged: const CloudyRisk(
        CloudyRiskLevel.caution,
        'Restarts the test shop. It is away for a minute.',
      ),
    ),
  );

  void _fail(Session session) {
    final build = shellStep(
      'Built the shop',
      'npm run build',
      'ENOSPC: no space left on device, write',
      failed: true,
    );
    _steps(
      session,
      [(_was(build, 'Building the shop'), build)],
      then: () {
        session.said.add(Broke('The build stopped.', 'The disk is full.'));
        _end(
          session,
          session.card.now(
            state: CloudyMarkState.stopped,
            says: 'The disk is full',
            speed: 0,
          ),
        );
      },
    );
  }

  /// Goes on after [answers] to [question].
  void hear(Session session, Question question, List<CloudyAnswer> answers) {
    question.change(() {
      question
        ..state = CloudyAskState.sending
        ..answers = answers;
    });
    begin(session);
    after(session, 600, () {
      question.change(() => question.state = CloudyAskState.answered);
      _feel(session, CloudyCaretMood.working, words: 'Thinking');
      _show(session, session.card.now(says: 'Reading', speed: 52));
      after(
        session,
        1200,
        () => _tell(
          session,
          'Good. I write that down in `notes/cookies.md`, so the next person '
          'who wonders finds it there.',
        ),
      );
    });
  }

  /// Goes on after [request], which stands in [did], was allowed or denied.
  void take(
    Session session,
    Did did,
    Request request, {
    required bool allowed,
  }) {
    did.change(() {
      request
        ..state = CloudyAskState.sending
        ..allowed = allowed;
    });
    // Its row still shows the request, with the answer on its way.
    session.card = session.card.now(ask: request);
    _onChange();
    _runs[session] = Object();
    session
      ..answering.value = true
      ..doing.value = (
        mood: CloudyCaretMood.working,
        // The card itself shows which answer is on its way.
        words: null,
        spoken: 'Sending',
      );
    after(session, 500, () {
      did.change(() => request.state = CloudyAskState.answered);
      _feel(
        session,
        allowed ? CloudyCaretMood.tool : CloudyCaretMood.working,
        words: 'Thinking',
      );
      _show(
        session,
        session.card.now(
          state: CloudyMarkState.working,
          says: allowed ? request.runs : 'Going on',
          speed: 44,
        ),
      );
      if (!allowed) {
        return _tell(session, 'All right, I leave it as it is.');
      }
      after(session, 2000, () {
        did.change(() => request.step = CloudyStepState.done);
        after(
          session,
          900,
          () => _tell(session, 'It went through. Everything answers.'),
        );
      });
    });
  }

  /// Does once more what [broke] off.
  void again(Session session, Broke broke) {
    session.said.remove(broke);
    begin(session);
    _feel(session, CloudyCaretMood.working, words: 'Trying again');
    _show(session, session.card.now(says: 'Trying again', speed: 37));
    final build = shellStep('Built it', 'npm run build', buildLog);
    _steps(session, [
      (_was(build, 'Building again'), build),
    ], then: () => _tell(session, 'This time it went through.'));
  }
}
