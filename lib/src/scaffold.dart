// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyScaffold: the page frame the bars mount through. It wraps Material's
// Scaffold and hands its other slots through. The body fills the whole
// screen, behind the bars, so content scrolls under their glass; the bars'
// heights reach it
// as MediaQuery.padding (the OS inset plus the bar), for the app's scroll
// view to take as content padding. The scaffold never pads the body itself,
// and viewPadding stays the OS's own. On iOS 26+ the bars are Apple's own
// and report how far they reach; the scaffold pads the page by that. The
// tab bar also goes to the toast stack, so toasts clear the bar. The
// system bars stay clear over the page, their icons against the theme.
// Its drawers are the package's side menu (side_menu.dart), which lies over the
// whole page, bars and all; `Scaffold.of(context)` opens and closes them as it
// does Material's. On Android the drawer's edge keeps a strip from the system
// back gesture, which glows while a back swipe runs from that edge
// (edge_strip.dart).
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/edge_strip.dart';
import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/native_bar.dart';
import 'package:cloudy_xui/src/page_keyboard.dart';
import 'package:cloudy_xui/src/side_menu.dart';
import 'package:cloudy_xui/src/tab_bar.dart';
import 'package:cloudy_xui/src/theme.dart'
    show CloudyGroundKind, CloudyOpaqueGround;
import 'package:cloudy_xui/src/toast.dart' show CloudyToastClearance;
import 'package:cloudy_xui/src/tone.dart' show CloudyGround;
import 'package:cloudy_xui/src/top_bar.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// One widget for the page frame: the body under a [CloudyTopBar] and over a
/// [CloudyTabBar], with an optional [drawer] the top bar's menu opens.
///
/// ```dart
/// CloudyScaffold(
///   topBar: const CloudyTopBar(title: 'Library'),
///   body: Builder(
///     builder: (context) => ListView(
///       padding: MediaQuery.paddingOf(context),
///       children: rows,
///     ),
///   ),
/// )
/// ```
///
/// While the user can see it, a [tabBar] also lifts the toasts of the
/// `CloudyToastStack` above it to 10px over the bar's top edge.
class CloudyScaffold extends StatefulWidget {
  /// Constructs a [CloudyScaffold].
  const CloudyScaffold({
    required this.body,
    super.key,
    this.topBar,
    this.tabBar,
    this.floatingActionButton,
    this.drawer,
    this.drawerLabel = 'Menu',
    this.endDrawer,
    this.bottomSheet,
    this.backgroundColor,
  });

  /// The page content: fills the screen behind the bars and reads their
  /// heights from `MediaQuery.paddingOf`.
  final Widget body;

  /// The top bar, over the body's top edge.
  final CloudyTopBar? topBar;

  /// The tab bar, floating over the body's bottom edge. It goes under a
  /// keyboard that comes up, and the page then has its room.
  final CloudyTabBar? tabBar;

  /// Material's floating action button, lifted above the tab bar.
  final Widget? floatingActionButton;

  /// The side menu at the start of the page: a `CloudySideMenu`, with its own
  /// moves and its own edge. With a [topBar], a menu button at the bar's start
  /// opens it (Apple's leading bar item on iOS 26+). `Scaffold.of(context)`
  /// opens and closes it from the app's code, and `Navigator.pop` from inside
  /// it closes it. A Material `Drawer` here gives its content alone: the menu
  /// brings the panel.
  ///
  /// Opened by Enter or Space on the button, focus moves to the drawer's first
  /// control; a tap or a click moves none. Once the drawer has left the
  /// screen, focus that was inside it, or on no control, goes back to the menu
  /// button, after the page is current again when the close pushed a route;
  /// focus a control outside the drawer took stays there.
  ///
  /// A finger opens it from anywhere on a page with nothing to go back to,
  /// where nothing under it scrolls sideways; on any other page from the
  /// screen's edge.
  ///
  /// On Android with gesture navigation, the drawer's edge (left, or right
  /// under right-to-left text) keeps a 200dp strip from the system back
  /// gesture, 20dp wide past the safe inset and centred on the lower half of
  /// the body between the bars: a swipe starting there opens the drawer, and
  /// the rest of that edge still goes back. The strip holds while the
  /// page is current at every navigator level, on screen, with neither
  /// drawer on screen and no drawn panel ahead of it taking the back first.
  /// While a back swipe runs from that edge, the strip glows in the accent
  /// colour, fading in with the swipe and out when it ends, even when the
  /// same touch dragged the start drawer part way first; a swipe that starts
  /// with the drawer open or opening, an end drawer on screen, or a route or
  /// an open drawn panel over the page shows no glow. On the app's first
  /// route, where back has nothing to pop, Android sends the app no back
  /// swipe, so no glow shows there; the strip still holds.
  final Widget? drawer;

  /// The name a screen reader reads for the menu button [drawer] puts at
  /// the top bar's start, which shows only its glyph.
  final String drawerLabel;

  /// The same menu at the end of the page. A finger opens it from the screen's
  /// edge alone, and it has no button of its own:
  /// `Scaffold.of(context).openEndDrawer()`.
  final Widget? endDrawer;

  /// Material's persistent bottom sheet.
  final Widget? bottomSheet;

  /// The page colour; null takes the theme's.
  final Color? backgroundColor;

  @override
  State<CloudyScaffold> createState() => _CloudyScaffoldState();
}

class _CloudyScaffoldState extends State<CloudyScaffold> {
  final CloudyBarExtents _extents = CloudyBarExtents();
  late final CloudyGlassSupport _support;
  final CloudySideMenuController _start = CloudySideMenuController();
  final CloudySideMenuController _end = CloudySideMenuController();

  @override
  void initState() {
    super.initState();
    _support = CloudyGlassSupport.instance..addListener(_rebuild);
    _extents.addListener(_rebuild);
  }

  @override
  void dispose() {
    _support.removeListener(_rebuild);
    _extents.dispose();
    _start.dispose();
    _end.dispose();
    super.dispose();
  }

  void _rebuild() => setState(() {});

  @override
  Widget build(BuildContext context) {
    // Android names the icons, iOS the bar's ground: a light page asks for
    // dark icons and a light ground. The OS's contrast scrims stay its own.
    final theme = Theme.of(context).brightness;
    final icons = theme == Brightness.light
        ? Brightness.dark
        : Brightness.light;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: const Color(0x00000000),
        systemNavigationBarColor: const Color(0x00000000),
        statusBarIconBrightness: icons,
        systemNavigationBarIconBrightness: icons,
        statusBarBrightness: theme,
      ),
      child: CloudyBarExtentsScope(
        extents: _extents,
        // The page is a new surface on its own ground: its content is off any
        // card or block the page sits in.
        child: CloudyGround(
          tone: null,
          child: CloudyPageKeyboard(child: Builder(builder: _frame)),
        ),
      ),
    );
  }

  Widget _frame(BuildContext context) {
    final topBar = widget.topBar;
    final tabBar = widget.tabBar;
    final fab = widget.floatingActionButton;
    final native = cloudyNativeApple();
    final inset = MediaQuery.paddingOf(context);
    final safe = MediaQuery.viewPaddingOf(context).bottom;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    // The start drawer's edge: the right one under right-to-left.
    final end = Directionality.of(context) == TextDirection.rtl;
    // How far each bar reaches into the screen, the OS inset included: Apple's
    // bars as they report it, the package's from its own sizes.
    final top = topBar == null
        ? inset.top
        : native
        ? (_extents.top ?? inset.top + cloudyNativeTopBarHeight) +
              cloudyTopBarMeta(context, topBar)
        : inset.top +
              cloudyTopBarHeight(context, topBar, menu: widget.drawer != null);
    final tabs = tabBar == null
        ? 0.0
        : native
        ? _extents.bottom ?? safe + cloudyNativeTabBarHeight
        : safe + cloudyTabBarHeight(context, tabBar) + cloudyTabBarGap;
    // The keyboard comes up over the tab bar, which stands: what is left of it
    // over the keyboard is what the page still makes room for.
    final bottom = tabBar == null
        ? inset.bottom
        : (tabs - keyboard).clamp(0.0, double.infinity);
    return _Frame(
      start: _start,
      end: _end,
      startLabel: widget.drawerLabel,
      button: topBar != null,
      startMenu: widget.drawer,
      endMenu: widget.endDrawer,
      backgroundColor: widget.backgroundColor,
      // Material places the button over the OS inset; the floating tab bar
      // sits there too, so the button rides above it.
      floatingActionButton: fab == null || tabBar == null
          ? fab
          : Padding(
              padding: EdgeInsets.only(
                bottom: (bottom - inset.bottom).clamp(0.0, double.infinity),
              ),
              child: fab,
            ),
      bottomSheet: widget.bottomSheet,
      body: CloudyOpaqueGround(
        kind: CloudyGroundKind.surface,
        child: Builder(
          builder: (context) {
            final media = MediaQuery.of(context);
            return Stack(
              // One tree shape with a bar and without one, so the page keeps
              // its State when a bar comes or goes and when the native
              // switchover flips; keyed, so the tab bar keeps its State
              // whatever the bar does.
              children: [
                Positioned.fill(
                  key: const ValueKey('cloudyScaffoldPage'),
                  child: MediaQuery(
                    data: media.copyWith(
                      padding: media.padding.copyWith(top: top, bottom: bottom),
                    ),
                    child: widget.body,
                  ),
                ),
                if (widget.drawer != null)
                  Positioned.fill(
                    key: const ValueKey('cloudyScaffoldEdgeStrip'),
                    child: CloudyEdgeStrip(
                      top: top,
                      bottom: bottom,
                      width: cloudyEdgeStripWidth(
                        end ? inset.right : inset.left,
                      ),
                      end: end,
                      drawerShown: _start.shown,
                      endDrawerShown: _end.shown,
                      drawerOpen: _start.claims,
                      pageShift: _start.pageShift,
                    ),
                  ),
                if (topBar != null)
                  Positioned(
                    key: const ValueKey('cloudyScaffoldTopBar'),
                    top: 0,
                    left: 0,
                    right: 0,
                    // What scrolls under the bar ends at it, as it does under
                    // a phone page's head. Apple's bar brings its own ground.
                    child: ColoredBox(
                      color: native
                          ? const Color(0x00000000)
                          : widget.backgroundColor ??
                                Theme.of(context).scaffoldBackgroundColor,
                      child: topBar,
                    ),
                  ),
                if (tabBar != null)
                  Positioned(
                    key: const ValueKey('cloudyScaffoldTabBar'),
                    left: 0,
                    right: 0,
                    bottom: -keyboard.clamp(0.0, tabs),
                    child: MediaQuery(
                      data: media.copyWith(
                        padding: media.padding.copyWith(bottom: safe),
                      ),
                      child: CloudyToastClearance(child: tabBar),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Material's scaffold with the package's menus for its drawers: the state is
/// Material's own type, so `Scaffold.of` finds it, and it opens these.
class _Frame extends Scaffold {
  const _Frame({
    required this.start,
    required this.end,
    required this.startLabel,
    required this.button,
    required this.startMenu,
    required this.endMenu,
    super.body,
    super.backgroundColor,
    super.floatingActionButton,
    super.bottomSheet,
  });

  final CloudySideMenuController start;
  final CloudySideMenuController end;
  final String startLabel;
  final bool button;
  final Widget? startMenu;
  final Widget? endMenu;

  @override
  ScaffoldState createState() => _FrameState();
}

class _FrameState extends ScaffoldState {
  _Frame get _frame => widget as _Frame;

  @override
  bool get hasDrawer => _frame.startMenu != null;

  @override
  bool get hasEndDrawer => _frame.endMenu != null;

  @override
  bool get isDrawerOpen => _frame.start.claims.value;

  @override
  bool get isEndDrawerOpen => _frame.end.claims.value;

  @override
  void openDrawer() => _frame.start.open();

  @override
  void openEndDrawer() => _frame.end.open();

  @override
  void closeDrawer() => _frame.start.close();

  @override
  void closeEndDrawer() => _frame.end.close();

  // A Material drawer names itself to a screen reader.
  static String? _nameOf(Widget? menu, String name) =>
      menu is Drawer ? null : name;

  @override
  Widget build(BuildContext context) {
    final frame = _frame;
    return CloudySideMenuHost(
      menu: frame.startMenu,
      controller: frame.start,
      label: _nameOf(frame.startMenu, frame.startLabel),
      buttonLabel: frame.startLabel,
      button: frame.button,
      other: frame.end,
      child: CloudySideMenuHost(
        menu: frame.endMenu,
        controller: frame.end,
        label: _nameOf(
          frame.endMenu,
          MaterialLocalizations.of(context).drawerLabel,
        ),
        atEnd: true,
        other: frame.start,
        child: super.build(context),
      ),
    );
  }
}
