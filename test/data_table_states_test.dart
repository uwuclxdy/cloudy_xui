// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyDataTable's waiting rows, its failure and its rows coming in: what
// stands where while the rows are not there, that nothing jumps when they come,
// and that a fade costs no layer once it is over.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/table_rows.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/frame_counts.dart';
import 'helpers/glide_oracle.dart';
import 'helpers/os_flags.dart';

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
  for (final cell in tester.renderObjectList<RenderCloudyTableCell>(
    find.ancestor(of: f, matching: find.byType(CloudyTableCell)),
  )) {
    o *= (cell.parent! as RenderCloudyTableRows).shownOf(cell);
  }
  return o;
}

/// A body row's ground: index 0 is the first body row.
Color _ground(WidgetTester tester, int index) => tester
    .widget<CloudyTableRows>(find.byType(CloudyTableRows))
    .grounds[index + 1]
    .now;

/// How far row [row] has come [ms] in: each starts 40 ms after the one over
/// it, up to the sixth.
double _fadeAt(int ms, int row) {
  final since = ms - 40 * (row > 5 ? 5 : row);
  if (since <= 0) return 0;
  return glideFrom(travelSpring, 0, 1, 0, Duration(milliseconds: since)).at;
}

void main() {
  group('loading', () {
    testWidgets('five skeleton rows by default, one block per column', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(const CloudyDataTable(columns: _columns, rows: [], loading: true)),
      );
      expect(_skeleton, findsNWidgets(15));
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
      expect(_ground(tester, 1), isNot(cloudyMocha.surface2));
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

    testWidgets('rows arriving come up on the same ground, in the same '
        'places', (tester) async {
      await tester.pumpWidget(
        _app(const CloudyDataTable(columns: _columns, rows: [], loading: true)),
      );
      await tester.pump(const Duration(seconds: 1));
      final head = tester.getRect(_head(0));
      final row = tester.getRect(_loadingCell(0, 0));
      await tester.pumpWidget(
        _app(CloudyDataTable(columns: _columns, rows: _rows())),
      );
      expect(_opacity(tester, find.text('name-0')), 0);
      expect(_ground(tester, 0), cloudyMocha.surface1);
      expect(
        tester.getRect(_cell('row-0', 0)).top - tester.getRect(_head(0)).top,
        row.top - head.top,
      );
      expect(tester.getRect(_cell('row-0', 0)).height, row.height);
      await tester.pumpAndSettle();
      expect(_skeleton, findsNothing);
      expect(_opacity(tester, find.text('name-0')), 1);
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

  group('rows of another page', () {
    CloudyDataTable table(Object page, {Object? rowsIn, int count = 8}) =>
        CloudyDataTable(
          columns: _columns,
          rows: [
            for (var i = 0; i < count; i++)
              CloudyTableRow(
                key: (page, i),
                selectLabel: '$page-$i',
                cells: [Text('$page-$i'), const Text('eu'), const Text('1')],
              ),
          ],
          rowsIn: rowsIn ?? page,
          onSelectionChanged: (_) {},
        );

    testWidgets('the first build plays nothing', (tester) async {
      await tester.pumpWidget(_app(table('a')));
      expect(_opacity(tester, find.text('a-5')), 1);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('come one after the other over those that go, in their places, '
        'and no frame of it builds or lays out', (tester) async {
      await tester.pumpWidget(_app(table('a')));
      final at = tester.getTopLeft(find.text('a-3'));
      await tester.pumpWidget(_app(table('b')));
      expect(tester.getTopLeft(find.text('b-3')), at);
      expect(tester.getTopLeft(find.text('a-3')), at);
      var elapsed = 0;
      for (final step in const [0, 60, 60, 100, 40]) {
        await tester.pump(Duration(milliseconds: step));
        elapsed += step;
        for (var row = 0; row < 8; row++) {
          expect(
            _opacity(tester, find.text('b-$row')),
            closeTo(_fadeAt(elapsed, row), 1e-3),
            reason: 'row $row at ${elapsed}ms',
          );
        }
        expect(
          _opacity(tester, find.text('a-7')),
          closeTo(1 - _fadeAt(elapsed, 0), 1e-3),
        );
      }
      await tester.pumpWidget(_app(table('c')));
      await tester.pump();
      expect(await costOf(tester), (builds: 0, layouts: 0));
      await tester.pumpAndSettle();
      expect(find.text('b-0'), findsNothing);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('come together where rowsIn says nothing new', (tester) async {
      await tester.pumpWidget(_app(table('a', rowsIn: 0)));
      await tester.pumpWidget(_app(table('b', rowsIn: 0)));
      await tester.pump(const Duration(milliseconds: 60));
      for (final row in const [0, 7]) {
        expect(
          _opacity(tester, find.text('b-$row')),
          closeTo(_fadeAt(60, 0), 1e-3),
        );
      }
    });

    for (final os in [false, true]) {
      testWidgets('fade together under reduced motion'
          '${os ? ' (the OS flag)' : ''}', (tester) async {
        if (os) osRemoveAnimations(tester);
        await tester.pumpWidget(_app(table('a', count: 2), reduce: true));
        final height = tester.getSize(find.byType(CloudyDataTable)).height;
        await tester.pumpWidget(_app(table('b'), reduce: true));
        expect(
          tester.getSize(find.byType(CloudyDataTable)).height,
          greaterThan(height),
        );
        await tester.pump(const Duration(milliseconds: 60));
        for (final row in const [0, 7]) {
          expect(
            _opacity(tester, find.text('b-$row')),
            closeTo(_fadeAt(60, 0), 1e-3),
          );
        }
        await tester.pumpAndSettle();
      });
    }

    testWidgets('a dispose on the way leaves no ticker', (tester) async {
      await tester.pumpWidget(_app(table('a')));
      await tester.pumpWidget(_app(table('b')));
      await tester.pump(const Duration(milliseconds: 30));
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    });
  });
}
