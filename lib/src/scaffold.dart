// CloudyScaffold: the page frame the bars mount through (cloudy's API,
// docs/decisions.md 2026-10-09 and 2026-10-11). It wraps Material's Scaffold
// and hands its other slots through. The body fills the whole screen, behind
// the bars, so content scrolls under their glass; the bars' heights reach it
// as MediaQuery.padding (the OS inset plus the bar), for the app's scroll
// view to take as content padding. The scaffold never pads the body itself,
// and viewPadding stays the OS's own. On iOS 26+ the bars are Apple's own
// and report how far they reach; the scaffold pads the page by that.
import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/native_bar.dart';
import 'package:cloudy_xui/src/top_bar.dart';
import 'package:material_ui/material_ui.dart';

/// One widget for the page frame: the body under a [CloudyTopBar].
///
/// ```dart
/// CloudyScaffold(
///   topBar: CloudyTopBar(title: const Text('Library')),
///   body: Builder(
///     builder: (context) => ListView(
///       padding: MediaQuery.paddingOf(context),
///       children: rows,
///     ),
///   ),
/// )
/// ```
class CloudyScaffold extends StatefulWidget {
  /// Constructs a [CloudyScaffold].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyScaffold({
    required this.body,
    super.key,
    this.topBar,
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

  /// Material's floating action button.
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
    return CloudyBarExtentsScope(
      extents: _extents,
      child: Builder(
        builder: (context) {
          final native = cloudyNativeBars();
          final inset = MediaQuery.paddingOf(context);
          // How far the bar reaches into the screen, the OS inset included:
          // Apple's bar as it reports it, the package's from its own size.
          final top = topBar == null
              ? inset.top
              : native
              ? _extents.top ?? inset.top + cloudyNativeTopBarHeight
              : inset.top + cloudyTopBarHeight(context);
          return Scaffold(
            backgroundColor: widget.backgroundColor,
            floatingActionButton: widget.floatingActionButton,
            drawer: widget.drawer,
            endDrawer: widget.endDrawer,
            bottomSheet: widget.bottomSheet,
            body: Builder(
              builder: (context) {
                final media = MediaQuery.of(context);
                return Stack(
                  children: [
                    Positioned.fill(
                      child: MediaQuery(
                        data: media.copyWith(
                          padding: media.padding.copyWith(top: top),
                        ),
                        child: widget.body,
                      ),
                    ),
                    if (topBar != null)
                      Positioned(top: 0, left: 0, right: 0, child: topBar),
                  ],
                );
              },
            ),
          );
        },
      ),
    );
  }
}
