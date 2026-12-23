// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Every earlier crumb on a gallery page leads somewhere the gallery has: a
// trail lists only screens that exist. The root crumb goes home, the
// Navigation page's Workspace crumb goes back to the workspace's first
// section, and no crumb answers with a toast that its screen is missing.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/gallery.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _pages = [
  'data',
  'forms',
  'navigation',
  'content',
  'surfaces',
  'foundations',
];

/// Each page holding a trail, with the crumbs before its current one; a page
/// gaining a trail joins here with a case below.
const _trails = {
  'data': ['Acme'],
  'navigation': ['Acme', 'Workspace'],
};

Finder _entry(String id) => find.byKey(ValueKey(('galleryEntry', id)));

Finder _crumb(String label) => find.descendant(
  of: find.byType(CloudyBreadcrumb),
  matching: find.text(label),
);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _home(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1280, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const GalleryApp());
  await _settle(tester);
}

Future<void> _open(WidgetTester tester, String id) async {
  await tester.scrollUntilVisible(_entry(id), 200);
  await tester.tap(_entry(id));
  await _settle(tester);
}

String _trailEnd(WidgetTester tester) =>
    tester.widget<CloudyBreadcrumb>(find.byType(CloudyBreadcrumb)).items.last;

void main() {
  setUp(() => CloudyGlassSupport.debugOverride(available: false));
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets('the pages holding a trail and their earlier crumbs are the '
      'ones covered here', (tester) async {
    await _home(tester);
    final seen = <String, List<String>>{};
    for (final page in _pages) {
      await _open(tester, page);
      final trail = find.byType(CloudyBreadcrumb);
      if (trail.evaluate().isNotEmpty) {
        final items = tester.widget<CloudyBreadcrumb>(trail).items;
        seen[page] = items.sublist(0, items.length - 1);
      }
      Navigator.of(tester.element(find.byType(CloudyTopBar))).pop();
      await _settle(tester);
      if (_entry(page).evaluate().isEmpty) {
        // an open popover claimed the pop: the next back pops the page
        Navigator.of(tester.element(find.byType(CloudyTopBar))).pop();
        await _settle(tester);
      }
    }
    expect(seen, _trails);
  });

  for (final page in _trails.keys) {
    testWidgets('the $page trail root crumb goes home', (tester) async {
      await _home(tester);
      await _open(tester, page);
      expect(_entry(page), findsNothing, reason: 'on the page');
      await tester.tap(_crumb('Acme'));
      await _settle(tester);
      expect(find.byType(CloudyToast), findsNothing);
      expect(_entry(page), findsOneWidget, reason: 'home');
    });
  }

  testWidgets('the Navigation Workspace crumb goes back to Members', (
    tester,
  ) async {
    await _home(tester);
    await _open(tester, 'navigation');
    await tester.tap(
      find.descendant(
        of: find.byType(CloudyTabs),
        matching: find.text('Activity'),
      ),
    );
    await _settle(tester);
    expect(_trailEnd(tester), 'Activity');

    await tester.tap(_crumb('Workspace'));
    await _settle(tester);
    expect(find.byType(CloudyToast), findsNothing);
    expect(_trailEnd(tester), 'Members');
    expect(tester.widget<CloudyTabs>(find.byType(CloudyTabs)).selectedIndex, 0);
  });
}
