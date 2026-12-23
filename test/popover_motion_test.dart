// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyPopover's own entrance (components.css `.popover`: popover-in over
// --dur-near on --ease-out, from 4px up at 0.98), played on any mount through
// any portal controller, the reduced-motion form, and the report a plain
// controller's hide earns by cutting the exit.
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/os_flags.dart';
import 'helpers/pose.dart';
import 'helpers/spring_oracle.dart';

const _start = {'opacity': 0.0, 'dy': -4.0, 'scale': 0.98};
const _rest = {'opacity': 1.0, 'dy': 0.0, 'scale': 1.0};

const _cut =
    'CloudyPopover hidden in the frame its portal hid.\n'
    'OverlayPortalController.hide() unmounts the overlay child at once, so '
    "the popover's exit never plays: give its OverlayPortal a "
    'CloudyPopoverController, whose hide() plays the exit before it hides.';

Finder _part(String key) => find.descendant(
  of: find.byType(CloudyPopover),
  matching: find.byKey(ValueKey(key)),
);

Map<String, double> _pose(WidgetTester tester) {
  expect(_part('cloudyPanelOpacity'), findsOneWidget);
  return {
    'opacity': tester.widget<Opacity>(_part('cloudyPanelOpacity')).opacity,
    'dy': tester
        .widget<Transform>(_part('cloudyPanelTranslate'))
        .transform
        .getTranslation()
        .y,
    'scale': tester
        .widget<Transform>(_part('cloudyPanelScale'))
        .transform
        .storage[0],
  };
}

Widget _portal(OverlayPortalController portal) => OverlayPortal(
  controller: portal,
  overlayChildBuilder: (context) => const Positioned(
    left: 16,
    top: 64,
    width: 200,
    child: CloudyPopover(child: SizedBox(height: 80)),
  ),
  child: const SizedBox.expand(),
);

Widget _app(
  Widget home, {
  TargetPlatform platform = TargetPlatform.macOS,
  bool reduce = false,
  GlobalKey<NavigatorState>? navigator,
}) => MaterialApp(
  navigatorKey: navigator,
  theme: buildCloudyTheme().copyWith(platform: platform),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
    child: child!,
  ),
  home: home,
);

void main() {
  setUp(() => CloudyGlassSupport.debugOverride(available: false));
  tearDown(CloudyGlassSupport.debugReset);

  for (final platform in [TargetPlatform.macOS, TargetPlatform.android]) {
    testWidgets('show() plays popover-in from 4px up at 0.98 to rest '
        '(${platform.name})', (tester) async {
      final portal = OverlayPortalController();
      await tester.pumpWidget(_app(_portal(portal), platform: platform));
      portal.show();
      await tester.pump();
      expectSamePose(_pose(tester), _start, when: 'on the first frame');
      await tester.pump();
      await expectPoseRun(
        tester,
        () => _pose(tester),
        from: _start,
        to: _rest,
        share: entranceShare(platform),
        phase: 'entrance',
        steps: const [16, 38, 53, 53],
      );
      await tester.pumpAndSettle();
      expectSamePose(_pose(tester), _rest, when: 'settled');
    });
  }

  for (final os in [false, true]) {
    testWidgets('reduced motion keeps the fade on the standard curve and '
        'drops the move${os ? ' (the OS flag)' : ''}', (tester) async {
      if (os) osRemoveAnimations(tester);
      final portal = OverlayPortalController();
      await tester.pumpWidget(_app(_portal(portal), reduce: true));
      portal.show();
      await tester.pump();
      await tester.pump();
      const still = {'opacity': 0.0, 'dy': 0.0, 'scale': 1.0};
      expectSamePose(_pose(tester), still, when: 'on the first tick');
      await expectPoseRun(
        tester,
        () => _pose(tester),
        from: still,
        to: _rest,
        share: (key, elapsed) => webStandard.transform(
          math.min(
            1,
            elapsed.inMicroseconds /
                const Duration(milliseconds: 180).inMicroseconds,
          ),
        ),
        phase: 'reduced entrance',
      );
    });
  }

  group('the cut-exit report', () {
    testWidgets("a plain controller's hide() names the fix", (tester) async {
      final portal = OverlayPortalController();
      await tester.pumpWidget(_app(_portal(portal)));
      portal.show();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      portal.hide();
      await tester.pump();
      expect(find.byType(CloudyPopover), findsNothing);
      final error = tester.takeException();
      expect(error, isA<FlutterError>());
      expect(error.toString(), _cut);
    });

    testWidgets('a labelled plain controller hides under its label and '
        'still reports', (tester) async {
      final portal = OverlayPortalController(debugLabel: 'tip DETACHED');
      await tester.pumpWidget(_app(_portal(portal)));
      portal.show();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      portal.hide();
      await tester.pump();
      expect(find.byType(CloudyPopover), findsNothing);
      final error = tester.takeException();
      expect(error, isA<FlutterError>());
      expect(error.toString(), _cut);
    });

    Future<(ValueNotifier<OverlayPortalController>, ValueNotifier<bool>)>
    swapRig(WidgetTester tester, OverlayPortalController first) async {
      final controllers = ValueNotifier<OverlayPortalController>(first);
      final mounted = ValueNotifier(true);
      addTearDown(controllers.dispose);
      addTearDown(mounted.dispose);
      await tester.pumpWidget(
        _app(
          ValueListenableBuilder<bool>(
            valueListenable: mounted,
            builder: (context, on, _) => on
                ? ValueListenableBuilder<OverlayPortalController>(
                    valueListenable: controllers,
                    builder: (context, controller, _) => _portal(controller),
                  )
                : const SizedBox.expand(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CloudyPopover), findsOneWidget);
      return (controllers, mounted);
    }

    Future<void> expectCut(WidgetTester tester) async {
      expect(find.byType(CloudyPopover), findsNothing);
      final error = tester.takeException();
      expect(error, isA<FlutterError>());
      expect(error.toString(), _cut);
    }

    testWidgets('a swap to a plain controller reports the plain hide', (
      tester,
    ) async {
      final (controllers, _) = await swapRig(
        tester,
        CloudyPopoverController()..show(),
      );
      final plain = OverlayPortalController();
      controllers.value = plain;
      await tester.pump();
      plain.hide();
      await tester.pump();
      await expectCut(tester);
    });

    testWidgets('a swap between plain controllers reports the new one '
        'hiding', (tester) async {
      final (controllers, _) = await swapRig(
        tester,
        OverlayPortalController()..show(),
      );
      final second = OverlayPortalController();
      controllers.value = second;
      await tester.pump();
      second.hide();
      await tester.pump();
      await expectCut(tester);
    });

    testWidgets('a route pop on a platform without the claim takes the shown '
        'popover with no report', (tester) async {
      // The override resets inside the body: the binding's foundation-variable
      // invariant runs before the tear-downs.
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      try {
        final navigator = GlobalKey<NavigatorState>();
        final portal = OverlayPortalController()..show();
        await tester.pumpWidget(
          _app(const SizedBox.expand(), navigator: navigator),
        );
        navigator.currentState!.push(
          MaterialPageRoute<void>(builder: (context) => _portal(portal)),
        );
        await tester.pumpAndSettle();
        expect(find.byType(CloudyPopover), findsOneWidget);
        navigator.currentState!.pop();
        await tester.pumpAndSettle();
        expect(find.byType(CloudyPopover), findsNothing);
        expect(tester.takeException(), isNull);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    testWidgets('a portal leaving the tree takes its popover with no report', (
      tester,
    ) async {
      final portal = OverlayPortalController()..show();
      final mounted = ValueNotifier(true);
      addTearDown(mounted.dispose);
      await tester.pumpWidget(
        _app(
          ValueListenableBuilder<bool>(
            valueListenable: mounted,
            builder: (context, on, _) =>
                on ? _portal(portal) : const SizedBox.expand(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CloudyPopover), findsOneWidget);
      mounted.value = false;
      await tester.pump();
      expect(find.byType(CloudyPopover), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a controller swap before a portal leaves the tree reports '
        'nothing', (tester) async {
      final shown = OverlayPortalController()..show();
      final swapped = OverlayPortalController();
      final controllers = ValueNotifier<OverlayPortalController>(shown);
      final mounted = ValueNotifier(true);
      addTearDown(controllers.dispose);
      addTearDown(mounted.dispose);
      await tester.pumpWidget(
        _app(
          ValueListenableBuilder<bool>(
            valueListenable: mounted,
            builder: (context, on, _) => on
                ? ValueListenableBuilder<OverlayPortalController>(
                    valueListenable: controllers,
                    builder: (context, controller, _) => _portal(controller),
                  )
                : const SizedBox.expand(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CloudyPopover), findsOneWidget);
      controllers.value = swapped;
      await tester.pump();
      // The swap alone never drops the child, and the const overlay child
      // never rebuilds the popover onto the new controller: the removal
      // reads a controller nobody hid through.
      expect(find.byType(CloudyPopover), findsOneWidget);
      mounted.value = false;
      await tester.pump();
      expect(find.byType(CloudyPopover), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
