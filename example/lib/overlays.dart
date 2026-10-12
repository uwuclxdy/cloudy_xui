// The overlays' screen: a plate (stripes, white or black) filling the page
// under a button that opens the modal. Shown when the launch config (see
// bars.dart: the environment plus `bars.env` in the app's temp directory)
// sets OVERLAYS=1. It picks the theme (OVERLAY_THEME dark | light), the plate
// (OVERLAY_PLATE stripes | white | black) and what opens on launch
// (OVERLAY_OPEN modal), so a simulator run can screenshot an open surface.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

/// Whether this launch shows the overlays' screen.
bool overlaysWanted(Map<String, String> config) => config['OVERLAYS'] == '1';

/// The overlays' app.
class OverlaysApp extends StatelessWidget {
  /// Constructs the app.
  const OverlaysApp({
    super.key,
    this.dark = true,
    this.plate = 'stripes',
    this.open,
  });

  /// Whether the app runs dark.
  final bool dark;

  /// The plate under the page: stripes, white or black.
  final String plate;

  /// What opens on launch: modal, or null for nothing.
  final String? open;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildCloudyTheme(
        brightness: dark ? Brightness.dark : Brightness.light,
      ),
      home: OverlaysPage(plate: plate, open: open),
    );
  }
}

/// The page: the plate, the openers and the last result.
class OverlaysPage extends StatefulWidget {
  /// Constructs the page.
  const OverlaysPage({required this.plate, super.key, this.open});

  /// The plate under the page.
  final String plate;

  /// What opens on launch.
  final String? open;

  @override
  State<OverlaysPage> createState() => _OverlaysPageState();
}

class _OverlaysPageState extends State<OverlaysPage> {
  String _result = 'none';

  @override
  void initState() {
    super.initState();
    if (widget.open == 'modal') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_openModal());
      });
    }
  }

  Future<void> _openModal() async {
    final discard = await showCloudyModal<bool>(
      context: context,
      builder: (context) => CloudyModal(
        head: const Text('Discard changes?'),
        body: const Text(
          'Your edits to the deploy settings will be lost. This cannot be '
          'undone.',
        ),
        actions: [
          CloudyButton(
            label: 'Cancel',
            variant: CloudyButtonVariant.secondary,
            onPressed: () => Navigator.pop(context, false),
          ),
          CloudyButton(
            label: 'Discard',
            variant: CloudyButtonVariant.danger,
            onPressed: () => Navigator.pop(context, true),
          ),
        ],
      ),
    );
    if (!mounted) return;
    setState(() => _result = 'modal $discard');
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return Scaffold(
      backgroundColor: p.bg,
      body: Stack(
        fit: StackFit.expand,
        children: [
          _Plate(widget.plate),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(CloudySpace.s4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: CloudySpace.s2,
                children: [
                  CloudyButton(label: 'Open modal', onPressed: _openModal),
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
        ],
      ),
    );
  }
}

/// A full-page plate the glass samples: white, black, or colour stripes.
class _Plate extends StatelessWidget {
  const _Plate(this.name);

  final String name;

  @override
  Widget build(BuildContext context) {
    return switch (name) {
      'white' => const ColoredBox(color: Color(0xFFFFFFFF)),
      'black' => const ColoredBox(color: Color(0xFF000000)),
      _ => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < 24; i++)
            Expanded(
              child: ColoredBox(
                color: i.isEven
                    ? const Color(0xFFE5484D)
                    : const Color(0xFF3E63DD),
              ),
            ),
        ],
      ),
    };
  }
}
