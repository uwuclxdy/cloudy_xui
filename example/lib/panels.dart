// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The panels' screen: a plate (stripes, white or black) filling the page
// under the openers of the three floating panels: the menu, a popover and
// the command palette (also on Cmd/Ctrl+K). Shown when the launch config
// (see bars.dart: the environment plus `bars.env` in the app's temp
// directory) sets PANELS=1. It picks the theme (PANEL_THEME dark | light),
// the plate (PANEL_PLATE stripes | white | black) and what opens on launch
// (PANEL_OPEN menu | popover | palette), so a device run can screenshot an
// open panel.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/overlays.dart';
import 'package:material_ui/material_ui.dart';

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

  /// What opens on launch: menu, popover or palette, or null for nothing.
  final String? open;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      builder: (context, child) => CloudyHitAreaRouter(child: child!),
      theme: buildCloudyTheme(
        brightness: dark ? Brightness.dark : Brightness.light,
      ),
      home: PanelsPage(plate: plate, open: open),
    );
  }
}

/// The page: the plate, the three openers and the last result.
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
  late bool _menu = widget.open == 'menu';
  late bool _palette = widget.open == 'palette';
  final CloudyPopoverController _popover = CloudyPopoverController();
  final LayerLink _popoverLink = LayerLink();
  final Object _popoverGroup = Object();
  String _query = '';
  String _result = 'none';

  @override
  void initState() {
    super.initState();
    if (widget.open == 'popover') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(_popover.show);
      });
    }
  }

  void _ran(String what) => setState(() => _result = what);

  void _togglePopover() => setState(_popover.toggle);

  // The web's palette opens on an empty field every time; the package leaves
  // the query to the app.
  void _setPalette(bool open) => setState(() {
    if (open && !_palette) _query = '';
    _palette = open;
  });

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
              padding: const EdgeInsets.all(CloudySpace.s4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: CloudySpace.s2,
                children: [
                  CloudyMenu(
                    open: _menu,
                    onOpenChanged: (open) => setState(() => _menu = open),
                    anchor: CloudyButton(
                      label: 'Open menu',
                      onPressed: () => setState(() => _menu = !_menu),
                    ),
                    items: [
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
                  TapRegion(
                    groupId: _popoverGroup,
                    child: CompositedTransformTarget(
                      link: _popoverLink,
                      child: OverlayPortal(
                        controller: _popover,
                        overlayChildBuilder: (context) => _PopoverPanel(
                          link: _popoverLink,
                          group: _popoverGroup,
                          onDismiss: () => setState(_popover.hide),
                        ),
                        child: CloudyButton(
                          label: 'Open popover',
                          onPressed: _togglePopover,
                        ),
                      ),
                    ),
                  ),
                  CloudyButton(
                    label: 'Open palette',
                    onPressed: () => _setPalette(true),
                  ),
                  ColoredBox(
                    color: p.bg,
                    child: Text(
                      'Result: $_result',
                      style: CloudyType.sm.copyWith(color: p.text),
                    ),
                  ),
                ],
              ),
            ),
          ),
          CloudyCommandPalette(
            open: _palette,
            onOpenChanged: _setPalette,
            query: _query,
            onQueryChanged: (query) => setState(() => _query = query),
            placeholder: 'Search commands',
            groups: [
              CloudyPaletteGroup('Navigate', [
                CloudyPaletteItem(
                  label: 'Go to logs',
                  icon: CloudyIcons.terminal,
                  keys: const ['G', 'L'],
                  onPressed: () => _ran('palette go to logs'),
                ),
                CloudyPaletteItem(
                  label: 'Go to settings',
                  icon: CloudyIcons.settings,
                  onPressed: () => _ran('palette go to settings'),
                ),
              ]),
              CloudyPaletteGroup('Deploy', [
                CloudyPaletteItem(
                  label: 'Redeploy production',
                  onPressed: () => _ran('palette redeploy'),
                ),
              ]),
            ],
          ),
        ],
      ),
    );
  }
}

/// The popover hung 4px under its trigger, closed by a tap outside it and
/// its trigger.
class _PopoverPanel extends StatelessWidget {
  const _PopoverPanel({
    required this.link,
    required this.group,
    required this.onDismiss,
  });

  final LayerLink link;
  final Object group;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return Positioned(
      width: 260,
      child: CompositedTransformFollower(
        link: link,
        targetAnchor: Alignment.bottomLeft,
        offset: const Offset(0, CloudySpace.s1),
        child: TapRegion(
          groupId: group,
          onTapOutside: (_) => onDismiss(),
          child: CloudyPopover(
            child: Padding(
              padding: const EdgeInsets.all(CloudySpace.s4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: CloudySpace.s1,
                children: [
                  Text(
                    'Build 482',
                    style: CloudyType.base.copyWith(
                      fontWeight: CloudyType.w600,
                      color: p.text,
                    ),
                  ),
                  Text(
                    'Deployed to production 4 minutes ago from main.',
                    style: CloudyType.sm.copyWith(color: p.text2),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
