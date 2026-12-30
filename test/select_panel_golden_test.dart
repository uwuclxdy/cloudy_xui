// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySelect open over its trigger: the picked option on its tile, one that
// cannot be used. The panel paints in an Overlay, so the sample carries its
// own.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

const List<CloudySelectOption<String>> _options = [
  CloudySelectOption(value: 'Production', label: 'Production'),
  CloudySelectOption(
    value: 'Staging',
    label: 'Staging',
    note: 'A copy, a day old',
  ),
  CloudySelectOption(
    value: 'Development',
    label: 'Development',
    enabled: false,
  ),
  CloudySelectOption(value: 'Local', label: 'Local'),
];

class _Sample extends StatelessWidget {
  /// Constructs one select in its own overlay.
  // ignore: unnecessary_type_name_in_constructor
  const _Sample();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 260,
      height: 260,
      child: Overlay(
        initialEntries: [
          OverlayEntry(
            builder: (context) => Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.all(CloudySpace.inset),
                child: CloudySelect<String>(
                  value: 'Production',
                  options: _options,
                  onChanged: (_) {},
                  autofocus: true,
                  semanticLabel: 'Environment',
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
  for (final brightness in Brightness.values) {
    goldenTest(
      'select, open, ${brightness.name}',
      fileName: 'select_panel_open_${brightness.name}',
      whilePerforming: (tester) async {
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        return null;
      },
      builder: () => GoldenTestGroup(
        children: [
          cloudyScenario(
            name: brightness.name,
            brightness: brightness,
            textScaler: TextScaler.noScaling,
            platform: TargetPlatform.macOS,
            singleGround: true,
            childBuilder: () => const _Sample(),
          ),
        ],
      ),
    );
  }
}
