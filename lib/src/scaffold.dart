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
// With a drawer the top bar's start holds the menu button that opens it, and
// focus moves as the web drawer moves it: into the drawer on a keyboard
// open, back to the menu once it closes from inside. On Android the
// drawer's edge keeps a strip from the system back gesture, which glows
// while a back swipe runs from that edge (edge_strip.dart).
import 'package:cloudy_xui/src/bar_item.dart';
import 'package:cloudy_xui/src/edge_strip.dart';
import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/native_bar.dart';
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/press.dart' show cloudyKeyFiring;
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/spring.dart';
import 'package:cloudy_xui/src/tab_bar.dart';
import 'package:cloudy_xui/src/theme.dart'
    show CloudyGroundKind, CloudyOpaqueGround;
import 'package:cloudy_xui/src/toast.dart' show CloudyToastClearance;
import 'package:cloudy_xui/src/tokens.dart';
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
/// `CloudyToastStack` above it to 24px over the bar's top edge.
class CloudyScaffold extends StatefulWidget {
  /// Constructs a [CloudyScaffold].
  // ignore: unnecessary_type_name_in_constructor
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

  /// The tab bar, floating over the body's bottom edge.
  final CloudyTabBar? tabBar;

  /// Material's floating action button, lifted above the tab bar.
  final Widget? floatingActionButton;

  /// Material's start drawer. With a [topBar], a menu button at the bar's
  /// start opens it (Apple's leading bar item on iOS 26+). Opened by Enter
  /// or Space on the menu, focus moves to the drawer's first control; a tap
  /// or a click moves none. Once the drawer has closed and its content left
  /// the screen, focus that was inside it, or on no control, goes back to
  /// the menu button, after the page is current again when the close pushed
  /// a route; focus a control outside the drawer took stays there. With no
  /// [topBar] no button is drawn and Material's own ways open it:
  /// `Scaffold.of(context).openDrawer()`, and the edge swipe on a phone.
  ///
  /// On Android with gesture navigation, the drawer's edge (left, or right
  /// under right-to-left text) keeps a 200dp strip from the system back
  /// gesture, as wide as Material's edge drag and centred on the lower half
  /// of the body between the bars: a swipe starting there opens the drawer,
  /// and the rest of that edge still goes back. The strip holds while the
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

  /// Material's end drawer.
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
  final GlobalKey<ScaffoldState> _scaffold = GlobalKey();
  final FocusNode _menuFocus = FocusNode(debugLabel: 'CloudyScaffold menu');

  // Whether each drawer's content is on screen: Material's edge drag is gone
  // for that span, so the edge strip lets go of the edge.
  final ValueNotifier<bool> _drawerOnScreen = ValueNotifier(false);
  final ValueNotifier<bool> _endDrawerOnScreen = ValueNotifier(false);

  // Whether the start drawer is open or opening past Material's threshold:
  // the strip leaves such a drawer's swipe its own, instead of glowing.
  final ValueNotifier<bool> _drawerOpen = ValueNotifier(false);

  // A keyboard open: focus moves into the drawer once its content shows.
  bool _focusIntoDrawer = false;

  // Whether the frame before this one drew a package top bar: only then is
  // the page's padding moving between two bar heights, and only that move
  // rides the fold clock.
  bool _hadPackageTop = false;

  // The drawer closed while a route over this page was current: focus goes
  // back to the menu once the page is current again.
  bool _returnPending = false;

  // The control holding focus just before the drawer took it, whichever way
  // the drawer opened: a FocusManager listener keeps the primary focus one
  // change behind while no drawer content is mounted, and the drawer host
  // freezes that record when it mounts, so the open's own focus move, which
  // Material makes before the host mounts, is never the record. A different
  // control at the return is the app's or the user's, which the return must
  // not take.
  FocusNode? _preOpenFocus;
  FocusNode? _lastPrimary;
  bool _preOpenKnown = false;
  bool _recording = true;

  @override
  void initState() {
    super.initState();
    _support = CloudyGlassSupport.instance..addListener(_rebuild);
    _extents.addListener(_rebuild);
    FocusManager.instance.addListener(_recordPrimary);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Read here so a return the drawer's close left pending runs once the
    // page is current again.
    final current = ModalRoute.isCurrentOf(context) ?? true;
    if (_returnPending && current) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _returnFocus());
    }
  }

  @override
  void dispose() {
    _support.removeListener(_rebuild);
    _extents.dispose();
    _menuFocus.dispose();
    _drawerOnScreen.dispose();
    _endDrawerOnScreen.dispose();
    _drawerOpen.dispose();
    FocusManager.instance.removeListener(_recordPrimary);
    super.dispose();
  }

  void _rebuild() => setState(() {});

  /// The menu's press. Only Enter or Space moves focus into the drawer, as
  /// the web's keyboard open does: a tap, a click, a screen reader's tap and
  /// Apple's bar item move none.
  void _openDrawer() {
    _focusIntoDrawer = cloudyKeyFiring;
    _scaffold.currentState?.openDrawer();
  }

  /// Keeps the pre-open record one focus change behind the primary while no
  /// drawer content is mounted, so when the drawer takes focus, the record
  /// is what it took it from.
  void _recordPrimary() {
    if (!_recording || _returnPending) return;
    _preOpenFocus = _lastPrimary;
    _lastPrimary = FocusManager.instance.primaryFocus;
  }

  /// The drawer's content is mounting, after the open's focus move: the
  /// record is done.
  void _drawerOpened() {
    _recording = false;
    _preOpenKnown = true;
    _drawerOnScreen.value = true;
  }

  /// The drawer's content is on screen, [context] inside it.
  void _drawerShown(BuildContext context, FocusScopeNode drawer) {
    if (!_focusIntoDrawer) return;
    _focusIntoDrawer = false;
    FocusTraversalGroup.maybeOf(context)
        ?.findFirstFocus(drawer, ignoreCurrentFocus: true)
        ?.requestFocus();
  }

  /// Whether focus at [primary] is the drawer's to hand back: inside the
  /// [drawer], or on no control (nothing, or a node above the menu).
  bool _focusHeld(FocusNode? primary, FocusScopeNode drawer) =>
      primary == null ||
      primary == drawer ||
      primary.ancestors.contains(drawer) ||
      _menuFocus.ancestors.contains(primary);

  /// The drawer's content left the screen: Material drops it once the
  /// drawer's controller is dismissed, the one event every real close
  /// reaches and a drag's halfway crossing does not. [held] is whether
  /// focus was the drawer's to hand back up to then.
  void _drawerClosed({required bool held}) {
    _drawerOnScreen.value = false;
    _focusIntoDrawer = false;
    _recording = true;
    _lastPrimary = FocusManager.instance.primaryFocus;
    if (!held) {
      // No return is armed, so the open's snapshot dies with the close.
      _preOpenFocus = null;
      _preOpenKnown = false;
      return;
    }
    _returnPending = true;
    // After the frame the content left on, which detaches the drawer's
    // focus nodes; a pop that takes this page along leaves it unmounted.
    WidgetsBinding.instance.addPostFrameCallback((_) => _returnFocus());
  }

  void _returnFocus() {
    if (!mounted || !_returnPending) return;
    if (!(ModalRoute.isCurrentOf(context) ?? true)) return;
    _returnPending = false;
    // The close restores the control the open took focus from; a different
    // control at the return is one the app or the user focused since, and it
    // keeps focus.
    final focus = FocusManager.instance.primaryFocus;
    final known = _preOpenKnown;
    final preOpen = _preOpenFocus;
    _preOpenFocus = null;
    _preOpenKnown = false;
    _lastPrimary = focus;
    if (known &&
        focus != null &&
        focus != preOpen &&
        focus is! FocusScopeNode) {
      return;
    }
    if (_menuFocus.context?.mounted ?? false) _menuFocus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final topBar = widget.topBar;
    final tabBar = widget.tabBar;
    final fab = widget.floatingActionButton;
    final drawer = widget.drawer;
    final menu = drawer == null || topBar == null
        ? null
        : CloudyBarItem(
            icon: CloudyIcons.menu,
            label: widget.drawerLabel,
            onPressed: _openDrawer,
          );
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
        child: Builder(
          builder: (context) {
            final native = cloudyNativeApple();
            final inset = MediaQuery.paddingOf(context);
            // The start drawer's edge: the right one under right-to-left.
            final end = Directionality.of(context) == TextDirection.rtl;
            // How far each bar reaches into the screen, the OS inset included:
            // Apple's bars as they report it, the package's from its own sizes.
            final top = topBar == null
                ? inset.top
                : native
                ? _extents.top ?? inset.top + cloudyNativeTopBarHeight
                : inset.top + cloudyTopBarHeight(context, topBar);
            final bottom = tabBar == null
                ? inset.bottom
                : native
                ? _extents.bottom ?? inset.bottom + cloudyNativeTabBarHeight
                : inset.bottom + cloudyTabBarHeight(context) + cloudyTabBarGap;
            return Scaffold(
              key: _scaffold,
              onDrawerChanged: (isOpened) => _drawerOpen.value = isOpened,
              backgroundColor: widget.backgroundColor,
              // Material places the button over the OS inset; the floating tab
              // bar sits there too, so the button rides above it.
              floatingActionButton: fab == null || tabBar == null
                  ? fab
                  : Padding(
                      padding: EdgeInsets.only(bottom: bottom - inset.bottom),
                      child: fab,
                    ),
              drawer: drawer == null
                  ? null
                  : _DrawerHost(
                      focusHeld: _focusHeld,
                      onOpened: _drawerOpened,
                      onShown: _drawerShown,
                      onClosed: _drawerClosed,
                      child: drawer,
                    ),
              endDrawer: widget.endDrawer == null
                  ? null
                  : _DrawerPresence(
                      onChanged: (onScreen) =>
                          _endDrawerOnScreen.value = onScreen,
                      child: widget.endDrawer!,
                    ),
              bottomSheet: widget.bottomSheet,
              // The page is a new surface on its own ground: its content is
              // off any card the page sits in.
              body: CloudyOpaqueGround(
                kind: CloudyGroundKind.surface,
                child: Builder(
                  builder: (context) {
                    final media = MediaQuery.of(context);
                    // The package bar's own height, which the page follows: a
                    // live text-size change moves it on the fold steps' clock,
                    // the bar's box with it.
                    final packageTop = topBar != null && !native;
                    // How far the page's top padding reaches: the package
                    // bar's height under the OS inset, else what the OS and a
                    // native bar reach.
                    final target = packageTop
                        ? inset.top + cloudyTopBarHeight(context, topBar)
                        : top;
                    final reduce = cloudyReduceMotion(context);
                    final move = cloudyMove(
                      Theme.of(context).platform,
                      CloudyMotion.near,
                      CloudyMotion.standard,
                      reduce: reduce,
                    );
                    // Only a move between two package bars' heights rides
                    // the fold clock: a bar arriving or leaving lands the
                    // page's padding in that frame, as it does without one.
                    final animate = packageTop && _hadPackageTop && !reduce;
                    _hadPackageTop = packageTop;
                    Widget page(double animatedTop, Widget child) => MediaQuery(
                      data: media.copyWith(
                        padding: media.padding.copyWith(
                          top: animatedTop,
                          bottom: bottom,
                        ),
                      ),
                      child: child,
                    );
                    return Stack(
                      // One tree shape with a bar and without one, so the
                      // page keeps its State when a bar comes or goes and
                      // when the native switchover flips; keyed, so the tab
                      // bar keeps its State whatever the bar does.
                      children: [
                        Positioned.fill(
                          key: const ValueKey('cloudyScaffoldPage'),
                          child: TweenAnimationBuilderPreserved<double>(
                            tween: Tween<double>(begin: target, end: target),
                            duration: animate ? move.duration : Duration.zero,
                            curve: move.move,
                            builder: (context, padded, child) =>
                                page(padded, child!),
                            child: widget.body,
                          ),
                        ),
                        if (drawer != null)
                          Positioned.fill(
                            key: const ValueKey('cloudyScaffoldEdgeStrip'),
                            child: CloudyEdgeStrip(
                              top: target,
                              bottom: bottom,
                              width: cloudyEdgeStripWidth(
                                end ? inset.right : inset.left,
                              ),
                              end: end,
                              drawerShown: _drawerOnScreen,
                              endDrawerShown: _endDrawerOnScreen,
                              drawerOpen: _drawerOpen,
                            ),
                          ),
                        if (topBar != null)
                          Positioned(
                            key: const ValueKey('cloudyScaffoldTopBar'),
                            top: 0,
                            left: 0,
                            right: 0,
                            // There with no drawer too: a drawer added later
                            // keeps the bar's state.
                            child: CloudyTopBarMenu(
                              item: menu,
                              focusNode: _menuFocus,
                              child: topBar,
                            ),
                          ),
                        if (tabBar != null)
                          Positioned(
                            key: const ValueKey('cloudyScaffoldTabBar'),
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: CloudyToastClearance(child: tabBar),
                          ),
                      ],
                    );
                  },
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// The scaffold's start drawer as Material mounts it: on screen from the
/// open's first frame until the drawer's controller is dismissed. It
/// records, on each focus change while its route is current, whether focus
/// is the drawer's to hand back, and reports that record when its content
/// leaves, so a focus move the close itself makes (the drawer's nodes
/// detaching, a pushed route taking focus) never counts.
class _DrawerHost extends StatefulWidget {
  /// Constructs the drawer host.
  // ignore: unnecessary_type_name_in_constructor
  const _DrawerHost({
    required this.focusHeld,
    required this.onOpened,
    required this.onShown,
    required this.onClosed,
    required this.child,
  });

  /// Whether focus at a node is the drawer's to hand back, given Material's
  /// scope around the drawer.
  final bool Function(FocusNode? primary, FocusScopeNode drawer) focusHeld;

  /// Runs when the host mounts, after the open's focus move: the open's
  /// record is done.
  final VoidCallback onOpened;

  /// Runs after the frame the content first showed on.
  final void Function(BuildContext context, FocusScopeNode drawer) onShown;

  /// Runs when the content leaves, with the last record.
  final void Function({required bool held}) onClosed;

  /// The drawer the app handed the scaffold.
  final Widget child;

  @override
  State<_DrawerHost> createState() => _DrawerHostState();
}

class _DrawerHostState extends State<_DrawerHost> {
  late FocusScopeNode _drawer;
  ModalRoute<Object?>? _route;
  bool _held = false;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_record);
    widget.onOpened();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onShown(context, _drawer);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Material's own scope around the drawer.
    _drawer = FocusScope.of(context);
    _route = ModalRoute.of(context);
    _record();
  }

  void _record() {
    if (!(_route?.isCurrent ?? true)) return;
    _held = widget.focusHeld(FocusManager.instance.primaryFocus, _drawer);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_record);
    widget.onClosed(held: _held);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Reports whether Material has the drawer's content on screen, for a drawer
/// whose host does no other work: mounted from the open's first frame until
/// its controller is dismissed, however the drawer was opened or closed.
class _DrawerPresence extends StatefulWidget {
  /// Constructs the presence host.
  // ignore: unnecessary_type_name_in_constructor
  const _DrawerPresence({required this.onChanged, required this.child});

  /// Runs with true when the content mounts and false when it leaves.
  final ValueChanged<bool> onChanged;

  /// The drawer the app handed the scaffold.
  final Widget child;

  @override
  State<_DrawerPresence> createState() => _DrawerPresenceState();
}

class _DrawerPresenceState extends State<_DrawerPresence> {
  @override
  void initState() {
    super.initState();
    widget.onChanged(true);
  }

  @override
  void dispose() {
    widget.onChanged(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
