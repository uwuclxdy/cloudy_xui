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
import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/native_bar.dart';
import 'package:cloudy_xui/src/tab_bar.dart';
import 'package:cloudy_xui/src/theme.dart'
    show CloudyGroundKind, CloudyOpaqueGround;
import 'package:cloudy_xui/src/toast.dart' show CloudyToastClearance;
import 'package:cloudy_xui/src/top_bar.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// One widget for the page frame: the body under a [CloudyTopBar] and over a
/// [CloudyTabBar].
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

  /// Material's start drawer.
  final Widget? drawer;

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
    super.dispose();
  }

  void _rebuild() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final topBar = widget.topBar;
    final tabBar = widget.tabBar;
    final fab = widget.floatingActionButton;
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
            // How far each bar reaches into the screen, the OS inset included:
            // Apple's bars as they report it, the package's from its own sizes.
            final top = topBar == null
                ? inset.top
                : native
                ? _extents.top ?? inset.top + cloudyNativeTopBarHeight
                : inset.top + cloudyTopBarHeight(context);
            final bottom = tabBar == null
                ? inset.bottom
                : native
                ? _extents.bottom ?? inset.bottom + cloudyNativeTabBarHeight
                : inset.bottom + cloudyTabBarHeight(context) + cloudyTabBarGap;
            return Scaffold(
              backgroundColor: widget.backgroundColor,
              // Material places the button over the OS inset; the floating tab
              // bar sits there too, so the button rides above it.
              floatingActionButton: fab == null || tabBar == null
                  ? fab
                  : Padding(
                      padding: EdgeInsets.only(bottom: bottom - inset.bottom),
                      child: fab,
                    ),
              drawer: widget.drawer,
              endDrawer: widget.endDrawer,
              bottomSheet: widget.bottomSheet,
              // The page is a new surface on its own ground: its content is
              // off any card the page sits in.
              body: CloudyOpaqueGround(
                kind: CloudyGroundKind.surface,
                child: Builder(
                  builder: (context) {
                    final media = MediaQuery.of(context);
                    return Stack(
                      children: [
                        Positioned.fill(
                          child: MediaQuery(
                            data: media.copyWith(
                              padding: media.padding.copyWith(
                                top: top,
                                bottom: bottom,
                              ),
                            ),
                            child: widget.body,
                          ),
                        ),
                        if (topBar != null)
                          Positioned(top: 0, left: 0, right: 0, child: topBar),
                        if (tabBar != null)
                          Positioned(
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
