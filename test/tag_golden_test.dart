// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The tag family: every variant (the status ones with their dot), the chip
// form beside it, and the coarse chip (the desktop chip, whole) on iOS;
// then the chip's remove hovered (held past the tint clock) and keyboard
// focused, one golden per corner. Fine pointer (macOS) for every corner;
// both brightnesses, both text scales, on the page and card grounds.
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

const _variants = <(CloudyTagVariant, String, bool)>[
  (CloudyTagVariant.success, 'live', true),
  (CloudyTagVariant.warning, 'pending', true),
  (CloudyTagVariant.danger, 'failed', true),
  (CloudyTagVariant.info, 'queued', true),
  (CloudyTagVariant.standard, 'archived', false),
  (CloudyTagVariant.accent, 'frontend', false),
];

Widget _chip() => const CloudyTag(
  'live',
  variant: CloudyTagVariant.info,
  dot: true,
  onRemove: _noop,
  removeLabel: 'Remove live filter',
);

Widget _row() => Wrap(
  spacing: CloudySpace.s2,
  runSpacing: CloudySpace.s2,
  crossAxisAlignment: WrapCrossAlignment.center,
  children: [
    for (final (variant, label, dot) in _variants)
      CloudyTag(label, variant: variant, dot: dot),
    _chip(),
  ],
);

final Finder _close = find.byKey(const ValueKey('cloudyTagClose'));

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
  // The harness's route scope takes the first Tab, so focus the remove's own
  // node directly; the strategy above makes it keyboard focus.
  Focus.of(tester.element(_close)).requestFocus();
  await tester.pump();
  return null;
}

void main() {
  goldenTest(
    'tag variants and the chip',
    fileName: 'tag',
    builder: () => GoldenTestGroup(
      columns: 2,
      children: [
        ...cloudyCorners(
          namePrefix: 'tags',
          platform: TargetPlatform.macOS,
          childBuilder: () => SizedBox(width: 420, child: _row()),
        ),
        for (final brightness in Brightness.values)
          cloudyScenario(
            name: 'chip coarse ${brightness.name} 1.0x',
            brightness: brightness,
            textScaler: TextScaler.noScaling,
            platform: TargetPlatform.iOS,
            childBuilder: _chip,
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
          'tag remove $state ${brightness.name} $scaleLabel',
          fileName: 'tag_remove_${state}_${brightness.name}_$scaleLabel',
          whilePerforming: interaction,
          builder: () => GoldenTestGroup(
            children: [
              cloudyScenario(
                name: state,
                brightness: brightness,
                textScaler: scaler,
                platform: TargetPlatform.macOS,
                singleGround: true,
                childBuilder: _chip,
              ),
            ],
          ),
        );
      }
    }
  }
}
