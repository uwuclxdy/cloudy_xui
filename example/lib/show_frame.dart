// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The frame of an app, twice: the sessions of a coding assistant, and chats
// between people. A side menu, pages that slide with their tabs, one foot that
// carries a box and the tabs, a head with its meta line, the line that says the
// page is not from now, and the page round a camera.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/app/archive.dart';
import 'package:cloudy_xui_example/app/file_tile.dart';
import 'package:cloudy_xui_example/app/picks.dart';
import 'package:cloudy_xui_example/app/uploads.dart';
import 'package:cloudy_xui_example/way_back.dart';
import 'package:material_ui/material_ui.dart';

/// Which of the two apps shows.
enum FrameKind {
  /// Sessions of a coding assistant.
  sessions,

  /// Chats between people.
  people,
}

/// One of the two apps on its own.
class FrameApp extends StatelessWidget {
  /// Constructs the app.
  const FrameApp({super.key, this.kind = FrameKind.sessions, this.dark = true});

  /// Which app it is.
  final FrameKind kind;

  /// Whether it wears the dark theme.
  final bool dark;

  @override
  Widget build(BuildContext context) => CloudyThemeBuilder(
    brightness: dark ? Brightness.dark : Brightness.light,
    builder: (context, theme) => MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'cloudy_xui frame',
      builder: (_, child) => CloudyToastStack(child: child!),
      theme: theme,
      home: FramePage(kind: kind),
    ),
  );
}

/// What stands in a list of either app: a session, a chat.
class _Entry {
  const _Entry({
    required this.id,
    required this.name,
    required this.note,
    required this.when,
    required this.place,
    this.state = CloudyMarkState.done,
    this.lines = const [],
  });

  final String id;
  final String name;
  final String note;
  final String when;

  /// The folder of a session, the people of a chat.
  final String place;
  final CloudyMarkState state;

  /// What was said, the newest last; every other line is the person's own.
  final List<String> lines;

  /// The tone of its block; null for one that lies on the page.
  CloudyTone? get tone => switch (state) {
    CloudyMarkState.waiting => CloudyTone.needsYou,
    CloudyMarkState.stopped => CloudyTone.stopped,
    CloudyMarkState.working => CloudyTone.plain,
    _ => null,
  };
}

const List<String> _login = [
  'Why does the login send people back to the start?',
  'Two places set the same cookie. The one for the checkout is set last and '
      'never cleared, so the browser goes on sending it first.',
  'Clear it on every login then.',
  'Done. The login now clears both, and the tests pass.',
];

final List<_Entry> _sessions = [
  _Entry(
    id: 'login',
    name: 'Fix the login loop',
    note: 'Which cookie should win when both are set?',
    when: 'now',
    place: 'web-shop',
    state: CloudyMarkState.waiting,
    lines: _login,
  ),
  _Entry(
    id: 'images',
    name: 'Move images to the new bucket',
    note: 'Copying 1,204 of 3,310 files',
    when: '2 min',
    place: 'web-shop',
    state: CloudyMarkState.working,
    lines: _login,
  ),
  _Entry(
    id: 'upgrade',
    name: 'Upgrade the notes app',
    note: 'The build stopped on a missing icon font',
    when: '26 min',
    place: 'notes-app',
    state: CloudyMarkState.stopped,
    lines: _login,
  ),
  _Entry(
    id: 'rename',
    name: 'Rename the settings page',
    note: 'Done. 3 files changed',
    when: '1 h',
    place: 'notes-app',
    lines: _login,
  ),
  _Entry(
    id: 'log',
    name: 'Read the price log',
    note: 'Two prices were written twice on Monday',
    when: 'Mon',
    place: 'price-log',
    lines: _login,
  ),
  for (final (i, name) in const [
    'Trim the test logs',
    'Compare the two builds',
    'Sort the receipts',
    'Check the export',
    'Update the screenshots',
    'Remove old snapshots',
    'Test the new filters',
    'Write the release notes',
  ].indexed)
    _Entry(
      id: 'older $i',
      name: name,
      note: 'Done',
      when: '${i + 2} w',
      place: 'price-log',
      lines: _login,
    ),
];

const List<_Entry> _chats = [
  _Entry(
    id: 'lakes',
    name: 'Trip to the lakes',
    note: 'Mia: the train leaves at 9:40',
    when: '9:12',
    place: '4 people',
    state: CloudyMarkState.waiting,
    lines: [
      'Who brings the tent?',
      'I have one for four.',
      'Then I bring the stove.',
      'The train leaves at 9:40, platform 3.',
    ],
  ),
  _Entry(
    id: 'noor',
    name: 'Noor',
    note: 'See you at six then',
    when: '8:47',
    place: 'Last here at 8:50',
    lines: ['Six or seven?', 'Six.', 'See you at six then'],
  ),
  _Entry(
    id: 'book',
    name: 'Book club',
    note: 'Sam: chapter 4 by Friday',
    when: 'Mon',
    place: '7 people',
    lines: ['How far are we?', 'Chapter 4 by Friday.'],
  ),
];

/// What the app knows and every page of it shows.
class _Live extends ChangeNotifier {
  bool _online = true;
  String? _place;
  final _gone = <_Entry>{};
  late final Archive<_Entry> archive = Archive(notifyListeners, _gone.addAll);

  bool shows(_Entry entry) => !_gone.contains(entry) && archive.shows(entry);

  @override
  void dispose() {
    archive.dispose();
    super.dispose();
  }

  /// Whether the other side is there.
  bool get online => _online;
  set online(bool value) {
    _online = value;
    notifyListeners();
  }

  /// The folder the list is narrowed to.
  String? get place => _place;
  set place(String? value) {
    _place = value;
    notifyListeners();
  }
}

/// The first page of either app.
class FramePage extends StatefulWidget {
  /// Constructs the page.
  const FramePage({super.key, this.kind = FrameKind.sessions});

  /// Which app it opens.
  final FrameKind kind;

  @override
  State<FramePage> createState() => _FramePageState();
}

class _FramePageState extends State<FramePage> {
  final _Live _live = _Live();
  final CloudySideMenuController _menu = CloudySideMenuController();
  final CloudyTabPagesController _pages = CloudyTabPagesController();
  final CloudyComposerController _draft = CloudyComposerController();
  final ValueNotifier<int> _tab = ValueNotifier(0);

  bool get _agent => widget.kind == FrameKind.sessions;
  List<_Entry> get _entries => _agent ? _sessions : _chats;

  // Built once: a tab that opens builds the bar and its page, not the app.
  late final Widget _places = _Places(
    live: _live,
    entries: _entries,
    agent: _agent,
    onLeave: wayBack(context),
  );
  late final List<Widget> _tabs = [
    _Overview(live: _live, entries: _entries, onOpen: () => _open(1)),
    _ListPage(live: _live, entries: _entries, agent: _agent),
    _SettingsPage(live: _live, agent: _agent),
  ];
  final Uploads _uploads = Uploads();
  final ValueNotifier<int> _model = ValueNotifier(0);
  late final Widget _box = ListenableBuilder(
    key: GlobalKey(),
    listenable: Listenable.merge([_uploads, _model]),
    builder: (context, _) => CloudyComposer(
      controller: _draft,
      hint: _agent ? 'Start a session' : 'Write to somebody',
      leading: AddFileButton(uploads: _uploads),
      tools: [if (_agent) modelTool(_model)],
      attachments: [
        for (final file in _uploads.files)
          FileTile(file, key: ValueKey(file), uploads: _uploads),
      ],
      line: CloudyComposerLine.files(
        _uploads.stands,
        onRetry: _uploads.loadAgain,
        onRemove: _uploads.removeRefused,
      ),
      onSend: _uploads.blocks ? null : _send,
    ),
  );

  void _send() {
    _draft.take();
    _uploads.take();
  }

  @override
  void dispose() {
    _uploads.dispose();
    _model.dispose();
    _live.dispose();
    _menu.dispose();
    _draft.dispose();
    _tab.dispose();
    super.dispose();
  }

  void _open(int tab) {
    // The open tab, pressed again, goes to the start of its page.
    if (tab == _tab.value) return _pages.toStart();
    _tab.value = tab;
  }

  @override
  Widget build(BuildContext context) => CloudySideMenu(
    controller: _menu,
    fromAnywhere: true,
    menu: _places,
    child: CloudyScreen(
      body: (context, _) => ValueListenableBuilder(
        valueListenable: _tab,
        builder: (context, tab, _) => CloudyTabPages(
          controller: _pages,
          selectedIndex: tab,
          children: _tabs,
        ),
      ),
      foot: ValueListenableBuilder(
        valueListenable: _tab,
        builder: (context, tab, _) => CloudyFoot(
          children: [
            if (tab == 1) _box,
            CloudyTabBar(
              selectedIndex: tab,
              onSelected: _open,
              items: [
                const CloudyTabBarItem(icon: CloudyIcons.home, label: 'Home'),
                CloudyTabBarItem(
                  icon: _agent ? CloudyIcons.terminal : CloudyIcons.user,
                  label: _agent ? 'Sessions' : 'Chats',
                  badge: '1',
                ),
                const CloudyTabBarItem(
                  icon: CloudyIcons.settings,
                  label: 'Settings',
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// The menu: the folders of the sessions, the groups of the chats. A press
/// narrows the list and closes it.
class _Places extends StatelessWidget {
  const _Places({
    required this.onLeave,
    required this.live,
    required this.entries,
    required this.agent,
  });

  final _Live live;
  final List<_Entry> entries;
  final bool agent;

  final VoidCallback? onLeave;

  @override
  Widget build(BuildContext context) {
    final places = [
      null,
      ...{for (final entry in entries) entry.place},
    ];
    return ListenableBuilder(
      listenable: live,
      builder: (context, _) => ListView(
        padding:
            MediaQuery.paddingOf(context) +
            const EdgeInsets.all(CloudySpace.edge),
        children: [
          CloudyChoices<String?>(
            value: live.place,
            semanticLabel: agent ? 'Folders' : 'Groups',
            options: [
              for (final place in places)
                CloudySelectOption(
                  value: place,
                  label: place ?? 'All',
                  leading: CloudyIcon(
                    agent ? CloudyIcons.folder : CloudyIcons.user,
                  ),
                ),
            ],
            onChanged: (place) {
              live.place = place;
              Navigator.pop(context);
            },
          ),
          if (onLeave case final leave?)
            CloudyRow(
              'Back to the gallery', // PLACEHOLDER(copy)
              leading: const CloudyIcon(CloudyIcons.home),
              onPressed: () {
                Navigator.pop(context);
                leave();
              },
            ),
        ],
      ),
    );
  }
}

/// A page of a tab: its head, the line under it, its list.
class _TabPage extends StatelessWidget {
  const _TabPage({required this.live, required this.bar, required this.rows});

  final _Live live;
  final CloudyTopBar bar;
  final List<Widget> Function(BuildContext context) rows;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: live,
    builder: (context, _) => CloudyScreen(
      head: bar,
      notice: _notice(live),
      body: (context, padding) =>
          ListView(primary: true, padding: padding, children: rows(context)),
    ),
  );
}

CloudyScreenNotice? _notice(_Live live) => live.online
    ? null
    : CloudyScreenNotice(
        'No connection. This is from 14:02.',
        lost: true,
        onRetry: () => live.online = true,
      );

class _ListPage extends StatelessWidget {
  const _ListPage({
    required this.live,
    required this.entries,
    required this.agent,
  });

  final _Live live;
  final List<_Entry> entries;
  final bool agent;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: live,
    builder: (context, _) => CloudyScreen(
      head: CloudyTopBar(
        title: agent ? 'Sessions' : 'Chats',
        end: agent ? const Text('85 tok/s') : null,
        actions: [
          CloudyBarItem(
            icon: CloudyIcons.search,
            label: 'Search',
            onPressed: () {},
          ),
        ],
      ),
      notice: _notice(live),
      body: (context, padding) => CloudyGlideList<_Entry>(
        padding: padding,
        items: [
          for (final entry in entries)
            if (live.shows(entry) &&
                (live.place == null || live.place == entry.place))
              entry,
        ],
        idOf: (entry) => entry.id,
        toneOf: (entry) => entry.tone,
        builder: (context, entry) {
          final row = _row(
            entry,
            onPressed: () => Navigator.push(
              context,
              CloudyPageRoute<void>(
                from: entry.id,
                builder: (_) => _TalkPage(entry, live: live, agent: agent),
              ),
            ),
          );
          if (!agent || entry.tone != null) return row;
          return CloudySwipeActions(
            end: [Archive.action(() => live.archive.hide(context, entry))],
            child: row,
          );
        },
      ),
    ),
  );
}

/// The row of a session or a chat; its page grows out of it.
CloudyListRow _row(_Entry entry, {required VoidCallback onPressed}) =>
    CloudyListRow(
      id: entry.id,
      mark: CloudyStateMark(entry.state),
      title: entry.name,
      time: entry.when,
      note: entry.note,
      onPressed: onPressed,
    );

/// A session or a chat: its head tells more when it is pressed, and its foot
/// grows a row while the reader is away from the end.
class _TalkPage extends StatefulWidget {
  const _TalkPage(this.entry, {required this.live, required this.agent});

  final _Entry entry;
  final _Live live;
  final bool agent;

  @override
  State<_TalkPage> createState() => _TalkPageState();
}

class _TalkPageState extends State<_TalkPage> {
  final CloudyComposerController _draft = CloudyComposerController();
  final CloudyChatController _chat = CloudyChatController();
  late final List<String> _said = [
    for (var i = 0; i < 6; i++) ...widget.entry.lines,
  ];

  @override
  void dispose() {
    _draft.dispose();
    _chat.dispose();
    super.dispose();
  }

  void _send() {
    setState(() => _said.add(_draft.take()));
    _chat.sent(_said.length - 1);
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    return ListenableBuilder(
      listenable: widget.live,
      builder: (context, _) => CloudyScreen(
        head: CloudyTopBar(
          title: entry.name,
          titleTag: 'name',
          mark: CloudyHero(tag: 'mark', child: CloudyStateMark(entry.state)),
          meta: Text(entry.place),
          spokenMeta: entry.place,
          end: const CloudyRing(
            value: 0.6,
            size: CloudyRingSize.head,
            semanticLabel: 'Context',
          ),
          details: Column(
            children: [
              for (final (name, value) in [
                (widget.agent ? 'Folder' : 'People', entry.place),
                ('Started', entry.when),
                ('Messages', '${_said.length}'),
              ])
                CloudyRow(name, value: value),
            ],
          ),
        ),
        notice: _notice(widget.live),
        body: (context, padding) => CloudyChatView(
          controller: _chat,
          padding: padding,
          itemCount: _said.length,
          idAt: (i) => i,
          itemBuilder: (context, i) => CloudyMessage(
            text: _said[i],
            side: i.isEven ? CloudyMessageSide.own : CloudyMessageSide.other,
          ),
        ),
        foot: CloudyJumpRow(
          controller: _chat,
          child: CloudyComposer(
            controller: _draft,
            hint: 'Message',
            onSend: _send,
          ),
        ),
      ),
    );
  }
}

/// What the app says about itself at one look.
class _Overview extends StatelessWidget {
  const _Overview({
    required this.live,
    required this.entries,
    required this.onOpen,
  });

  final _Live live;
  final List<_Entry> entries;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => _TabPage(
    live: live,
    bar: const CloudyTopBar(title: 'Home'),
    rows: (context) => [
      for (final entry in entries)
        if (entry.state == CloudyMarkState.waiting)
          CloudyBlock(
            tone: entry.tone,
            children: [_row(entry, onPressed: onOpen)],
          ),
    ],
  );
}

class _SettingsPage extends StatelessWidget {
  const _SettingsPage({required this.live, required this.agent});

  final _Live live;
  final bool agent;

  @override
  Widget build(BuildContext context) => _TabPage(
    live: live,
    bar: const CloudyTopBar(title: 'Settings'),
    rows: (context) => [
      CloudyBlock(
        children: [
          CloudySettingRow(
            label: 'Connected',
            value: live.online,
            onChanged: (on) => live.online = on,
          ),
          CloudyRow(
            agent ? 'Connect a computer' : 'Add a friend by code',
            opens: true,
            id: 'scan',
            onPressed: () => Navigator.push(
              context,
              CloudyPageRoute<void>(builder: (_) => const _ScanPage()),
            ),
          ),
        ],
      ),
    ],
  );
}

/// The page round a camera. The picture is the app's own camera view; here a
/// drawn one stands in, and starts a moment late as a real one does.
class _ScanPage extends StatefulWidget {
  const _ScanPage();

  @override
  State<_ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<_ScanPage> {
  late final Future<void> _starts = Future.delayed(const Duration(seconds: 1));

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _starts,
    builder: (context, start) {
      final ready = start.connectionState == ConnectionState.done;
      return CloudyScanFrame(
        camera: ready
            ? const CloudyImagePlaceholder(label: 'camera')
            : const SizedBox(),
        hint: ready ? 'Point at the QR code' : 'Starting the camera',
        onClose: () => Navigator.maybePop(context),
      );
    },
  );
}
