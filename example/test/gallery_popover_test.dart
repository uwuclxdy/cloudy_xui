// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The gallery's two popovers, "Build 4812" on the surfaces page and the
// filter tip on the data page, each entering and leaving on the web's
// popover motion: opacity on --ease-out over --dur-near in, on --ease over
// --dur-out-near out.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/gallery.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The web's `--ease-out` and `--ease`, written from tokens.css.
const _easeOut = Cubic(0.16, 1, 0.3, 1);
const _ease = Cubic(0.2, 0, 0, 1);

Finder _entry(String id) => find.byKey(ValueKey(('galleryEntry', id)));

Finder _panel(String line) => find.ancestor(
  of: find.text(line),
  matching: find.byKey(const ValueKey('cloudyPanelOpacity')),
);

double _opacity(WidgetTester tester, String line) =>
    tester.widget<Opacity>(_panel(line)).opacity;

/// A fixed window: a page may hold a running spinner, which never settles.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// [height] in physical px: the data page's filter bar sits past 932 logical
/// px, so its tip needs a taller view to take a tap.
Future<void> _home(WidgetTester tester, {double height = 2796}) async {
  tester.view.physicalSize = Size(1290, height);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const GalleryApp());
  await _settle(tester);
}

/// Half the exit on --ease, then the panel gone at its end.
Future<void> _expectExit(WidgetTester tester, String line) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 54));
  expect(_opacity(tester, line), closeTo(1 - _ease.transform(0.5), 1e-6));
  await _settle(tester);
  expect(find.text(line), findsNothing);
}

void main() {
  setUp(() => CloudyGlassSupport.debugOverride(available: false));
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets('"Build 4812" fades in and out on the popover motion', (
    tester,
  ) async {
    const line = 'Deployed to production 4 minutes ago from main.';
    await _home(tester);
    await tester.scrollUntilVisible(_entry('surfaces'), 200);
    await tester.tap(_entry('surfaces'));
    await _settle(tester);
    final trigger = find.widgetWithText(CloudyButton, 'Build 4812');
    await tester.scrollUntilVisible(trigger, 200);
    await tester.tap(trigger);
    await tester.pump();
    expect(_opacity(tester, line), 0);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    expect(_opacity(tester, line), closeTo(_easeOut.transform(0.5), 1e-6));
    await _settle(tester);
    expect(_opacity(tester, line), 1);
    await tester.tap(trigger);
    await _expectExit(tester, line);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the filter tip fades in on the page and out on "Got it", '
      'scaling from its top-end corner', (tester) async {
    const line = 'Filters follow you';
    await _home(tester, height: 6000);
    await tester.scrollUntilVisible(_entry('data'), 200);
    await tester.tap(_entry('data'));
    var frames = 0;
    while (find.text(line).evaluate().isEmpty && frames++ < 20) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(_opacity(tester, line), 0, reason: 'its first frame');
    await _settle(tester);
    expect(_opacity(tester, line), 1);
    final scale = tester.widget<Transform>(
      find.ancestor(
        of: find.text(line),
        matching: find.byKey(const ValueKey('cloudyPanelScale')),
      ),
    );
    expect(scale.alignment, AlignmentDirectional.topEnd);
    await tester.tap(find.widgetWithText(CloudyButton, 'Got it'));
    await _expectExit(tester, line);
    expect(tester.takeException(), isNull);
  });

  testWidgets('"Build 4812" closes on Android back at its trigger on the '
      'exit clock; the next back pops the page', (tester) async {
    const line = 'Deployed to production 4 minutes ago from main.';
    await _home(tester);
    await tester.scrollUntilVisible(_entry('surfaces'), 200);
    await tester.tap(_entry('surfaces'));
    await _settle(tester);
    final trigger = find.widgetWithText(CloudyButton, 'Build 4812');
    await tester.scrollUntilVisible(trigger, 200);
    await tester.tap(trigger);
    await _settle(tester);
    final at = tester.getRect(_panel(line));
    await tester.binding.handlePopRoute();
    await tester.pump();
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      final r = tester.getRect(_panel(line));
      expect(
        r.left,
        closeTo(at.left, 1),
        reason: 'frame $i: the corner the exit scales about holds',
      );
      expect(
        r.top,
        allOf(
          greaterThanOrEqualTo(at.top - 4.01),
          lessThanOrEqualTo(at.top + 0.01),
        ),
        reason: 'frame $i: only the exit move moves it',
      );
      if (i == 2 || i == 5) {
        expect(
          _opacity(tester, line),
          closeTo(1 - _ease.transform((i + 1) * 16 / 108), 1e-6),
          reason: 'frame $i: the exit clock',
        );
      }
    }
    await _settle(tester);
    expect(find.text(line), findsNothing);
    expect(trigger, findsOneWidget, reason: 'the page stayed');
    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(trigger, findsNothing, reason: 'the next back pops the page');
    expect(tester.takeException(), isNull);
  });

  testWidgets('the filter tip closes on Android back at its trigger (the '
      'end edge holds); the next back pops the page', (tester) async {
    const line = 'Filters follow you';
    await _home(tester, height: 6000);
    await tester.scrollUntilVisible(_entry('data'), 200);
    await tester.tap(_entry('data'));
    var frames = 0;
    while (find.text(line).evaluate().isEmpty && frames++ < 20) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(_opacity(tester, line), 0, reason: 'its first frame');
    await _settle(tester);
    final at = tester.getRect(_panel(line));
    await tester.binding.handlePopRoute();
    await tester.pump();
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      final r = tester.getRect(_panel(line));
      expect(
        r.right,
        closeTo(at.right, 1),
        reason: 'frame $i: the end edge the tip scales about holds',
      );
      expect(
        r.top,
        allOf(
          greaterThanOrEqualTo(at.top - 4.01),
          lessThanOrEqualTo(at.top + 0.01),
        ),
        reason: 'frame $i: only the exit move moves it',
      );
      if (i == 2 || i == 5) {
        expect(
          _opacity(tester, line),
          closeTo(1 - _ease.transform((i + 1) * 16 / 108), 1e-6),
          reason: 'frame $i: the exit clock',
        );
      }
    }
    await _settle(tester);
    expect(find.text(line), findsNothing);
    expect(
      find.bySemanticsLabel('About filters'),
      findsOneWidget,
      reason: 'the page stayed',
    );
    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(
      find.bySemanticsLabel('About filters'),
      findsNothing,
      reason: 'the next back pops the page',
    );
    expect(tester.takeException(), isNull);
  });
}
