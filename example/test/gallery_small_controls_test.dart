// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The Data page on a phone (a touch platform): the Services toolbar's
// segmented control and the chart card's legend draw at one size, with no band around them; the legend sits the web's
// 20 above the card's bottom. Every expected size is the one a desktop
// platform gives the control. Both touch platforms drive the page.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/gallery.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Finder _entry(String id) => find.byKey(ValueKey(('galleryEntry', id)));

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _openData(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const GalleryApp());
  await _settle(tester);
  await tester.scrollUntilVisible(_entry('data'), 200);
  await tester.tap(_entry('data'));
  await _settle(tester);
}

void main() {
  setUp(() => CloudyGlassSupport.debugOverride(available: false));
  tearDown(CloudyGlassSupport.debugReset);

  const touch = TargetPlatformVariant({
    TargetPlatform.android,
    TargetPlatform.iOS,
  });

  testWidgets('the Services toolbar rows hold their desktop sizes on a touch '
      'platform', (tester) async {
    final platform = defaultTargetPlatform;
    await _openData(tester);
    expect(
      Theme.of(tester.element(find.byType(CloudySearchField))).platform,
      platform,
    );
    final services = find.ancestor(
      of: find.text('Loaded', skipOffstage: false),
      matching: find.byType(CloudySegmented, skipOffstage: false),
    );
    expect(tester.getSize(services).height, 36);
  }, variant: touch);
}
