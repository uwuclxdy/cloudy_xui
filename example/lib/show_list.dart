// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Lists that live: the sessions of a coding assistant and the chats of a
// person, on the same parts. Rows glide when something changes, a pull reads
// anew, a row is pushed aside, a chat grows out of its row. The menu in the
// head lets something happen.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/app/archive.dart';
import 'package:cloudy_xui_example/way_back.dart';
import 'package:material_ui/material_ui.dart';

/// The list screens as an app of their own.
class ListShowApp extends StatelessWidget {
  /// Constructs the app.
  const ListShowApp({super.key, this.dark = true, this.people = false});

  /// Whether it wears the dark theme.
  final bool dark;

  /// Whether it opens on the chats between people.
  final bool people;

  @override
  Widget build(BuildContext context) => CloudyThemeBuilder(
    brightness: dark ? Brightness.dark : Brightness.light,
    builder: (context, theme) => MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'cloudy_xui lists',
      builder: (_, child) => CloudyToastStack(child: child!),
      theme: theme,
      home: people ? const PeoplePage() : const AgentSessionsPage(),
    ),
  );
}

/// One session of the assistant.
@immutable
class AgentSession {
  /// Constructs a session.
  const AgentSession({
    required this.id,
    required this.name,
    required this.account,
    required this.folder,
    required this.when,
    required this.state,
    this.branch,
    this.says,
    this.command,
    this.requestId,
    this.others = 0,
    this.figure,
  });

  /// What it is, wherever it stands.
  final String id;

  /// Its name.
  final String name;

  /// The account it runs on.
  final String account;

  /// The folder it works in.
  final String folder;

  /// The branch, when it is on one.
  final String? branch;

  /// When it last did something.
  final String when;

  /// How it stands.
  final CloudyMarkState state;

  /// What it does or asks; null once it is done.
  final String? says;

  /// The command it wants to run; null when it asks for none.
  final String? command;

  /// Which request asks for the command.
  final Object? requestId;

  /// Further requests in this session.
  final int others;

  /// How fast it works, even before its first line arrives.
  final String? figure;

  /// The block it stands in: what needs the person first.
  CloudyTone? get tone => switch (state) {
    CloudyMarkState.waiting => CloudyTone.needsYou,
    CloudyMarkState.working => CloudyTone.plain,
    CloudyMarkState.stopped => CloudyTone.stopped,
    _ => null,
  };

  /// The same session a moment later.
  AgentSession after({
    required CloudyMarkState state,
    String when = 'now',
    String? says,
  }) => AgentSession(
    id: id,
    name: name,
    account: account,
    folder: folder,
    branch: branch,
    when: when,
    state: state,
    says: says,
  );
}

/// The sessions, in the order they stand, and what can happen to them.
class AgentSessions extends ChangeNotifier {
  /// The sessions as the last read found them.
  List<AgentSession> get list => _list.where(_archive.shows).toList();
  List<AgentSession> _list = _first;

  /// Whether the computer cannot be reached, so the list is an old one.
  bool get offline => _offline;
  bool _offline = false;

  int _new = 0;

  static const List<CloudyTone?> _order = [
    CloudyTone.needsYou,
    CloudyTone.plain,
    CloudyTone.stopped,
    null,
  ];

  // The one that changed goes to the top of its kind.
  void _put(AgentSession session) {
    final rest = _list.where((s) => s.id != session.id).toList();
    final rank = _order.indexOf(session.tone);
    final at = rest.indexWhere((s) => _order.indexOf(s.tone) >= rank);
    _list = [...rest]..insert(at < 0 ? rest.length : at, session);
    notifyListeners();
  }

  /// Allows or denies what [session] asks.
  void answer(AgentSession session, {required bool allow}) => _put(
    session.after(
      state: CloudyMarkState.working,
      says: allow ? 'Running the command' : 'Looking for another way',
    ),
  );

  /// The first one at work has finished.
  void finishOne() {
    final at = _list.where((s) => s.state == CloudyMarkState.working);
    if (at.isNotEmpty) _put(at.first.after(state: CloudyMarkState.unread));
  }

  /// The last one at work asks something.
  void askOne() {
    final at = _list.where((s) => s.state == CloudyMarkState.working);
    if (at.isEmpty) return;
    _put(
      at.last.after(
        state: CloudyMarkState.waiting,
        says: 'Should the old files stay?',
      ),
    );
  }

  /// A new one starts.
  void start() => _put(
    AgentSession(
      id: 'new ${_new++}',
      name: 'Check the invoice totals',
      account: 'spare',
      folder: 'web-shop',
      when: 'now',
      state: CloudyMarkState.working,
      says: 'Reading the project',
    ),
  );

  /// Looked at: its answer is no longer new.
  void seen(AgentSession session) {
    if (session.state != CloudyMarkState.unread) return;
    _list = [
      for (final s in _list)
        s.id == session.id
            ? s.after(state: CloudyMarkState.done, when: s.when)
            : s,
    ];
    notifyListeners();
  }

  late final Archive<AgentSession> _archive = Archive(notifyListeners, (gone) {
    _list = _list.where((s) => !gone.contains(s)).toList();
  });

  /// Takes [session] off the list.
  void archive(BuildContext context, AgentSession session) =>
      _archive.hide(context, session);

  @override
  void dispose() {
    _archive.dispose();
    super.dispose();
  }

  /// Loses the computer, or finds it again.
  void toggleOffline() {
    _offline = !_offline;
    notifyListeners();
  }

  /// Reads the list anew; false when the computer does not answer.
  Future<bool> read() async {
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!_offline && _list.length < _first.length) {
      _list = _first;
      notifyListeners();
    }
    return !_offline;
  }
}

const List<AgentSession> _first = [
  AgentSession(
    id: 'docs',
    name: 'Publish the new docs',
    account: 'spare',
    folder: 'docs-site',
    when: '1 min',
    state: CloudyMarkState.waiting,
    says: 'npm run build && rsync -a dist/ docs:/srv',
    command: 'npm run build && rsync -a dist/ docs:/srv',
    requestId: 'publish',
    others: 2,
  ),
  AgentSession(
    id: 'login',
    name: 'Fix the login loop',
    account: 'work',
    folder: 'web-shop',
    branch: 'fix/login-cookies',
    when: 'now',
    state: CloudyMarkState.waiting,
    says: 'Which cookie should win when both are set?',
  ),
  AgentSession(
    id: 'images',
    name: 'Move images to the new bucket',
    account: 'work',
    folder: 'web-shop',
    branch: 'image-bucket',
    when: '2 min',
    state: CloudyMarkState.working,
    says: 'Copying 1,204 of 3,310 files',
  ),
  AgentSession(
    id: 'tests',
    name: 'Write tests for the price parser',
    account: 'home',
    folder: 'price-log',
    when: '4 min',
    state: CloudyMarkState.working,
    figure: '28 tok/s', // PLACEHOLDER(copy)
  ),
  AgentSession(
    id: 'upgrade',
    name: 'Upgrade to Flutter 3.50',
    account: 'home',
    folder: 'notes-app',
    branch: 'flutter-3.50',
    when: '26 min',
    state: CloudyMarkState.stopped,
    says: 'The build stopped on a missing icon font',
  ),
  AgentSession(
    id: 'settings',
    name: 'Rename the settings page',
    account: 'work',
    folder: 'notes-app',
    when: '1 h',
    state: CloudyMarkState.unread,
  ),
  AgentSession(
    id: 'backup',
    name: 'Find why the backup is slow',
    account: 'spare',
    folder: 'home-server',
    when: '3 h',
    state: CloudyMarkState.done,
  ),
  AgentSession(
    id: 'summer',
    name: 'Plan the summer release',
    account: 'work',
    folder: 'notes-app',
    branch: 'summer',
    when: 'yesterday',
    state: CloudyMarkState.done,
  ),
  AgentSession(
    id: 'branches',
    name: 'Clean up old branches',
    account: 'home',
    folder: 'price-log',
    when: 'yesterday',
    state: CloudyMarkState.ended,
  ),
  AgentSession(
    id: 'photos',
    name: 'Sort the photo folders',
    account: 'home',
    folder: 'home-server',
    when: 'Mon',
    state: CloudyMarkState.unknown,
  ),
];

/// The menu in the head of the page [context] that lets something happen.
CloudyBarItem _happens(
  BuildContext context,
  Map<String, VoidCallback> entries,
) => CloudyBarItem(
  id: 'happens',
  label: 'Let something happen',
  icon: CloudyIcons.more,
  onPressed: () => Navigator.push(
    context,
    CloudyPanelRoute<void>(
      from: 'happens',
      semanticLabel: 'Let something happen',
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final MapEntry(key: label, value: run) in entries.entries)
            CloudyBlockRow.pressable(
              semanticLabel: label,
              onPressed: () {
                Navigator.pop(context);
                run();
              },
              child: Text(label, style: CloudyType.row),
            ),
        ],
      ),
    ),
  ),
);

/// The sessions of a coding assistant.
class AgentSessionsPage extends StatefulWidget {
  /// Constructs the page.
  const AgentSessionsPage({super.key});

  @override
  State<AgentSessionsPage> createState() => _AgentSessionsPageState();
}

class _AgentSessionsPageState extends State<AgentSessionsPage> {
  final AgentSessions _sessions = AgentSessions();

  @override
  void dispose() {
    _sessions.dispose();
    super.dispose();
  }

  void _open(AgentSession session) {
    unawaited(
      Navigator.push(
        context,
        CloudyPageRoute<void>(
          from: session.id,
          builder: (_) => _SessionPage(session),
        ),
      ),
    );
    _sessions.seen(session);
  }

  @override
  Widget build(BuildContext context) => CloudyScreen(
    head: CloudyTopBar(
      title: 'Sessions',
      onBack: wayBack(context),
      actions: [
        _happens(context, {
          'One finishes': _sessions.finishOne,
          'One asks something': _sessions.askOne,
          'A new one starts': _sessions.start,
          'The connection goes or comes back': _sessions.toggleOffline,
          // PLACEHOLDER(copy)
          'Ended sessions': () => Navigator.push(
            context,
            CloudyPageRoute<void>(builder: (_) => const _EndedSessions()),
          ),
          'Show chats between people': () => Navigator.push(
            context,
            CloudyPageRoute<void>(builder: (_) => const PeoplePage()),
          ),
        }),
      ],
    ),
    body: (context, padding) => CloudyPullToRefresh(
      onRefresh: _sessions.read,
      child: ListenableBuilder(
        listenable: _sessions,
        builder: (context, _) => CloudyGlideList(
          items: _sessions.list,
          idOf: (session) => session.id,
          toneOf: (session) => session.tone,
          // A row shows nothing but its session, and asks for the connection
          // itself: only what changed is built again.
          same: identical,
          padding: padding,
          builder: (context, session) => _SessionRow(
            session,
            sessions: _sessions,
            onOpen: () => _open(session),
            onAnswer: ({required allow}) =>
                _sessions.answer(session, allow: allow),
            onArchive: () => _sessions.archive(context, session),
          ),
        ),
      ),
    ),
  );
}

// PLACEHOLDER(copy): the example names and counts.
class _EndedSessions extends StatefulWidget {
  const _EndedSessions();

  @override
  State<_EndedSessions> createState() => _EndedSessionsState();
}

class _EndedSessionsState extends State<_EndedSessions> {
  final _rows = List.generate(5000, (i) => i + 1);
  bool _open = false;
  bool _many = true;
  late final Archive<int> _archive = Archive(
    () => setState(() {}),
    (gone) => _rows.removeWhere(gone.contains),
  );

  @override
  void dispose() {
    _archive.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shown = (_many ? _rows : _rows.takeWhile((i) => i <= 20))
        .where(_archive.shows)
        .toList();
    return CloudyScreen(
      head: CloudyTopBar(
        title: 'Sessions',
        onBack: wayBack(context),
        actions: [
          _happens(context, {
            _many ? 'Show 20 sessions' : 'Show 5,000 sessions': () =>
                setState(() => _many = !_many),
          }),
        ],
      ),
      body: (context, padding) => CustomScrollView(
        slivers: [
          SliverPadding(
            padding: padding.copyWith(bottom: 0),
            sliver: SliverToBoxAdapter(
              child: CloudyFoldHeading(
                title: 'Ended sessions',
                value: shown.length == 5000 ? '5,000' : '${shown.length}',
                open: _open,
                onChanged: (open) => setState(() => _open = open),
              ),
            ),
          ),
          SliverPadding(
            padding: padding.copyWith(top: 0),
            sliver: CloudyGlideList<int>.sliver(
              items: _open ? shown : const [],
              idOf: (i) => i,
              builder: (context, i) => CloudySwipeActions(
                end: [Archive.action(() => _archive.hide(context, i))],
                child: CloudyListRow(
                  mark: const CloudyStateMark(CloudyMarkState.ended),
                  title: 'Session $i',
                  note: 'Ran the tests',
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SessionRow extends StatelessWidget {
  const _SessionRow(
    this.session, {
    required this.sessions,
    required this.onOpen,
    required this.onAnswer,
    required this.onArchive,
  });

  final AgentSession session;
  final AgentSessions sessions;
  final VoidCallback onOpen;
  final void Function({required bool allow}) onAnswer;
  final VoidCallback onArchive;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final command = session.command;
    final row = CloudyListRow(
      id: session.id,
      mark: ListenableBuilder(
        listenable: sessions,
        builder: (context, _) =>
            CloudyStateMark(session.state, stale: sessions.offline),
      ),
      title: session.name,
      time: session.when,
      note: command == null ? session.says : null,
      figure: session.figure,
      ask: command == null
          ? null
          : CloudyRowAsk(
              id: session.requestId!,
              others: session.others,
              tool: 'Bash',
              what: command,
              onAnswer: ({required allowed}) => onAnswer(allow: allowed),
            ),
      meta: [
        CloudyLinePart(
          gives: 2,
          child: Text(
            session.account,
            style: CloudyType.group.copyWith(color: p.text3),
          ),
        ),
        CloudyLinePart(gives: 1, child: Text(session.folder)),
        if (session.branch case final branch?)
          CloudyLinePart(parted: true, child: Text(branch)),
      ],
      onPressed: onOpen,
    );
    // Only what is over can go. The widgets round a row stay the same ones
    // whatever its state, so that it turns from one into the other.
    return CloudySwipeActions(
      end: [if (session.tone == null) Archive.action(onArchive)],
      child: row,
    );
  }
}

/// A page's way back and the mark and name that travelled into it.
class _PageHead extends StatelessWidget {
  const _PageHead({required this.mark, required this.name});

  final Widget mark;
  final String name;

  @override
  Widget build(BuildContext context) => CloudyTopBar(
    title: name,
    titleTag: 'name',
    mark: CloudyHero(tag: 'mark', child: mark),
    onBack: wayBack(context),
  );
}

class _SessionPage extends StatelessWidget {
  const _SessionPage(this.session);

  final AgentSession session;

  @override
  Widget build(BuildContext context) => CloudyScreen(
    head: _PageHead(mark: CloudyStateMark(session.state), name: session.name),
    body: (context, padding) => ListView(
      padding: padding,
      children: [
        CloudyBlock(
          children: [
            for (final (label, value) in [
              ('Account', session.account),
              ('Folder', session.folder),
              if (session.branch case final branch?) ('Branch', branch),
            ])
              CloudyBlockRow(
                child: Row(
                  spacing: CloudySpace.inset,
                  children: [
                    Text(label, style: CloudyType.row),
                    Expanded(
                      child: Text(
                        value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                        style: CloudyType.note.copyWith(
                          color: CloudyTokens.of(context).palette.text4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        if (session.says case final says?)
          Padding(
            padding: const EdgeInsets.all(CloudySpace.inset),
            child: Text(says),
          ),
      ],
    ),
  );
}

/// One chat with a person or a group.
@immutable
class PersonChat {
  /// Constructs a chat.
  const PersonChat({
    required this.name,
    required this.initials,
    required this.last,
    required this.when,
    this.unread = 0,
  });

  /// Who it is with; no two are the same here.
  final String name;

  /// What stands in the face's place.
  final String initials;

  /// What was said last.
  final String last;

  /// When that was.
  final String when;

  /// How many messages wait to be read.
  final int unread;

  /// The same chat with everything read.
  PersonChat get read =>
      PersonChat(name: name, initials: initials, last: last, when: when);
}

/// Chats between people, on the same parts as the sessions.
class PeoplePage extends StatefulWidget {
  /// Constructs the page.
  const PeoplePage({super.key});

  @override
  State<PeoplePage> createState() => _PeoplePageState();
}

class _PeoplePageState extends State<PeoplePage> {
  List<PersonChat> _chats = _people;

  void _change(PersonChat chat, PersonChat? now) => setState(() {
    _chats = [
      for (final c in _chats)
        if (c.name != chat.name) c else ?now,
    ];
  });

  // The oldest chat on the list has something new and goes to the top.
  void _message() {
    if (_chats.isEmpty) return;
    final from = _chats.last;
    setState(() {
      _chats = [
        PersonChat(
          name: from.name,
          initials: from.initials,
          last: 'Are you there already?',
          when: 'now',
          unread: from.unread + 1,
        ),
        ..._chats.take(_chats.length - 1),
      ];
    });
  }

  Future<bool> _read() async {
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (mounted) setState(() => _chats = _people);
    return true;
  }

  void _open(PersonChat chat) {
    unawaited(
      Navigator.push(
        context,
        CloudyPageRoute<void>(
          from: chat.name,
          builder: (_) => _PersonPage(chat),
        ),
      ),
    );
    _change(chat, chat.read);
  }

  @override
  Widget build(BuildContext context) => CloudyScreen(
    head: CloudyTopBar(
      title: 'Chats',
      onBack: wayBack(context),
      actions: [
        _happens(context, {'Somebody writes': _message}),
      ],
    ),
    body: (context, padding) => CloudyPullToRefresh(
      onRefresh: _read,
      child: CloudyGlideList(
        items: _chats,
        idOf: (chat) => chat.name,
        padding: padding,
        builder: (context, chat) => CloudySwipeActions(
          start: [
            if (chat.unread > 0)
              CloudySwipeAction(
                icon: CloudyIcons.check,
                label: 'Read',
                onPressed: () => _change(chat, chat.read),
              ),
          ],
          end: [
            CloudySwipeAction(
              icon: CloudyIcons.folder,
              label: 'Archive',
              onPressed: () => _change(chat, null),
            ),
            CloudySwipeAction(
              icon: CloudyIcons.trash,
              label: 'Delete',
              tone: CloudyTone.stopped,
              onPressed: () => _change(chat, null),
            ),
          ],
          child: CloudyListRow(
            id: chat.name,
            mark: CloudyAvatar(label: chat.initials, size: CloudyAvatarSize.lg),
            title: chat.name,
            time: chat.when,
            note: chat.last,
            end: chat.unread == 0
                ? null
                : CloudyTag('${chat.unread}', variant: CloudyTagVariant.accent),
            semanticLabel: [
              chat.name,
              if (chat.unread > 0) '${chat.unread} new',
              chat.last,
              chat.when,
            ].join(', '),
            onPressed: () => _open(chat),
          ),
        ),
      ),
    ),
  );
}

class _PersonPage extends StatelessWidget {
  const _PersonPage(this.chat);

  final PersonChat chat;

  @override
  Widget build(BuildContext context) => CloudyScreen(
    head: _PageHead(
      mark: CloudyAvatar(label: chat.initials, size: CloudyAvatarSize.sm),
      name: chat.name,
    ),
    body: (context, padding) => ListView(
      padding: padding,
      children: [
        Padding(
          padding: const EdgeInsets.all(CloudySpace.inset),
          child: Text(chat.last),
        ),
      ],
    ),
  );
}

const List<PersonChat> _people = [
  PersonChat(
    name: 'Mira',
    initials: 'M',
    last: 'I have the tickets, meet me at the north door',
    when: '2 min',
    unread: 3,
  ),
  PersonChat(
    name: 'Climbing on Thursday',
    initials: 'C',
    last: 'Jonas: the hall opens at six now',
    when: '14 min',
    unread: 12,
  ),
  PersonChat(
    name: 'Papa',
    initials: 'P',
    last: 'Thank you, it works again',
    when: '1 h',
  ),
  PersonChat(
    name: 'Lena from the bakery',
    initials: 'L',
    last: 'Two loaves are set aside for you',
    when: '3 h',
  ),
  PersonChat(
    name: 'Neighbours',
    initials: 'N',
    last: 'Who has the ladder?',
    when: 'yesterday',
    unread: 1,
  ),
  PersonChat(
    name: 'Tomas',
    initials: 'T',
    last: 'See you in spring!',
    when: 'Sun',
  ),
  PersonChat(
    name: 'Book club',
    initials: 'B',
    last: 'Chapter nine until next week',
    when: 'Sat',
  ),
];
