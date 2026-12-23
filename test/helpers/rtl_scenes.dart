// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'chart_samples.dart';

/// One scene per site that orders its row by the ambient text direction (and
/// the plain callouts around them), drawn on a desktop platform. The keys
/// name the fixture rows in `test/fixtures/ltr_reading_order.json`.
final Map<String, Widget Function()> readingOrderScenes = {
  'tabs': () => CloudyTabs(
    tabs: const [
      CloudyTab('Overview'),
      CloudyTab('Activity', badge: '3'),
      CloudyTab('Settings'),
    ],
    selectedIndex: 0,
    onSelected: (_) {},
  ),
  'segmented': _segmented,
  'pager': _pager,
  'labelled pager': () => CloudyPagination(
    page: 2,
    pageSize: 5,
    total: 12,
    noun: 'services',
    onPageChanged: (_) {},
    semanticLabel: 'Pages',
  ),
  'filter bar': () => CloudyFilterBar(
    filters: const [
      CloudyFilter(id: 'a', label: 'env: prod'),
      CloudyFilter(id: 'b', label: 'region: eu'),
    ],
    onRemove: (_) {},
    onSearchChanged: (_) {},
    searchLabel: 'Search services',
  ),
  'tab bar': () => CloudyTabBar(
    items: const [
      CloudyTabBarItem(label: 'Home', icon: CloudyIcons.search),
      CloudyTabBarItem(label: 'Logs', icon: CloudyIcons.search, badge: '2'),
      CloudyTabBarItem(label: 'Me', icon: CloudyIcons.search),
    ],
    selectedIndex: 0,
    onSelected: (_) {},
  ),
  'callout with actions': () => CloudyCallout(
    title: 'Card expires',
    body: 'Update it.',
    actions: [CloudyButton(label: 'Update card', onPressed: () {})],
    onDismiss: () {},
    dismissLabel: 'Dismiss',
  ),
  'callout with a close only': () => CloudyCallout(
    title: 'Saved',
    body: 'All set.',
    onDismiss: () {},
    dismissLabel: 'Dismiss',
  ),
  'text-only callout': () =>
      const CloudyCallout(title: 'Heads up', body: 'Read me.'),
  'page notice': () => CloudyCallout(
    title: 'Card expires',
    body: 'Update it.',
    pageNotice: true,
    actions: [CloudyButton(label: 'Update card', onPressed: () {})],
    onDismiss: () {},
    dismissLabel: 'Dismiss',
  ),
  'chart error': () => const CloudyChart(
    semanticLabel: 'Requests served',
    xLabels: chartDays,
    yAxis: chartAxis,
    error: (title: 'No data', body: 'The feed failed.'),
  ),
  'chart legend': chartLineSample,
  'chart key': chartBarSample,
  'tappable card holding a text-only callout': () => CloudyCard(
    onTap: () {},
    child: const CloudyCallout(title: 'Billing', body: 'Card expires soon.'),
  ),
  'labelled container holding a text-only callout': () => Semantics(
    container: true,
    label: 'Notices',
    child: const CloudyCallout(title: 'Heads up', body: 'Read me.'),
  ),
  'top bar': () => CloudyTopBar(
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
  'modal': () => CloudyModal(
    head: const Text('Delete it?'),
    body: const Text('Body'),
    actions: [
      CloudyButton(label: 'Cancel', onPressed: () {}),
      CloudyButton(label: 'Delete', onPressed: () {}),
    ],
  ),
  'data table': () => CloudyDataTable(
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
  'data table failure': () => const CloudyDataTable(
    columns: [
      CloudyTableColumn(label: 'Service'),
      CloudyTableColumn(label: 'P50', numeric: true),
    ],
    rows: [],
    failure: CloudyCallout(
      variant: CloudyCalloutVariant.danger,
      title: 'Could not load',
      body: 'Try again.',
    ),
    failureLabel: 'Services',
  ),
  'info table': () => const CloudyInfoTable(
    rows: [
      CloudyInfoRow(key: 'Region', value: 'eu-west-1'),
      CloudyInfoRow(key: 'Owner', value: 'platform'),
    ],
  ),
  'info table trailing': () => CloudyInfoTable(
    layout: CloudyInfoLayout.trailing,
    rows: [
      const CloudyInfoRow(key: 'Region', value: 'eu-west-1'),
      const CloudyInfoRow.text(key: 'Access', text: 'Reads sessions only'),
      CloudyInfoRow.child(
        key: 'Computer',
        child: CloudyCopyChip(value: 'box.example.ts.net:8443', onCopy: () {}),
      ),
    ],
  ),
  'code block': () => const CloudyCodeBlock(
    code: 'const a = 1;',
    fileName: 'main.ts',
    language: 'ts',
  ),
  'log view': () => const CloudyLogView(
    text: '12:00 INFO start',
    head: CloudyCodeHead(fileName: 'edge-1.log', language: 'tail'),
  ),
};

/// The scenes whose rows are Apple's controls on iOS 26+.
final Map<String, Widget Function()> nativeReadingOrderScenes = {
  'native segmented': _segmented,
  'native pager': _pager,
};

Widget _segmented() => CloudySegmented(
  segments: const ['Day', 'Week', 'Month'],
  selectedIndex: 0,
  onSelected: (_) {},
);

Widget _pager() => CloudyPagination(
  page: 2,
  pageSize: 5,
  total: 12,
  noun: 'services',
  onPageChanged: (_) {},
);
