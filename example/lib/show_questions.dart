// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Questions and permissions where they are asked: in a chat. Two chats use the
// same cards, one with an agent that works on a computer and one between
// friends who pick a day. The app holds every ask and what became of it; the
// cards show it.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/way_back.dart';
import 'package:material_ui/material_ui.dart';

/// Something in a chat.
sealed class Entry {
  /// Constructs an entry named [id].
  const Entry(this.id);

  /// Its name in the list.
  final String id;
}

/// Words somebody wrote.
class Words extends Entry {
  /// Constructs the words.
  const Words(super.id, this.text, {this.own = false});

  /// The words.
  final String text;

  /// Whether this reader wrote them.
  final bool own;
}

/// A question, and where it stands.
class Asked extends Entry {
  /// Constructs the ask.
  const Asked(
    super.id,
    this.questions, {
    this.source,
    this.state = CloudyAskState.open,
    this.answers,
    this.reason,
    this.reopen = false,
  });

  /// What is asked.
  final List<CloudyQuestion> questions;

  /// Who asks.
  final String? source;

  /// Where it stands.
  final CloudyAskState state;

  /// The answers the app has sent.
  final List<CloudyAnswer>? answers;

  /// Why they were refused.
  final String? reason;

  /// Whether the answer can still be changed.
  final bool reopen;

  /// The same ask, further on.
  Asked to(CloudyAskState state, {List<CloudyAnswer>? answers, String? why}) =>
      Asked(
        id,
        questions,
        source: source,
        state: state,
        answers: answers ?? this.answers,
        reason: why,
        reopen: reopen,
      );
}

/// A request for leave to do something, and where it stands.
class Wanted extends Entry {
  /// Constructs the request.
  const Wanted(
    super.id, {
    required this.title,
    required this.line,
    required this.text,
    required this.risk,
    this.icon = CloudyIcons.console,
    this.meta = const [],
    this.always,
    this.judged = false,
    this.state = CloudyAskState.open,
    this.allowed,
    this.reason,
  });

  /// What the card asks.
  final String title;

  /// What it is for, and what is left of it once answered.
  final String line;

  /// The very command, path or address.
  final String text;

  /// What it can do.
  final CloudyRisk risk;

  /// Its drawing.
  final CloudyIcons icon;

  /// Short facts.
  final List<String> meta;

  /// What else can be allowed with it.
  final String? always;

  /// Whether [risk] is known yet: it comes after the request.
  final bool judged;

  /// Where it stands.
  final CloudyAskState state;

  /// What was answered.
  final bool? allowed;

  /// Why the answer was refused.
  final String? reason;

  /// The same request, further on.
  Wanted to({
    CloudyAskState? state,
    bool? allowed,
    bool? judged,
    String? why,
  }) => Wanted(
    id,
    title: title,
    line: line,
    text: text,
    risk: risk,
    icon: icon,
    meta: meta,
    always: always,
    judged: judged ?? this.judged,
    state: state ?? this.state,
    allowed: allowed ?? this.allowed,
    reason: why,
  );
}

const _script = r'''
set -euo pipefail
old="s3://web-shop-images"
new="s3://web-shop-images-eu"
list="$(mktemp)"
trap 'rm -f "$list"' EXIT

aws s3 ls --recursive "$old" | awk '{ print $4 }' > "$list"
echo "Copying $(wc -l < "$list") files"

while IFS= read -r file; do
  case "$file" in
    *.jpg|*.jpeg) type="image/jpeg" ;;
    *.png) type="image/png" ;;
    *.webp) type="image/webp" ;;
    *) echo "Skipping $file"; continue ;;
  esac
  aws s3 cp "$old/$file" "$new/$file" \
    --content-type "$type" \
    --cache-control "public, max-age=31536000, immutable" \
    --only-show-errors
done < "$list"

missing=0
while IFS= read -r file; do
  if ! aws s3api head-object --bucket web-shop-images-eu --key "$file" > /dev/null 2>&1; then
    echo "Missing: $file"
    missing=$((missing + 1))
  fi
done < "$list"

if [ "$missing" -gt 0 ]; then
  echo "$missing files did not arrive"
  exit 1
fi
echo "All files are there"''';

/// What the agent asks, in turn.
final List<Entry> agentAsks = [
  const Asked('cookie', [
    CloudyQuestion(
      'Which cookie should win when both are set?',
      options: [
        CloudyQuestionOption('The newest one', note: 'Nobody gets logged out'),
        CloudyQuestionOption(
          'The one for the whole site',
          note: 'Some people log in once more',
        ),
        CloudyQuestionOption(
          'Neither, ask for a login',
          note: 'Safest, everybody logs in once more',
        ),
      ],
    ),
  ]),
  const Wanted(
    'tests',
    title: 'Run a command',
    line: 'Run the login tests',
    text: 'npm test -- auth/session.test.ts',
    risk: CloudyRisk(
      CloudyRiskLevel.safe,
      'It only runs the tests of this project.',
    ),
    always: 'npm test ...',
  ),
  Asked('plan', [
    const CloudyQuestion(
      'Where should the login page send people?',
      options: [
        CloudyQuestionOption('Back to the page they came from'),
        CloudyQuestionOption('To their account'),
      ],
    ),
    const CloudyQuestion(
      'What should the tests cover?',
      several: true,
      options: [
        CloudyQuestionOption(
          'Two tabs at once',
          note: 'Login in one, logout in the other',
        ),
        CloudyQuestionOption('An old cookie', note: 'As people have it now'),
        CloudyQuestionOption('A wrong password'),
      ],
    ),
    CloudyQuestion(
      // PLACEHOLDER(copy)
      'How should the **old** `sid` cookie go away?',
      note: true,
      options: [
        CloudyQuestionOption(
          'On every login',
          note: 'One line, nobody notices',
          preview: (_) => const CloudyExactText(
            "export function login(res, user) {\n"
            "  res.clearCookie('sid', { path: '/checkout' });\n"
            "  res.cookie('sid', sign(user));\n"
            '}',
          ),
        ),
        CloudyQuestionOption(
          'Give it a new name',
          note: 'Everybody logs in once more',
          preview: (_) => const CloudyExactText("const cookie = 'sid2';"),
        ),
      ],
    ),
  ], source: 'From the helper Explore'),
  const Wanted(
    'push',
    title: 'Run a command',
    line: 'Replace the history on the server',
    text: 'git push --force origin main',
    risk: CloudyRisk(
      CloudyRiskLevel.notUndone,
      'It replaces main on the server. 14 commits that are only there are '
      'lost.',
    ),
    always: 'git push ...',
  ),
  const Wanted(
    'copy',
    title: 'Run a command',
    line: 'Copy all images and check each one',
    text: _script,
    meta: ['Up to 10 min', 'In the background'],
    risk: CloudyRisk(
      CloudyRiskLevel.caution,
      'It writes to the new bucket and leaves the old one as it is.',
    ),
  ),
  const Wanted(
    'odd',
    title: 'Fetch a page',
    line: 'Read the cookie docs',
    icon: CloudyIcons.external,
    // Two signs that are not what they look like.
    text: 'https://ex\u{430}mple.com/help/cookies\u{202E}gnp.sh',
    risk: CloudyRisk(
      CloudyRiskLevel.caution,
      'The address holds signs that pass for others.',
    ),
  ),
];

/// What the friends ask, in turn.
final List<Entry> friendAsks = [
  const Asked('day', reopen: true, [
    CloudyQuestion(
      'Which evening for the climbing hall?',
      options: [
        CloudyQuestionOption('Thursday', note: 'Mira and Jon can'),
        CloudyQuestionOption('Friday', note: 'Everybody but Jon'),
        CloudyQuestionOption('Sunday', note: 'Only until eight'),
      ],
    ),
  ], source: 'Mira asks'),
  const Asked('bring', reopen: true, [
    CloudyQuestion(
      'Who brings what?',
      several: true,
      options: [
        CloudyQuestionOption('Rope'),
        CloudyQuestionOption('Chalk'),
        CloudyQuestionOption('Snacks'),
      ],
    ),
  ], source: 'Jon asks'),
];

/// A chat with asks in it.
class ShowQuestions extends StatefulWidget {
  /// Shows the chat with an agent, or the one between [friends].
  const ShowQuestions({super.key, this.friends = false, this.first = 0});

  /// Whether people write here.
  final bool friends;

  /// Which ask the chat begins with.
  final int first;

  @override
  State<ShowQuestions> createState() => _ShowQuestionsState();
}

class _ShowQuestionsState extends State<ShowQuestions> {
  final CloudyChatController _scroll = CloudyChatController();
  final CloudyComposerController _box = CloudyComposerController();
  final Map<String, CloudyQuestionDraft> _drafts = {};
  final Set<String> _folded = {};
  int _sent = 0;
  final Set<Timer> _clocks = {};
  late final List<Entry> _asks = widget.friends ? friendAsks : agentAsks;
  late int _next = widget.first;
  late final List<Entry> _entries = widget.friends
      ? const <Entry>[
          Words('f1', 'Are we still on for this week?'),
          Words('f2', 'Yes! I only have to look at my calendar.', own: true),
        ].toList()
      : const <Entry>[
          Words(
            'a1',
            'People get sent back to the login page right after they log in. '
                'Can you find out why?',
            own: true,
          ),
          Words(
            'a2',
            'I can reproduce it. After a login the shop sets two cookies with '
                'the same name, one for the whole site and one for the '
                'checkout. The browser sends the old one first.',
          ),
        ].toList();

  // The first answer to this one does not get through.
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    _ask();
  }

  @override
  void dispose() {
    for (final clock in _clocks) {
      clock.cancel();
    }
    _box.dispose();
    for (final draft in _drafts.values) {
      draft.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  void _after(int ms, VoidCallback run) {
    late final Timer clock;
    clock = Timer(Duration(milliseconds: ms), () {
      _clocks.remove(clock);
      setState(run);
    });
    _clocks.add(clock);
  }

  void _put(Entry entry) =>
      _entries[_entries.indexWhere((e) => e.id == entry.id)] = entry;

  T _get<T extends Entry>(String id) =>
      _entries.firstWhere((e) => e.id == id) as T;

  // The next ask joins the chat; one that is asked again starts over.
  void _ask() {
    final ask = _asks[_next % _asks.length];
    _next++;
    _entries
      ..removeWhere((entry) => entry.id == ask.id)
      ..add(ask);
    if (ask is Wanted) {
      // Somebody has to look at the command first.
      _after(1600, () => _put(_get<Wanted>(ask.id).to(judged: true)));
    }
  }

  void _askNext() {
    final id = _asks[_next % _asks.length].id;
    if (_folded.contains(id)) {
      _next++;
      return _open(id);
    }
    if (_entries.any(
      (entry) =>
          entry.id == id &&
          entry is Asked &&
          entry.state == CloudyAskState.answered,
    )) {
      _drafts[id]?.clear();
    }
    setState(_ask);
    _scroll.toEnd();
  }

  void _open(String id) {
    setState(() => _folded.remove(id));
    _scroll.show(id);
  }

  void _send() {
    final text = _box.take().trim();
    if (text.isEmpty) return;
    final message = Words('sent${_sent++}', text, own: true);
    setState(() => _entries.add(message));
    _scroll.sent(message.id);
  }

  Widget _bar() {
    final id = _folded.firstOrNull;
    final entry = id == null ? null : _get<Entry>(id);
    return CloudyAskBar(
      title: switch (entry) {
        Asked(:final questions) => questions[_drafts[id]!.page].text,
        Wanted(:final title) => title,
        _ => null,
      },
      icon: entry is Wanted ? CloudyIcon(entry.icon) : null,
      marks: entry is Asked,
      others: id == null ? 0 : _folded.length - 1,
      tone: entry is Wanted && entry.risk.level == CloudyRiskLevel.notUndone
          ? CloudyTone.stopped
          : CloudyTone.needsYou,
      onOpen: () {
        if (id != null) _open(id);
      },
      child: CloudyComposer(
        controller: _box,
        // PLACEHOLDER(copy)
        hint: 'Message',
        onSend: _send,
      ),
    );
  }

  void _answer(Asked ask, List<CloudyAnswer> answers) {
    setState(
      () => _put(
        _get<Asked>(ask.id).to(CloudyAskState.sending, answers: answers),
      ),
    );
    _after(700, () => _put(_get<Asked>(ask.id).to(CloudyAskState.answered)));
  }

  void _decide(Wanted wanted, {required bool allow}) {
    setState(
      () => _put(
        _get<Wanted>(wanted.id)
            .to(state: CloudyAskState.sending, allowed: allow),
      ),
    );
    final refuse = _busy && wanted.id == 'tests' && allow;
    if (refuse) _busy = false;
    _after(
      900,
      () => _put(
        _get<Wanted>(wanted.id).to(
          state: refuse ? CloudyAskState.refused : CloudyAskState.answered,
          why: refuse ? 'The session is busy. Try again.' : null,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => CloudyScreen(
    head: CloudyTopBar(
      title: widget.friends ? 'Climbing' : 'Fix the login loop',
      onBack: wayBack(context),
    ),
    body: (context, padding) => CloudyScrollFade(
      axis: Axis.vertical,
      child: CloudyChatView(
        controller: _scroll,
        padding: padding,
        itemCount: _entries.length,
        idAt: (i) => _entries[i].id,
        itemBuilder: (context, i) => _view(_entries[i]),
      ),
    ),
    foot: CloudyFoot(
      children: [
        CloudyBlockRow.pressable(
          onPressed: _askNext,
          semanticLabel: 'Next question',
          child: const Text('Next question', style: CloudyType.row),
        ),
        _bar(),
      ],
    ),
  );

  Widget _view(Entry entry) => switch (entry) {
    final Words words => _Said(words),
    final Asked ask => CloudyQuestionCard(
      questions: ask.questions,
      draft: _drafts.putIfAbsent(ask.id, CloudyQuestionDraft.new),
      folded: _folded.contains(ask.id),
      onFold: () => setState(() => _folded.add(ask.id)),
      source: ask.source,
      state: ask.state,
      answers: ask.answers,
      reason: ask.reason,
      reopen: ask.reopen,
      onAnswer: (answers) => _answer(ask, answers),
    ),
    final Wanted wanted => CloudyPermissionCard(
      id: wanted.id,
      folded: _folded.contains(wanted.id),
      onFold: () => setState(() => _folded.add(wanted.id)),
      icon: CloudyIcon(wanted.icon),
      title: wanted.title,
      purpose: wanted.line,
      line: wanted.line,
      meta: wanted.meta,
      body: CloudyExactText(wanted.text),
      risk: wanted.judged ? wanted.risk : null,
      judging: !wanted.judged,
      always: wanted.always,
      state: wanted.state,
      allowed: wanted.allowed,
      reason: wanted.reason,
      onAllow: ({required always}) => _decide(wanted, allow: true),
      onDeny: () => _decide(wanted, allow: false),
    ),
  };
}

class _Said extends StatelessWidget {
  const _Said(this.words);

  final Words words;

  @override
  Widget build(BuildContext context) {
    final text = Text(words.text, style: CloudyType.reading);
    if (!words.own) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: CloudySpace.inset),
        child: text,
      );
    }
    return Align(
      alignment: AlignmentDirectional.centerEnd,
      child: FractionallySizedBox(
        widthFactor: 0.855,
        child: Align(
          alignment: AlignmentDirectional.centerEnd,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: CloudyTokens.of(context).palette.said,
              borderRadius: const BorderRadiusDirectional.only(
                topStart: Radius.circular(CloudyRadii.message),
                topEnd: Radius.circular(CloudyRadii.message),
                bottomStart: Radius.circular(CloudyRadii.message),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: CloudySpace.inset,
                vertical: CloudySpace.between,
              ),
              child: text,
            ),
          ),
        ),
      ),
    );
  }
}
