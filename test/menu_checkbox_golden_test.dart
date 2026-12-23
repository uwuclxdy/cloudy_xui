// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyMenu's checkbox rows off glass (tonal): open at rest (a ticked and
// an unticked row, an inert ticked and an inert unticked row, a divider and a
// plain row) on a fine pointer at both scales and on a coarse pointer, then
// the keyboard-focused ticked row (the hover band plus the inset accent
// ring), one golden per corner as focus is one widget at a time. Both
// brightnesses, on the page and card grounds; the open menu paints in an
// Overlay, so each sample carries its own.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

class _Sample extends StatefulWidget {
  /// Constructs one menu in its own overlay.
  // ignore: unnecessary_type_name_in_constructor
  const _Sample({required this.open});

  final bool open;

  @override
  State<_Sample> createState() => _SampleState();
}

class _SampleState extends State<_Sample> {
  late bool _open = widget.open;
  final Set<String> _ticked = {'live'};

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 260,
      height: 330,
      child: Overlay(
        initialEntries: [
          OverlayEntry(
            builder: (context) => Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.all(CloudySpace.s3),
                child: CloudyMenu(
                  open: _open,
                  onOpenChanged: (open) => setState(() => _open = open),
                  anchor: CloudyButton(
                    label: 'Status',
                    autofocus: !widget.open,
                    onPressed: () => setState(() => _open = !_open),
                  ),
                  items: [
                    for (final o in const ['live', 'pending'])
                      CloudyMenuItem(
                        label: o,
                        checked: _ticked.contains(o),
                        onToggled: (on) => setState(
                          () => on ? _ticked.add(o) : _ticked.remove(o),
                        ),
                      ),
                    const CloudyMenuItem(label: 'archived', checked: true),
                    const CloudyMenuItem(label: 'failed', checked: false),
                    const CloudyMenuDivider(),
                    CloudyMenuItem(label: 'Clear all', onPressed: () {}),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

void main() {
  goldenTest(
    'menu, checkbox rows, open',
    fileName: 'menu_checkbox',
    builder: () => GoldenTestGroup(
      columns: 2,
      children: [
        ...cloudyCorners(
          namePrefix: 'fine',
          platform: TargetPlatform.macOS,
          childBuilder: () => const _Sample(open: true),
        ),
        for (final brightness in Brightness.values)
          cloudyScenario(
            name: 'coarse ${brightness.name} 1.0x',
            brightness: brightness,
            textScaler: TextScaler.noScaling,
            platform: TargetPlatform.iOS,
            childBuilder: () => const _Sample(open: true),
          ),
      ],
    ),
  );
  for (final brightness in Brightness.values) {
    for (final (scaleLabel, scaler) in cloudyGoldenScales) {
      final corner = '${brightness.name}_$scaleLabel';
      goldenTest(
        'menu checkbox focused $corner',
        fileName: 'menu_checkbox_focused_$corner',
        whilePerforming: (tester) async {
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          await tester.pumpAndSettle();
          return null;
        },
        builder: () => GoldenTestGroup(
          children: [
            cloudyScenario(
              name: 'focused $corner',
              brightness: brightness,
              textScaler: scaler,
              platform: TargetPlatform.macOS,
              singleGround: true,
              childBuilder: () => const _Sample(open: false),
            ),
          ],
        ),
      );
    }
  }
}
