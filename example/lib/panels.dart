// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The panels' screen: a plate (stripes, white or black) filling the page
// under what opens the two floating panels: a menu and a panel of a few facts.
// Shown when the launch config (see bars.dart: the environment plus `bars.env`
// in the app's temp directory) sets PANELS=1. It picks the theme (PANEL_THEME
// dark | light), the plate (PANEL_PLATE stripes | white | black) and whether
// the panel opens on launch (PANEL_OPEN panel), so a device run can screenshot
// it open.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/overlays.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

// The room round the check screen's content, in px.
const double _pagePad = 16;

/// Whether this launch shows the panels' screen.
bool panelsWanted(Map<String, String> config) => config['PANELS'] == '1';

/// The panels' app.
class PanelsApp extends StatelessWidget {
  /// Constructs the app.
  const PanelsApp({
    super.key,
    this.dark = true,
    this.plate = 'stripes',
    this.open,
  });

  /// Whether the app runs dark.
  final bool dark;

  /// The plate under the page: stripes, white or black.
  final String plate;

  /// What opens on launch: panel, or null for nothing.
  final String? open;

  @override
  Widget build(BuildContext context) {
    return CloudyThemeBuilder(
      brightness: dark ? Brightness.dark : Brightness.light,
      builder: (context, theme) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme,
        home: PanelsPage(plate: plate, open: open),
      ),
    );
  }
}

/// The page: the plate, the two openers and the last result.
class PanelsPage extends StatefulWidget {
  /// Constructs the page.
  const PanelsPage({super.key, this.plate = 'stripes', this.open});

  /// The plate under the page.
  final String plate;

  /// What opens on launch.
  final String? open;

  @override
  State<PanelsPage> createState() => _PanelsPageState();
}

class _PanelsPageState extends State<PanelsPage> {
  final GlobalKey _row = GlobalKey();
  String _result = 'none';

  @override
  void initState() {
    super.initState();
    if (widget.open == 'panel') {
      // No finger is heard until the app's first frame is out.
      WidgetsBinding.instance.addPostFrameCallback((_) => Timer.run(_press));
    }
  }

  // Only a press opens a panel.
  void _press() {
    if (!mounted) return;
    final row = _row.currentContext!.findRenderObject()! as RenderBox;
    final at = row.localToGlobal(row.size.center(Offset.zero));
    GestureBinding.instance
      ..handlePointerEvent(PointerDownEvent(position: at))
      ..handlePointerEvent(PointerUpEvent(position: at));
  }

  void _ran(String what) => setState(() => _result = what);

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return Scaffold(
      backgroundColor: p.bg,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Plate(widget.plate),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(_pagePad),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: CloudySpace.between,
                children: [
                  CloudyButton(
                    label: 'Open menu',
                    menu: [
                      CloudyMenuItem(
                        label: 'Rename',
                        icon: CloudyIcons.edit,
                        onPressed: () => _ran('menu rename'),
                      ),
                      CloudyMenuItem(
                        label: 'Duplicate',
                        icon: CloudyIcons.copy,
                        onPressed: () => _ran('menu duplicate'),
                      ),
                      const CloudyMenuDivider(),
                      CloudyMenuItem(
                        label: 'Delete',
                        danger: true,
                        onPressed: () => _ran('menu delete'),
                      ),
                    ],
                  ),
                  // A row, which is drawn on iOS 26+ too.
                  CloudyBlock(
                    children: [
                      CloudyRow(
                        'Open panel',
                        key: _row,
                        panel: (_) => const SizedBox(
                          width: 260,
                          child: CloudyRow(
                            'Build 482',
                            note:
                                'Deployed to production 4 minutes ago from '
                                'main.',
                          ),
                        ),
                      ),
                    ],
                  ),
                  ColoredBox(
                    color: p.bg,
                    child: Text(
                      'Result: $_result',
                      style: CloudyType.note.copyWith(color: p.text),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
