// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The Data page on a phone (a touch platform): the Services toolbar's chips
// and segmented control, the breadcrumb row and the chart card's legend draw
// at their desktop size, with no band around them; the legend sits the web's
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

Finder _in(Finder scope, Finder target) =>
    find.descendant(of: scope, matching: target, skipOffstage: false);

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
      Theme.of(tester.element(find.byType(CloudyFilterBar))).platform,
      platform,
    );
    final chips = _in(
      find.byType(CloudyFilterBar),
      find.byKey(const ValueKey('cloudyTagBody')),
    );
    expect(chips, findsWidgets);
    for (var i = 0; i < chips.evaluate().length; i++) {
      expect(tester.getSize(chips.at(i)).height, 24, reason: 'chip $i');
    }
    final services = find.ancestor(
      of: find.text('Loaded', skipOffstage: false),
      matching: find.byType(CloudySegmented, skipOffstage: false),
    );
    final track = _in(
      services,
      find.byKey(const ValueKey('cloudySegmentedTrack')),
    );
    expect(tester.getSize(track).height, closeTo(32.4, 0.01));
    expect(
      tester.getSize(find.byType(CloudyBreadcrumb)).height,
      closeTo(18.6, 0.01),
    );
  }, variant: touch);

  testWidgets("the chart card's legend sits 20 above the card's bottom on a "
      'touch platform', (tester) async {
    await _openData(tester);
    final chart = find.byType(CloudyChart, skipOffstage: false).first;
    final card = find.ancestor(
      of: chart,
      matching: find.byType(CloudyCard, skipOffstage: false),
    );
    final label = _in(chart, find.text('production'));
    await tester.ensureVisible(label);
    await _settle(tester);
    expect(
      tester.getRect(card.first).bottom - tester.getRect(label).bottom,
      closeTo(20, 0.01),
    );
  }, variant: touch);
}
