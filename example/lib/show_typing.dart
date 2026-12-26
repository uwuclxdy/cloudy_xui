// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The typing box where an app needs it: under a list, where it starts a
// session; in a session with an agent, with its model, its permissions, files,
// a voice and a computer that refuses; and between two people, where it is only
// a box. What the app keeps (the messages, the files, what runs) is in Talk;
// the words in the box are its controller's.
//
// PLACEHOLDER(copy): every word on these pages.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/app/voice.dart';
import 'package:cloudy_xui_example/show_typing_marks.dart';
import 'package:cloudy_xui_example/way_back.dart';
import 'package:material_ui/material_ui.dart';

/// A file on its way into a message.
class Upload {
  /// Constructs the file.
  Upload(this.id, this.name, this.size, {this.picture = false});

  /// Its id, the same in the box and on the message.
  final String id;

  /// Its name.
  final String name;

  /// How large it is.
  final String size;

  /// Whether it is a picture.
  final bool picture;

  /// How far it is.
  CloudyAttachmentState state = CloudyAttachmentState.arriving;

  /// How much of it has gone.
  double share = 0;
}

/// One message.
class Message {
  /// Constructs the message.
  Message(this.id, this.text, {this.own = true, this.files = const []});

  /// Its id.
  final String id;

  /// What it says.
  final String text;

  /// Whether the person holding the phone wrote it.
  final bool own;

  /// What came with it.
  final List<Upload> files;

  /// Why it was not taken.
  String? refusal;

  /// How far it has come.
  CloudyMessageState state = CloudyMessageState.sent;
}

/// A talk: its messages, its files, and the other side of it.
class Talk extends ChangeNotifier {
  /// Constructs the talk with [messages] already in it.
  Talk({
    List<Message> messages = const [],
    this.answer = 'Done.',
    this.between = false,
  }) : messages = [...messages];

  /// Whether two people write each other: what one sends arrives and is seen.
  final bool between;

  /// Everything said, oldest first.
  final List<Message> messages;

  /// The files in the box.
  final List<Upload> files = [];

  /// What the other side says to everything.
  final String answer;

  /// Whether an answer is being made.
  bool answering = false;

  /// Whether the other side refuses what is sent.
  bool busy = false;

  /// Whether this phone may write at all.
  bool readOnly = false;

  /// Whether the message goes once its files are there.
  bool waits = false;

  /// Why the last message is back in the box.
  String? refusal;

  final List<Timer> _timers = [];
  int _count = 0;

  /// The id of the next message.
  String get nextId => 'message ${messages.length} ${_count++}';

  void _after(int milliseconds, VoidCallback run) => _timers.add(
    Timer(Duration(milliseconds: milliseconds), () {
      run();
      notifyListeners();
    }),
  );

  /// Says that something changed.
  void change(VoidCallback run) {
    run();
    notifyListeners();
  }

  /// Adds [file] and loads it. The first try of a trace fails, a film is too
  /// large.
  void add(Upload file) {
    files.add(file);
    notifyListeners();
    _after(260, () => load(file, fails: file.name.endsWith('.log')));
  }

  /// Loads [file].
  void load(Upload file, {bool fails = false}) => change(() {
    if (file.name.endsWith('.mp4')) {
      file.state = CloudyAttachmentState.refused;
      return;
    }
    file
      ..state = CloudyAttachmentState.loading
      ..share = 0;
    void step() {
      file.share += 0.2;
      if (fails && file.share > 0.5) {
        file.state = CloudyAttachmentState.failed;
      } else if (file.share >= 1) {
        file.state = CloudyAttachmentState.ready;
      } else {
        _after(180, step);
      }
    }

    _after(180, step);
  });

  /// Takes [file] out.
  void remove(Upload file) => change(() => files.remove(file));

  /// Whether none of the files stands in the way of sending.
  bool get sendable => files.every(
    (f) =>
        f.state != CloudyAttachmentState.refused &&
        f.state != CloudyAttachmentState.failed,
  );

  /// How much of the files is there; null when all of it is.
  double? get loaded {
    final coming = files.where(
      (f) =>
          f.state == CloudyAttachmentState.arriving ||
          f.state == CloudyAttachmentState.loading,
    );
    if (coming.isEmpty) return null;
    return files.fold<double>(
          0,
          (sum, f) =>
              sum + (f.state == CloudyAttachmentState.ready ? 1 : f.share),
        ) /
        files.length;
  }

  /// Sends [message]; [onRefused] gets it back when the other side does not
  /// take it.
  void send(Message message, {required ValueChanged<Message> onRefused}) {
    refusal = null;
    messages.add(message);
    files.clear();
    notifyListeners();
    if (busy) {
      return _after(1300, () => onRefused(message));
    }
    if (between) {
      message.state = CloudyMessageState.sending;
      _after(500, () => message.state = CloudyMessageState.sent);
      _after(1200, () => message.state = CloudyMessageState.delivered);
      _after(2400, () => message.state = CloudyMessageState.seen);
    }
    _after(700, () => answering = true);
    _after(4200, () {
      if (!answering) return;
      answering = false;
      messages.add(Message(nextId, answer, own: false));
    });
  }

  @override
  void dispose() {
    for (final timer in _timers) {
      timer.cancel();
    }
    super.dispose();
  }
}

const List<({String name, String note, int strength})> _models = [
  (name: 'Opus', note: 'Best for hard work', strength: 3),
  (name: 'Sonnet', note: 'Fast, good at most things', strength: 2),
  (name: 'Haiku', note: 'Fastest, for small jobs', strength: 1),
];

const List<({String name, String note})> _modes = [
  (name: 'Ask first', note: 'Every change waits for you'),
  (name: 'Allow edits', note: 'Files change, commands wait'),
  (name: 'Allow all', note: 'Nothing waits for you'),
];

const List<({String name, String note})> _folders = [
  (name: 'web-shop', note: '~/work/web-shop'),
  (name: 'home-server', note: '~/home-server'),
  (name: 'recipes', note: '~/private/recipes'),
];

const List<({String name, String note})> _accounts = [
  (name: 'work', note: '38% used'),
  (name: 'private', note: '91% used'),
];

/// The sessions and the box under them. What is sent flies from here into the
/// page of its session, which takes a `CloudyFlight` over the app's
/// `Navigator`, in `MaterialApp.builder`.
class StartPage extends StatefulWidget {
  /// Constructs the page.
  const StartPage({super.key});

  @override
  State<StartPage> createState() => _StartPageState();
}

class _StartPageState extends State<StartPage> {
  final CloudyComposerController _box = CloudyComposerController();
  final Talk _login = loginTalk();
  final List<Talk> _started = [];
  int _folder = 0;
  int? _account;
  String? _why;

  @override
  void dispose() {
    _box.dispose();
    _login.dispose();
    for (final talk in _started) {
      talk.dispose();
    }
    super.dispose();
  }

  void _start() {
    final talk = Talk(answer: 'Found it. The old logs are gone.');
    _started.add(talk);
    setState(() => _why = null);
    final id = talk.nextId;
    final text = _box.take(id: id);
    _box.close();
    talk.send(Message(id, text), onRefused: (_) {});
    unawaited(
      Navigator.push(
        context,
        CloudyPageRoute<void>(
          from: 'start',
          builder: (_) => SessionPage(name: text, talk: talk),
        ),
      ),
    );
  }

  void _open(String name, Widget page) => unawaited(
    Navigator.push(
      context,
      CloudyPageRoute<void>(from: name, builder: (_) => page),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final account = _account;
    Widget row(String name, String note, Widget page) =>
        CloudyBlockRow.pressable(
          id: name,
          minHeight: CloudyControls.rowNamed,
          semanticLabel: '$name, $note',
          onPressed: () => _open(name, page),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: CloudyType.name.copyWith(color: p.text)),
              Text(note, style: CloudyType.note.copyWith(color: p.text3)),
            ],
          ),
        );
    return CloudyScreen(
      head: CloudyTopBar(title: 'Sessions', onBack: wayBack(context)),
      body: (context, padding) => ListView(
        padding: padding,
        children: [
          CloudyBlock(
            children: [
              row(
                'Fix the login loop',
                'web-shop',
                SessionPage(name: 'Fix the login loop', talk: _login),
              ),
              row('Nora', 'See you at eight', const PeoplePage()),
            ],
          ),
          const SizedBox(height: CloudySpace.between),
          row(
            'Voice models',
            'What turns your voice into words',
            const SpeechPage(),
          ),
        ],
      ),
      foot: CloudyComposer(
        controller: _box,
        id: 'start',
        hint: 'Start a session',
        leading: AttachButton(
          why: 'Files can be added once the session runs.',
          onWhy: (why) => setState(() => _why = why),
        ),
        tools: [
          CloudyComposerTool(
            label: _folders[_folder].name,
            mark: const CloudyIcon(CloudyIcons.folder),
            id: 'folder',
            onPressed: () => _box.showShelf(
              (context) => PickList(
                label: 'Folder',
                rows: _folders,
                picked: _folder,
                onPick: (i) {
                  setState(() => _folder = i);
                  _box.closeShelf();
                },
              ),
              id: 'folder',
            ),
          ),
          CloudyComposerTool(
            label: account == null ? 'Account' : _accounts[account].name,
            mark: const CloudyIcon(CloudyIcons.user),
            tone: account == 1 ? CloudyTone.needsYou : CloudyTone.plain,
            id: 'account',
            onPressed: () => _box.showShelf(
              (context) => PickList(
                label: 'Account',
                rows: _accounts,
                picked: account,
                onPick: (i) {
                  setState(() => _account = i);
                  _box.closeShelf();
                },
              ),
              id: 'account',
            ),
          ),
        ],
        line: switch (_why) {
          final why? => CloudyComposerLine(why, tone: CloudyTone.plain),
          _ when account == 1 => const CloudyComposerLine(
            'private has 9% left until 18:00.',
            tone: CloudyTone.needsYou,
          ),
          _ => null,
        },
        onSend: _start,
      ),
    );
  }
}

/// The talk about the login.
Talk loginTalk() => Talk(
  answer: 'Done. The newest cookie wins now, and the log says which one lost.',
  messages: [
    Message('a', 'Does the fix also cover people who are logged in right now?'),
    Message(
      'b',
      'Not yet. They keep the old cookie until it runs out, up to 30 days. I '
          'can also clear it on the next page they open.',
      own: false,
    ),
    Message('c', 'How many people is that?'),
    Message(
      'd',
      'About 1,900. That is everybody who has logged in at the checkout during '
          'the last month.',
      own: false,
    ),
  ],
);

/// A session with an agent.
class SessionPage extends StatefulWidget {
  /// Constructs the page of [talk].
  const SessionPage({required this.name, required this.talk, super.key});

  /// What the session is called.
  final String name;

  /// What is said in it.
  final Talk talk;

  @override
  State<SessionPage> createState() => _SessionPageState();
}

class _SessionPageState extends State<SessionPage> {
  final CloudyComposerController _box = CloudyComposerController();
  final CloudyChatController _chat = CloudyChatController();
  late final Speaker _speaker = Speaker(_box);
  int _model = 0;
  int _mode = 0;

  CloudyDictationController get _voice => _speaker.voice;
  Talk get _talk => widget.talk;

  @override
  void initState() {
    super.initState();
    _talk.addListener(_sendWaiting);
  }

  @override
  void dispose() {
    _talk.removeListener(_sendWaiting);
    _speaker.dispose();
    _chat.dispose();
    _box.dispose();
    super.dispose();
  }

  void _sendWaiting() {
    if (_talk.waits && _talk.loaded == null) _send();
  }

  void _send() {
    // With files still loading it goes once they are there; a second press
    // takes that back.
    if (_talk.loaded != null) {
      return _talk.change(() => _talk.waits = !_talk.waits);
    }
    _talk.waits = false;
    final id = _talk.nextId;
    final files = [..._talk.files];
    final text = _box.take(id: id);
    _box.close();
    _talk.send(Message(id, text, files: files), onRefused: _refused);
    _chat.sent(id);
  }

  void _refused(Message message) {
    const why = 'Not sent. desktop is busy.';
    if (!_box.giveBack(message.text, id: message.id)) {
      message.refusal = why;
      return;
    }
    _talk
      ..messages.remove(message)
      ..files.addAll(message.files)
      ..refusal = why;
  }

  CloudyComposerLine? get _line {
    final wrong = _talk.files
        .where((f) => f.state == CloudyAttachmentState.refused)
        .firstOrNull;
    final failed = _talk.files
        .where((f) => f.state == CloudyAttachmentState.failed)
        .firstOrNull;
    return switch ((wrong, failed, _talk.refusal)) {
      (final _?, _, _) => const CloudyComposerLine(
        'Too large. The most is 30 MB.',
      ),
      (_, final failed?, _) => CloudyComposerLine(
        '${failed.name} did not load.',
      ),
      (_, _, final refusal?) => CloudyComposerLine(refusal),
      _ when _talk.waits => const CloudyComposerLine(
        'Goes out when the files have loaded.',
        tone: CloudyTone.plain,
      ),
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_talk, _voice]),
    builder: (context, _) => CloudyScreen(
      head: CloudyTopBar(
        title: widget.name,
        onBack: wayBack(context),
        actions: [
          CloudyBarItem(
            id: 'state',
            icon: CloudyIcons.more,
            label: 'The computer',
            onPressed: () => showStates(context, _talk, _speaker),
          ),
        ],
      ),
      body: (context, padding) =>
          TalkView(talk: _talk, chat: _chat, padding: padding),
      foot: CloudyComposer(
        controller: _box,
        hint: _talk.answering ? 'Queue a message' : 'Message',
        locked: _talk.readOnly ? 'This phone can only read.' : null,
        leading: AttachButton(onFile: _talk.add),
        tools: [
          CloudyComposerTool(
            label: _models[_model].name,
            mark: StrengthMark(_models[_model].strength),
            atRest: true,
            id: 'model',
            onPressed: () => _box.showShelf(
              (context) => PickList(
                label: 'Model',
                rows: [for (final m in _models) (name: m.name, note: m.note)],
                marks: [for (final m in _models) StrengthMark(m.strength)],
                picked: _model,
                onPick: (i) {
                  setState(() => _model = i);
                  _box.closeShelf();
                },
              ),
              id: 'model',
            ),
          ),
          CloudyComposerTool(
            label: _modes[_mode].name,
            mark: const CloudyIcon(CloudyIcons.shield),
            bare: true,
            atRest: _mode == 2,
            tone: _mode == 2 ? CloudyTone.needsYou : CloudyTone.plain,
            id: 'mode',
            onPressed: () => _box.showShelf(
              (context) => PickList(
                label: 'Permissions',
                rows: _modes,
                picked: _mode,
                onPick: (i) {
                  setState(() => _mode = i);
                  _box.closeShelf();
                },
              ),
              id: 'mode',
            ),
          ),
        ],
        trailing: CloudyMicrophoneButton(_voice),
        attachments: [
          for (final file in _talk.files)
            FileTile(
              key: ValueKey(file.id),
              file,
              onRemove: () => _talk.remove(file),
              onRetry: () => _talk.load(file),
            ),
        ],
        line: _line ?? _voice.line,
        share: _talk.waits ? _talk.loaded : null,
        onSend: _talk.sendable ? _send : null,
        onStop: _talk.answering
            ? () => _talk.change(() => _talk.answering = false)
            : null,
        dictation: _voice.view(onSend: _talk.sendable ? _send : null),
      ),
    ),
  );
}

/// A chat between two people that has just begun: the same box, with nothing in
/// it but a plus, so it stays one row.
class PeoplePage extends StatefulWidget {
  /// Constructs the page.
  const PeoplePage({super.key});

  @override
  State<PeoplePage> createState() => _PeoplePageState();
}

class _PeoplePageState extends State<PeoplePage> {
  final CloudyComposerController _box = CloudyComposerController();
  final CloudyChatController _chat = CloudyChatController();
  final Talk _talk = Talk(
    between: true,
    answer: 'Perfect, see you then!',
    messages: [
      Message('a', 'Are we still on for tonight?', own: false),
      Message('b', 'Yes! I booked a table for eight.'),
      Message('c', 'See you at eight', own: false),
    ],
  );

  @override
  void dispose() {
    _chat.dispose();
    _box.dispose();
    _talk.dispose();
    super.dispose();
  }

  // Between people the keyboard stays: the next message is already coming.
  void _send() {
    final id = _talk.nextId;
    final files = [..._talk.files];
    _talk.send(
      Message(id, _box.take(id: id), files: files),
      onRefused: (_) {},
    );
    _chat.sent(id);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _talk,
    builder: (context, _) => CloudyScreen(
      head: CloudyTopBar(title: 'Nora', onBack: wayBack(context)),
      body: (context, padding) =>
          TalkView(talk: _talk, chat: _chat, padding: padding),
      foot: CloudyComposer(
        controller: _box,
        hint: 'Message Nora',
        leading: AttachButton(onFile: _talk.add),
        attachments: [
          for (final file in _talk.files)
            FileTile(
              key: ValueKey(file.id),
              file,
              onRemove: () => _talk.remove(file),
              onRetry: () => _talk.load(file),
            ),
        ],
        onSend: _talk.sendable && _talk.loaded == null ? _send : null,
      ),
    ),
  );
}

/// The voice models of the phone.
class SpeechPage extends StatefulWidget {
  /// Constructs the page.
  const SpeechPage({super.key});

  @override
  State<SpeechPage> createState() => _SpeechPageState();
}

class _SpeechPageState extends State<SpeechPage> {
  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return CloudyScreen(
      head: CloudyTopBar(title: 'Voice models', onBack: wayBack(context)),
      body: (context, padding) => ListView(
        padding: padding,
        children: [
          ListenableBuilder(
            listenable: VoiceModels.phone,
            builder: (context, _) =>
                CloudyBlock(children: VoiceModels.phone.rows),
          ),
          Padding(
            padding: const EdgeInsets.all(CloudySpace.inset),
            child: Text(
              'What you say stays on this phone.',
              style: CloudyType.note.copyWith(color: p.text4),
            ),
          ),
        ],
      ),
    );
  }
}

/// The messages of a talk. A machine's answer is the page's own text, a
/// person's a message.
class TalkView extends StatelessWidget {
  /// Constructs the view.
  const TalkView({
    required this.talk,
    required this.chat,
    required this.padding,
    super.key,
  });

  /// The talk.
  final Talk talk;

  /// The page's handle on it.
  final CloudyChatController chat;

  /// The room round it.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => CloudyChatView(
    controller: chat,
    padding: padding,
    sentPlace: talk.between ? CloudySentPlace.end : CloudySentPlace.top,
    itemCount: talk.messages.length,
    idAt: (i) => talk.messages[i].id,
    itemBuilder: (context, i) {
      final message = talk.messages[i];
      if (message.own || talk.between) return Said(message);
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: CloudySpace.inset),
        child: Text(
          message.text,
          style: CloudyType.reading.copyWith(
            color: CloudyTokens.of(context).palette.text,
          ),
        ),
      );
    },
    below: switch (talk) {
      Talk(answering: false) => null,
      // PLACEHOLDER(copy)
      Talk(between: true) => const CloudyTypingBubble(label: 'Nora is typing'),
      _ => const Padding(
        padding: EdgeInsets.all(CloudySpace.inset),
        child: CloudySpinner(semanticLabel: 'Answering'),
      ),
    },
  );
}

/// What a person said. One that was just sent flies here out of the box.
class Said extends StatelessWidget {
  /// Constructs the message.
  const Said(this.message, {super.key});

  /// The message.
  final Message message;

  @override
  Widget build(BuildContext context) => CloudyFlightPlace(
    id: message.id,
    child: CloudyMessage(
      text: message.text.isEmpty ? null : message.text,
      side: message.own ? CloudyMessageSide.own : CloudyMessageSide.other,
      state: message.refusal == null
          ? message.state
          : CloudyMessageState.failed,
      reason: message.refusal,
      attachments: [for (final file in message.files) FileTile(file)],
    ),
  );
}

/// A file, in the box and on a message.
class FileTile extends StatelessWidget {
  /// Constructs the tile.
  const FileTile(
    this.file, {
    super.key,
    this.extent = CloudyControls.attachment,
    this.onRemove,
    this.onRetry,
  });

  /// The file.
  final Upload file;

  /// Its height.
  final double extent;

  /// Takes it out.
  final VoidCallback? onRemove;

  /// Loads it again.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => CloudyFlightPlace(
    id: file.id,
    child: CloudyAttachmentTile(
      name: file.name,
      note: file.size,
      picture: file.picture ? Landscape(file.name.length) : null,
      state: file.state,
      share: file.share,
      extent: extent,
      onRemove: onRemove,
      onRetry: onRetry,
    ),
  );
}

/// The plus and its menu.
class AttachButton extends StatelessWidget {
  /// Constructs the button.
  const AttachButton({super.key, this.onFile, this.why, this.onWhy});

  /// Hears a picked file.
  final ValueChanged<Upload>? onFile;

  /// Why no file can be added here; null where one can.
  final String? why;

  /// Hears [why] on a press.
  final ValueChanged<String>? onWhy;

  static int _count = 0;
  static const List<(String, String)> _files = [
    ('login-trace.txt', '48 KB'),
    ('checkout.log', '1.2 MB'),
    ('screen-recording.mp4', '48 MB'),
  ];
  static const List<(String, String)> _photos = [
    ('Photo 1.jpg', '2.1 MB'),
    ('Holiday.jpg', '3.4 MB'),
  ];

  void _pick(BuildContext context, {required bool photo}) {
    Navigator.pop(context);
    final from = photo ? _photos : _files;
    final (name, size) = from[_count % from.length];
    onFile?.call(Upload('file ${_count++}', name, size, picture: photo));
  }

  void _open(BuildContext context) => unawaited(
    Navigator.push(
      context,
      CloudyPanelRoute<void>(
        from: 'attach',
        semanticLabel: 'Attach',
        builder: (context) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (name, photo) in [('Files', false), ('Photos', true)])
              CloudyRow(
                name,
                leading: CloudyIcon(
                  photo ? CloudyIcons.photo : CloudyIcons.file,
                ),
                onPressed: () => _pick(context, photo: photo),
              ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => CloudyUnavailable(
    why: why,
    onWhy: (why) => onWhy?.call(why),
    child: CloudyButton(
      id: 'attach',
      semanticLabel: 'Attach',
      icon: CloudyIcons.plus,
      variant: CloudyButtonVariant.secondary,
      onPressed: () => _open(context),
    ),
  );
}

/// The rows of a list the box grows into.
class PickList extends StatelessWidget {
  /// Constructs the list.
  const PickList({
    required this.label,
    required this.rows,
    required this.picked,
    required this.onPick,
    super.key,
    this.marks,
  });

  /// What a screen reader calls it.
  final String label;

  /// What there is to pick.
  final List<({String name, String note})> rows;

  /// A drawing before each.
  final List<Widget>? marks;

  /// Which one is picked.
  final int? picked;

  /// Hears the pick.
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) => CloudyChoices<int>(
    semanticLabel: label,
    value: picked,
    onChanged: onPick,
    notesAtEnd: true,
    options: [
      for (final (i, row) in rows.indexed)
        CloudySelectOption(
          value: i,
          label: row.name,
          note: row.note,
          leading: marks?[i],
        ),
    ],
  );
}

/// What can go wrong with the computer and with a voice, one tap away.
Future<void> showStates(BuildContext context, Talk talk, Speaker speaker) =>
    Navigator.push(
      context,
      CloudyPanelRoute<void>(
        from: 'state',
        semanticLabel: 'The computer',
        builder: (context) => StatefulBuilder(
          builder: (context, set) {
            final Speaker(:recogniser, :models) = speaker;
            Widget row(
              String label,
              ValueChanged<bool> turn, {
              bool on = false,
            }) => CloudySettingRow(
              label: label,
              value: on,
              onChanged: (on) => set(() => turn(on)),
            );
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                row(
                  'The computer is busy',
                  (on) => talk.change(() => talk.busy = on),
                  on: talk.busy,
                ),
                row(
                  'This phone can only read',
                  (on) => talk.change(() => talk.readOnly = on),
                  on: talk.readOnly,
                ),
                row(
                  'The microphone is not allowed',
                  (on) => recogniser.microphone = on
                      ? CloudyMicrophone.refused
                      : CloudyMicrophone.open,
                  on: recogniser.microphone == CloudyMicrophone.refused,
                ),
                row(
                  'The voice is far away',
                  (on) => recogniser.far = on,
                  on: recogniser.far,
                ),
                row(
                  'The next download breaks off',
                  (on) => models.setBreaks(on: on),
                  on: models.breaks,
                ),
                CloudyRow(
                  'A call comes in',
                  onPressed: () {
                    Navigator.pop(context);
                    speaker.voice.interrupt();
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
