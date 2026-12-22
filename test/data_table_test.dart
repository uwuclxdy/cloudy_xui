// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyDataTable pins, each against the installed web kit
// (components.css "---- Table ----" and "---- Table patterns ----", ui.js
// `initTables`, components.md §Tables / §Table patterns):
//  - the sort cycle: the same column steps none, ascending, descending, none;
//    a new column starts ascending
//  - the heights Chrome 157 lays out at 1280 (measured 2026-11-10 on the
//    web kit's components.css): each cell pads 10 above and below its
//    content, so a header row is 31.5 plain (the 11px caps line), 34.5 with a
//    sortable column (the 14px sort glyph), 36.5 with the select column (the
//    16px box), 64.5 coarse wherever a control floors at 44; a body row
//    holding a tag is 40.5 (the 19px tag sits 0.5 down in the 12/1.55 text
//    line, which grows to 19.5), the last one 40, and a
//    text-only one 39.59 / 39.09. The web counts half of each 1px row line in
//    the row on either side; here every line belongs to the row above it, so
//    a header reads 0.5 taller (32 / 35 / 37 / 65) and a body row holding a
//    line the web's height; a tag row reads 40 / 39, 0.5 short of Chrome
//  - header caps on the well (surface2 light), body text2, numeric mono
//    tabular right-aligned in text, hover surface2, no zebra
//  - the sort glyph: one fixed 14px box, both glyphs laid out, only fills move
//  - selection: select-all off / mixed / on through CloudyCheckbox, the row
//    tint and the 2px accent edge, the row as one target, each select cell
//    one focusable node whose semantics focus action focuses its box
//  - the scroller and the empty state
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart' show SemanticsAction;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/focus_probe.dart';
import 'helpers/hit_ring.dart' show semanticsRectInView;

const _columns = [
  CloudyTableColumn(label: 'Service', sortKey: 'name'),
  CloudyTableColumn(label: 'Status'),
  CloudyTableColumn(label: 'Region'),
  CloudyTableColumn(label: 'P50', numeric: true),
  CloudyTableColumn(label: 'P99', numeric: true, sortKey: 'p99'),
];

const _plainColumns = [
  CloudyTableColumn(label: 'Service'),
  CloudyTableColumn(label: 'Region'),
  CloudyTableColumn(label: 'P50', numeric: true),
];

List<CloudyTableRow> _rows() => const [
  CloudyTableRow(
    key: 'api-gateway',
    selectLabel: 'Select api-gateway',
    cells: [
      Text('api-gateway'),
      CloudyTag('live', variant: CloudyTagVariant.success, dot: true),
      Text('us-east-1'),
      Text('12ms'),
      Text('84ms'),
    ],
  ),
  CloudyTableRow(
    key: 'billing-sync',
    selectLabel: 'Select billing-sync',
    cells: [
      Text('billing-sync'),
      CloudyTag('pending', variant: CloudyTagVariant.warning, dot: true),
      Text('us-east-1'),
      Text('44ms'),
      Text('180ms'),
    ],
  ),
  CloudyTableRow(
    key: 'indexer',
    selectLabel: 'Select indexer',
    cells: [
      Text('indexer'),
      CloudyTag('failed', variant: CloudyTagVariant.danger, dot: true),
      Text('us-west-1'),
      Text('301ms'),
      Text('1.2s'),
    ],
  ),
];

Widget _app(
  Widget child, {
  Brightness brightness = Brightness.dark,
  TargetPlatform platform = TargetPlatform.macOS,
  double width = 760,
}) => MaterialApp(
  theme: buildCloudyTheme(brightness: brightness).copyWith(platform: platform),
  home: Center(
    child: SizedBox(width: width, child: child),
  ),
);

Finder _head(int column) => find.byKey(ValueKey(('cloudyTableHead', column)));
Finder _cell(Object row, int column) =>
    find.byKey(ValueKey(('cloudyTableCell', row, column)));
Finder _sortIcon(int column) =>
    find.byKey(ValueKey(('cloudyTableSortIcon', column)));
final Finder _wrap = find.byKey(const ValueKey('cloudyTableWrap'));

/// A row's decoration: row 0 is the header, then the body rows in order.
/// The ground paints once per row (per-cell fills seam at fractional x).
BoxDecoration _row(WidgetTester tester, int index) =>
    tester.widget<Table>(find.byType(Table)).children[index].decoration!
        as BoxDecoration;

const _rowIndex = {'api-gateway': 1, 'billing-sync': 2, 'indexer': 3};

Color _rowColor(WidgetTester tester, String row) =>
    _row(tester, _rowIndex[row]!).color!;

void main() {
  group('the sort cycle (ui.js initTables)', () {
    test('the same column steps none, ascending, descending, none', () {
      const none = CloudyTableSort.none;
      final a = none.next('p99');
      expect(
        a,
        const CloudyTableSort(
          key: 'p99',
          direction: CloudySortDirection.ascending,
        ),
      );
      final d = a.next('p99');
      expect(
        d,
        const CloudyTableSort(
          key: 'p99',
          direction: CloudySortDirection.descending,
        ),
      );
      final n = d.next('p99');
      expect(n.direction, CloudySortDirection.none);
      expect(n.next('p99').direction, CloudySortDirection.ascending);
    });

    test('a new column starts ascending, whatever the old one held', () {
      const d = CloudyTableSort(
        key: 'p99',
        direction: CloudySortDirection.descending,
      );
      expect(
        d.next('name'),
        const CloudyTableSort(
          key: 'name',
          direction: CloudySortDirection.ascending,
        ),
      );
    });

    test('directionOf reads none for every other column', () {
      const s = CloudyTableSort(
        key: 'p99',
        direction: CloudySortDirection.ascending,
      );
      expect(s.directionOf('p99'), CloudySortDirection.ascending);
      expect(s.directionOf('name'), CloudySortDirection.none);
    });
  });

  group('heights', () {
    testWidgets('a sortable header with no select column is 35, a body row '
        'with a tag 40', (tester) async {
      await tester.pumpWidget(
        _app(
          CloudyDataTable(
            columns: _columns,
            rows: _rows(),
            onSortChanged: (_) {},
          ),
        ),
      );
      for (var c = 0; c < _columns.length; c++) {
        expect(tester.getSize(_head(c)).height, 35, reason: 'head $c');
      }
      // Chrome lays a tag row 40.5 / 39.5 here: the tag sits on the text
      // line's baseline, which Flutter places 1.15 lower in a 12/1.55 line;
      // the port centres the tag in the cell, 0.5 short
      expect(tester.getSize(_cell('api-gateway', 0)).height, 40);
      expect(tester.getSize(_cell('billing-sync', 3)).height, 40);
      // the last row carries no line under it
      expect(tester.getSize(_cell('indexer', 0)).height, 39);
      expect(tester.getSize(_wrap).height, 35 + 40 + 40 + 39);
    });

    testWidgets('a header beside the select column is 37, sortable or not', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          CloudyDataTable(
            columns: _columns,
            rows: _rows(),
            onSortChanged: (_) {},
            onSelectionChanged: (_) {},
          ),
        ),
      );
      for (var c = 0; c < _columns.length; c++) {
        expect(tester.getSize(_head(c)).height, 37, reason: 'head $c');
      }
      expect(tester.getSize(_wrap).height, 37 + 40 + 40 + 39);

      await tester.pumpWidget(
        _app(
          CloudyDataTable(
            columns: _plainColumns,
            rows: const [
              CloudyTableRow(
                key: 'a',
                selectLabel: 'Select a',
                cells: [Text('a'), Text('b'), Text('1')],
              ),
            ],
            onSelectionChanged: (_) {},
          ),
        ),
      );
      expect(tester.getSize(_head(0)).height, 37);
      expect(tester.getSize(_head(2)).height, 37);
    });

    testWidgets('a text-only body row keeps the 12/1.55 line', (tester) async {
      await tester.pumpWidget(
        _app(
          const CloudyDataTable(
            columns: _plainColumns,
            rows: [
              CloudyTableRow(
                key: 'a',
                cells: [Text('a'), Text('b'), Text('1')],
              ),
              CloudyTableRow(
                key: 'b',
                cells: [Text('b'), Text('c'), Text('2')],
              ),
            ],
          ),
        ),
      );
      // Chrome 39.59 / 39.09; the test font rounds the 18.6 line box to 19,
      // so the port reads up to 0.41 over
      expect(tester.getSize(_cell('a', 0)).height, closeTo(39.59, 0.45));
      expect(tester.getSize(_cell('b', 0)).height, closeTo(39.09, 0.45));
    });

    testWidgets('a plain header is 32', (tester) async {
      await tester.pumpWidget(
        _app(
          const CloudyDataTable(
            columns: _plainColumns,
            rows: [
              CloudyTableRow(
                key: 'a',
                cells: [Text('a'), Text('b'), Text('1')],
              ),
            ],
          ),
        ),
      );
      expect(tester.getSize(_head(0)).height, 32);
      expect(tester.getSize(_head(2)).height, 32);
    });

    testWidgets('a coarse sortable header carries the 44 floor: 65', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          CloudyDataTable(
            columns: _columns,
            rows: _rows(),
            onSortChanged: (_) {},
          ),
          platform: TargetPlatform.iOS,
        ),
      );
      expect(tester.getSize(_head(0)).height, 65);
    });

    testWidgets('a coarse selection row carries the 44 floor: 65', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          CloudyDataTable(
            columns: _plainColumns,
            rows: const [
              CloudyTableRow(
                key: 'a',
                selectLabel: 'Select a',
                cells: [Text('a'), Text('b'), Text('1')],
              ),
              CloudyTableRow(
                key: 'b',
                selectLabel: 'Select b',
                cells: [Text('b'), Text('c'), Text('2')],
              ),
            ],
            onSelectionChanged: (_) {},
          ),
          platform: TargetPlatform.iOS,
        ),
      );
      expect(tester.getSize(_cell('a', 0)).height, 65);
      expect(tester.getSize(_head(0)).height, 65);
    });
  });

  // Chrome's paint of the header ground and the selected row, `color-mix(in
  // srgb, ...)` of the accent, 14 percent into the well dark, 12 into
  // surface-1 light, whose accent mixes out of gamut before the clip.
  for (final (brightness, p, webHead, webSelected) in [
    (Brightness.dark, cloudyMocha, 0xFF131927, 0xFF1F3043),
    (Brightness.light, cloudyLatte, 0xFFE6E9F3, 0xFFDBEAF8),
  ]) {
    group(brightness.name, () {
      testWidgets('header caps on the well, a soft line under it', (
        tester,
      ) async {
        await tester.pumpWidget(
          _app(
            CloudyDataTable(columns: _columns, rows: _rows()),
            brightness: brightness,
          ),
        );
        // `thead tr` paints --well dark, --surface-2 light (Chrome: webHead).
        final box = _row(tester, 0);
        expect(box.color, Color(webHead));
        expect((box.border! as Border).bottom.color, p.lineSoft);
        expect((box.border! as Border).bottom.width, 1);
        final caps = tester.widget<Text>(find.text('STATUS'));
        expect(caps.style!.color, p.text3);
        expect(caps.style!.fontSize, 11);
        expect(caps.style!.height, 1);
        expect(caps.style!.fontWeight, FontWeight.w500);
        expect(caps.style!.letterSpacing, closeTo(0.99, 1e-9));
      });

      testWidgets('body text2, numeric mono tabular right in text', (
        tester,
      ) async {
        await tester.pumpWidget(
          _app(
            CloudyDataTable(columns: _columns, rows: _rows()),
            brightness: brightness,
          ),
        );
        final region = DefaultTextStyle.of(
          tester.element(find.text('us-west-1')),
        ).style;
        expect(region.color, p.text2);
        expect(region.fontSize, 12);
        expect(region.height, 1.55);
        expect(region.fontFamily, CloudyType.sansFamily);
        final num = DefaultTextStyle.of(tester.element(find.text('84ms')))
            .style;
        expect(num.color, p.text);
        expect(num.fontFamily, CloudyType.monoFamily);
        expect(num.fontFeatures, CloudyType.tnum);
        expect(num.fontSize, 12);
        // right-aligned: the text ends on the cell's 16px inner edge
        expect(
          tester.getRect(_cell('api-gateway', 4)).right -
              tester.getRect(find.text('84ms')).right,
          16,
        );
        expect(
          tester.getRect(find.text('us-west-1')).left -
              tester.getRect(_cell('indexer', 2)).left,
          16,
        );
      });

      testWidgets('no zebra: every resting row is the wrap surface', (
        tester,
      ) async {
        await tester.pumpWidget(
          _app(
            CloudyDataTable(columns: _columns, rows: _rows()),
            brightness: brightness,
          ),
        );
        for (final row in ['api-gateway', 'billing-sync', 'indexer']) {
          expect(_rowColor(tester, row).a, 0, reason: row);
        }
        final wrap = tester.widget<Container>(_wrap);
        final box = wrap.decoration! as BoxDecoration;
        expect(box.color, p.surface1);
        expect(box.borderRadius, CloudyRadii.allR2);
        // `.table-wrap { box-shadow: 0 0 0 1px var(--card-line) }`: the drawn
        // card line, no elevation and no lit edge
        expect(box.boxShadow, [p.cardLine]);
        expect(box.border, isNull);
      });

      testWidgets('a hovered row takes surface2', (tester) async {
        await tester.pumpWidget(
          _app(
            CloudyDataTable(columns: _columns, rows: _rows()),
            brightness: brightness,
          ),
        );
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        await mouse.moveTo(tester.getCenter(_cell('billing-sync', 2)));
        await tester.pump();
        await tester.pump(CloudyMotion.tint);
        expect(_rowColor(tester, 'billing-sync'), p.surface2);
        expect(_rowColor(tester, 'indexer').a, 0);
        await mouse.removePointer();
      });

      testWidgets('a selected row takes the tint and the 2px accent edge', (
        tester,
      ) async {
        await tester.pumpWidget(
          _app(
            CloudyDataTable(
              columns: _columns,
              rows: _rows(),
              selected: const {'billing-sync'},
              onSelectionChanged: (_) {},
            ),
            brightness: brightness,
          ),
        );
        await tester.pump(CloudyMotion.tint);
        {
          final color = _rowColor(tester, 'billing-sync');
          expect(color, CloudyMix.rowSelected(p));
          // within 1 level of Chrome's paint
          final web = Color(webSelected);
          expect((color.r - web.r).abs() * 255, lessThanOrEqualTo(1.01));
          expect((color.g - web.g).abs() * 255, lessThanOrEqualTo(1.01));
          expect((color.b - web.b).abs() * 255, lessThanOrEqualTo(1.01));
        }
        final edge = find.byKey(
          const ValueKey<(String, Object)>(('cloudyTableEdge', 'billing-sync')),
        );
        expect(tester.widget<ColoredBox>(edge).color, p.accent);
        final edgeRect = tester.getRect(edge);
        final rowRect = tester.getRect(_cell('billing-sync', -1));
        expect(edgeRect.width, 2);
        expect(edgeRect.left, rowRect.left);
        expect(edgeRect.height, rowRect.height);
        // the edge takes no layout: the box sits where an unselected one does
        final unselected = tester.getRect(
          find.descendant(
            of: _cell('api-gateway', -1),
            matching: find.byKey(const ValueKey('cloudyCheckboxBox')),
          ),
        );
        final selected = tester.getRect(
          find.descendant(
            of: _cell('billing-sync', -1),
            matching: find.byKey(const ValueKey('cloudyCheckboxBox')),
          ),
        );
        expect(selected.left, unselected.left);
        // an unselected row's edge is laid out and clear, so the edge fades
        // over the tint clock both ways
        final clear = tester.widget<ColoredBox>(
          find.byKey(
            const ValueKey<(String, Object)>((
              'cloudyTableEdge',
              'api-gateway',
            )),
          ),
        );
        expect(clear.color.a, 0);
      });

      testWidgets('selection outranks hover', (tester) async {
        await tester.pumpWidget(
          _app(
            CloudyDataTable(
              columns: _columns,
              rows: _rows(),
              selected: const {'billing-sync'},
              onSelectionChanged: (_) {},
            ),
            brightness: brightness,
          ),
        );
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        await mouse.moveTo(tester.getCenter(_cell('billing-sync', 2)));
        await tester.pump();
        await tester.pump(CloudyMotion.tint);
        expect(_rowColor(tester, 'billing-sync'), CloudyMix.rowSelected(p));
        await mouse.removePointer();
      });

      testWidgets('the sort glyph: text4 dark / text3 light at rest, '
          'accentText sorted', (tester) async {
        await tester.pumpWidget(
          _app(
            CloudyDataTable(
              columns: _columns,
              rows: _rows(),
              sort: const CloudyTableSort(
                key: 'p99',
                direction: CloudySortDirection.descending,
              ),
              onSortChanged: (_) {},
            ),
            brightness: brightness,
          ),
        );
        await tester.pump(CloudyMotion.tint);
        Color glyph(int c) => IconTheme.of(
          tester.element(
            find
                .descendant(of: _sortIcon(c), matching: find.byType(CloudyIcon))
                .first,
          ),
        ).color!;
        expect(glyph(0), brightness == Brightness.dark ? p.text4 : p.text3);
        expect(glyph(4), p.accentText);
      });
    });
  }

  group('sort', () {
    testWidgets('a header tap reports the next sort', (tester) async {
      final seen = <CloudyTableSort>[];
      await tester.pumpWidget(
        _app(
          CloudyDataTable(
            columns: _columns,
            rows: _rows(),
            sort: const CloudyTableSort(
              key: 'p99',
              direction: CloudySortDirection.ascending,
            ),
            onSortChanged: seen.add,
          ),
        ),
      );
      await tester.tap(find.text('P99'));
      await tester.tap(find.text('SERVICE'));
      expect(seen, const [
        CloudyTableSort(key: 'p99', direction: CloudySortDirection.descending),
        CloudyTableSort(key: 'name', direction: CloudySortDirection.ascending),
      ]);
    });

    testWidgets('the glyph box is a fixed 14px square in every direction, '
        'and the column never moves', (tester) async {
      Rect? icon;
      Rect? head;
      for (final direction in CloudySortDirection.values) {
        await tester.pumpWidget(
          _app(
            CloudyDataTable(
              columns: _columns,
              rows: _rows(),
              sort: CloudyTableSort(key: 'p99', direction: direction),
              onSortChanged: (_) {},
            ),
          ),
        );
        final nowIcon = tester.getRect(_sortIcon(4));
        final nowHead = tester.getRect(_head(4));
        expect(nowIcon.size, const Size(14, 14), reason: direction.name);
        icon ??= nowIcon;
        head ??= nowHead;
        expect(nowIcon, icon, reason: direction.name);
        expect(nowHead, head, reason: direction.name);
        // both glyphs are always laid out, one painted
        final glyphs = find.descendant(
          of: _sortIcon(4),
          matching: find.byType(CloudyIcon),
        );
        expect(glyphs, findsNWidgets(2));
        final opacities = [
          for (final o in tester.widgetList<Opacity>(
            find.descendant(of: _sortIcon(4), matching: find.byType(Opacity)),
          ))
            o.opacity,
        ];
        expect(
          opacities,
          direction == CloudySortDirection.none ? [1.0, 0.0] : [0.0, 1.0],
          reason: direction.name,
        );
      }
    });

    testWidgets('descending turns the chevron, ascending holds it', (
      tester,
    ) async {
      for (final (direction, turns) in [
        (CloudySortDirection.ascending, 0.0),
        (CloudySortDirection.descending, 0.5),
      ]) {
        await tester.pumpWidget(
          _app(
            CloudyDataTable(
              columns: _columns,
              rows: _rows(),
              sort: CloudyTableSort(key: 'p99', direction: direction),
              onSortChanged: (_) {},
            ),
          ),
        );
        final turn = tester.widget<RotatedBox>(
          find.descendant(of: _sortIcon(4), matching: find.byType(RotatedBox)),
        );
        expect(turn.quarterTurns, turns * 4, reason: direction.name);
      }
    });

    testWidgets('a numeric header leads with the glyph on the right edge', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          CloudyDataTable(
            columns: _columns,
            rows: _rows(),
            onSortChanged: (_) {},
          ),
        ),
      );
      final icon = tester.getRect(_sortIcon(4));
      final label = tester.getRect(find.text('P99'));
      expect(label.left - icon.right, 6);
      expect(tester.getRect(_head(4)).right - label.right, 16);
      final nameIcon = tester.getRect(_sortIcon(0));
      final name = tester.getRect(find.text('SERVICE'));
      expect(nameIcon.left - name.right, 6);
      expect(name.left - tester.getRect(_head(0)).left, 16);
    });

    testWidgets('the sort button announces its direction', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(
          CloudyDataTable(
            columns: _columns,
            rows: _rows(),
            sort: const CloudyTableSort(
              key: 'p99',
              direction: CloudySortDirection.descending,
            ),
            onSortChanged: (_) {},
          ),
        ),
      );
      expect(find.bySemanticsLabel('P99, sorted descending'), findsOneWidget);
      expect(find.bySemanticsLabel('Service'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('a header hover steps the label to text', (tester) async {
      await tester.pumpWidget(
        _app(
          CloudyDataTable(
            columns: _columns,
            rows: _rows(),
            onSortChanged: (_) {},
          ),
        ),
      );
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(find.text('SERVICE')));
      await tester.pump();
      await tester.pump(CloudyMotion.tint);
      expect(
        tester.widget<Text>(find.text('SERVICE')).style!.color,
        cloudyMocha.text,
      );
      await mouse.removePointer();
    });

    testWidgets('without onSortChanged a sortable column is a plain header', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(CloudyDataTable(columns: _columns, rows: _rows())),
      );
      expect(_sortIcon(0), findsNothing);
      expect(tester.getSize(_head(0)).height, 32);
    });
  });

  group('selection', () {
    Future<Set<Object>?> tapAndRead(
      WidgetTester tester,
      Set<Object> selected,
      Finder target,
    ) async {
      Set<Object>? next;
      await tester.pumpWidget(
        _app(
          CloudyDataTable(
            columns: _columns,
            rows: _rows(),
            selected: selected,
            onSelectionChanged: (s) => next = s,
          ),
        ),
      );
      await tester.tap(target);
      return next;
    }

    CloudyCheckbox selectAll(WidgetTester tester) => tester.widget(
      find.descendant(of: _head(-1), matching: find.byType(CloudyCheckbox)),
    );

    testWidgets('select-all reads off, mixed, on', (tester) async {
      for (final (selected, want) in [
        (<Object>{}, false),
        ({'indexer'}, null),
        ({'api-gateway', 'billing-sync', 'indexer'}, true),
      ]) {
        await tester.pumpWidget(
          _app(
            CloudyDataTable(
              columns: _columns,
              rows: _rows(),
              selected: selected,
              onSelectionChanged: (_) {},
            ),
          ),
        );
        expect(selectAll(tester).value, want, reason: '$selected');
      }
    });

    testWidgets('select-all from mixed takes the page, from all clears it, '
        'and keeps keys from other pages', (tester) async {
      final header = find.descendant(
        of: _head(-1),
        matching: find.byType(CloudyCheckbox),
      );
      expect(await tapAndRead(tester, {'indexer', 'other-page'}, header), {
        'indexer',
        'other-page',
        'api-gateway',
        'billing-sync',
      });
      expect(
        await tapAndRead(tester, {
          'api-gateway',
          'billing-sync',
          'indexer',
          'other-page',
        }, header),
        {'other-page'},
      );
    });

    testWidgets('the row is one target: a tap on its text toggles it', (
      tester,
    ) async {
      expect(await tapAndRead(tester, {}, find.text('us-west-1')), {'indexer'});
      expect(
        await tapAndRead(tester, {'indexer'}, find.text('1.2s')),
        <Object>{},
      );
    });

    testWidgets("a tap on a control inside the row is the control's", (
      tester,
    ) async {
      var pressed = 0;
      Set<Object>? next;
      await tester.pumpWidget(
        _app(
          CloudyDataTable(
            columns: _plainColumns,
            rows: [
              CloudyTableRow(
                key: 'a',
                selectLabel: 'Select a',
                cells: [
                  CloudyButton(
                    label: 'Restart',
                    size: CloudyButtonSize.sm,
                    onPressed: () => pressed++,
                  ),
                  const Text('b'),
                  const Text('1'),
                ],
              ),
            ],
            onSelectionChanged: (s) => next = s,
          ),
        ),
      );
      await tester.tap(find.text('Restart'));
      expect(pressed, 1);
      expect(next, isNull);
    });

    // One node per select cell: focusable, focused while its box holds
    // keyboard focus, announcing the label, the state and the tap, and
    // covering the whole cell (the cell is the coarse target).
    for (final (name, label, cell, matcher) in [
      (
        'a row box',
        'Select indexer',
        _cell('indexer', -1),
        (bool focused) => matchesSemantics(
          label: 'Select indexer',
          hasCheckedState: true,
          isChecked: true,
          hasTapAction: true,
          hasFocusAction: true,
          isFocusable: true,
          isFocused: focused,
          hasEnabledState: true,
          isEnabled: true,
        ),
      ),
      (
        'the select-all box',
        'Select all services on this page',
        _head(-1),
        (bool focused) => matchesSemantics(
          label: 'Select all services on this page',
          hasCheckedState: true,
          isCheckStateMixed: true,
          hasTapAction: true,
          hasFocusAction: true,
          isFocusable: true,
          isFocused: focused,
          hasEnabledState: true,
          isEnabled: true,
        ),
      ),
    ]) {
      for (final platform in [TargetPlatform.macOS, TargetPlatform.iOS]) {
        testWidgets('$name is one focusable node over its cell, focused with '
            'its box (${platform.name})', (tester) async {
          final handle = tester.ensureSemantics();
          await tester.pumpWidget(
            _app(
              CloudyDataTable(
                columns: _columns,
                rows: _rows(),
                selected: const {'indexer'},
                selectAllLabel: 'Select all services on this page',
                onSelectionChanged: (_) {},
              ),
              platform: platform,
            ),
          );
          final node = find.bySemanticsLabel(label);
          expect(node, findsOneWidget);
          expect(tester.getSemantics(node), matcher(false));
          expect(
            semanticsRectInView(tester, tester.getSemantics(node)),
            tester.getRect(cell),
          );
          final strategy = FocusManager.instance.highlightStrategy;
          addTearDown(() => FocusManager.instance.highlightStrategy = strategy);
          FocusManager.instance.highlightStrategy =
              FocusHighlightStrategy.alwaysTraditional;
          Focus.of(
            tester.element(
              find.descendant(
                of: cell,
                matching: find.byKey(const ValueKey('cloudyCheckboxBox')),
              ),
            ),
          ).requestFocus();
          await tester.pump();
          expect(tester.getSemantics(node), matcher(true));
          handle.dispose();
        });
      }

      testWidgets("$name's semantics focus action puts keyboard focus on its "
          'box', (tester) async {
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(
          _app(
            CloudyDataTable(
              columns: _columns,
              rows: _rows(),
              selected: const {'indexer'},
              selectAllLabel: 'Select all services on this page',
              onSelectionChanged: (_) {},
            ),
          ),
        );
        final node = find.bySemanticsLabel(label);
        final box = Focus.of(
          tester.element(
            find.descendant(
              of: cell,
              matching: find.byKey(const ValueKey('cloudyCheckboxBox')),
            ),
          ),
        );
        expect(box.hasPrimaryFocus, isFalse);
        final semantics = tester.getSemantics(node);
        semantics.owner!.performAction(semantics.id, SemanticsAction.focus);
        await tester.pump();
        expect(FocusManager.instance.primaryFocus, same(box));
        expect(tester.getSemantics(node), matcher(true));
        handle.dispose();
      });
    }

    testWidgets('the select column is one box wide: 12px each side', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          CloudyDataTable(
            columns: _columns,
            rows: _rows(),
            onSelectionChanged: (_) {},
          ),
        ),
      );
      expect(tester.getSize(_cell('indexer', -1)).width, 40);
    });

    testWidgets('coarse: every select and sort target clears the iOS floor', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          CloudyDataTable(
            columns: _columns,
            rows: _rows(),
            onSortChanged: (_) {},
            onSelectionChanged: (_) {},
          ),
          platform: TargetPlatform.iOS,
        ),
      );
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      expect(tester.getSize(_cell('indexer', -1)).width, 44);
    });
  });

  group('scroller and empty', () {
    testWidgets('a wide wrap: the table fills it, columns by their content', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(CloudyDataTable(columns: _columns, rows: _rows())),
      );
      var sum = 0.0;
      for (var c = 0; c < _columns.length; c++) {
        sum += tester.getSize(_head(c)).width;
      }
      expect(sum, closeTo(760, 0.01));
      expect(
        tester.getSize(_head(0)).width,
        greaterThan(tester.getSize(_head(3)).width),
      );
    });

    testWidgets('a narrow wrap scrolls the table inside itself', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(CloudyDataTable(columns: _columns, rows: _rows()), width: 240),
      );
      expect(tester.getSize(_wrap).width, 240);
      final scrollable = find.descendant(
        of: _wrap,
        matching: find.byType(Scrollable),
      );
      expect(
        tester.widget<Scrollable>(scrollable).axisDirection,
        AxisDirection.right,
      );
      var sum = 0.0;
      for (var c = 0; c < _columns.length; c++) {
        sum += tester.getSize(_head(c)).width;
      }
      expect(sum, greaterThan(240));
      expect(tester.takeException(), isNull);
    });

    testWidgets('no rows: the empty state seats under the header, full width', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const CloudyDataTable(
            columns: _columns,
            rows: [],
            empty: CloudyEmptyState(
              icon: CloudyIcons.search,
              title: 'No services match "cache"',
            ),
          ),
        ),
      );
      final empty = tester.getRect(find.byType(CloudyEmptyState));
      expect(empty.top, tester.getRect(_head(0)).bottom);
      expect(
        tester.getRect(find.byKey(const ValueKey('cloudyTableEmpty'))).width,
        760,
      );
    });
  });

  testWidgets('a focused sort button shows the header row through it, bg only '
      'on the 1px rim', (tester) async {
    await tester.pumpWidget(
      _app(
        cloudyProbeGround(
          ground: cloudyMocha.surface1,
          child: CloudyDataTable(
            columns: _columns,
            rows: _rows(),
            onSortChanged: (_) {},
          ),
        ),
      ),
    );
    final label = tester.getRect(find.text('SERVICE'));
    final button = tester.getRect(
      find
          .ancestor(
            of: find.text('SERVICE'),
            matching: find.byType(CustomPaint),
          )
          .first,
    );
    // In the 6px gap between the label and the sort glyph.
    final inside = Offset(
      (label.right + tester.getRect(_sortIcon(0)).left) / 2,
      label.center.dy,
    );
    final [rest] = await cloudyProbePixels(tester, [inside]);
    cloudyProbeFocus(tester, find.text('SERVICE'));
    await tester.pumpAndSettle();
    final [focused, rim] = await cloudyProbePixels(tester, [
      inside,
      Offset(button.left - 0.5, button.center.dy),
    ]);
    expect(focused, cloudyArgb(rest));
    expect(rim, cloudyArgb(cloudyMocha.bg));
  });

  testWidgets('an RTL table too wide for its wrap opens on its first column', (
    tester,
  ) async {
    // `.table-wrap { overflow-x: auto }` in a `dir="rtl"` page: the scroll
    // origin is the start edge, the right, so column 1 shows first.
    await tester.pumpWidget(
      _app(
        width: 300,
        Directionality(
          textDirection: TextDirection.rtl,
          child: CloudyDataTable(columns: _columns, rows: _rows()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final wrap = tester.getRect(_wrap);
    final first = tester.getRect(_head(0));
    final last = tester.getRect(_head(_columns.length - 1));
    // The columns mirror: column 1 sits right of the last one.
    expect(first.center.dx, greaterThan(last.center.dx));
    // Column 1 is inside the wrap, at its right (start) edge.
    expect(first.left, greaterThanOrEqualTo(wrap.left));
    expect(first.right, lessThanOrEqualTo(wrap.right));
    expect(first.center.dx, greaterThan(wrap.center.dx));
    // The last column lies past the left (end) edge, off view.
    expect(last.left, lessThan(wrap.left));
  });

  testWidgets('a sortable label holding a space fits its header in a wrap '
      'narrower than its rows', (tester) async {
    // Window over 720px, so the header is nowrap; the wrap is narrower than
    // the table, so the columns size to their minimum. A column's minimum is
    // its longest word, while a nowrap sort button needs the whole label
    // plus its glyph: the column must floor at that width.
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
    await tester.pumpWidget(
      _app(
        width: 360,
        CloudyDataTable(columns: columns, rows: rows, onSortChanged: (_) {}),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final head = tester.getRect(_head(1));
    final icon = tester.getRect(_sortIcon(1));
    // The glyph sits whole inside its header cell.
    expect(icon.right, lessThanOrEqualTo(head.right));
    expect(icon.left, greaterThanOrEqualTo(head.left));
  });
}
