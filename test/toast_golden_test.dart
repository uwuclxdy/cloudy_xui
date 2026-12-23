// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The toast family: the four variants on the stack's 340px column; the close
// hovered (held past the tint clock) and keyboard-focused, one golden per
// corner. Fine pointer (macOS), so the 30px close shows; both brightnesses,
// both text scales, on the page and card grounds.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

void _noop() {}

Widget _toast(CloudyToastVariant variant) => SizedBox(
  width: 340,
  child: CloudyToast(
    variant: variant,
    title: 'Deploy complete',
    message: 'Production updated to v3.2.1.',
    onDismiss: _noop,
  ),
);

final Finder _close = find.byKey(const ValueKey('cloudyToastClose'));

Future<Future<void> Function()?> _hover(WidgetTester tester) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: Offset.zero);
  await mouse.moveTo(tester.getCenter(_close));
  await tester.pump();
  // Past the tint clock, so the golden holds the hover, not its first frame.
  await tester.pump(CloudyMotion.tint + const Duration(milliseconds: 20));
  return mouse.removePointer;
}

Future<Future<void> Function()?> _focus(WidgetTester tester) async {
  FocusManager.instance.highlightStrategy =
      FocusHighlightStrategy.alwaysTraditional;
  // The harness's route scope takes the first Tab, so focus the close's own
  // node directly; the strategy above makes it keyboard focus.
  Focus.of(tester.element(_close)).requestFocus();
  await tester.pump();
  return null;
}

void main() {
  goldenTest(
    'toast variants',
    fileName: 'toast',
    builder: () => GoldenTestGroup(
      columns: 2,
      children: [
        for (final variant in CloudyToastVariant.values)
          ...cloudyCorners(
            namePrefix: variant.name,
            platform: TargetPlatform.macOS,
            childBuilder: () => _toast(variant),
          ),
      ],
    ),
  );

  for (final brightness in Brightness.values) {
    for (final (scaleLabel, scaler) in cloudyGoldenScales) {
      for (final (state, interaction) in [
        ('hover', _hover),
        ('focused', _focus),
      ]) {
        goldenTest(
          'toast close $state ${brightness.name} $scaleLabel',
          fileName: 'toast_close_${state}_${brightness.name}_$scaleLabel',
          whilePerforming: interaction,
          builder: () => GoldenTestGroup(
            children: [
              cloudyScenario(
                name: state,
                brightness: brightness,
                textScaler: scaler,
                platform: TargetPlatform.macOS,
                singleGround: true,
                childBuilder: () => _toast(CloudyToastVariant.danger),
              ),
            ],
          ),
        );
      }
    }
  }
}
