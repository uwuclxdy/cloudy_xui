// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The gallery's two popovers, "Build 4812" on the surfaces page and the
// filter tip on the data page: each goes back into the corner at its trigger,
// on its button and on Android back.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/gallery.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Finder _entry(String id) => find.byKey(ValueKey(('galleryEntry', id)));

/// A fixed window: a page may hold a running spinner, which never settles.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// [height] in physical px: the data page's search sits past 932 logical
/// px, so its tip needs a taller view to take a tap.
Future<void> _home(WidgetTester tester, {double height = 2796}) async {
  tester.view.physicalSize = Size(1290, height);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const GalleryApp());
  await _settle(tester);
}

/// The panel folding up toward its trigger, its words standing where they stood
/// meanwhile, then gone.
Future<void> _expectExit(WidgetTester tester, String line) async {
  final at = tester.getTopLeft(find.text(line));
  await tester.pump(const Duration(milliseconds: 60));
  final now = tester.getTopLeft(find.text(line));
  expect(now.dx, closeTo(at.dx, 0.01));
  expect(now.dy, closeTo(at.dy, 0.01));
  await _settle(tester);
  expect(find.text(line), findsNothing);
}

void main() {
  setUp(() => CloudyGlassSupport.debugOverride(available: false));
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets('"Build 4812" goes back into its start corner on its button and '
      'on back; the next back pops the page', (tester) async {
    const line = 'Deployed to production 4 minutes ago from main.';
    await _home(tester);
    await tester.scrollUntilVisible(_entry('surfaces'), 200);
    await tester.tap(_entry('surfaces'));
    await _settle(tester);
    final trigger = find.widgetWithText(CloudyButton, 'Build 4812');
    await tester.scrollUntilVisible(trigger, 200);
    for (final close in [
      () => tester.tap(trigger),
      tester.binding.handlePopRoute,
    ]) {
      await tester.tap(trigger);
      await _settle(tester);
      await close();
      await tester.pump();
      await _expectExit(tester, line);
    }
    expect(trigger, findsOneWidget, reason: 'the page stayed');
    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(trigger, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the filter tip goes back into its end corner on back; the next '
      'back pops the page', (tester) async {
    const line = 'Filters follow you';
    await _home(tester, height: 6000);
    await tester.scrollUntilVisible(_entry('data'), 200);
    await tester.tap(_entry('data'));
    await _settle(tester);
    expect(find.text(line), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pump();
    await _expectExit(tester, line);
    final about = find.bySemanticsLabel('About filters');
    expect(about, findsOneWidget, reason: 'the page stayed');
    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(about, findsNothing);
    expect(tester.takeException(), isNull);
  });
}
