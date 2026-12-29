// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The bars' screen: CloudyScreen with a top bar (the way back, title and
// subtitle, two actions, a Save CTA) and a four-item tab bar over a scrolling
// body of three plates (colour stripes, white, black). Shown when the launch
// config or the BARS dart-define asks for it.
// The launch config is the process environment plus `bars.env` (KEY=VALUE
// lines) in the app's temp directory, which a simulator run writes into the
// app container: the iOS app's Dart side reads no environment `simctl launch`
// hands it. It picks the theme (BAR_THEME dark | light), the plate scrolled
// under both bars (BAR_PLATE stripes | white | black, or none for the page
// at rest), a side menu on this first route (BAR_DRAWER=1), on Android a probe
// sending the plugin a malformed edge strip (BAR_EDGE_PROBE=1), and on macOS
// the window size (BAR_WIN_W, BAR_WIN_H) and a capture of the app's own
// window to BAR_SHOT, after which it quits.
import 'dart:async';
import 'dart:io';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Whether this build shows the bars' screen.
const bool barsDefine = bool.fromEnvironment('BARS');

/// The launch config: the process environment, overlaid by `bars.env` in
/// the app's temp directory when one is there.
Map<String, String> barLaunchConfig() {
  final config = {...Platform.environment};
  final file = File('${Directory.systemTemp.path}/bars.env');
  if (file.existsSync()) {
    for (final line in file.readAsLinesSync()) {
      final at = line.indexOf('=');
      if (at <= 0) continue;
      config[line.substring(0, at).trim()] = line.substring(at + 1).trim();
    }
  }
  return config;
}

/// Whether this launch shows the bars' screen.
bool barsWanted(Map<String, String> config) =>
    barsDefine || config['BARS'] == '1';

/// The three plates, in scroll order, each taller than a phone screen.
const List<String> barPlates = ['stripes', 'white', 'black'];

/// One plate's height.
const double barPlateHeight = 1200;

/// The bars' app.
class BarsApp extends StatelessWidget {
  /// Constructs the app.
  const BarsApp({
    super.key,
    this.dark = true,
    this.plate,
    this.menu = false,
    this.edgeProbe = false,
  });

  /// Whether the app runs dark.
  final bool dark;

  /// The plate scrolled under both bars; null leaves the page at rest.
  final String? plate;

  /// Whether the screen, the app's first route, has a side menu (BAR_DRAWER).
  final bool menu;

  /// Whether the launch sends the plugin a malformed edge strip and logs
  /// the error it answers (BAR_EDGE_PROBE, Android only).
  final bool edgeProbe;

  @override
  Widget build(BuildContext context) {
    return CloudyThemeBuilder(
      brightness: dark ? Brightness.dark : Brightness.light,
      builder: (context, theme) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme,
        home: BarsScreen(plate: plate, menu: menu, edgeProbe: edgeProbe),
      ),
    );
  }
}

/// The bars' screen.
class BarsScreen extends StatefulWidget {
  /// Constructs the screen.
  const BarsScreen({
    super.key,
    this.plate,
    this.menu = false,
    this.edgeProbe = false,
  });

  /// The plate scrolled under both bars; null leaves the page at rest.
  final String? plate;

  /// Whether the screen has a side menu.
  final bool menu;

  /// Whether the launch sends the plugin a malformed edge strip.
  final bool edgeProbe;

  @override
  State<BarsScreen> createState() => _BarsScreenState();
}

class _BarsScreenState extends State<BarsScreen> {
  static const _probe = MethodChannel('cloudy_xui_example/probe');
  int _tab = 0;
  int _saves = 0;
  int _backs = 0;

  @override
  void initState() {
    super.initState();
    debugPrint('XUI bars plate=${widget.plate}');
    if (Platform.isMacOS) unawaited(_macShot());
    if (widget.edgeProbe && Platform.isAndroid) unawaited(_edgeProbe());
  }

  /// Sends the plugin a strip with a missing side and an empty message,
  /// logging what each answers.
  Future<void> _edgeProbe() async {
    const channel = MethodChannel('cloudy_xui');
    for (final arguments in <Object?>[
      {
        'rects': [
          [0.0, 10.0, 20.0],
        ],
      },
      null,
    ]) {
      try {
        await channel.invokeMethod<Object?>('setGestureExclusion', arguments);
        debugPrint('XUI edge probe $arguments: accepted');
      } on PlatformException catch (error) {
        debugPrint('XUI edge probe $arguments: ${error.code} ${error.message}');
      }
    }
  }

  /// Sizes the window, lets the glass settle, captures it, quits.
  Future<void> _macShot() async {
    final env = barLaunchConfig();
    final width = double.tryParse(env['BAR_WIN_W'] ?? '');
    final height = double.tryParse(env['BAR_WIN_H'] ?? '');
    if (width != null && height != null) {
      await _probe.invokeMethod<void>('resize', {'w': width, 'h': height});
    }
    final window = await _probe.invokeMethod<int>('windowNumber');
    debugPrint('XUI window $window');
    final shot = env['BAR_SHOT'];
    if (shot == null) return;
    await Future<void>.delayed(const Duration(seconds: 3));
    final failed = await _probe.invokeMethod<String>('capture', {'path': shot});
    debugPrint('XUI captured $shot ${failed ?? 'ok'}');
    await _probe.invokeMethod<void>('quit');
  }

  void _record(String what) =>
      debugPrint('XUI $what tab=$_tab saves=$_saves backs=$_backs');

  @override
  Widget build(BuildContext context) {
    final page = CloudyScreen(
      head: CloudyTopBar(
        title: 'Library',
        subtitle: 'Synced just now',
        onBack: () {
          setState(() => _backs++);
          _record('back');
        },
        actions: [
          CloudyBarItem(
            icon: CloudyIcons.search,
            label: 'Search',
            onPressed: () => _record('search'),
          ),
          CloudyBarItem(
            icon: CloudyIcons.bell,
            label: 'Alerts',
            onPressed: () => _record('alerts'),
          ),
        ],
        cta: CloudyBarItem(
          label: 'Save',
          onPressed: () {
            setState(() => _saves++);
            _record('save');
          },
        ),
      ),
      foot: CloudyTabBar(
        selectedIndex: _tab,
        onSelected: (i) {
          setState(() => _tab = i);
          _record('tab');
        },
        items: const [
          CloudyTabBarItem(icon: CloudyIcons.grid, label: 'Home'),
          CloudyTabBarItem(icon: CloudyIcons.bell, label: 'Inbox', badge: '3'),
          CloudyTabBarItem(icon: CloudyIcons.folder, label: 'Files'),
          CloudyTabBarItem(icon: CloudyIcons.user, label: 'You'),
        ],
      ),
      // The plates go on to the sides of the screen.
      body: (context, padding) => _Plates(
        plate: widget.plate,
        padding: padding.copyWith(left: 0, right: 0),
      ),
    );
    if (!widget.menu) return page;
    return CloudySideMenu(
      menu: const Center(child: Text('Drawer')),
      child: page,
    );
  }
}

/// The colour-stripe, white and black plates in one scroll view that takes
/// the bars' heights as its content padding, scrolled so [plate] fills the
/// screen behind both bars.
class _Plates extends StatefulWidget {
  const _Plates({required this.plate, required this.padding});

  final String? plate;
  final EdgeInsets padding;

  @override
  State<_Plates> createState() => _PlatesState();
}

class _PlatesState extends State<_Plates> {
  late final ScrollController _controller = ScrollController(
    initialScrollOffset: _offset,
  );

  double get _offset => switch (barPlates.indexOf(widget.plate ?? '')) {
    -1 => 0,
    final index => widget.padding.top + index * barPlateHeight,
  };

  // The first padding is that of the package's bars, until the glass probe has
  // answered.
  @override
  void didUpdateWidget(_Plates oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.padding.top == widget.padding.top) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _controller.jumpTo(_offset);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    // The run's log reads the padding the bars hand the page.
    debugPrint('XUI padding ${widget.padding}');
    return ListView(
      controller: _controller,
      padding: widget.padding,
      children: [
        SizedBox(
          height: barPlateHeight,
          child: Column(
            children: [
              for (var i = 0; i < barPlateHeight ~/ 40; i++)
                Container(
                  height: 40,
                  color: const [
                    Color(0xFFFF0000),
                    Color(0xFF00FF00),
                    Color(0xFF0000FF),
                    Color(0xFFFFFF00),
                  ][i % 4],
                ),
            ],
          ),
        ),
        Container(height: barPlateHeight, color: const Color(0xFFFFFFFF)),
        Container(height: barPlateHeight, color: const Color(0xFF000000)),
        for (final (label, color) in [
          ('text', p.text),
          ('text2', p.text2),
          ('text3', p.text3),
          ('text4', p.text4),
        ])
          Container(
            height: 64,
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              label,
              style: CloudyType.reading.copyWith(color: color),
            ),
          ),
      ],
    );
  }
}
