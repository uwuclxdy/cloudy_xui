// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The frame of the app: a side menu with the folders, three pages that slide
// with their tabs, and one foot that carries the box and the tabs.
//
// PLACEHOLDER(copy): every word in this file.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/app/accounts_page.dart';
import 'package:cloudy_xui_example/app/chat_box.dart';
import 'package:cloudy_xui_example/app/content.dart';
import 'package:cloudy_xui_example/app/sessions_page.dart';
import 'package:cloudy_xui_example/app/settings_page.dart';
import 'package:cloudy_xui_example/app/studio.dart';
import 'package:material_ui/material_ui.dart';

/// The first page.
class HomePage extends StatefulWidget {
  /// Constructs the page.
  const HomePage(this.studio, {required this.look, super.key, this.onLeave});

  /// The app's store.
  final Studio studio;

  /// How the app looks.
  final Look look;

  /// Leaves the app, where another one opened it.
  final VoidCallback? onLeave;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final CloudySideMenuController _menu = CloudySideMenuController();
  final CloudyTabPagesController _pages = CloudyTabPagesController();
  final ValueNotifier<int> _tab = ValueNotifier(0);

  // Built once: a tab that opens builds the bar and its page, not the app.
  late final Widget _folders = _FolderMenu(
    widget.studio,
    // Wherever the menu was opened, it leads to the list it narrows.
    onPicked: () => _tab.value = 0,
    onLeave: widget.onLeave,
  );
  late final Widget _box = NewSessionBox(widget.studio, key: GlobalKey());
  late final List<Widget> _tabs = [
    SessionsPage(widget.studio),
    AccountsPage(widget.studio.accounts),
    SettingsPage(widget.studio, look: widget.look),
  ];

  @override
  void dispose() {
    _menu.dispose();
    _tab.dispose();
    super.dispose();
  }

  // The open tab, pressed again, goes to the start of its page.
  void _open(int tab) =>
      tab == _tab.value ? _pages.toStart() : _tab.value = tab;

  @override
  Widget build(BuildContext context) => CloudySideMenu(
    controller: _menu,
    fromAnywhere: true,
    menu: _folders,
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
        builder: (context, tab, _) =>
            CloudyFoot(children: [if (tab == 0) _box, _bar(tab)]),
      ),
    ),
  );

  Widget _bar(int tab) => ListenableBuilder(
    listenable: widget.studio,
    builder: (context, _) => CloudyTabBar(
      selectedIndex: tab,
      onSelected: _open,
      pages: _pages,
      items: [
        CloudyTabBarItem(
          icon: CloudyIcons.terminal,
          label: 'Sessions',
          badge: switch (widget.studio.waiting) {
            0 => null,
            final waiting => '$waiting',
          },
        ),
        const CloudyTabBarItem(icon: CloudyIcons.user, label: 'Accounts'),
        const CloudyTabBarItem(icon: CloudyIcons.settings, label: 'Settings'),
      ],
    ),
  );
}

/// The folders. A press narrows the list and closes the menu.
class _FolderMenu extends StatelessWidget {
  const _FolderMenu(this.studio, {required this.onPicked, this.onLeave});

  final VoidCallback? onLeave;

  final Studio studio;
  final VoidCallback onPicked;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([studio, studio.online]),
    builder: (context, _) {
      final open = studio.folder.value;
      final online = studio.online.value;
      return ListView(
        padding:
            MediaQuery.paddingOf(context) +
            const EdgeInsets.all(CloudySpace.edge),
        children: [
          CloudyRow(
            'studio-pc',
            note: _breaksAtDots('holt-lamps.example'),
            semanticLabel: [
              'studio-pc',
              'holt-lamps.example',
              if (online) 'Live' else 'Offline',
            ].join(', '),
            leading: const CloudyIcon(CloudyIcons.screen),
            trailing: CloudyTag(
              online ? 'Live' : 'Offline',
              dot: true,
              variant: online
                  ? CloudyTagVariant.success
                  : CloudyTagVariant.warning,
            ),
          ),
          const SizedBox(height: CloudySpace.between),
          CloudyChoices<String?>(
            value: open,
            semanticLabel: 'Folders',
            notesAtEnd: true,
            options: [
              CloudySelectOption(
                value: null,
                label: 'All folders',
                note: '${studio.inFolder(null).count}',
                leading: const CloudyIcon(CloudyIcons.grid),
              ),
              for (final folder in folders) _option(folder, online: online),
            ],
            onChanged: (folder) {
              studio.folder.value = folder;
              onPicked();
              Navigator.pop(context);
            },
          ),
          if (onLeave case final leave?)
            CloudyRow(
              'Back to the gallery',
              leading: const CloudyIcon(CloudyIcons.home),
              onPressed: () {
                Navigator.pop(context);
                leave();
              },
            ),
        ],
      );
    },
  );

  // An address with no room for all of it goes on under its first part, and is
  // never cut at a hyphen: word joiners hold that, a blank of no width lets go.
  static String _breaksAtDots(String address) =>
      address.replaceAll('-', '\u2060-\u2060').replaceAll('.', '\u200B.');

  // Its mark is that of the session in it that calls loudest.
  CloudySelectOption<String?> _option(String folder, {required bool online}) {
    final (:count, :calls) = studio.inFolder(folder);
    return CloudySelectOption(
      value: folder,
      label: folder,
      note: '$count',
      leading: calls == null
          ? const CloudyIcon(CloudyIcons.folder)
          // As wide as the drawings of the others.
          : CloudyStateMark(calls.state, stale: !online, size: 18),
      semanticLabel: ['$folder, $count', ?calls?.stateName].join(', '),
    );
  }
}
