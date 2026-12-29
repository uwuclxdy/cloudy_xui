// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyDataTable edges under a too-wide wrap: a sortable header holding a
// space at a phone width (the web's `@media (max-width: 720px)` wraps the
// header, so the label wraps inside `.th-sort`), keyboard reach and the scroll
// origin under RTL (Chrome scrolls a focused element into view and starts a
// `dir="rtl"` `.table-wrap` at its right edge, resetting it when the
// direction flips).
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _cols = [
  CloudyTableColumn(label: 'Service', sortKey: 'name'),
  CloudyTableColumn(label: 'Status'),
  CloudyTableColumn(label: 'Region'),
  CloudyTableColumn(label: 'P50', numeric: true),
  CloudyTableColumn(label: 'P99', numeric: true, sortKey: 'p99'),
];

const _rows = [
  CloudyTableRow(
    key: 'api-gateway',
    cells: [
      Text('api-gateway'),
      Text('live'),
      Text('us-east-1'),
      Text('12ms'),
      Text('84ms'),
    ],
  ),
];

final Finder _wrap = find.byKey(const ValueKey('cloudyTableWrap'));
Finder _head(int c) => find.byKey(ValueKey(('cloudyTableHead', c)));
Finder _sortIcon(int c) => find.byKey(ValueKey(('cloudyTableSortIcon', c)));
final Finder _scrollable = find.descendant(
  of: _wrap,
  matching: find.byType(Scrollable),
);

Widget _table(
  TextDirection dir, {
  List<CloudyTableColumn> columns = _cols,
  List<CloudyTableRow> rows = _rows,
  double width = 300,
}) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
  home: ColoredBox(
    color: const Color(0xFFFF0000),
    child: Center(
      child: RepaintBoundary(
        key: const ValueKey('boundary'),
        child: SizedBox(
          width: width,
          child: Directionality(
            textDirection: dir,
            child: CloudyDataTable(
              columns: columns,
              rows: rows,
              onSortChanged: (_) {},
            ),
          ),
        ),
      ),
    ),
  ),
);

void main() {
  for (final window in [720.0, 400.0]) {
    testWidgets('a sortable two-word label in a wrapping header (window '
        '$window) fits its header', (t) async {
      t.view.physicalSize = Size(window, 900);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      const columns = [
        CloudyTableColumn(label: 'Service'),
        CloudyTableColumn(label: 'Last deploy', sortKey: 'deploy'),
        CloudyTableColumn(label: 'Region'),
        CloudyTableColumn(label: 'Owner team'),
        CloudyTableColumn(label: 'P99', numeric: true),
      ];
      const rows = [
        CloudyTableRow(
          key: 'api-gateway',
          cells: [
            Text('api-gateway'),
            Text('2026-11-08 21:50'),
            Text('us-east-1'),
            Text('platform'),
            Text('84ms'),
          ],
        ),
      ];
      await t.pumpWidget(
        _table(TextDirection.ltr, columns: columns, rows: rows, width: 360),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      final head = t.getRect(_head(1));
      final icon = t.getRect(_sortIcon(1));
      expect(icon.right, lessThanOrEqualTo(head.right));
    });
  }

  testWidgets('Tab to an off-view sort button under RTL scrolls it into view', (
    t,
  ) async {
    await t.pumpWidget(_table(TextDirection.rtl));
    await t.pump();
    bool onLast() {
      final focus = FocusManager.instance.primaryFocus?.context;
      return focus != null &&
          find
              .descendant(of: _head(4), matching: find.byWidget(focus.widget))
              .evaluate()
              .isNotEmpty;
    }

    for (var i = 0; i < 6 && !onLast(); i++) {
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await t.pumpAndSettle();
    }
    expect(onLast(), isTrue, reason: 'Tab reaches column 5');
    final focus = FocusManager.instance.primaryFocus!;
    final wrap = t.getRect(_wrap);
    expect(focus.rect.left, greaterThanOrEqualTo(wrap.left));
    expect(focus.rect.right, lessThanOrEqualTo(wrap.right));
  });

  testWidgets('a scrolled LTR table flipped to RTL opens on column 1', (
    t,
  ) async {
    await t.pumpWidget(_table(TextDirection.ltr));
    await t.pump();
    t.state<ScrollableState>(_scrollable).position.jumpTo(100);
    await t.pump();
    await t.pumpWidget(_table(TextDirection.rtl));
    await t.pump();
    final wrap = t.getRect(_wrap);
    final first = t.getRect(_head(0));
    expect(first.right, lessThanOrEqualTo(wrap.right + 0.01));
    expect(first.left, greaterThanOrEqualTo(wrap.left));
  });
}
