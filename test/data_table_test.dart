// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyDataTable: the sort cycle, what a press and a pick do to a row, the
// selection and its one target per row, columns that can be read on a phone,
// the scroller and the empty state.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/table_rows.dart' show CloudyTableRows;
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/rendering.dart' show SemanticsAction;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/frame_counts.dart';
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

/// The ground of a row now: 0 is the header, then the body rows in order.
Color _ground(WidgetTester tester, int index) => tester
    .widget<CloudyTableRows>(find.byType(CloudyTableRows))
    .grounds[index]
    .now;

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

  group('rows', () {
    testWidgets('one that is pressed is as tall as any row, one that is read '
        'a little lower, on every platform', (tester) async {
      for (final platform in TargetPlatform.values) {
        await tester.pumpWidget(
          _app(
            platform: platform,
            CloudyDataTable(
              columns: _columns,
              rows: _rows(),
              onSelectionChanged: (_) {},
            ),
          ),
        );
        // The last row has no cut under it.
        expect(tester.getSize(_cell('indexer', 0)).height, 48);
        await tester.pumpWidget(
          _app(
            platform: platform,
            const CloudyDataTable(
              columns: _plainColumns,
              rows: [
                CloudyTableRow(
                  key: 'a',
                  cells: [Text('a'), Text('b'), Text('c')],
                ),
              ],
            ),
          ),
        );
        expect(tester.getSize(_cell('a', 0)).height, 40);
      }
    });

    testWidgets('a table is as high as its rows, wherever it is cut sideways: '
        'no line of a long cell is out of sight', (tester) async {
      for (var width = 260.0; width < 440; width += 6) {
        await tester.pumpWidget(
          _app(
            width: width,
            CloudyDataTable(
              key: UniqueKey(),
              columns: const [
                CloudyTableColumn(label: 'Service or machine'),
                CloudyTableColumn(label: 'Requests per second', numeric: true),
                CloudyTableColumn(label: 'State'),
              ],
              rows: const [
                CloudyTableRow(
                  key: 'a',
                  cells: [
                    Text('a name that goes on for longer than one line'),
                    Text('1,204'),
                    CloudyTag('Healthy'),
                  ],
                ),
              ],
            ),
          ),
        );
        expect(
          tester.getSize(_wrap).height,
          tester.getSize(find.byType(CloudyTableRows)).height,
          reason: '$width wide',
        );
      }
    });

    testWidgets('a finger and a pick move the tone of their own row alone, and '
        'no frame of it is laid out', (tester) async {
      Widget table(Set<Object> selected) => _app(
        CloudyDataTable(
          columns: _columns,
          rows: _rows(),
          selected: selected,
          onSelectionChanged: (_) {},
        ),
      );
      const p = cloudyMocha;
      await tester.pumpWidget(table(const {}));
      expect(
        [for (var i = 0; i < 4; i++) _ground(tester, i)],
        [p.surface1, p.surface1, p.surface1, p.surface1],
      );
      final finger = await tester.startGesture(
        tester.getCenter(_cell('billing-sync', 2)),
      );
      await tester.pump(const Duration(milliseconds: 120));
      expect(await costOf(tester), (builds: 0, layouts: 0));
      await tester.pumpAndSettle();
      expect(_ground(tester, 2), p.surface2);
      expect(_ground(tester, 1), p.surface1);
      await finger.up();
      await tester.pumpWidget(table(const {'billing-sync'}));
      await tester.pump();
      // The checkbox builds its own mark.
      expect((await costOf(tester)).layouts, 0);
      await tester.pumpAndSettle();
      expect(_ground(tester, 2), p.surface2);
      await tester.pumpWidget(table(const {}));
      await tester.pumpAndSettle();
      expect(_ground(tester, 2), p.surface1);
    });

    testWidgets('a long text keeps a column it can be read in, and the table '
        'scrolls sideways', (tester) async {
      Widget table(double minWidth, {double scale = 1}) => _app(
        width: 360,
        MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(scale)),
          child: CloudyDataTable(
            columns: [
              const CloudyTableColumn(label: 'Who'),
              CloudyTableColumn(label: 'Before', minWidth: minWidth),
              const CloudyTableColumn(label: 'Now'),
            ],
            rows: const [
              CloudyTableRow(
                key: 'a',
                cells: [
                  Text('Is logged in now'),
                  Text('Keeps the old cookie for thirty days, then signs in'),
                  Text('Loses it on the next visit and signs in once more'),
                ],
              ),
            ],
          ),
        ),
      );
      await tester.pumpWidget(table(CloudyTableColumn.readable));
      expect(tester.getSize(_cell('a', 1)).width, greaterThanOrEqualTo(164));
      expect(tester.getSize(_cell('a', 2)).width, greaterThanOrEqualTo(164));
      final scroll = tester.state<ScrollableState>(
        find.descendant(of: _wrap, matching: find.byType(Scrollable)),
      );
      expect(scroll.position.maxScrollExtent, greaterThan(0));
      await tester.pumpWidget(table(CloudyTableColumn.readable, scale: 2));
      expect(tester.getSize(_cell('a', 1)).width, greaterThanOrEqualTo(304));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(table(60));
      expect(tester.getSize(_cell('a', 1)).width, lessThan(164));
    });
  });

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
      await tester.tap(find.text('Service'));
      expect(seen, const [
        CloudyTableSort(key: 'p99', direction: CloudySortDirection.descending),
        CloudyTableSort(key: 'name', direction: CloudySortDirection.ascending),
      ]);
    });

    testWidgets('a column keeps its width and its place whether it sorts or '
        'not, and its arrow stays inside it', (tester) async {
      Rect? name;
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
        final nowName = tester.getRect(find.text('P99'));
        final nowHead = tester.getRect(_head(4));
        name ??= nowName;
        head ??= nowHead;
        expect(nowName, name, reason: direction.name);
        expect(nowHead, head, reason: direction.name);
        final arrow = tester.getRect(_sortIcon(4));
        expect(nowHead.expandToInclude(arrow), nowHead, reason: direction.name);
        expect(arrow.overlaps(nowName), isFalse, reason: direction.name);
      }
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

    testWidgets('without onSortChanged a sortable column is a plain header', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(CloudyDataTable(columns: _columns, rows: _rows())),
      );
      expect(_sortIcon(0), findsNothing);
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

    testWidgets('every select and sort target clears the iOS floor', (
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
      expect(tester.getSize(_cell('indexer', -1)), const Size(48, 48));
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

  testWidgets('an RTL table too wide for its wrap opens on its first column', (
    tester,
  ) async {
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
