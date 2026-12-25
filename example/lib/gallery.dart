// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The gallery the example opens on with no launch config: a home list of
// one page per family group and of every check screen, and a theme switch
// that flips the whole app, dark by default. Each page and each check screen
// opens as a route on the gallery's navigator, back returns home.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/alert.dart';
import 'package:cloudy_xui_example/bars.dart';
import 'package:cloudy_xui_example/controls.dart';
import 'package:cloudy_xui_example/gallery_content.dart';
import 'package:cloudy_xui_example/gallery_data.dart';
import 'package:cloudy_xui_example/gallery_forms.dart';
import 'package:cloudy_xui_example/gallery_foundations.dart';
import 'package:cloudy_xui_example/gallery_frame.dart';
import 'package:cloudy_xui_example/gallery_navigation.dart';
import 'package:cloudy_xui_example/gallery_surfaces.dart';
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
import 'package:cloudy_xui_example/show_questions.dart';
import 'package:cloudy_xui_example/show_rows.dart';
import 'package:cloudy_xui_example/show_typing.dart';
import 'package:material_ui/material_ui.dart';

/// The gallery app.
class GalleryApp extends StatefulWidget {
  /// Constructs the gallery app.
  const GalleryApp({super.key});

  @override
  State<GalleryApp> createState() => _GalleryAppState();
}

class _GalleryAppState extends State<GalleryApp> {
  bool _dark = true;

  void _toggle() => setState(() => _dark = !_dark);

  @override
  Widget build(BuildContext context) {
    return GalleryTheme(
      dark: _dark,
      onToggle: _toggle,
      child: CloudyThemeBuilder(
        brightness: _dark ? Brightness.dark : Brightness.light,
        builder: (context, theme) => MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'cloudy_xui gallery',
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
  CloudyIconTileVariant tone,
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
    tone: CloudyIconTileVariant.accent,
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
    tone: CloudyIconTileVariant.accent,
    page: (_) => const ShowChat(),
  ),
  (
    id: 'box',
    title: 'The typing box',
    summary: 'Files, a voice, a model, and a computer that refuses',
    icon: CloudyIcons.mic,
    tone: CloudyIconTileVariant.accent2,
    page: (_) => const StartPage(),
  ),
  (
    id: 'frame',
    title: 'The frame of an app',
    summary: 'A side menu, tabs, a head that tells more, a page for the camera',
    icon: CloudyIcons.phone,
    tone: CloudyIconTileVariant.success,
    page: (_) => const FramePage(),
  ),
  (
    id: 'reading',
    title: 'Text and notices',
    summary:
        'A server that reports: notices, a log, code, an answer that arrives',
    icon: CloudyIcons.book,
    tone: CloudyIconTileVariant.warning,
    page: (_) => const ServerPage(),
  ),
  (
    id: 'sessions',
    title: 'Sessions and chats',
    summary: 'Rows that glide when something changes, a pull that reads anew, a page out of its row',
    icon: CloudyIcons.folder,
    tone: CloudyIconTileVariant.accent,
    page: (_) => const AgentSessionsPage(),
  ),
  (
    id: 'mascot',
    title: 'Caret',
    summary: 'The mascot in every state, small and large, and the plain marks in his place',
    icon: CloudyIcons.clock,
    tone: CloudyIconTileVariant.accent2,
    page: (_) => const ShowCaret(),
  ),
  (
    id: 'questions',
    title: 'Questions and permissions',
    summary: 'An agent that asks before it acts, and friends who pick a day',
    icon: CloudyIcons.shield,
    tone: CloudyIconTileVariant.success,
    page: (_) => const ShowQuestions(),
  ),
  (
    id: 'typing',
    title: 'Text fields',
    summary: 'Connecting to a computer: labelled fields, a code, a search and a note',
    icon: CloudyIcons.edit,
    tone: CloudyIconTileVariant.warning,
    page: (_) => const ShowFields(),
  ),
  (
    id: 'backup',
    title: 'Buttons and switches',
    summary: 'A backup that runs, waits and fails for want of a connection',
    icon: CloudyIcons.settings,
    tone: CloudyIconTileVariant.danger,
    page: (_) => const ShowControls(),
  ),
  (
    id: 'choices',
    title: 'Menus and picks',
    summary:
        'A library of recordings: menus, filters, a search over every command',
    icon: CloudyIcons.menu,
    tone: CloudyIconTileVariant.accent,
    page: (_) => const ChoosingPage(),
  ),
  (
    id: 'sheets',
    title: 'Sheets and questions',
    summary: 'A sheet with pages, a dialog, a question before something is deleted, toasts',
    icon: CloudyIcons.external,
    tone: CloudyIconTileVariant.accent2,
    page: (_) => const OverlaysShow(),
  ),
  (
    id: 'groups',
    title: 'Groups and folds',
    summary:
        'A home server: groups, cards, folds, tabs, a trail and a side menu',
    icon: CloudyIcons.grid,
    tone: CloudyIconTileVariant.success,
    page: (_) => const ShowRows(),
  ),
  (
    id: 'usage',
    title: 'Numbers',
    summary: 'What a plan has left, how services run, and the table they are compared in',
    icon: CloudyIcons.chart,
    tone: CloudyIconTileVariant.warning,
    page: (_) => const UsagePage(),
  ),
];

/// The family pages, together every family the package draws in a page.
final List<_Entry> _pages = [
  (
    id: 'data',
    title: 'Tables and charts',
    summary:
        'A services dashboard: stat cards, a chart, meters and a ring over '
        'a filtered table',
    icon: CloudyIcons.chart,
    tone: CloudyIconTileVariant.accent,
    page: (_) => const DataPage(),
  ),
  (
    id: 'forms',
    title: 'Forms and controls',
    summary:
        'Creating a service: fields, inputs, a select, radios, toggles, a '
        'slider and errors',
    icon: CloudyIcons.edit,
    tone: CloudyIconTileVariant.accent2,
    page: (_) => const FormsPage(),
  ),
  (
    id: 'navigation',
    title: 'Navigation',
    summary: 'A team workspace: the tab bar, a drawer, tabs and avatars',
    icon: CloudyIcons.grid,
    tone: CloudyIconTileVariant.success,
    page: (_) => const NavigationPage(),
  ),
  (
    id: 'content',
    title: 'Content',
    summary:
        'A release mid-rollout: a page notice, progress, details, code, '
        'diffs and logs',
    icon: CloudyIcons.file,
    tone: CloudyIconTileVariant.warning,
    page: (_) => const ContentPage(),
  ),
  (
    id: 'surfaces',
    title: 'Overlays',
    summary:
        'A draft page: modal, alert, sheet, toasts, menu, popover and the '
        'palette',
    icon: CloudyIcons.external,
    tone: CloudyIconTileVariant.danger,
    page: (_) => const SurfacesPage(),
  ),
  (
    id: 'foundations',
    title: 'Foundations',
    summary: 'Colour, type, icons and the brand mark on the sky',
    icon: CloudyIcons.sun,
    tone: CloudyIconTileVariant.accent,
    page: (_) => const FoundationsPage(),
  ),
];

/// The check screens, each at the default its launch config gives it.
final List<_Entry> _rigs = [
  (
    id: 'check',
    title: 'Glass check',
    summary: 'Two glass capsules over plates, every tap logged',
    icon: CloudyIcons.copy,
    tone: CloudyIconTileVariant.accent,
    page: (_) => const _EscapeBack(child: GlassCheck()),
  ),
  (
    id: 'bars',
    title: 'Bars check',
    summary: 'The top bar and tab bar over colour plates',
    icon: CloudyIcons.menu,
    tone: CloudyIconTileVariant.accent,
    page: (_) => const _EscapeBack(child: BarsScreen()),
  ),
  (
    id: 'overlays',
    title: 'Overlay check',
    summary: 'The modal and the sheet over a striped plate',
    icon: CloudyIcons.external,
    tone: CloudyIconTileVariant.accent,
    page: (_) => const OverlaysPage(plate: 'stripes'),
  ),
  (
    id: 'panels',
    title: 'Panel check',
    summary: 'Menu, popover and palette over a striped plate',
    icon: CloudyIcons.more,
    tone: CloudyIconTileVariant.accent,
    page: (_) => const PanelsPage(),
  ),
  (
    id: 'controls',
    title: 'Controls check',
    summary: 'Every control with an Apple twin, four sets deep',
    icon: CloudyIcons.settings,
    tone: CloudyIconTileVariant.accent,
    page: (_) => const ControlsPage(),
  ),
  (
    id: 'alert',
    title: 'Alert check',
    summary: 'The alert with every role and a preferred action',
    icon: CloudyIcons.warning,
    tone: CloudyIconTileVariant.accent,
    page: (_) => const AlertPage(),
  ),
];

/// The home list: the theme switch, the family pages, the check screens.
class GalleryHome extends StatelessWidget {
  /// Constructs the home list.
  const GalleryHome({super.key});

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final theme = GalleryTheme.of(context);
    return GalleryPage(
      title: 'Gallery',
      subtitle: 'cloudy_xui',
      back: false,
      themeAction: false,
      sky: true,
      children: [
        Row(
          spacing: CloudySpace.s4,
          children: [
            const CloudySona(size: CloudySpace.s12),
            Expanded(
              child: Text(
                'Every family of the package on screens a team would ship, '
                'and the device check screens.',
                style: CloudyType.base.copyWith(color: p.text2),
              ),
            ),
          ],
        ),
        CloudyBlock(
          children: [
            CloudySettingRow(
              key: const ValueKey('galleryTheme'),
              label: 'Dark theme',
              description: 'Every page and overlay follows it.',
              value: theme.dark,
              onChanged: (_) => theme.onToggle(),
            ),
          ],
        ),
        GallerySection(
          title: 'In use', // PLACEHOLDER(copy)
          children: [for (final entry in _shows) _EntryRow(entry, shows: true)],
        ),
        GallerySection(
          title: 'Pages',
          children: [for (final entry in _pages) _EntryRow(entry)],
        ),
        GallerySection(
          title: 'Check screens',
          lede:
              'The screens the device checks run on, each at its default '
              "config, with the gallery's theme and pointer trail. The bars "
              'and glass checks only count their back presses: leave them '
              "with Android's back, the iOS edge swipe or Escape.",
          children: [for (final entry in _rigs) _EntryRow(entry)],
        ),
      ],
    );
  }
}

/// A home row: the tile, the title over its summary, the chevron.
class _EntryRow extends StatelessWidget {
  _EntryRow(this.entry, {this.shows = false})
    : super(key: ValueKey((shows ? 'galleryShow' : 'galleryEntry', entry.id)));

  final _Entry entry;

  /// Whether it opens one of the pages of [_shows].
  final bool shows;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return CloudyCard(
      semanticLabel: entry.title,
      padding: const EdgeInsets.all(CloudySpace.s4),
      onTap: () => Navigator.push(
        context,
        shows
            ? CloudyPageRoute<void>(builder: entry.page)
            : MaterialPageRoute<void>(builder: entry.page),
      ),
      child: Row(
        spacing: CloudySpace.s4,
        children: [
          CloudyIconTile(entry.icon, variant: entry.tone),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: CloudySpace.s1,
              children: [
                Text(
                  entry.title,
                  style: CloudyType.base.copyWith(
                    fontWeight: CloudyType.w600,
                    color: p.text,
                  ),
                ),
                Text(
                  entry.summary,
                  style: CloudyType.sm.copyWith(color: p.text3),
                ),
              ],
            ),
          ),
          const CloudyIcon(CloudyIcons.chevronRight),
        ],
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
