// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// One app of all the parts: the sessions of a coding agent on a phone. It
// starts by itself (main_app.dart) or as a page of the gallery; its pages, its
// store and the made-up agent behind it stand in app/.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/app/home.dart';
import 'package:cloudy_xui_example/app/settings_page.dart';
import 'package:cloudy_xui_example/app/studio.dart';
import 'package:material_ui/material_ui.dart';

/// The app on its own.
class StudioApp extends StatefulWidget {
  /// Constructs the app.
  const StudioApp({super.key, this.dark = true});

  /// Whether it starts in the dark theme.
  final bool dark;

  @override
  State<StudioApp> createState() => _StudioAppState();
}

class _StudioAppState extends State<StudioApp> {
  final Studio _studio = Studio();
  late final Look _look = Look(dark: widget.dark);

  @override
  void dispose() {
    _studio.dispose();
    _look.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _look,
    builder: (context, _) => CloudyThemeBuilder(
      brightness: _look.dark ? Brightness.dark : Brightness.light,
      builder: (context, theme) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'cloudy_xui',
        theme: theme,
        // Over the pages: the mascot's switch, the toasts, and the air what is
        // sent flies through from one page into the next.
        builder: (context, page) => CloudyMascot(
          small: _look.caret,
          ways: _look.ways,
          child: CloudyToastStack(child: CloudyFlight(child: page!)),
        ),
        home: HomePage(_studio, look: _look),
      ),
    ),
  );
}

/// The app as a page of another one, whose theme it wears and changes.
class ShowApp extends StatefulWidget {
  /// Constructs the page.
  const ShowApp({required this.onDark, super.key});

  /// Runs when the person picks the dark or the light theme.
  final ValueChanged<bool> onDark;

  @override
  State<ShowApp> createState() => _ShowAppState();
}

class _ShowAppState extends State<ShowApp> {
  final Studio _studio = Studio();
  final GlobalKey<NavigatorState> _pages = GlobalKey();
  Look? _look;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final dark = Theme.of(context).brightness == Brightness.dark;
    _look ??= Look(dark: dark)..addListener(_changed);
  }

  void _changed() {
    widget.onDark(_look!.dark);
    setState(() {});
  }

  @override
  void dispose() {
    _studio.dispose();
    _look?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CloudyMascot(
    small: _look!.caret,
    ways: _look!.ways,
    child: NavigatorPopHandler(
      onPopWithResult: (_) => _pages.currentState?.maybePop(),
      child: Navigator(
        key: _pages,
        onGenerateRoute: (settings) => CloudyPageRoute<void>(
          settings: settings,
          builder: (_) => HomePage(
            _studio,
            look: _look!,
            onLeave: () => Navigator.maybePop(context),
          ),
        ),
      ),
    ),
  );
}
