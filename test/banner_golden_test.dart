// The banner family: the four variants with a title, an action and the
// dismiss on a 480px column; the 358px column (a 390 viewport's page) where
// the action drops to its own row; the bleed form on a desktop viewport (32px
// gutter) and a 768 one (16px); the dismiss hovered (held past the tint
// clock) and keyboard-focused, one golden per corner. Fine pointer (macOS),
// so the 30px dismiss shows; both brightnesses, both text scales, on the page
// and card grounds.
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

Widget _banner(
  CloudyBannerVariant variant, {
  double width = 480,
  bool actions = true,
}) => SizedBox(
  width: width,
  child: CloudyBanner(
    variant: variant,
    title: 'Your card expires in 6 days',
    text: 'Runs keep going until 7 september, then queue.',
    actions: [
      if (actions)
        const CloudyButton(
          label: 'Update card',
          size: CloudyButtonSize.sm,
          onPressed: _noop,
        ),
    ],
    onDismiss: _noop,
    dismissLabel: 'Dismiss the card notice',
  ),
);

final Finder _close = find.byKey(const ValueKey('cloudyBannerClose'));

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
  // The harness's route scope takes the first Tab, so focus the dismiss's
  // own node directly; the strategy above makes it keyboard focus.
  Focus.of(tester.element(_close)).requestFocus();
  await tester.pump();
  return null;
}

void main() {
  goldenTest(
    'banner variants',
    fileName: 'banner',
    builder: () => GoldenTestGroup(
      columns: 2,
      children: [
        for (final variant in CloudyBannerVariant.values)
          ...cloudyCorners(
            namePrefix: variant.name,
            platform: TargetPlatform.macOS,
            childBuilder: () => _banner(variant),
          ),
      ],
    ),
  );

  goldenTest(
    'banner wrap at a 390 viewport',
    fileName: 'banner_wrap',
    builder: () => GoldenTestGroup(
      columns: 2,
      children: [
        ...cloudyCorners(
          namePrefix: 'wrap',
          platform: TargetPlatform.macOS,
          childBuilder: () => _banner(CloudyBannerVariant.warning, width: 358),
        ),
      ],
    ),
  );

  goldenTest(
    'banner bleed',
    fileName: 'banner_bleed',
    builder: () => GoldenTestGroup(
      columns: 2,
      children: [
        for (final viewport in [1024.0, 768.0])
          ...cloudyCorners(
            namePrefix: 'bleed ${viewport.toInt()}',
            platform: TargetPlatform.macOS,
            childBuilder: () => Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(size: Size(viewport, 800)),
                child: const SizedBox(
                  width: 560,
                  child: CloudyBanner(
                    bleed: true,
                    title: 'Scheduled maintenance tonight',
                    text: 'Deploys pause from 02:00 to 02:30 UTC.',
                    onDismiss: _noop,
                    dismissLabel: 'Dismiss the maintenance notice',
                  ),
                ),
              ),
            ),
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
          'banner close $state ${brightness.name} $scaleLabel',
          fileName: 'banner_close_${state}_${brightness.name}_$scaleLabel',
          whilePerforming: interaction,
          builder: () => GoldenTestGroup(
            children: [
              cloudyScenario(
                name: state,
                brightness: brightness,
                textScaler: scaler,
                platform: TargetPlatform.macOS,
                singleGround: true,
                childBuilder: () => _banner(
                  CloudyBannerVariant.danger,
                  width: 358,
                  actions: false,
                ),
              ),
            ],
          ),
        );
      }
    }
  }
}
