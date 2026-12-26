// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Two chats from the same parts: one with a coding agent, one between friends.
// Each page holds a store of its own, as an app does, and hands the parts plain
// values. The menu in the head plays what else can happen.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/show_typing.dart'
    show AttachButton, FileTile, Upload;
import 'package:cloudy_xui_example/way_back.dart';
import 'package:material_ui/material_ui.dart';

/// The two chats, to pick from.
class ShowChat extends StatelessWidget {
  /// Constructs the list.
  const ShowChat({super.key});

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    Widget row(String id, String name, String note, Widget page) =>
        CloudyBlockRow.pressable(
          id: id,
          minHeight: CloudyControls.rowNamed,
          semanticLabel: '$name, $note',
          onPressed: () => Navigator.push(
            context,
            CloudyPageRoute<void>(from: id, builder: (_) => page),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CloudyHero(
                tag: 'name',
                child: Text(
                  name,
                  style: CloudyType.name.copyWith(color: p.text),
                ),
              ),
              Text(note, style: CloudyType.note.copyWith(color: p.text4)),
            ],
          ),
        );
    return CloudyScreen(
      head: CloudyTopBar(title: 'Chats', onBack: wayBack(context)),
      body: (context, padding) => ListView(
        padding: padding,
        children: [
          CloudyBlock(
            children: [
              row(
                'agent',
                'Fix the login loop',
                'web-shop',
                const AgentChatPage(),
              ),
              row(
                'friends',
                'Cabin weekend',
                'Mira, Jon and Ada',
                const FriendsChatPage(),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// -- the agent ----------------------------------------------------------------

/// One thing in the chat. It tells its own row when it changes, so a word that
/// comes builds one row and not the page.
sealed class _Entry extends ChangeNotifier {
  _Entry(this.id);

  final int id;

  void change(VoidCallback how) {
    how();
    notifyListeners();
  }
}

class _Asked extends _Entry {
  _Asked(super.id, this.text, {this.state = CloudyMessageState.sent});

  final String text;
  CloudyMessageState state;
  String? refusal;
}

class _Answer extends _Entry {
  _Answer(super.id, this.text, {this.running = false});

  String text;
  bool running;
}

class _Run extends _Entry {
  _Run(super.id, this.steps);

  List<CloudyStep> steps;
}

class _Mark extends _Entry {
  _Mark(super.id, this.label, {this.missing = false});

  final String label;
  final bool missing;
}

const _before = '''
import { sign } from './sign';
import { cookieOptions } from '../config';

export function login(res, user) {
  res.cookie('sid', sign(user), cookieOptions);
}''';

const _after = '''
import { sign } from './sign';
import { cookieOptions, checkoutPath } from '../config';

export function login(res, user) {
  res.clearCookie('sid', { path: checkoutPath });
  res.cookie('sid', sign(user), { ...cookieOptions, path: '/' });
}''';

final CloudyDiff _change = CloudyDiff.between(_before, _after);

String _log(int lines) => [
  '> web-shop@4.2.0 test',
  '> vitest run login',
  for (var i = 1; i <= lines; i++) '  ok  logs in with a code, case $i (4 ms)',
].join('\n');

/// A command over what it wrote.
class _Output extends StatelessWidget {
  const _Output(this.command, this.output);

  final String command;
  final String output;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final style = CloudyType.codeLines.copyWith(color: p.text2);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.well,
        borderRadius: CloudyRadii.allNested,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              CloudySpace.inset,
              CloudySpace.inset,
              CloudySpace.inset,
              CloudySpace.between,
            ),
            child: Text('\$ $command', style: style.copyWith(color: p.text)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              CloudySpace.inset,
              0,
              CloudySpace.inset,
              CloudySpace.inset,
            ),
            child: Text(output, style: style),
          ),
        ],
      ),
    );
  }
}

/// What a session of the agent holds. An app reads this from its server.
class _AgentStore extends ChangeNotifier {
  _AgentStore() {
    entries = [
      for (var i = 0; i < 12; i++) ...[
        _Asked(_next(), _questions[i % _questions.length]),
        _Answer(_next(), _answers[i % _answers.length]),
      ],
      _Mark(_next(), 'Messages were skipped here.', missing: true),
      _Asked(_next(), 'Why does the shop sign people out at the checkout?'),
      _Run(_next(), [
        _step(
          'Checked the branch',
          CloudyStepKind.command,
          note: 'main, clean',
        ),
      ]),
      _Answer(
        _next(),
        'Two places set the same cookie, each with its own path. The one of '
        'the checkout is never cleared, so the browser goes on sending it.',
      ),
      _Asked(_next(), 'Fix it, and show me what you did step by step'),
      _Run(_next(), [
        _step(
          'Ran the login tests',
          CloudyStepKind.command,
          note: '196 passed',
          details: (_) => _Output('npm test -- login', _log(196)),
        ),
        CloudyStep(
          id: _next(),
          kind: CloudyStepKind.change,
          words: 'Edited session.ts',
          added: _change.added,
          removed: _change.removed,
          details: (_) => CloudyDiffView(_change),
        ),
        _step('Read config.ts', CloudyStepKind.read),
      ]),
      _Mark(_next(), 'New'),
      _Answer(
        _next(),
        'The old cookie is cleared on every login now, and the new one holds '
        'for the whole site. Nobody has to sign in again by hand.',
      ),
      _Run(_next(), _many()),
      _Answer(_next(), 'Everything is where it should be.'),
    ];
  }

  static const _questions = [
    'Which pages use the old header?',
    'Take the photos out of the bundle, they load slowly on a phone',
    'And how warm is it?',
    '/review the login change',
  ];

  static const _answers = [
    'Three: the cart, the checkout and the page for a lost password. The cart '
        'is the only one people see often.',
    'Done. The bundle went from 4.1 MB to 1.3 MB. The photos come from the '
        'image server now, at the size the screen needs.\n\nThe first visit '
        'asks for eleven files instead of forty.',
    '61 degrees under load.',
    'I found nothing that has to change. One name could be clearer: tidy says '
        'little about cookies.',
  ];

  late final List<_Entry> entries;
  int _ids = 0;
  int _next() => _ids++;

  CloudyStep _step(
    String words,
    CloudyStepKind kind, {
    String? note,
    CloudyStepState state = CloudyStepState.done,
    WidgetBuilder? details,
  }) => CloudyStep(
    id: _next(),
    kind: kind,
    words: words,
    note: note,
    state: state,
    details:
        details ??
        (_) => _Output(words.toLowerCase(), note ?? 'nothing to report'),
  );

  List<CloudyStep> _many() => [
    for (var i = 0; i < 38; i++)
      if (i == 12 || i == 20)
        _step(
          i == 12 ? 'Copied ten files as a test' : 'Ran the image tests',
          CloudyStepKind.command,
          note: i == 12 ? 'Access denied for shop-images-2' : '1 of 3 failed',
          state: CloudyStepState.failed,
          details: (_) => _Output('npm test -- images', _log(40)),
        )
      else if (i % 9 == 4)
        CloudyStep(
          id: _next(),
          kind: CloudyStepKind.change,
          words: 'Edited gallery-$i.ts',
          added: 1 + i % 4,
          removed: 1,
          details: (_) => CloudyDiffView(_change),
        )
      else
        _step('Read part-$i.ts', CloudyStepKind.read, note: '14 lines'),
  ];

  Timer? _script;

  /// Sends [text] and plays an answer. Returns the message's id.
  int send(String text) {
    final asked = _Asked(_next(), text, state: CloudyMessageState.sending);
    final first = _Answer(
      _next(),
      'I look at the cookies first.',
      running: true,
    );
    final run = _Run(_next(), [
      _step(
        'Reading session.ts',
        CloudyStepKind.read,
        state: CloudyStepState.running,
      ),
    ]);
    final answer = _Answer(_next(), '', running: true);
    _add(asked);
    _play([
      () => asked.change(() => asked.state = CloudyMessageState.sent),
      () => _add(first),
      () {
        first.change(() => first.running = false);
        _add(run);
      },
      () => _goOn(run, 'Read session.ts', 'Running the login tests'),
      () => _goOn(run, 'Ran the login tests', 'Editing session.ts'),
      () => _goOn(run, 'Edited session.ts', null),
      () => _add(answer),
      for (final word in _long.split(' '))
        () => answer.change(() => answer.text += '$word '),
      () => answer.change(() => answer.running = false),
    ]);
    return asked.id;
  }

  void _add(_Entry entry) {
    entries.add(entry);
    notifyListeners();
  }

  static const _long =
      'That was it. There were three places that set the cookie, and each used '
      'its own path: the login, the start of the checkout, and an old one in '
      'the logout that cleared the wrong one. All of them use one function '
      'now.\n\nPeople who are logged in keep the old cookie until it runs out, '
      'which takes up to thirty days. The next page they open clears it, so '
      'nobody has to do anything.\n\nThe tests cover a login with a code, one '
      'with a password, and a session that goes on over the checkout. I also '
      'took out the second copy of the options, because two copies are how '
      'this came about.\n\nWhat is left is the name of the function: tidy says '
      'little about cookies. Tell me if I should change it, it is used in four '
      'files.';

  void _goOn(_Run run, String done, String? next) => run.change(() {
    final was = run.steps.last;
    run.steps = [
      ...run.steps.take(run.steps.length - 1),
      CloudyStep(id: was.id, kind: was.kind, words: done, details: was.details),
      if (next != null)
        _step(
          next,
          next.startsWith('Edit')
              ? CloudyStepKind.change
              : CloudyStepKind.command,
          state: CloudyStepState.running,
        ),
    ];
  });

  void _play(List<VoidCallback> script) {
    _script?.cancel();
    var at = 0;
    void next() {
      if (at == script.length) return;
      script[at++]();
      final words = at > 8;
      _script = Timer(Duration(milliseconds: words ? 60 : 900), next);
    }

    _script = Timer(const Duration(milliseconds: 500), next);
  }

  /// A message the computer does not take.
  int refuse(String text) {
    final asked = _Asked(_next(), text, state: CloudyMessageState.sending);
    _add(asked);
    Timer(const Duration(milliseconds: 900), () {
      asked.change(() {
        asked
          ..state = CloudyMessageState.failed
          ..refusal = 'The computer is busy.';
      });
    });
    return asked.id;
  }

  /// Takes the message [id] out of the chat.
  void take(int id) {
    entries.removeWhere((entry) => entry.id == id);
    notifyListeners();
  }

  /// Brings the messages that were skipped.
  void fill(_Mark gap) {
    final at = entries.indexOf(gap);
    if (at < 0) return;
    entries.replaceRange(at, at + 1, [
      for (var i = 0; i < 4; i++) ...[
        _Asked(_next(), _questions[i]),
        _Answer(_next(), _answers[i]),
      ],
    ]);
    notifyListeners();
  }

  @override
  void dispose() {
    _script?.cancel();
    super.dispose();
  }
}

/// A session with a coding agent.
class AgentChatPage extends StatefulWidget {
  /// Constructs the page.
  const AgentChatPage({super.key});

  @override
  State<AgentChatPage> createState() => _AgentChatPageState();
}

class _AgentChatPageState extends State<AgentChatPage> {
  final _AgentStore _store = _AgentStore();
  final CloudyChatController _chat = CloudyChatController();
  final CloudyComposerController _text = CloudyComposerController();
  final TextEditingController _query = TextEditingController();
  CloudyStepsOpen _opens = CloudyStepsOpen.both;
  bool _searching = false;
  int _hit = 0;

  @override
  void dispose() {
    _store.dispose();
    _chat.dispose();
    _text.dispose();
    _query.dispose();
    super.dispose();
  }

  void _send() {
    final text = _text.take().trim();
    if (text.isEmpty) return;
    FocusScope.of(context).unfocus();
    _chat.sent(_store.send(text));
  }

  List<_Entry> get _hits {
    final query = _query.text.trim().toLowerCase();
    if (query.isEmpty) return const [];
    bool holds(String text) => text.toLowerCase().contains(query);
    return [
      for (final entry in _store.entries)
        if (switch (entry) {
          _Asked(:final text) => holds(text),
          _Answer(:final text) => holds(text),
          _ => false,
        })
          entry,
    ];
  }

  void _seek(int by) {
    final hits = _hits;
    if (hits.isEmpty) return;
    setState(() => _hit = (_hit + by) % hits.length);
    _chat.show(hits[_hit].id);
  }

  double _gap(int index, int above) {
    final entries = _store.entries;
    final (over, here) = (entries[above], entries[index]);
    return over is _Asked && here is _Asked
        ? CloudySpace.joined
        : over is _Asked || here is _Asked
        ? CloudySpace.speaker
        : CloudySpace.part;
  }

  @override
  Widget build(BuildContext context) => CloudyScreen(
    head: _searching
        ? _FindHead(
            query: _query,
            onChanged: () => setState(() => _hit = 0),
            onSeek: _seek,
            onClose: () => setState(() {
              _searching = false;
              _query.clear();
            }),
          )
        : _Head(
            name: 'Fix the login loop',
            note: 'web-shop',
            actions: {
              'Find in chat': () => setState(() => _searching = true),
              'A message is refused': () =>
                  _chat.sent(_store.refuse('Is the shop still up?')),
              for (final (label, opens) in const [
                ('Steps open in place', CloudyStepsOpen.inPlace),
                ('Steps open in a sheet', CloudyStepsOpen.inSheet),
                ('Steps open both ways', CloudyStepsOpen.both),
              ])
                label: () => setState(() => _opens = opens),
            },
          ),
    body: (context, padding) => ListenableBuilder(
      listenable: _store,
      builder: (context, _) => CloudyChatView(
        controller: _chat,
        padding: padding,
        itemCount: _store.entries.length,
        idAt: (i) => _store.entries[i].id,
        gapBefore: _gap,
        itemBuilder: (context, i) => ListenableBuilder(
          listenable: _store.entries[i],
          builder: (context, _) => _row(_store.entries[i]),
        ),
      ),
    ),
    foot: CloudyJumpRow(
      controller: _chat,
      child: _Box(controller: _text, onSend: _send),
    ),
  );

  Widget _row(_Entry entry) {
    final query = _query.text.trim();
    final hits = _hits;
    final current = hits.isNotEmpty && hits[_hit].id == entry.id ? 0 : null;
    return switch (entry) {
      _Asked(:final id, :final text, :final state, :final refusal) =>
        CloudyFindHighlight(
          text: query,
          current: current,
          child: CloudyMessage(
            text: text,
            code: text.startsWith('/'),
            state: state,
            reason: refusal,
            action: refusal == null
                ? null
                : CloudyButton(
                    label: 'Get text back',
                    icon: CloudyIcons.undo,
                    variant: CloudyButtonVariant.secondary,
                    onPressed: () {
                      _text.giveBack(text);
                      _store.take(id);
                    },
                  ),
          ),
        ),
      _Answer(:final text, :final running) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: CloudySpace.inset),
        child: CloudyFindHighlight(
          text: query,
          current: current,
          child: CloudyArrivingText(
            arriving: running,
            child: Text(text, style: CloudyType.reading),
          ),
        ),
      ),
      _Run(:final steps) => CloudySteps(steps: steps, opens: _opens),
      _Mark(:final label, missing: false) => CloudyChatDivider(
        label,
        fresh: true,
      ),
      _Mark(:final label) => CloudyChatDivider(
        label,
        action: 'Load them',
        onAction: () => _store.fill(entry),
      ),
    };
  }
}

// -- the friends --------------------------------------------------------------

class _Letter {
  _Letter(
    this.id,
    this.by,
    this.text, {
    this.at = '',
    this.photo = false,
    this.files = const [],
    this.state = CloudyMessageState.seen,
  });

  final int id;

  /// Its writer; null is the person holding the phone.
  final String? by;
  final String text;
  final String at;
  final bool photo;

  /// What the person holding the phone sent with it.
  final List<Upload> files;
  CloudyMessageState state;
}

/// A chat between friends, thousands of messages long. What is sent lands right
/// over the box, which stays one row, and somebody answers.
class FriendsChatPage extends StatefulWidget {
  /// Constructs the page.
  const FriendsChatPage({super.key, this.count = 5000});

  /// How many messages there are.
  final int count;

  @override
  State<FriendsChatPage> createState() => _FriendsChatPageState();
}

class _FriendsChatPageState extends State<FriendsChatPage> {
  static const _says = [
    (null, 'Who brings the big pot?'),
    ('Mira', 'I have one'),
    ('Mira', 'It holds eight liters, so soup for everybody'),
    (
      'Jon',
      'The road over the pass is closed until Friday. We have to go '
          'round by the lake, which takes an hour more. I would leave at two.',
    ),
    (null, 'Two is fine'),
    (null, 'I can take three people and the skis'),
    ('Ada', 'Then I go with you'),
    ('Jon', 'And I take the dog'),
  ];

  final CloudyChatController _chat = CloudyChatController();
  final CloudyComposerController _text = CloudyComposerController();
  late final List<_Letter> _letters = _page(widget.count);
  int _ids = 0;
  CloudyOlderMessages _older = CloudyOlderMessages.idle;
  bool _failsOnce = false;
  bool _refusesOnce = false;
  List<Upload> _files = [];
  final Set<Timer> _timers = {};
  int _answers = 0;

  // PLACEHOLDER(copy)
  static const _replies = [
    ('Mira', 'Good. I bring the bread'),
    ('Jon', 'The dog is packed already'),
    (
      'Ada',
      'Can somebody bring a second lamp? The one in the kitchen went out '
          'last time, and nobody has been up there since.',
    ),
    ('Mira', 'I have two'),
  ];

  List<_Letter> _page(int count) => [
    for (var i = 0; i < count; i++)
      if (_says[i % _says.length] case (final by, final text))
        _Letter(
          _ids++,
          by,
          text,
          at: '${8 + i ~/ 7 % 12}:${(i * 7 % 60).toString().padLeft(2, '0')}',
          photo: i % 29 == 3,
        ),
  ];

  @override
  void dispose() {
    for (final timer in _timers) {
      timer.cancel();
    }
    _chat.dispose();
    _text.dispose();
    super.dispose();
  }

  void _after(int milliseconds, VoidCallback run) {
    late final Timer timer;
    timer = Timer(Duration(milliseconds: milliseconds), () {
      _timers.remove(timer);
      setState(run);
    });
    _timers.add(timer);
  }

  void _loadOlder() {
    setState(() => _older = CloudyOlderMessages.loading);
    _after(1200, () {
      if (_failsOnce) {
        _failsOnce = false;
        _older = CloudyOlderMessages.failed;
      } else {
        _letters.insertAll(0, _page(60));
        _older = CloudyOlderMessages.idle;
      }
    });
  }

  void _send() {
    final id = _ids++;
    final letter = _Letter(
      id,
      null,
      _text.take(id: id),
      at: '19:40',
      files: _files,
      state: CloudyMessageState.sending,
    );
    setState(() {
      _files = [];
      _letters.add(letter);
    });
    _chat.sent(id);
    _deliver(letter);
  }

  // One that was refused goes out again as the newest one.
  void _sendAgain(_Letter letter) {
    setState(() {
      letter.state = CloudyMessageState.sending;
      _letters
        ..remove(letter)
        ..add(letter);
    });
    _chat.sent(letter.id);
    _deliver(letter);
  }

  void _deliver(_Letter letter) {
    if (_refusesOnce) {
      _refusesOnce = false;
      return _after(900, () => letter.state = CloudyMessageState.failed);
    }
    _after(500, () => letter.state = CloudyMessageState.sent);
    _after(1200, () => letter.state = CloudyMessageState.delivered);
    _after(2400, () => letter.state = CloudyMessageState.seen);
    // Several in a row have one answer.
    _after(3100, () {
      if (_letters.lastWhere((one) => one.by == null) != letter) return;
      final (by, text) = _replies[_answers++ % _replies.length];
      _write(by, text);
    });
  }

  // Who types now.
  String? _types;

  void _write(String by, String text) {
    _types = by;
    _after(2600, () {
      _types = null;
      _letters.add(_Letter(_ids++, by, text, at: '19:41'));
    });
  }

  void _hear(String by, String text) => setState(() => _write(by, text));

  void _stop(String by) {
    setState(() => _types = by);
    _after(2600, () => _types = null);
  }

  bool _joins(int a, int b) =>
      a >= 0 && b < _letters.length && _letters[a].by == _letters[b].by;

  @override
  Widget build(BuildContext context) => CloudyScreen(
    head: _Head(
      name: 'Cabin weekend',
      note: 'Mira, Jon and Ada',
      actions: {
        'Mira writes': () => _hear('Mira', 'The key is under the third stone'),
        // PLACEHOLDER(copy)
        'Jon types and sends nothing': () => _stop('Jon'),
        // PLACEHOLDER(copy)
        'The next message fails': () => _refusesOnce = true,
        'Go to the first message': () => _chat.show(_letters.first.id),
        'Older messages fail once': () => _failsOnce = true,
      },
    ),
    body: (context, padding) => CloudyChatView(
      controller: _chat,
      padding: padding,
      sentPlace: CloudySentPlace.end,
      older: _older,
      onOlder: _loadOlder,
      itemCount: _letters.length,
      idAt: (i) => _letters[i].id,
      gapBefore: (i, over) =>
          _joins(over, i) ? CloudySpace.joined : CloudySpace.speaker,
      itemBuilder: (context, i) {
        final letter = _letters[i];
        final _Letter(:by, :text, :at, :photo, :files, :state) = letter;
        final first = !_joins(i - 1, i);
        final last = !_joins(i, i + 1);
        return CloudyFlightPlace(
          id: letter.id,
          child: CloudyMessage(
            text: text.isEmpty ? null : text,
            side: by == null ? CloudyMessageSide.own : CloudyMessageSide.other,
            state: by == null ? state : CloudyMessageState.sent,
            onSendAgain: () => _sendAgain(letter),
            joinsAbove: !first,
            joinsBelow: !last,
            above: by != null && first ? Text(by) : null,
            below: last ? Text(at) : null,
            attachments: [
              if (photo) const _Photo(),
              for (final file in files) FileTile(file),
            ],
          ),
        );
      },
      below: switch (_types) {
        null => null,
        final by => CloudyTypingBubble(
          // PLACEHOLDER(copy)
          label: '$by is typing',
          joinsAbove: _letters.last.by == by,
        ),
      },
    ),
    foot: CloudyJumpRow(
      controller: _chat,
      // Nothing but a plus: the box stays one row while somebody writes.
      child: CloudyComposer(
        controller: _text,
        hint: 'Message',
        leading: AttachButton(
          onFile: (file) => setState(
            () =>
                _files = [..._files, file..state = CloudyAttachmentState.ready],
          ),
        ),
        attachments: [
          for (final file in _files)
            FileTile(
              key: ValueKey(file.id),
              file,
              onRemove: () => setState(
                () => _files = [
                  for (final one in _files)
                    if (one != file) one,
                ],
              ),
            ),
        ],
        onSend: _send,
      ),
    ),
  );
}

class _Photo extends StatelessWidget {
  const _Photo();

  @override
  Widget build(BuildContext context) => const ClipRRect(
    borderRadius: CloudyRadii.allNested,
    child: SizedBox(
      width: 180,
      child: CloudyImagePlaceholder(label: 'the cabin', aspectRatio: 1.5),
    ),
  );
}

// -- what both pages share ----------------------------------------------------

class _Head extends StatelessWidget {
  const _Head({required this.name, required this.note, required this.actions});

  final String name;
  final String note;
  final Map<String, VoidCallback> actions;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: CloudySpace.joined),
      child: Row(
        children: [
          CloudyButton(
            icon: CloudyIcons.arrowLeft,
            semanticLabel: 'Back',
            variant: CloudyButtonVariant.secondary,
            size: CloudyButtonSize.lg,
            onPressed: () => Navigator.maybePop(context),
          ),
          const SizedBox(width: CloudySpace.joined),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CloudyHero(
                  tag: 'name',
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CloudyType.name.copyWith(color: p.text),
                  ),
                ),
                Text(
                  note,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CloudyType.note.copyWith(color: p.text4),
                ),
              ],
            ),
          ),
          CloudyButton(
            icon: CloudyIcons.more,
            semanticLabel: 'More',
            variant: CloudyButtonVariant.secondary,
            size: CloudyButtonSize.lg,
            id: 'more',
            onPressed: () => Navigator.push(
              context,
              CloudyPanelRoute<void>(
                from: 'more',
                semanticLabel: 'More',
                builder: (context) => Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final MapEntry(key: label, value: run)
                        in actions.entries)
                      CloudyBlockRow.pressable(
                        semanticLabel: label,
                        onPressed: () {
                          Navigator.pop(context);
                          run();
                        },
                        child: Text(
                          label,
                          style: CloudyType.row.copyWith(color: p.text),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FindHead extends StatelessWidget {
  const _FindHead({
    required this.query,
    required this.onChanged,
    required this.onSeek,
    required this.onClose,
  });

  final TextEditingController query;
  final VoidCallback onChanged;
  final ValueChanged<int> onSeek;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: CloudySpace.joined),
    child: Row(
      children: [
        CloudyButton(
          icon: CloudyIcons.x,
          semanticLabel: 'Close search',
          variant: CloudyButtonVariant.secondary,
          size: CloudyButtonSize.lg,
          onPressed: onClose,
        ),
        Expanded(
          child: CloudySearchField(
            controller: query,
            placeholder: 'Find in chat',
            place: CloudyInputPlace.none,
            onChanged: (_) => onChanged(),
            onSubmitted: (_) => onSeek(0),
          ),
        ),
        CloudyButton(
          icon: CloudyIcons.chevronUp,
          semanticLabel: 'Previous',
          variant: CloudyButtonVariant.secondary,
          size: CloudyButtonSize.lg,
          onPressed: () => onSeek(-1),
        ),
        CloudyButton(
          icon: CloudyIcons.chevronDown,
          semanticLabel: 'Next',
          variant: CloudyButtonVariant.secondary,
          size: CloudyButtonSize.lg,
          onPressed: () => onSeek(1),
        ),
      ],
    ),
  );
}

class _Box extends StatelessWidget {
  const _Box({required this.controller, required this.onSend});

  final CloudyComposerController controller;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) =>
      CloudyComposer(controller: controller, hint: 'Message', onSend: onSend);
}
