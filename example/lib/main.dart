// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The example's launch: with no launch config, the gallery (gallery.dart);
// asked for the alert (alert.dart), the overlays (overlays.dart), the
// controls (controls.dart), the floating panels (panels.dart), the bars
// (bars.dart), the lists (show_list.dart) or the glass check
// (CHECK=1, or XUI_CHECK naming the macOS hit probe's shot; below), the first
// of those it names, in that order.
// The glass native check: a two-capsule glass host over scrolling content.
// The back capsule is interactive (native glass takes the touch, the press
// re-injects into the Flutter control); the status capsule is not (Flutter
// takes the touch itself). Every count, the probe's answer and every pointer
// Flutter dispatches land in the log, for the iOS UI test run and the macOS
// probe to read.
import 'dart:async';
import 'dart:io';

import 'package:cloudy_xui/cloudy_xui.dart';
// The glass core is internal until a chrome surface exports it.
// ignore: implementation_imports
import 'package:cloudy_xui/src/glass.dart';
// ignore: implementation_imports
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui_example/alert.dart';
import 'package:cloudy_xui_example/bars.dart';
import 'package:cloudy_xui_example/controls.dart';
import 'package:cloudy_xui_example/gallery.dart';
import 'package:cloudy_xui_example/overlays.dart';
import 'package:cloudy_xui_example/panels.dart';
import 'package:cloudy_xui_example/show_list.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final config = barLaunchConfig();
  final app = launchApp(config);
  if (app is AlertApp) logAlertChannels();
  runApp(app);
}

/// The app [config] asks for: the first screen it names, in the order alert,
/// overlays, controls, panels, bars, phone, glass check; the gallery when it
/// names none.
Widget launchApp(Map<String, String> config) {
  if (alertWanted(config)) {
    return AlertApp(
      dark: config['ALERT_THEME'] != 'light',
      openAtLaunch: config['ALERT_OPEN'] == '1',
      reverse: config['ALERT_REVERSE'] == '1',
    );
  }
  if (overlaysWanted(config)) {
    return OverlaysApp(
      dark: config['OVERLAY_THEME'] != 'light',
      plate: config['OVERLAY_PLATE'] ?? 'stripes',
      open: config['OVERLAY_OPEN'],
      stop: config['OVERLAY_STOP'] ?? 'half',
    );
  }
  if (controlsWanted(config)) {
    return ControlsApp(
      dark: config['CONTROL_THEME'] != 'light',
      on: config['CONTROL_ON'] == '1',
      selectsFirst: config['CONTROL_SELECTS'] == 'top',
      busyFirst: config['CONTROL_BUSY'] == 'top',
      reorderAfter: _seconds(config['CONTROL_REORDER']),
      resetAfter: _seconds(config['CONTROL_RESET']),
      progressEvery: _seconds(config['CONTROL_PROGRESS']),
      focusLog: config['CONTROL_FOCUS'] == '1',
      fields: config['CONTROL_FIELD'] == '1',
    );
  }
  if (panelsWanted(config)) {
    return PanelsApp(
      dark: config['PANEL_THEME'] != 'light',
      plate: config['PANEL_PLATE'] ?? 'stripes',
      open: config['PANEL_OPEN'],
    );
  }
  if (barsWanted(config)) {
    final plate = config['BAR_PLATE'];
    return BarsApp(
      dark: config['BAR_THEME'] != 'light',
      plate: plate == null || plate == 'none' ? null : plate,
      menu: config['BAR_DRAWER'] == '1',
      edgeProbe: config['BAR_EDGE_PROBE'] == '1',
    );
  }
  if (config['PHONE'] == '1') {
    return ListShowApp(dark: config['PHONE_THEME'] != 'light');
  }
  return checkWanted(config) ? const CheckApp() : const GalleryApp();
}

/// Whether this launch runs the glass check: CHECK=1, or an XUI_CHECK shot
/// path, which only the check reads.
bool checkWanted(Map<String, String> config) =>
    config['CHECK'] == '1' || config.containsKey('XUI_CHECK');

// A config value of whole seconds, or null when unset or not a number.
Duration? _seconds(String? value) => switch (int.tryParse(value ?? '')) {
  final seconds? => Duration(seconds: seconds),
  null => null,
};

/// The check app.
class CheckApp extends StatelessWidget {
  /// Constructs the check app.
  const CheckApp({super.key});

  @override
  Widget build(BuildContext context) {
    return CloudyThemeBuilder(
      brightness: Brightness.dark,
      builder: (context, theme) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme,
        home: const GlassCheck(),
      ),
    );
  }
}

/// Logical rects of the two capsules inside the 60px host.
const Rect backCapsule = Rect.fromLTWH(16, 8, 44, 44);

/// The status capsule sits 16px in from the right edge.
Rect statusCapsule(double width) => Rect.fromLTWH(width - 16 - 120, 8, 120, 44);

/// The native check screen.
class GlassCheck extends StatefulWidget {
  /// Constructs the check screen.
  const GlassCheck({super.key});

  @override
  State<GlassCheck> createState() => _GlassCheckState();
}

class _GlassCheckState extends State<GlassCheck> {
  static const _probe = MethodChannel('cloudy_xui_example/probe');
  final _focus = FocusNode();
  final _support = CloudyGlassSupport.instance;
  int _back = 0;
  int _flutter = 0;

  @override
  void initState() {
    super.initState();
    _support.addListener(_record);
    _record();
    // Whether the first frame the device showed already wore glass.
    unawaited(
      WidgetsBinding.instance.waitUntilFirstFrameRasterized.then(
        (_) => debugPrint('XUI first frame glass=${_support.value}'),
      ),
    );
    if (Platform.isMacOS) unawaited(_macCheck());
  }

  @override
  void dispose() {
    _support.removeListener(_record);
    _focus.dispose();
    super.dispose();
  }

  void _record() {
    final glass = _support.value ? 'on' : 'off';
    debugPrint('XUI glass=$glass back=$_back flutter=$_flutter');
  }

  /// When XUI_CHECK names a shot path, the macOS Runner answers a native hit
  /// test at each capsule, captures the window and clicks each capsule
  /// through its own event dispatch, then quits.
  Future<void> _macCheck() async {
    final shot = Platform.environment['XUI_CHECK'];
    if (shot == null) return;
    await Future<void>.delayed(const Duration(seconds: 3));
    if (!mounted) return;
    final top = MediaQuery.paddingOf(context).top + 4;
    final width = MediaQuery.sizeOf(context).width;
    for (final (name, rect) in [
      ('interactive', backCapsule),
      ('noninteractive', statusCapsule(width)),
    ]) {
      final at = rect.center.translate(0, top);
      final hit = await _probe.invokeMethod<String>('hitTest', {
        'x': at.dx,
        'y': at.dy,
      });
      debugPrint('XUI hit $name ${at.dx},${at.dy} -> $hit');
    }
    final failed = await _probe.invokeMethod<String>('capture', {'path': shot});
    debugPrint('XUI captured $shot ${failed ?? 'ok'}');
    for (final rect in [backCapsule, statusCapsule(width)]) {
      final at = rect.center.translate(0, top);
      await _probe.invokeMethod<void>('click', {'x': at.dx, 'y': at.dy});
      await Future<void>.delayed(const Duration(seconds: 1));
    }
    debugPrint('XUI clicked back=$_back flutter=$_flutter');
    await _probe.invokeMethod<void>('quit');
  }

  void _pressBack() {
    setState(() => _back++);
    _record();
  }

  void _pressStatus() {
    setState(() => _flutter++);
    _record();
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final top = MediaQuery.paddingOf(context).top;
    final width = MediaQuery.sizeOf(context).width;
    return Listener(
      // Every pointer Flutter dispatches, so the check log shows whether a
      // real click reached Flutter beside the re-injected one.
      behavior: HitTestBehavior.translucent,
      onPointerDown: (event) => debugPrint(
        'XUI pointer down device=${event.device} kind=${event.kind.name}',
      ),
      child: Scaffold(
        backgroundColor: p.bg,
        body: Stack(
          children: [
            const Positioned.fill(child: _Content()),
            Positioned(
              top: top + 4,
              left: 0,
              right: 0,
              height: 60,
              child: CloudyGlassHost(
                child: Stack(
                  children: [
                    Positioned.fromRect(
                      rect: backCapsule,
                      child: CloudyGlassPane(
                        material: CloudyGlassMaterial.bar,
                        shape: const CloudyGlassShape.capsule(),
                        tonal: p.surface1,
                        tonalRadius: CloudyRadii.allPill,
                        interactive: true,
                        child: CloudyPress(
                          onPressed: _pressBack,
                          focusNode: _focus,
                          semanticLabel: 'Back',
                          builder:
                              (
                                context, {
                                required hovered,
                                required pressed,
                                required focused,
                              }) => Center(
                                child: Text(
                                  '$_back',
                                  style: CloudyType.reading.copyWith(
                                    color: p.text,
                                  ),
                                ),
                              ),
                        ),
                      ),
                    ),
                    Positioned.fromRect(
                      rect: statusCapsule(width),
                      child: CloudyGlassPane(
                        material: CloudyGlassMaterial.bar,
                        shape: const CloudyGlassShape.capsule(),
                        tonal: p.surface1,
                        tonalRadius: CloudyRadii.allPill,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: _pressStatus,
                          child: ValueListenableBuilder(
                            valueListenable: _support,
                            builder: (context, on, _) => Center(
                              child: Text(
                                'glass ${on ? 'on' : 'off'} $_flutter',
                                style: CloudyType.note.copyWith(color: p.text3),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// White, black, stripes and the text tiers: a backdrop whose blur and tint
/// read in a screenshot.
class _Content extends StatelessWidget {
  const _Content();

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return ListView(
      children: [
        Container(height: 240, color: const Color(0xFFFFFFFF)),
        Container(height: 240, color: const Color(0xFF000000)),
        for (final c in const [
          Color(0xFFFF0000),
          Color(0xFF00FF00),
          Color(0xFF0000FF),
          Color(0xFFFFFF00),
        ])
          Container(height: 40, color: c),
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
        Container(height: 1400, color: p.surface1),
      ],
    );
  }
}
