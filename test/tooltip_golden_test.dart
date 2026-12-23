// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The tooltip family: a short tip above its trigger, and a long one wrapping at
// the 240px cap, flipped below a trigger at the top of its viewport. One tip is
// open at a time (keyboard focus holds it), so one golden per corner; each
// sample carries its own Overlay so the tip lands inside the capture. Fine
// pointer (macOS); both brightnesses, both text scales, on the page ground.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

void _noop() {}

Widget _sample({required String message, required Alignment trigger}) =>
    SizedBox(
      width: 320,
      height: 140,
      child: Overlay(
        initialEntries: [
          OverlayEntry(
            // Off the edge by the focus ring's reach, so the ring draws whole.
            builder: (_) => Padding(
              padding: const EdgeInsets.all(CloudySpace.s2),
              child: Align(
                alignment: trigger,
                child: CloudyTooltip(
                  message: message,
                  child: const CloudyButton(
                    label: 'Copy',
                    variant: CloudyButtonVariant.secondary,
                    onPressed: _noop,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );

Future<Future<void> Function()?> _open(WidgetTester tester) async {
  FocusManager.instance.highlightStrategy =
      FocusHighlightStrategy.alwaysTraditional;
  Focus.of(
    tester.element(
      find.descendant(
        of: find.byType(CloudyButton),
        matching: find.text('Copy'),
      ),
    ),
  ).requestFocus();
  await tester.pump();
  // Past the entrance, so the golden holds the open tip.
  await tester.pump(CloudyMotion.near + const Duration(milliseconds: 20));
  return null;
}

void main() {
  for (final (name, message, trigger) in [
    ('above', 'Copy api key', Alignment.bottomCenter),
    (
      'below',
      'Copies the api key to the clipboard so a deploy script can read it',
      Alignment.topCenter,
    ),
  ]) {
    for (final brightness in Brightness.values) {
      for (final (scaleLabel, scaler) in cloudyGoldenScales) {
        goldenTest(
          'tooltip $name ${brightness.name} $scaleLabel',
          fileName: 'tooltip_${name}_${brightness.name}_$scaleLabel',
          whilePerforming: _open,
          builder: () => GoldenTestGroup(
            children: [
              cloudyScenario(
                name: name,
                brightness: brightness,
                textScaler: scaler,
                platform: TargetPlatform.macOS,
                singleGround: true,
                childBuilder: () => _sample(message: message, trigger: trigger),
              ),
            ],
          ),
        );
      }
    }
  }
}
