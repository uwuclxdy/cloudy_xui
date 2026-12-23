// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// One navigation set per screen: the gallery's Navigation page carries no
// side rail beside its tab bar and in-page tabs, at any width. Its
// `CloudyNavRail` opens from a drawer instead, through the top bar's "Menu"
// button, and holds only sections nothing else on the page reaches.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/gallery.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A fixed settle window: a page may hold a running spinner.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _openNavigation(WidgetTester tester, Size window) async {
  tester.view.physicalSize = window;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const GalleryApp());
  await _settle(tester);
  final entry = find.byKey(const ValueKey(('galleryEntry', 'navigation')));
  await tester.scrollUntilVisible(entry, 200);
  await tester.tap(entry);
  await _settle(tester);
}

List<String> _railLabels(WidgetTester tester) => [
  for (final group
      in tester.widget<CloudyNavRail>(find.byType(CloudyNavRail)).groups)
    for (final item in group.items) item.label,
];

void main() {
  for (final window in [const Size(390, 844), const Size(1280, 900)]) {
    testWidgets('at ${window.width.toInt()} wide no rail sits beside the '
        'tab bar', (tester) async {
      await _openNavigation(tester, window);
      expect(find.byType(CloudyTabBar), findsOneWidget);
      expect(find.byType(CloudyNavRail), findsNothing);
    });

    testWidgets('at ${window.width.toInt()} wide the menu opens a rail of '
        'sections nothing else reaches', (tester) async {
      await _openNavigation(tester, window);
      final elsewhere = {
        for (final item
            in tester.widget<CloudyTabBar>(find.byType(CloudyTabBar)).items)
          item.label,
        for (final tabs in tester.widgetList<CloudyTabs>(
          find.byType(CloudyTabs),
        ))
          for (final tab in tabs.tabs) tab.label,
      };
      expect(elsewhere, isNotEmpty);

      await tester.tap(find.bySemanticsLabel('Menu'));
      await _settle(tester);
      expect(find.byType(CloudyNavRail), findsOneWidget);
      final rail = _railLabels(tester);
      expect(rail, isNotEmpty);
      expect(
        rail.toSet().intersection(elsewhere),
        isEmpty,
        reason: 'rail $rail repeats a link the page already has',
      );
    });
  }
}
