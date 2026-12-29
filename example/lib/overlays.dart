// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The overlays' screen: a plate (stripes, white or black) filling the page
// under the buttons that open the modal and the sheet. Shown when the launch
// config (see bars.dart: the environment plus `bars.env` in the app's temp
// directory) sets OVERLAYS=1. It picks the theme (OVERLAY_THEME dark |
// light), the plate (OVERLAY_PLATE stripes | white | black) and what opens on
// launch (OVERLAY_OPEN modal | sheet), and for the sheet its stop
// (OVERLAY_STOP half | full: the app taps the grabber itself, a synthetic
// tap at the grabber's spot), so a simulator run can screenshot an open
// surface.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

// The room round the check screen's content, in px.
const double _pagePad = 16;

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
    this.stop = 'half',
  });

  /// Whether the app runs dark.
  final bool dark;

  /// The plate under the page: stripes, white or black.
  final String plate;

  /// What opens on launch: modal or sheet, or null for nothing.
  final String? open;

  /// The sheet's stop on launch: half or full.
  final String stop;

  @override
  Widget build(BuildContext context) {
    return CloudyThemeBuilder(
      brightness: dark ? Brightness.dark : Brightness.light,
      builder: (context, theme) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme,
        home: OverlaysPage(plate: plate, open: open, stop: stop),
      ),
    );
  }
}

/// The page: the plate, the openers and the last result.
class OverlaysPage extends StatefulWidget {
  /// Constructs the page.
  const OverlaysPage({
    required this.plate,
    super.key,
    this.open,
    this.stop = 'half',
  });

  /// The plate under the page.
  final String plate;

  /// What opens on launch.
  final String? open;

  /// The sheet's stop on launch.
  final String stop;

  @override
  State<OverlaysPage> createState() => _OverlaysPageState();
}

class _OverlaysPageState extends State<OverlaysPage> {
  String _result = 'none';

  @override
  void initState() {
    super.initState();
    final open = switch (widget.open) {
      'modal' => _openModal,
      'sheet' => _openSheet,
      _ => null,
    };
    if (open != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(open());
      });
    }
    if (widget.open == 'sheet' && widget.stop == 'full') {
      unawaited(Future<void>.delayed(const Duration(seconds: 1), _tapGrabber));
    }
  }

  /// Taps the open sheet's grabber where it sits at the half stop: the
  /// sheet's top stands 8 plus 0.5556 of the full stop's height (the window
  /// under the safe area) above the bottom, the grabber's bar 8 below it.
  void _tapGrabber() {
    if (!mounted) return;
    final media = MediaQuery.of(context);
    final full = media.size.height - media.padding.top;
    final top = media.size.height - 8 - 0.5556 * full;
    final at = Offset(media.size.width / 2, top + 8);
    final viewId = View.of(context).viewId;
    for (final event in [
      PointerDownEvent(viewId: viewId, pointer: 0x7E57, position: at),
      PointerUpEvent(viewId: viewId, pointer: 0x7E57, position: at),
    ]) {
      GestureBinding.instance.handlePointerEvent(event);
    }
  }

  Future<void> _openSheet() async {
    final picked = await showCloudySheet<String>(
      context: context,
      builder: (context, scrollController) =>
          _SheetRows(controller: scrollController),
    );
    if (!mounted) return;
    setState(() => _result = 'sheet $picked');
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
            icon: CloudyIcons.trash,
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
          Plate(widget.plate),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(_pagePad),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: CloudySpace.between,
                children: [
                  CloudyButton(label: 'Open modal', onPressed: _openModal),
                  CloudyButton(label: 'Open sheet', onPressed: _openSheet),
                  CloudyButton(
                    label: 'Open page',
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(builder: (_) => const _Page()),
                    ),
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

/// The sheet's content: a head line and rows that pick, in a list wired to
/// the sheet's controller.
class _SheetRows extends StatelessWidget {
  const _SheetRows({required this.controller});

  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return ListView(
      controller: controller,
      padding: const EdgeInsets.symmetric(horizontal: CloudySpace.text),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: CloudySpace.part),
          child: Text(
            'Share deployment',
            style: CloudyType.name.copyWith(color: p.text),
          ),
        ),
        for (var i = 1; i <= 30; i++)
          SizedBox(
            height: CloudyControls.row,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.pop(context, 'target $i'),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Target $i',
                  style: CloudyType.row.copyWith(color: p.text2),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// A full-page plate the glass samples: white, black, or colour stripes.
class Plate extends StatelessWidget {
  /// Constructs the plate named stripes, white or black.
  const Plate(this.name, {super.key});

  /// The plate's name: stripes, white or black.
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

/// A plain page route over the overlays page, for the platform's page
/// transition (on Android, the predictive back gesture).
class _Page extends StatelessWidget {
  const _Page();

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return Scaffold(
      backgroundColor: p.surface1,
      body: Center(
        child: Text(
          'A page',
          style: CloudyType.reading.copyWith(color: p.text),
        ),
      ),
    );
  }
}
