// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A screen reader reads each family's row first to last under right-to-left
// text, as Tab and the eye do and as Chrome reads a `dir="rtl"` row in DOM
// order: in an rtl subtree of an ltr app and in a whole rtl app alike. Each
// expected order is the family's order under left-to-right text.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/bar_item.dart' show cloudyBarGlyphs;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/chart_samples.dart';
import 'helpers/glass_native.dart';
import 'helpers/rtl.dart';
import 'helpers/rtl_scenes.dart';

CloudyPagination _pager() => CloudyPagination(
  page: 2,
  pageSize: 5,
  total: 12,
  noun: 'services',
  onPageChanged: (_) {},
);

const _pagerOrder = [
  '6-10 of 12 services',
  'Previous page',
  'Page 1',
  'Page 2',
  'Page 3',
  'Next page',
];

final _families = <String, (Widget Function(), List<String>)>{
  'the pager': (_pager, _pagerOrder),
  'the filter bar': (
    () => CloudyFilterBar(
      filters: const [
        CloudyFilter(id: 'a', label: 'env: prod'),
        CloudyFilter(id: 'b', label: 'region: eu'),
      ],
      onRemove: (_) {},
      onSearchChanged: (_) {},
      searchLabel: 'Search services',
    ),
    [
      'Search services',
      'env: prod',
      'Remove env: prod filter',
      'region: eu',
      'Remove region: eu filter',
    ],
  ),
  "the drawn tab bar's items": (
    () => CloudyTabBar(
      items: const [
        CloudyTabBarItem(label: 'Home', icon: CloudyIcons.search),
        CloudyTabBarItem(label: 'Logs', icon: CloudyIcons.search),
        CloudyTabBarItem(label: 'Me', icon: CloudyIcons.search),
      ],
      selectedIndex: 0,
      onSelected: (_) {},
    ),
    ['Home', 'Logs', 'Me'],
  ),
  "the callout's text, action and close": (
    () => CloudyCallout(
      title: 'Card expires',
      body: 'Update it.',
      actions: [CloudyButton(label: 'Update card', onPressed: () {})],
      onDismiss: () {},
      dismissLabel: 'Dismiss',
    ),
    ['Card expires', 'Update it.', 'Update card', 'Dismiss'],
  ),
  'the info table': (
    readingOrderScenes['info table']!,
    ['Region', 'eu-west-1', 'Owner', 'platform'],
  ),
  "the code block's head": (
    readingOrderScenes['code block']!,
    ['main.ts', 'ts', 'const a = 1;'],
  ),
  "the log view's head": (
    readingOrderScenes['log view']!,
    ['edge-1.log', 'tail', '12:00 INFO start'],
  ),
  // A page notice's text merges into its live region, which announces it.
  "a page notice's text, action and close": (
    () => CloudyCallout(
      title: 'Card expires',
      body: 'Update it.',
      pageNotice: true,
      actions: [CloudyButton(label: 'Update card', onPressed: () {})],
      onDismiss: () {},
      dismissLabel: 'Dismiss',
    ),
    ['Card expires\nUpdate it.', 'Update card', 'Dismiss'],
  ),
  'the drawn top bar': (
    () => CloudyTopBar(
      title: 'Deploys',
      onBack: () {},
      actions: [
        CloudyBarItem(
          label: 'Search',
          icon: CloudyIcons.search,
          onPressed: () {},
        ),
        CloudyBarItem(
          label: 'Filter',
          icon: CloudyIcons.search,
          onPressed: () {},
        ),
      ],
      cta: CloudyBarItem(label: 'Save', onPressed: () {}),
    ),
    ['Back', 'Deploys', 'Search', 'Filter', 'Save'],
  ),
  "the drawn top bar after its drawer's menu": (
    () => CloudyScaffold(
      topBar: CloudyTopBar(
        title: 'Deploys',
        onBack: () {},
        actions: [
          CloudyBarItem(
            label: 'Search',
            icon: CloudyIcons.search,
            onPressed: () {},
          ),
        ],
        cta: CloudyBarItem(label: 'Save', onPressed: () {}),
      ),
      drawer: const Drawer(),
      body: const SizedBox.expand(),
    ),
    ['Menu', 'Back', 'Deploys', 'Search', 'Save'],
  ),
  "the modal's actions": (
    () => CloudyModal(
      body: const Text('Body'),
      actions: [
        CloudyButton(label: 'Cancel', onPressed: () {}),
        CloudyButton(label: 'Delete', onPressed: () {}),
      ],
    ),
    ['Body', 'Cancel', 'Delete'],
  ),
  "the data table's rows": (
    () => CloudyDataTable(
      columns: const [
        CloudyTableColumn(label: 'Service', sortKey: 's'),
        CloudyTableColumn(label: 'P50', numeric: true, sortKey: 'p'),
      ],
      rows: const [
        CloudyTableRow(key: 'a', cells: [Text('api'), Text('12')]),
      ],
      onSortChanged: (_) {},
      onSelectionChanged: (_) {},
    ),
    [
      'Select all rows on this page',
      'Service',
      'P50',
      'Select row',
      'api',
      '12',
    ],
  ),
};

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  final shapes = <String, Widget Function(Widget, {TargetPlatform? platform})>{
    'an rtl subtree of an ltr app': rtlSubtree,
    'a whole rtl app': rtlApp,
  };

  for (final MapEntry(key: shape, value: app) in shapes.entries) {
    for (final MapEntry(key: family, value: (build, order))
        in _families.entries) {
      testWidgets('a screen reader reads $family first to last in $shape', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(app(build(), platform: TargetPlatform.macOS));
        await tester.pumpAndSettle();
        expect(readOrder(tester), order);
        handle.dispose();
      });
    }

    testWidgets("a screen reader reads the chart legend's toggles first to "
        'last in $shape', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        app(chartLineSample(), platform: TargetPlatform.macOS),
      );
      await tester.pumpAndSettle();
      const legend = ['requests', 'errors'];
      expect(readOrder(tester).where(legend.contains), legend);
      handle.dispose();
    });

    testWidgets("a screen reader reads Apple's pager buttons first to last in "
        '$shape', (tester) async {
      final handle = tester.ensureSemantics();
      GlassNative(tester).install();
      await tester.runAsync(
        () => cloudyBarGlyphs([
          CloudyIcons.chevronLeft,
          CloudyIcons.chevronRight,
        ]),
      );
      await tester.pumpWidget(app(_pager()));
      await tester.pumpAndSettle();
      expect(find.byType(UiKitView), findsNWidgets(5));
      expect(readOrder(tester), _pagerOrder);
      handle.dispose();
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  }
}
