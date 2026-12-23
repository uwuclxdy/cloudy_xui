// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyMenu off glass (tonal), on a fine pointer: open at rest under its
// anchor (rows, a divider, a danger row, an inert row), then a
// keyboard-focused row (the hover band plus the inset accent ring) and a
// keyboard-focused danger row (its own tint). Focus is one widget at a time,
// so each focused state is its own golden per corner. The open menu paints in
// an Overlay, so each sample carries its own.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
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

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 260,
      height: 250,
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
                    label: 'Actions',
                    autofocus: !widget.open,
                    onPressed: () => setState(() => _open = !_open),
                  ),
                  items: [
                    CloudyMenuItem(
                      label: 'Rename',
                      icon: CloudyIcons.edit,
                      onPressed: () {},
                    ),
                    CloudyMenuItem(
                      label: 'Duplicate',
                      icon: CloudyIcons.copy,
                      onPressed: () {},
                    ),
                    const CloudyMenuDivider(),
                    CloudyMenuItem(
                      label: 'Delete',
                      icon: CloudyIcons.trash,
                      danger: true,
                      onPressed: () {},
                    ),
                    const CloudyMenuItem(label: 'Archive'),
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

Future<void> Function(WidgetTester) _press(LogicalKeyboardKey key) =>
    (tester) async {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    };

void main() {
  goldenTest(
    'menu, tonal, open',
    fileName: 'menu_tonal',
    builder: () => GoldenTestGroup(
      columns: 2,
      children: [
        for (final brightness in Brightness.values)
          for (final (label, scaler) in cloudyGoldenScales)
            cloudyScenario(
              name: 'open ${brightness.name} $label',
              brightness: brightness,
              textScaler: scaler,
              platform: TargetPlatform.macOS,
              singleGround: true,
              childBuilder: () => const _Sample(open: true),
            ),
      ],
    ),
  );
  for (final brightness in Brightness.values) {
    for (final (scaleLabel, scaler) in cloudyGoldenScales) {
      final corner = '${brightness.name}_$scaleLabel';
      for (final (state, key) in [
        ('focused', LogicalKeyboardKey.arrowDown),
        ('danger_focused', LogicalKeyboardKey.arrowUp),
      ]) {
        goldenTest(
          'menu $state $corner',
          fileName: 'menu_${state}_$corner',
          whilePerforming: (tester) async {
            await _press(key)(tester);
            return null;
          },
          builder: () => GoldenTestGroup(
            children: [
              cloudyScenario(
                name: '$state $corner',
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
}
