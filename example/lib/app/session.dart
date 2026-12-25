// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// One session of the agent: what its row in the list shows, and what is said in
// it.
//
// PLACEHOLDER(copy): every word in this file.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/app/said.dart';
import 'package:cloudy_xui_example/app/uploads.dart';
import 'package:flutter/foundation.dart';

/// Everything a row of the list shows. A session that changes gets another one,
/// so the list knows by looking which rows are new.
@immutable
class SessionCard {
  /// Constructs the card.
  const SessionCard({
    required this.id,
    required this.name,
    required this.account,
    required this.folder,
    required this.state,
    required this.when,
    this.branch,
    this.says,
    this.ask,
    this.memory = 0.08,
    this.steps = 0,
    this.done = 0,
    this.speed = 0,
  });

  /// Which session it is.
  final Object id;

  /// Its name.
  final String name;

  /// The account it runs on.
  final String account;

  /// The folder it works in.
  final String folder;

  /// The branch it works on.
  final String? branch;

  /// Where it stands.
  final CloudyMarkState state;

  /// When it last did something.
  final String when;

  /// Its last word.
  final String? says;

  /// What it asks leave to run; null when it asks for none.
  final Request? ask;

  /// How full its memory is, 0 to 1.
  final double memory;

  /// How many steps its plan has.
  final int steps;

  /// How many of them are done.
  final int done;

  /// How many tokens a second it writes; 0 while it does not.
  final int speed;

  /// The tone of its block; null for one that lies on the page.
  CloudyTone? get tone => switch (state) {
    CloudyMarkState.waiting => CloudyTone.needsYou,
    CloudyMarkState.stopped => CloudyTone.stopped,
    CloudyMarkState.working => CloudyTone.plain,
    _ => null,
  };

  /// What the state is called.
  String get stateName => switch (state) {
    CloudyMarkState.waiting => 'waits for you',
    CloudyMarkState.working => 'works',
    CloudyMarkState.stopped => 'stopped',
    CloudyMarkState.unread => 'has a new answer',
    CloudyMarkState.done => 'done',
    CloudyMarkState.ended => 'ended',
    CloudyMarkState.unknown => 'state unknown',
  };

  /// The same session a moment later. A request that is not handed on is over.
  SessionCard now({
    CloudyMarkState? state,
    String? says,
    Request? ask,
    double? memory,
    int? steps,
    int? done,
    int? speed,
    String when = 'now',
  }) => SessionCard(
    id: id,
    name: name,
    account: account,
    folder: folder,
    branch: branch,
    when: when,
    state: state ?? this.state,
    says: says ?? this.says,
    ask: ask,
    memory: memory ?? this.memory,
    steps: steps ?? this.steps,
    done: done ?? this.done,
    speed: speed ?? this.speed,
  );
}

/// What the agent of a session does now: in a word where
/// nothing else on the page shows it, else for a screen reader alone.
typedef Doing = ({CloudyCaretMood mood, String? words, String? spoken});

/// What was said in a session, oldest first. It tells when something joins or
/// leaves; the things themselves tell their own rows.
class SaidList extends ChangeNotifier {
  /// Starts with what was said before.
  SaidList(List<Said> before) : _all = [...before] {
    before.forEach(_hear);
  }

  final List<Said> _all;

  // What came since the person was heard last, that message first.
  final List<Said> _turn = [];

  void _hear(Said next) {
    if (next is Asked) _turn.clear();
    _turn.add(next);
  }

  /// Whether [said] is a message that the agent has not taken yet.
  static bool waits(Said said) =>
      said is Asked && said.state == CloudyMessageState.queued;

  /// What the agent and the person know as said last.
  Said? get last => _turn.lastOrNull;

  /// What the agent has said since the person was heard last.
  Iterable<Told> get answer => _turn.whereType<Told>();

  /// Everything said.
  List<Said> get all => List.unmodifiable(_all);

  /// Adds [next].
  void add(Said next) {
    _all.add(next);
    if (!waits(next)) _hear(next);
    notifyListeners();
  }

  /// The agent takes every message that has waited for it, in the order they
  /// were sent. Answers them.
  List<Asked> takeWaiting() {
    final taken = _all.where(waits).cast<Asked>().toList();
    if (taken.isEmpty) return taken;
    for (final asked in taken) {
      asked
        ..heardAfter = last?.id
        ..change(() => asked.state = CloudyMessageState.sending);
      _hear(asked);
    }
    notifyListeners();
    return taken;
  }

  /// Takes [what] out.
  void remove(Said what) {
    _all.remove(what);
    _turn.remove(what);
    notifyListeners();
  }

  @override
  void dispose() {
    for (final one in _all) {
      one.dispose();
    }
    super.dispose();
  }
}

/// A session while the app runs. What changes at another time than the rest is
/// something of its own to listen to, so each part of the page builds only for
/// what it shows.
class Session {
  /// The session of [card], in which [said] was said already.
  Session(SessionCard card, {List<Said> said = const []})
    : cards = ValueNotifier(card),
      said = SaidList(said),
      answering = ValueNotifier(card.state == CloudyMarkState.working),
      doing = ValueNotifier(_first(card.state));

  static Doing _first(CloudyMarkState state) => switch (state) {
    CloudyMarkState.working => (
      mood: CloudyCaretMood.tool,
      words: 'Thinking',
      spoken: null,
    ),
    CloudyMarkState.waiting => (
      mood: CloudyCaretMood.waiting,
      words: null,
      spoken: null,
    ),
    final rests => (mood: moodOf(rests), words: null, spoken: null),
  };

  /// How somebody feels whose session stands at [state].
  static CloudyCaretMood moodOf(CloudyMarkState state) => switch (state) {
    CloudyMarkState.waiting => CloudyCaretMood.waiting,
    CloudyMarkState.working => CloudyCaretMood.working,
    CloudyMarkState.stopped => CloudyCaretMood.stopped,
    CloudyMarkState.unread => CloudyCaretMood.unread,
    CloudyMarkState.done => CloudyCaretMood.done,
    CloudyMarkState.ended => CloudyCaretMood.ended,
    CloudyMarkState.unknown => CloudyCaretMood.unknown,
  };

  /// What its row shows, over time.
  final ValueNotifier<SessionCard> cards;

  /// What was said in it.
  final SaidList said;

  /// Whether the agent is at work on an answer.
  final ValueNotifier<bool> answering;

  /// What the agent does now.
  final ValueNotifier<Doing> doing;

  /// When it last turned from one state into another, by the agent's count. The
  /// list shows the newest first.
  int turned = 0;

  /// Whether the person looks at its page: what comes in then is read.
  bool looked = false;

  /// Why the last message is back in the box.
  final ValueNotifier<String?> refusal = ValueNotifier(null);

  /// What is being written to it: it is still there when its page is opened
  /// again.
  final CloudyComposerController box = CloudyComposerController();

  /// The files in its box.
  final Uploads uploads = Uploads();

  /// What its row shows now.
  SessionCard get card => cards.value;
  set card(SessionCard value) => cards.value = value;

  /// Frees all of it.
  void dispose() {
    cards.dispose();
    said.dispose();
    answering.dispose();
    doing.dispose();
    refusal.dispose();
    box.dispose();
    uploads.dispose();
  }
}
