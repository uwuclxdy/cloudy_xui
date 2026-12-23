// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The CloudySelect panel (`.select-menu`) open under its trigger, on a fine
// pointer (macOS): the picked row's accent band, a disabled row, the open
// edge on the trigger's three sides and the panel's; then a keyboard-active
// row (the hover band) and a panel opened upward where the window has no room
// below. One select is open at a time, so each state is its own golden per
// corner, and the panel paints in an Overlay, so each sample carries its own.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

const List<CloudySelectOption<String>> _options = [
  CloudySelectOption(value: 'Production', label: 'Production'),
  CloudySelectOption(value: 'Staging', label: 'Staging'),
  CloudySelectOption(
    value: 'Development',
    label: 'Development',
    enabled: false,
  ),
  CloudySelectOption(value: 'Local', label: 'Local'),
];

class _Sample extends StatelessWidget {
  /// Constructs one select in its own overlay, at the top or the bottom.
  // ignore: unnecessary_type_name_in_constructor
  const _Sample({this.bottom = false, this.invalid = false});

  final bool bottom;
  final bool invalid;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 260,
      height: 260,
      child: Overlay(
        initialEntries: [
          OverlayEntry(
            builder: (context) => Align(
              alignment: bottom ? Alignment.bottomLeft : Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.all(CloudySpace.s3),
                child: CloudySelect<String>(
                  value: 'Production',
                  options: _options,
                  onChanged: (_) {},
                  invalid: invalid,
                  autofocus: true,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> Function(WidgetTester) _keys(List<LogicalKeyboardKey> keys) =>
    (tester) async {
      for (final key in keys) {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
      }
    };

void main() {
  for (final brightness in Brightness.values) {
    for (final (scaleLabel, scaler) in cloudyGoldenScales) {
      final corner = '${brightness.name}_$scaleLabel';
      for (final (state, sample, keys) in [
        ('open', const _Sample(), [LogicalKeyboardKey.enter]),
        (
          'active',
          const _Sample(),
          [LogicalKeyboardKey.enter, LogicalKeyboardKey.arrowDown],
        ),
        ('up', const _Sample(bottom: true), [LogicalKeyboardKey.enter]),
        ('invalid', const _Sample(invalid: true), [LogicalKeyboardKey.enter]),
      ]) {
        goldenTest(
          'select panel $state $corner',
          fileName: 'select_panel_${state}_$corner',
          whilePerforming: (tester) async {
            await _keys(keys)(tester);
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
                childBuilder: () => sample,
              ),
            ],
          ),
        );
      }
    }
  }
}
