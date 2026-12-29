// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The rows of a data table on their way: a sort and a filter move the rows that
// stay, one that is gone lets go of touch and reader at once, and the first
// column stays in sight, in touch and in a reader's reach while the rest
// scrolls sideways.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/frame_counts.dart';
import 'helpers/glide_oracle.dart';
import 'helpers/hit_ring.dart' show semanticsRectInView;

const _columns = [
  CloudyTableColumn(label: 'Service', sortKey: 'name'),
  CloudyTableColumn(label: 'Region'),
  CloudyTableColumn(label: 'P99', numeric: true),
];

const _long = 'Signs people out after ninety days without a single visit';

CloudyDataTable _table(
  List<String> names, {
  ValueChanged<Set<Object>>? onPicked,
  bool wide = false,
}) => CloudyDataTable(
  columns: [
    ..._columns,
    if (wide) const CloudyTableColumn(label: 'Change'),
    if (wide) const CloudyTableColumn(label: 'Before'),
  ],
  rows: [
    for (final name in names)
      CloudyTableRow(
        key: name,
        selectLabel: 'Pick $name',
        cells: [
          Text(name),
          Text('eu $name'),
          const Text('12'),
          if (wide) const Text(_long),
          if (wide) const Text(_long),
        ],
      ),
  ],
  onSortChanged: (_) {},
  onSelectionChanged: onPicked,
);

Widget _app(
  Widget child, {
  bool reduce = false,
  TextDirection direction = TextDirection.ltr,
}) => MaterialApp(
  theme: buildCloudyTheme(),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
    child: Directionality(textDirection: direction, child: child!),
  ),
  home: Align(
    alignment: Alignment.topLeft,
    child: SizedBox(width: 360, child: child),
  ),
);

double _top(WidgetTester tester, String name) =>
    tester.getTopLeft(find.text(name)).dy;

ScrollPosition _sideways(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.descendant(
        of: find.byKey(const ValueKey('cloudyTableWrap')),
        matching: find.byType(Scrollable),
      ),
    )
    .position;

void main() {
  testWidgets('a sorted row goes to its place, a second sort takes it from '
      'where it is at its speed, and no frame builds or lays out', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_table(['a', 'b', 'c'])));
    final (from, to) = (_top(tester, 'a'), _top(tester, 'c'));
    await tester.pumpWidget(_app(_table(['c', 'b', 'a'])));
    expect(_top(tester, 'a'), from);
    const some = Duration(milliseconds: 80);
    await tester.pump(some);
    final way = glideFrom(travelSpring, from, to, 0, some);
    expect(_top(tester, 'a'), closeTo(way.at, 0.01));
    expect(_top(tester, 'b'), moreOrLessEquals((from + to) / 2));
    await tester.pumpWidget(_app(_table(['a', 'b', 'c'])));
    expect(_top(tester, 'a'), closeTo(way.at, 0.01));
    await tester.pump(some);
    expect(
      _top(tester, 'a'),
      closeTo(glideFrom(travelSpring, way.at, from, way.speed, some).at, 0.01),
    );
    expect(await costOf(tester), (builds: 0, layouts: 0));
    await tester.pumpAndSettle();
    expect(_top(tester, 'a'), from);
  });

  testWidgets('under reduced motion a sorted row stands there at once', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_table(['a', 'b']), reduce: true));
    final to = _top(tester, 'b');
    await tester.pumpWidget(_app(_table(['b', 'a']), reduce: true));
    expect(_top(tester, 'a'), to);
  });

  testWidgets('a turned phone and a new text size leave no row on its way', (
    tester,
  ) async {
    Widget app(double width, double scale) => _app(
      Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: width,
          child: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: CloudyDataTable(
              columns: const [
                CloudyTableColumn(label: 'Service'),
                CloudyTableColumn(label: 'Change'),
              ],
              rows: [
                for (final name in ['a', 'b'])
                  CloudyTableRow(
                    key: name,
                    cells: [Text(name), const Text(_long)],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(app(360, 1));
    final height = tester.getSize(find.byType(CloudyDataTable)).height;
    await tester.pumpWidget(app(220, 1));
    expect(
      tester.getSize(find.byType(CloudyDataTable)).height,
      greaterThan(height),
    );
    expect(tester.hasRunningAnimations, isFalse);
    await tester.pumpWidget(app(220, 1.5));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('a row that is gone takes no touch, no key and no word of a '
      'reader while it fades, and the room goes with it', (tester) async {
    final handle = tester.ensureSemantics();
    final picked = <Set<Object>>[];
    var presses = 0;
    Widget app({required bool all}) => _app(
      CloudyDataTable(
        columns: const [CloudyTableColumn(label: 'Service')],
        rows: [
          for (final name in ['a', if (all) 'gone', if (all) 'c'])
            CloudyTableRow(
              key: name,
              selectLabel: 'Pick $name',
              cells: [
                Focus(
                  onKeyEvent: (_, _) {
                    presses++;
                    return KeyEventResult.handled;
                  },
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => presses++,
                    child: Text(name),
                  ),
                ),
              ],
            ),
        ],
        onSelectionChanged: picked.add,
      ),
    );
    await tester.pumpWidget(app(all: true));
    final height = tester.getSize(find.byType(CloudyDataTable)).height;
    Focus.of(tester.element(find.text('gone'))).requestFocus();
    await tester.pump();
    await tester.pumpWidget(app(all: false));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('gone'), findsOneWidget);
    await tester.tapAt(tester.getCenter(find.text('gone')));
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(picked, isEmpty);
    expect(presses, 0);
    expect([
      for (final node in tester.semantics.simulatedAccessibilityTraversal())
        if (node.label.contains('gone')) node.label,
    ], isEmpty);
    final now = tester.getSize(find.byType(CloudyDataTable)).height;
    expect(now, inExclusiveRange(height - 100, height));
    await tester.pumpAndSettle();
    expect(find.text('gone'), findsNothing);
    expect(tester.getSize(find.byType(CloudyDataTable)).height, height - 100);
    handle.dispose();
  });

  testWidgets('a cell that grows by itself takes its row and the table along', (
    tester,
  ) async {
    final height = ValueNotifier<double>(20);
    addTearDown(height.dispose);
    await tester.pumpWidget(
      _app(
        CloudyDataTable(
          columns: const [CloudyTableColumn(label: 'Service')],
          rows: [
            CloudyTableRow(
              key: 1,
              cells: [
                ValueListenableBuilder(
                  valueListenable: height,
                  builder: (_, height, _) => SizedBox(height: height),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    final before = tester.getSize(find.byType(CloudyDataTable)).height;
    height.value = 70;
    await tester.pump();
    expect(tester.getSize(find.byType(CloudyDataTable)).height, before + 50);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets(
    'a row of a list that a finger drags stays under it while a table '
    'over it loses rows',
    (tester) async {
      Widget app(List<String> names) => _app(
        ListView(
          children: [
            // The finger lands under the table.
            const SizedBox(height: 360),
            _table(names),
            for (var i = 0; i < 30; i++)
              SizedBox(height: 50, child: Text('row $i')),
          ],
        ),
      );
      await tester.pumpWidget(app(['a', 'b', 'c', 'd']));
      final finger = await tester.startGesture(const Offset(100, 590));
      await finger.moveBy(const Offset(0, -20));
      await finger.moveBy(const Offset(0, -480));
      await tester.pump();
      final held = find.text('row 5');
      final at = tester.getTopLeft(held).dy;
      await tester.pumpWidget(app(['a']));
      for (var i = 1; i < 30; i++) {
        await finger.moveBy(const Offset(0, -1));
        await tester.pump(const Duration(milliseconds: 16));
        expect(tester.getTopLeft(held).dy, closeTo(at - i, 0.5), reason: '$i');
      }
      await finger.up();
      await tester.pumpAndSettle();
    },
  );

  testWidgets('a tap lands on the row that is seen there', (tester) async {
    final picked = <Set<Object>>[];
    Widget app(List<String> names) => _app(_table(names, onPicked: picked.add));
    await tester.pumpWidget(app(['a', 'b', 'c', 'd']));
    final last = _top(tester, 'd');
    await tester.pumpWidget(app(['d', 'a', 'b', 'c']));
    await tester.pump(const Duration(milliseconds: 40));
    expect(_top(tester, 'd'), inExclusiveRange(last / 2, last));
    await tester.tapAt(tester.getCenter(find.text('d')));
    expect(picked.single, {'d'});
    await tester.pumpAndSettle();
  });

  testWidgets('the names of the columns stay in sight and in touch while the '
      'page scrolls through the rows, whichever way it grows', (tester) async {
    for (final reverse in [false, true]) {
      final sorts = <CloudyTableSort>[];
      final picked = <Set<Object>>[];
      final page = ScrollController();
      addTearDown(page.dispose);
      await tester.pumpWidget(
        _app(
          SizedBox(
            key: UniqueKey(),
            height: 300,
            child: ListView(
              controller: page,
              reverse: reverse,
              children: [
                const SizedBox(height: 80),
                CloudyDataTable(
                  columns: _columns,
                  rows: [
                    for (var i = 0; i < 40; i++)
                      CloudyTableRow(
                        key: i,
                        cells: [Text('n$i'), const Text('eu'), const Text('1')],
                      ),
                  ],
                  onSortChanged: sorts.add,
                  onSelectionChanged: picked.add,
                ),
                const SizedBox(height: 400),
              ],
            ),
          ),
        ),
      );
      final name = find.text('Service');
      Future<double> at(double pixels) async {
        page.jumpTo(pixels);
        await tester.pump();
        return tester.getCenter(name).dy;
      }

      final all = page.position.maxScrollExtent;
      for (final share in [0.3, 0.5, 0.35]) {
        expect(await at(all * share), inInclusiveRange(10, 40));
        await tester.tapAt(tester.getCenter(name));
        await tester.pumpAndSettle();
      }
      expect(sorts, hasLength(3), reason: 'reverse: $reverse');
      expect(picked, isEmpty, reason: 'reverse: $reverse');
    }
  });

  testWidgets('a reader walks the rows in the order of the last sort', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    List<String> read() => [
      for (final node in tester.semantics.simulatedAccessibilityTraversal())
        if (node.label.startsWith('eu ')) node.label,
    ];
    await tester.pumpWidget(_app(_table(['a', 'b', 'c'])));
    expect(read(), ['eu a', 'eu b', 'eu c']);
    await tester.pumpWidget(_app(_table(['c', 'a', 'b'])));
    await tester.pumpAndSettle();
    expect(read(), ['eu c', 'eu a', 'eu b']);
    handle.dispose();
  });

  for (final direction in TextDirection.values) {
    testWidgets('the first column stays in sight, in touch and in reach of a '
        'reader (${direction.name})', (tester) async {
      final handle = tester.ensureSemantics();
      final picked = <Set<Object>>[];
      await tester.pumpWidget(
        _app(
          _table(['a', 'b'], onPicked: picked.add, wide: true),
          direction: direction,
        ),
      );
      final wrap = tester.getRect(find.byType(CloudyDataTable));
      final name = find.byKey(
        const ValueKey<(String, Object, int)>(('cloudyTableCell', 'a', 0)),
      );
      final head = find.byKey(const ValueKey(('cloudyTableHead', 0)));
      _sideways(tester).jumpTo(200);
      await tester.pump();
      double inset(Finder cell) => direction == TextDirection.ltr
          ? tester.getRect(cell).left - wrap.left
          : wrap.right - tester.getRect(cell).right;
      expect(inset(name), moreOrLessEquals(0, epsilon: 0.01));
      expect(inset(head), moreOrLessEquals(0, epsilon: 0.01));
      await tester.tapAt(tester.getCenter(name));
      expect(picked.single, {'a'});
      final node = tester.getSemantics(find.text('a'));
      expect(
        semanticsRectInView(tester, node).overlaps(tester.getRect(name)),
        isTrue,
      );
      handle.dispose();
    });
  }

  testWidgets('a first column that takes more than half of the place scrolls '
      'as any', (tester) async {
    await tester.pumpWidget(
      _app(
        const CloudyDataTable(
          columns: [
            CloudyTableColumn(label: 'Change', minWidth: 200),
            CloudyTableColumn(label: 'Before', minWidth: 200),
          ],
          rows: [
            CloudyTableRow(key: 1, cells: [Text(_long), Text(_long)]),
          ],
        ),
      ),
    );
    final head = find.text('Change');
    final at = tester.getTopLeft(head).dx;
    _sideways(tester).jumpTo(50);
    await tester.pump();
    expect(tester.getTopLeft(head).dx, at - 50);
  });

  testWidgets('focus that walks back comes out from under the column that '
      'stays', (tester) async {
    final strategy = FocusManager.instance.highlightStrategy;
    addTearDown(() => FocusManager.instance.highlightStrategy = strategy);
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    final nodes = [for (var i = 0; i < 3; i++) FocusNode()];
    addTearDown(() {
      for (final node in nodes) {
        node.dispose();
      }
    });
    await tester.pumpWidget(
      _app(
        CloudyDataTable(
          columns: const [
            CloudyTableColumn(label: 'Service'),
            CloudyTableColumn(label: 'One'),
            CloudyTableColumn(label: 'Two'),
            CloudyTableColumn(label: 'Three'),
          ],
          rows: [
            CloudyTableRow(
              key: 1,
              cells: [
                const Text('checkout'),
                for (final node in nodes)
                  Focus(
                    focusNode: node,
                    child: const SizedBox(width: 150, height: 20),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
    nodes[2].requestFocus();
    await tester.pump();
    _sideways(tester).jumpTo(_sideways(tester).maxScrollExtent);
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    expect(nodes[0].hasPrimaryFocus, isTrue);
    expect(
      nodes[0].rect.left,
      greaterThanOrEqualTo(
        tester
            .getRect(
              find.byKey(
                const ValueKey<(String, Object, int)>((
                  'cloudyTableCell',
                  1,
                  0,
                )),
              ),
            )
            .right,
      ),
    );
  });
}
