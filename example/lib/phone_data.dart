// What the phone screens show: the sessions of a coding assistant, the chat of
// the first one, the computers they run on.
import 'package:cloudy_xui/cloudy_xui.dart';

/// Where a session stands.
enum SessionState {
  /// It asks something.
  asks,

  /// It works.
  runs,

  /// It broke off.
  stopped,

  /// It is done.
  done;

  /// What a screen reader says for the mark.
  String get spoken => switch (this) {
    asks => 'needs you',
    runs => 'running',
    stopped => 'stopped',
    done => 'done',
  };

  /// The tone of its block; null for a session that stands on the page.
  CloudyTone? get tone => switch (this) {
    asks => CloudyTone.needsYou,
    runs => CloudyTone.plain,
    stopped => CloudyTone.stopped,
    done => null,
  };
}

/// One session.
class Session {
  /// Constructs a session.
  const Session({
    required this.id,
    required this.name,
    required this.note,
    required this.project,
    required this.when,
    required this.state,
    required this.used,
    this.computer,
    this.steps = 0,
    this.stepsDone = 0,
  });

  /// What it is, wherever it is shown.
  final String id;

  /// Its name.
  final String name;

  /// Its last word.
  final String note;

  /// The project it works in.
  final String project;

  /// The computer it runs on; null once it is done.
  final String? computer;

  /// When it last did something.
  final String when;

  /// Where it stands.
  final SessionState state;

  /// How full its context is, 0 to 1.
  final double used;

  /// Its steps, and how many are done.
  final int steps;

  /// How many of [steps] are done.
  final int stepsDone;

  /// Everything its row says.
  String get spoken => [
    name,
    state.spoken,
    note,
    project,
    ?computer,
    if (steps > 0) 'step $stepsDone of $steps',
    when,
    'context ${(used * 100).round()}%',
  ].join(', ');
}

/// The sessions, in the order the list shows them.
const List<Session> sessions = [
  Session(
    id: 'login',
    name: 'Fix the login loop',
    note: 'Which cookie should win when both are set?',
    project: 'web-shop',
    computer: 'desktop',
    when: 'now',
    state: SessionState.asks,
    used: 0.62,
    steps: 6,
    stepsDone: 4,
  ),
  Session(
    id: 'images',
    name: 'Move images to the new bucket',
    note: 'Copying 1,204 of 3,310 files',
    project: 'web-shop',
    computer: 'server',
    when: '2 min',
    state: SessionState.runs,
    used: 0.38,
    steps: 4,
    stepsDone: 2,
  ),
  Session(
    id: 'parser',
    name: 'Write tests for the price parser',
    note: 'Running 48 tests',
    project: 'price-log',
    computer: 'desktop',
    when: '4 min',
    state: SessionState.runs,
    used: 0.21,
    steps: 3,
    stepsDone: 1,
  ),
  Session(
    id: 'upgrade',
    name: 'Upgrade to Flutter 3.50',
    note: 'The build stopped on a missing icon font',
    project: 'notes-app',
    computer: 'laptop',
    when: '26 min',
    state: SessionState.stopped,
    used: 0.84,
    steps: 5,
    stepsDone: 3,
  ),
  Session(
    id: 'rename',
    name: 'Rename the settings page',
    note: 'Done. 3 files changed',
    project: 'notes-app',
    when: '1 h',
    state: SessionState.done,
    used: 0.24,
  ),
  Session(
    id: 'backup',
    name: 'Find why the backup is slow',
    note: 'The disk waits on a second copy of the same job',
    project: 'home-server',
    when: '3 h',
    state: SessionState.done,
    used: 0.47,
  ),
  Session(
    id: 'summer',
    name: 'Plan the summer release',
    note: 'Here is the plan in five parts',
    project: 'notes-app',
    when: 'yesterday',
    state: SessionState.done,
    used: 0.55,
  ),
  Session(
    id: 'branches',
    name: 'Clean up old branches',
    note: 'Deleted 14 branches, kept 3',
    project: 'price-log',
    when: 'yesterday',
    state: SessionState.done,
    used: 0.12,
  ),
  Session(
    id: 'long',
    name: 'A very long session name that never fits on one line of a phone',
    note: 'Nothing left to do',
    project: 'home-server',
    when: 'Mon',
    state: SessionState.done,
    used: 0.7,
  ),
];

/// One entry of a chat.
sealed class Turn {
  const Turn();
}

/// Something the person said.
class Said extends Turn {
  /// Constructs a message.
  const Said(this.text);

  /// The words.
  final String text;
}

/// Something the assistant answered.
class Answered extends Turn {
  /// Constructs an answer.
  const Answered(this.text);

  /// The words.
  final String text;
}

/// Steps the assistant took.
class Steps extends Turn {
  /// Constructs the steps.
  const Steps(this.last, this.icons, this.lines, {this.running = false});

  /// The last step's name.
  final String last;

  /// What kinds of step they were.
  final List<CloudyIcons> icons;

  /// Each step, once unfolded.
  final List<String> lines;

  /// Whether the last one still runs.
  final bool running;
}

/// A file the assistant shows.
class Code extends Turn {
  /// Constructs the file.
  const Code(this.file, this.lines);

  /// Its name.
  final String file;

  /// Its text.
  final List<String> lines;
}

/// A question that waits for an answer.
class Question extends Turn {
  /// Constructs the question.
  const Question(this.text, this.answers);

  /// The question.
  final String text;

  /// Each answer, and what follows from it.
  final List<(String, String)> answers;
}

/// The chat of [session].
List<Turn> chatOf(Session session) => session.id == 'login'
    ? const [
        Said(
          'People get sent back to the login page right after they log in. '
          'Can you find out why?',
        ),
        Answered(
          'I can reproduce it. After a login the shop sets two cookies with '
          'the same name, one for the whole site and one for the checkout. The '
          'browser sends the old one first.',
        ),
        Steps(
          'Ran the login tests',
          [CloudyIcons.search, CloudyIcons.file, CloudyIcons.terminal],
          ['Searched for “sid”', 'Read auth/session.ts', 'Ran the login tests'],
        ),
        Answered(
          'The checkout cookie is never cleared. This removes it on every '
          'login:',
        ),
        Code('auth/session.ts', [
          'export function login(res, user) {',
          "  res.clearCookie('sid', { path: '/checkout' });",
          "  res.cookie('sid', sign(user), cookieOptions);",
          '}',
        ]),
        Said('Nice. Does that also cover people who are logged in right now?'),
        Answered(
          'Not yet. They keep the old cookie until it runs out, up to 30 '
          'days. I can also clear it on the next page they open.',
        ),
        Steps(
          'Running the login tests',
          [CloudyIcons.edit],
          ['Edited auth/session.ts', 'Running the login tests'],
          running: true,
        ),
        Question('Which cookie should win when both are set?', [
          ('The newest one', 'Nobody gets logged out'),
          ('The one for the whole site', 'Some people log in once more'),
          ('Neither, ask for a login', 'Safest, everybody logs in once more'),
        ]),
      ]
    : [Said(session.name), Answered(session.note)];

/// One computer.
typedef Computer = ({String name, bool online, String seen});

/// The computers the sessions run on.
const List<Computer> computers = [
  (name: 'desktop', online: true, seen: 'Online'),
  (name: 'laptop', online: true, seen: 'Online'),
  (name: 'server', online: false, seen: 'Last seen 3 h ago'),
];
