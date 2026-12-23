// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyDataTable's loading rows, failed-to-load cell and fresh-row stagger,
// each against the installed web kit (components.md §Table extras' last
// paragraph, §Table patterns' "Sort and page changes re-render the set";
// components.css `.table-wrap tbody.rows-in` and the reduced-motion block).
//  - loading draws body rows of `.skeleton` blocks in place of the rows; they
//    hold a text row's height, take no target and add no semantics node
//  - failure seats in the cell `.table-empty` uses, and beats loading
//  - while either stands, select-all acts on nothing
//  - `rowsIn` changing plays `panel-in-fade` over --dur-near on ease-out,
//    opacity only, 40ms apart. The stagger stops growing at the sixth row,
//    the "capped at six" of components.md: the web's
//    `tr:nth-child(n + 6)` gives every later row the sixth's delay
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/data_table.dart' show CloudyTableCellFade;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/os_flags.dart';
import 'helpers/spring_oracle.dart';

const _columns = [
  CloudyTableColumn(label: 'Service', sortKey: 'name'),
  CloudyTableColumn(label: 'Region'),
  CloudyTableColumn(label: 'P99', numeric: true),
];

List<CloudyTableRow> _rows([int count = 3]) => [
  for (var i = 0; i < count; i++)
    CloudyTableRow(
      key: 'row-$i',
      selectLabel: 'Select row-$i',
      cells: [Text('name-$i'), const Text('us-east-1'), const Text('12ms')],
    ),
];

Widget _app(
  Widget child, {
  TargetPlatform platform = TargetPlatform.macOS,
  bool reduce = false,
}) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: platform),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
    child: child!,
  ),
  home: Center(
    child: SizedBox(width: 760, child: SingleChildScrollView(child: child)),
  ),
);

Finder _head(int column) => find.byKey(ValueKey(('cloudyTableHead', column)));
Finder _cell(Object row, int column) =>
    find.byKey(ValueKey(('cloudyTableCell', row, column)));
Finder _loadingCell(int row, int column) => find.byKey(
  ValueKey(('cloudyTableCell', ('cloudyTableLoading', row), column)),
);
final Finder _skeleton = find.byType(CloudySkeleton);
final Finder _failureSeat = find.byKey(const ValueKey('cloudyTableFailure'));
final Finder _emptySeat = find.byKey(const ValueKey('cloudyTableEmpty'));

const Widget _failure = CloudyCallout(
  variant: CloudyCalloutVariant.danger,
  body: "Couldn't load services",
);

/// The opacity painted over [f], every ancestor's included.
double _opacity(WidgetTester tester, Finder f) {
  var o = 1.0;
  for (final e in tester.widgetList<Opacity>(
    find.ancestor(of: f, matching: find.byType(Opacity)),
  )) {
    o *= e.opacity;
  }
  for (final e in tester.widgetList<CloudyTableCellFade>(
    find.ancestor(of: f, matching: find.byType(CloudyTableCellFade)),
  )) {
    o *= e.opacity;
  }
  return o;
}

/// A body row's ground: index 0 is the first body row.
BoxDecoration _ground(WidgetTester tester, int index) =>
    tester.widget<Table>(find.byType(Table)).children[index + 1].decoration!
        as BoxDecoration;

/// The share `panel-in-fade` reached on a row delayed [delay] ms at [ms].
double _fadeAt(int ms, int delay) => webEaseOut.transform(
  ((ms - delay) / CloudyMotion.near.inMilliseconds).clamp(0.0, 1.0),
);

void main() {
  group('loading', () {
    testWidgets('five skeleton rows by default, one block per column', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(const CloudyDataTable(columns: _columns, rows: [], loading: true)),
      );
      expect(_skeleton, findsNWidgets(15));
      expect(tester.widget<CloudySkeleton>(_skeleton.first).height, 14);
    });

    testWidgets('loadingRows sets the count', (tester) async {
      await tester.pumpWidget(
        _app(
          const CloudyDataTable(
            columns: _columns,
            rows: [],
            loading: true,
            loadingRows: 2,
          ),
        ),
      );
      expect(_skeleton, findsNWidgets(6));
    });

    testWidgets('it stands in for the rows and the empty state', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          CloudyDataTable(
            columns: _columns,
            rows: _rows(),
            loading: true,
            empty: const CloudyEmptyState(title: 'None'),
          ),
        ),
      );
      expect(find.text('name-0'), findsNothing);
      expect(_emptySeat, findsNothing);
      expect(_skeleton, findsNWidgets(15));
      await tester.pumpWidget(
        _app(
          const CloudyDataTable(
            columns: _columns,
            rows: [],
            loading: true,
            empty: CloudyEmptyState(title: 'None'),
          ),
        ),
      );
      expect(_emptySeat, findsNothing);
    });

    testWidgets("a loading row holds a text row's height, so nothing jumps", (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(CloudyDataTable(columns: _columns, rows: _rows(2))),
      );
      final text = tester.getSize(_cell('row-0', 0)).height;
      await tester.pumpWidget(
        _app(const CloudyDataTable(columns: _columns, rows: [], loading: true)),
      );
      expect(tester.getSize(_loadingCell(0, 0)).height, text);
    });

    testWidgets("a numeric column ends its block on the cell's inset", (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(const CloudyDataTable(columns: _columns, rows: [], loading: true)),
      );
      final cell = tester.getRect(_loadingCell(0, 2));
      final block = tester.getRect(
        find.descendant(of: _loadingCell(0, 2), matching: _skeleton),
      );
      expect(block.right, cell.right - CloudySpace.s4);
      final text = tester.getRect(
        find.descendant(of: _loadingCell(0, 0), matching: _skeleton),
      );
      expect(text.left, tester.getRect(_loadingCell(0, 0)).left + 16);
    });

    testWidgets('a loading row is no target and no hover', (tester) async {
      final changes = <Set<Object>>[];
      await tester.pumpWidget(
        _app(
          CloudyDataTable(
            columns: _columns,
            rows: const [],
            loading: true,
            onSelectionChanged: changes.add,
          ),
        ),
      );
      expect(find.byType(CloudyCheckbox), findsOneWidget);
      await tester.tap(_loadingCell(1, 0));
      await tester.pump();
      expect(changes, isEmpty);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: tester.getCenter(_loadingCell(1, 0)));
      addTearDown(mouse.removePointer);
      await tester.pumpAndSettle();
      expect(_ground(tester, 1).color, isNot(cloudyMocha.surface2));
    });

    testWidgets('loading rows add no semantics node', (tester) async {
      final handle = tester.ensureSemantics();
      Future<int> nodes(int rows) async {
        await tester.pumpWidget(
          _app(
            CloudyDataTable(
              columns: _columns,
              rows: const [],
              loading: true,
              loadingRows: rows,
            ),
          ),
        );
        await tester.pump();
        return tester.semantics.simulatedAccessibilityTraversal().length;
      }

      expect(await nodes(1), await nodes(5));
      handle.dispose();
    });

    testWidgets('select-all acts on nothing while the rows are not shown', (
      tester,
    ) async {
      final changes = <Set<Object>>[];
      await tester.pumpWidget(
        _app(
          CloudyDataTable(
            columns: _columns,
            rows: _rows(),
            loading: true,
            onSelectionChanged: changes.add,
          ),
        ),
      );
      await tester.tap(find.byType(CloudyCheckbox));
      await tester.pump();
      expect(changes, isEmpty);
    });

    testWidgets('rows arriving replace the blocks in one frame', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(const CloudyDataTable(columns: _columns, rows: [], loading: true)),
      );
      await tester.pumpWidget(
        _app(CloudyDataTable(columns: _columns, rows: _rows())),
      );
      expect(_skeleton, findsNothing);
      expect(find.text('name-0'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('failure', () {
    testWidgets('it seats under the header at full width, in place of the '
        'rows', (tester) async {
      await tester.pumpWidget(
        _app(
          CloudyDataTable(columns: _columns, rows: _rows(), failure: _failure),
        ),
      );
      expect(find.text('name-0'), findsNothing);
      expect(find.byType(CloudyCallout), findsOneWidget);
      final seat = tester.getRect(_failureSeat);
      expect(seat.top, tester.getRect(_head(0)).bottom);
      expect(
        seat.width,
        tester.getSize(find.byKey(const ValueKey('cloudyTableWrap'))).width,
      );
    });

    testWidgets('it beats loading and the empty state', (tester) async {
      await tester.pumpWidget(
        _app(
          const CloudyDataTable(
            columns: _columns,
            rows: [],
            loading: true,
            failure: _failure,
            empty: CloudyEmptyState(title: 'None'),
          ),
        ),
      );
      expect(_failureSeat, findsOneWidget);
      expect(_skeleton, findsNothing);
      expect(_emptySeat, findsNothing);
    });

    testWidgets('select-all acts on nothing', (tester) async {
      final changes = <Set<Object>>[];
      await tester.pumpWidget(
        _app(
          CloudyDataTable(
            columns: _columns,
            rows: _rows(),
            failure: _failure,
            onSelectionChanged: changes.add,
          ),
        ),
      );
      await tester.tap(find.byType(CloudyCheckbox));
      await tester.pump();
      expect(changes, isEmpty);
    });
  });

  group('rowsIn', () {
    Widget table(
      Object? rowsIn, {
      int count = 8,
      Set<Object> selected = const {},
    }) => CloudyDataTable(
      columns: _columns,
      rows: _rows(count),
      rowsIn: rowsIn,
      selected: selected,
      onSelectionChanged: selected.isEmpty ? null : (_) {},
    );

    testWidgets('the first build plays nothing', (tester) async {
      await tester.pumpWidget(_app(table('a')));
      expect(_opacity(tester, find.text('name-5')), 1);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('a change fades the rows in 40ms apart, opacity only', (
      tester,
    ) async {
      await tester.pumpWidget(_app(table('a')));
      final at = tester.getTopLeft(find.text('name-3'));
      await tester.pumpWidget(_app(table('b')));
      // Fill mode `both`: every row holds its start through its delay.
      for (var row = 0; row < 8; row++) {
        expect(_opacity(tester, find.text('name-$row')), 0, reason: 'row $row');
      }
      var elapsed = 0;
      for (final step in const [60, 60, 100, 100]) {
        await tester.pump(Duration(milliseconds: step));
        elapsed += step;
        for (var row = 0; row < 6; row++) {
          expect(
            _opacity(tester, find.text('name-$row')),
            closeTo(_fadeAt(elapsed, row * 40), 1e-6),
            reason: 'row $row at ${elapsed}ms',
          );
        }
      }
      expect(tester.getTopLeft(find.text('name-3')), at);
    });

    testWidgets('the stagger stops growing at the sixth row', (tester) async {
      await tester.pumpWidget(_app(table('a')));
      await tester.pumpWidget(_app(table('b')));
      await tester.pump(const Duration(milliseconds: 260));
      for (final row in const [5, 6, 7]) {
        expect(
          _opacity(tester, find.text('name-$row')),
          closeTo(_fadeAt(260, 200), 1e-6),
          reason: 'row $row',
        );
      }
      await tester.pumpAndSettle();
      expect(_opacity(tester, find.text('name-7')), 1);
      // 200 + 180, and the ticker retires.
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('a change of rows alone plays nothing: a keystroke', (
      tester,
    ) async {
      await tester.pumpWidget(_app(table('a')));
      await tester.pumpWidget(_app(table('a', count: 4)));
      expect(_opacity(tester, find.text('name-1')), 1);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('a record compares by value, so an equal one plays nothing', (
      tester,
    ) async {
      await tester.pumpWidget(_app(table(('p99', 1))));
      await tester.pumpWidget(_app(table(('p99', 1))));
      expect(tester.hasRunningAnimations, isFalse);
      await tester.pumpWidget(_app(table(('p99', 2))));
      expect(_opacity(tester, find.text('name-0')), 0);
    });

    testWidgets('a change mid-play restarts it', (tester) async {
      await tester.pumpWidget(_app(table('a')));
      await tester.pumpWidget(_app(table('b')));
      await tester.pump(const Duration(milliseconds: 120));
      expect(_opacity(tester, find.text('name-0')), greaterThan(0.5));
      await tester.pumpWidget(_app(table('c')));
      expect(_opacity(tester, find.text('name-0')), 0);
      await tester.pump(const Duration(milliseconds: 90));
      expect(
        _opacity(tester, find.text('name-0')),
        closeTo(_fadeAt(90, 0), 1e-6),
      );
    });

    testWidgets("the row's ground and rule fade with it", (tester) async {
      const picked = {'row-1'};
      await tester.pumpWidget(_app(table('a', selected: picked)));
      final rest = _ground(tester, 1).color!;
      expect(rest.a, greaterThan(0));
      final rule = (_ground(tester, 1).border! as Border).bottom.color;
      expect(rule.a, greaterThan(0));
      await tester.pumpWidget(_app(table('b', selected: picked)));
      await tester.pump(const Duration(milliseconds: 130));
      expect(
        _ground(tester, 1).color!.a,
        closeTo(rest.a * _fadeAt(130, 40), 1e-3),
      );
      expect(
        (_ground(tester, 1).border! as Border).bottom.color.a,
        closeTo(rule.a * _fadeAt(130, 40), 1e-3),
      );
      await tester.pumpAndSettle();
      expect(_ground(tester, 1).color, rest);
    });

    for (final os in [false, true]) {
      testWidgets('reduced motion drops it${os ? ' (the OS flag)' : ''}', (
        tester,
      ) async {
        if (os) osRemoveAnimations(tester);
        await tester.pumpWidget(_app(table('a'), reduce: true));
        await tester.pumpWidget(_app(table('b'), reduce: true));
        expect(_opacity(tester, find.text('name-0')), 1);
        expect(tester.hasRunningAnimations, isFalse);
      });
    }

    testWidgets('android keeps the same curve: an opacity is no spatial move', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(table('a'), platform: TargetPlatform.android),
      );
      await tester.pumpWidget(
        _app(table('b'), platform: TargetPlatform.android),
      );
      await tester.pump(const Duration(milliseconds: 90));
      expect(
        _opacity(tester, find.text('name-0')),
        closeTo(_fadeAt(90, 0), 1e-6),
      );
    });

    testWidgets('an app forcing motion on under the OS flag gets the whole '
        'fade', (tester) async {
      osRemoveAnimations(tester);
      await tester.pumpWidget(_app(table('a')));
      await tester.pumpWidget(_app(table('b')));
      await tester.pump(const Duration(milliseconds: 90));
      expect(
        _opacity(tester, find.text('name-0')),
        closeTo(_fadeAt(90, 0), 1e-6),
      );
    });

    testWidgets('a dispose mid-play leaves no ticker', (tester) async {
      await tester.pumpWidget(_app(table('a')));
      await tester.pumpWidget(_app(table('b')));
      await tester.pump(const Duration(milliseconds: 30));
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    });

    testWidgets('rows stay tappable while they fade', (tester) async {
      final changes = <Set<Object>>[];
      Widget selectable(Object rowsIn) => CloudyDataTable(
        columns: _columns,
        rows: _rows(),
        rowsIn: rowsIn,
        onSelectionChanged: changes.add,
      );
      await tester.pumpWidget(_app(selectable('a')));
      await tester.pumpWidget(_app(selectable('b')));
      await tester.pump(const Duration(milliseconds: 30));
      await tester.tap(find.text('name-1'));
      await tester.pump();
      expect(changes.single, {'row-1'});
      await tester.pumpAndSettle();
    });
  });
}
