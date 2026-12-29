// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The gallery the example opens on with no launch config: a list of small apps
// that use the parts and of every check screen, and a theme switch that flips
// the whole app, starting as the phone is. Each opens as a route on the
// gallery's navigator, back returns home.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/alert.dart';
import 'package:cloudy_xui_example/bars.dart';
import 'package:cloudy_xui_example/controls.dart';
import 'package:cloudy_xui_example/main.dart';
import 'package:cloudy_xui_example/overlays.dart';
import 'package:cloudy_xui_example/panels.dart';
import 'package:cloudy_xui_example/show_app.dart';
import 'package:cloudy_xui_example/show_caret.dart';
import 'package:cloudy_xui_example/show_chat.dart';
import 'package:cloudy_xui_example/show_choosing.dart';
import 'package:cloudy_xui_example/show_content.dart';
import 'package:cloudy_xui_example/show_controls.dart';
import 'package:cloudy_xui_example/show_data.dart';
import 'package:cloudy_xui_example/show_fields.dart';
import 'package:cloudy_xui_example/show_frame.dart';
import 'package:cloudy_xui_example/show_list.dart';
import 'package:cloudy_xui_example/show_overlays.dart';
import 'package:cloudy_xui_example/show_pictures.dart';
import 'package:cloudy_xui_example/show_questions.dart';
import 'package:cloudy_xui_example/show_rows.dart';
import 'package:cloudy_xui_example/show_typing.dart';
import 'package:material_ui/material_ui.dart';

/// The gallery's brightness and the switch that flips it, above the
/// navigator, so every page and every route over one follows it.
class GalleryTheme extends InheritedWidget {
  /// Constructs the theme switch.
  const GalleryTheme({
    required this.dark,
    required this.onToggle,
    required super.child,
    super.key,
  });

  /// Whether the gallery runs dark.
  final bool dark;

  /// Flips the gallery between dark and light.
  final VoidCallback onToggle;

  /// The nearest switch; the caller rebuilds when it flips.
  static GalleryTheme of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GalleryTheme>()!;

  @override
  bool updateShouldNotify(GalleryTheme oldWidget) =>
      dark != oldWidget.dark || onToggle != oldWidget.onToggle;
}

/// The gallery app.
class GalleryApp extends StatefulWidget {
  /// Constructs the gallery app.
  const GalleryApp({super.key});

  @override
  State<GalleryApp> createState() => _GalleryAppState();
}

class _GalleryAppState extends State<GalleryApp> {
  // Null follows the phone until the switch picks one.
  Brightness? _brightness;

  void _toggle(Brightness shown) => setState(
    () => _brightness = shown == Brightness.dark
        ? Brightness.light
        : Brightness.dark,
  );

  @override
  Widget build(BuildContext context) {
    return CloudyThemeBuilder(
      brightness: _brightness,
      builder: (context, theme) => GalleryTheme(
        dark: theme.brightness == Brightness.dark,
        onToggle: () => _toggle(theme.brightness),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'cloudy-xui',
          theme: theme,
          builder: (context, child) =>
              CloudyToastStack(child: CloudyFlight(child: child!)),
          home: const GalleryHome(),
        ),
      ),
    );
  }
}

/// One home row: what it opens and how the row reads.
typedef _Entry = ({
  String id,
  String title,
  String summary,
  CloudyIcons icon,
  WidgetBuilder page,
});

/// The parts in use: each page is a small app that uses them for what they are
/// for.
// PLACEHOLDER(copy): the titles and the summaries.
final List<_Entry> _shows = [
  (
    id: 'app',
    title: 'One app of all the parts',
    summary: 'The sessions of a coding agent: a list, a chat that answers, accounts, settings',
    icon: CloudyIcons.terminal,
    page: (context) {
      final theme = GalleryTheme.of(context);
      return ShowApp(
        onDark: (dark) => dark == theme.dark ? null : theme.onToggle(),
      );
    },
  ),
  (
    id: 'chat',
    title: 'Chats',
    summary: 'A coding agent at work, and three friends who plan a weekend',
    icon: CloudyIcons.speaker,
    page: (_) => const ShowChat(),
  ),
  (
    id: 'box',
    title: 'The typing box',
    summary: 'Files, a voice, a model, and a computer that refuses',
    icon: CloudyIcons.mic,
    page: (_) => const StartPage(),
  ),
  (
    id: 'frame',
    title: 'The frame of an app',
    summary: 'A side menu, tabs, a head that tells more, a page for the camera',
    icon: CloudyIcons.phone,
    page: (_) => const FramePage(),
  ),
  (
    id: 'reading',
    title: 'Text and notices',
    summary:
        'A server that reports: notices, a log, code, an answer that arrives',
    icon: CloudyIcons.book,
    page: (_) => const ServerPage(),
  ),
  (
    id: 'sessions',
    title: 'Sessions and chats',
    summary: 'Rows that glide when something changes, a pull that reads anew, a page out of its row',
    icon: CloudyIcons.folder,
    page: (_) => const AgentSessionsPage(),
  ),
  (
    id: 'mascot',
    title: 'Caret',
    summary: 'The mascot in every state, small and large, and the plain marks in his place',
    icon: CloudyIcons.clock,
    page: (_) => const ShowCaret(),
  ),
  (
    id: 'questions',
    title: 'Questions and permissions',
    summary: 'An agent that asks before it acts, and friends who pick a day',
    icon: CloudyIcons.shield,
    page: (_) => const ShowQuestions(),
  ),
  (
    id: 'typing',
    title: 'Text fields',
    summary: 'Connecting to a computer: labelled fields, a code, a search and a note',
    icon: CloudyIcons.edit,
    page: (_) => const ShowFields(),
  ),
  (
    id: 'backup',
    title: 'Buttons and switches',
    summary: 'A backup that runs, waits and fails for want of a connection',
    icon: CloudyIcons.settings,
    page: (_) => const ShowControls(),
  ),
  (
    id: 'choices',
    title: 'Menus and picks',
    summary:
        'A library of recordings: menus, filters, a search over every command',
    icon: CloudyIcons.menu,
    page: (_) => const ChoosingPage(),
  ),
  (
    id: 'sheets',
    title: 'Sheets and questions',
    summary: 'A sheet with pages, a dialog, a question before something is deleted, toasts',
    icon: CloudyIcons.external,
    page: (_) => const OverlaysShow(),
  ),
  (
    id: 'groups',
    title: 'Groups and folds',
    summary:
        'A home server: groups, cards, folds, tabs, a trail and a side menu',
    icon: CloudyIcons.grid,
    page: (_) => const ShowRows(),
  ),
  (
    id: 'usage',
    title: 'Numbers',
    summary: 'What a plan has left, how services run, and the table they are compared in',
    icon: CloudyIcons.chart,
    page: (_) => const UsagePage(),
  ),
  (
    id: 'pictures',
    title: 'Pictures and marks',
    summary: 'A walk by the sea: a picture to lean into, words that changed, a sky behind the page',
    icon: CloudyIcons.photo,
    page: (_) => const ShowPictures(),
  ),
];

/// The check screens, each at the default its launch config gives it.
final List<_Entry> _rigs = [
  (
    id: 'check',
    title: 'Glass check',
    summary: 'Two glass capsules over plates, every tap logged',
    icon: CloudyIcons.copy,
    page: (_) => const _EscapeBack(child: GlassCheck()),
  ),
  (
    id: 'bars',
    title: 'Bars check',
    summary: 'The top bar and tab bar over colour plates',
    icon: CloudyIcons.menu,
    page: (_) => const _EscapeBack(child: BarsScreen()),
  ),
  (
    id: 'overlays',
    title: 'Overlay check',
    summary: 'The modal and the sheet over a striped plate',
    icon: CloudyIcons.external,
    page: (_) => const OverlaysPage(plate: 'stripes'),
  ),
  (
    id: 'panels',
    title: 'Panel check',
    summary: 'A menu and a panel over a striped plate',
    icon: CloudyIcons.more,
    page: (_) => const PanelsPage(),
  ),
  (
    id: 'controls',
    title: 'Controls check',
    summary: 'Every control with an Apple twin, four sets deep',
    icon: CloudyIcons.settings,
    page: (_) => const ControlsPage(),
  ),
  (
    id: 'alert',
    title: 'Alert check',
    summary: 'The alert with every role and a preferred action',
    icon: CloudyIcons.warning,
    page: (_) => const AlertPage(),
  ),
];

/// The home list: the theme switch, the small apps, the check screens.
class GalleryHome extends StatelessWidget {
  /// Constructs the home list.
  const GalleryHome({super.key});

  // A small app grows out of its row; a check screen keeps the platform's own
  // way in.
  Widget _row(BuildContext context, _Entry entry, {required bool shows}) =>
      CloudyRow(
        entry.title,
        key: ValueKey((shows ? 'galleryShow' : 'galleryEntry', entry.id)),
        id: entry.id,
        note: entry.summary,
        leading: CloudyIcon(entry.icon),
        opens: true,
        onPressed: () => Navigator.push(
          context,
          shows
              ? CloudyPageRoute<void>(from: entry.id, builder: entry.page)
              : MaterialPageRoute<void>(builder: entry.page),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final theme = GalleryTheme.of(context);
    return CloudyScreen(
      head: const CloudyTopBar(title: 'cloudy-xui'),
      body: (context, padding) => SingleChildScrollView(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: CloudySpace.between,
          children: [
            CloudyBlock(
              children: [
                CloudySettingRow(
                  key: const ValueKey('galleryTheme'),
                  label: 'Dark theme',
                  value: theme.dark,
                  onChanged: (_) => theme.onToggle(),
                ),
              ],
            ),
            CloudyBlock(
              children: [
                for (final entry in _shows) _row(context, entry, shows: true),
              ],
            ),
            CloudyGroup(
              'Check screens',
              children: [
                for (final entry in _rigs) _row(context, entry, shows: false),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A check screen whose own back only counts, opened from home: Escape (the
/// app's dismiss key) leaves it, the way back a desktop has, with no system
/// back or edge swipe.
class _EscapeBack extends StatefulWidget {
  const _EscapeBack({required this.child});

  final Widget child;

  @override
  State<_EscapeBack> createState() => _EscapeBackState();
}

class _EscapeBackState extends State<_EscapeBack> {
  /// Holds focus inside the route, so the key reaches the action above it.
  final FocusNode _node = FocusNode(debugLabel: 'escape back');

  @override
  void initState() {
    super.initState();
    _node.addListener(_reclaim);
  }

  @override
  void dispose() {
    _node
      ..removeListener(_reclaim)
      ..dispose();
    super.dispose();
  }

  /// Focus that drops to the route's own scope (an `unfocus()`, a focused
  /// node leaving) sits above the action, where Escape reaches nothing: take
  /// it back. Focus on another route is left alone.
  void _reclaim() {
    if (_node.hasFocus || !mounted) return;
    final route = FocusScope.of(context, createDependency: false);
    if (FocusManager.instance.primaryFocus == route) {
      _node.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Actions(
      actions: {
        DismissIntent: CallbackAction<DismissIntent>(
          onInvoke: (_) => Navigator.maybePop(context),
        ),
      },
      // A focus target only: a node of its own would be one screen-sized
      // focusable element for a screen reader, named by whatever text the
      // check shows.
      child: Focus(
        focusNode: _node,
        autofocus: true,
        includeSemantics: false,
        child: widget.child,
      ),
    );
  }
}
