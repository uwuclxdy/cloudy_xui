// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyDataTable's scroller, with a seat beside it and a focus reveal of its
// own: a drag over the failure band still
// scrolls the table (the web's failure row sits inside `.table-wrap`'s
// scroller), an app's `OrderedTraversalPolicy` still orders focusable cells,
// a direction flip opens on column 1 under a `PageStorageKey` too, and a
// wrapped numeric sort label right-aligns its lines as
// `th.num-col { text-align: right }` does. The reveal follows the keyboard
// only: a mouse click that focuses a cut field leaves the wrap where it is,
// a control inside a cell's own horizontal scroller still comes into view,
// and a flip's reset dispatches no scroll notification during build.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const List<CloudyTableColumn> _cols = [
  CloudyTableColumn(label: 'Service', sortKey: 'name'),
  CloudyTableColumn(label: 'Status'),
  CloudyTableColumn(label: 'Region'),
  CloudyTableColumn(label: 'P50', numeric: true),
  CloudyTableColumn(label: 'P99', numeric: true, sortKey: 'p99'),
];

const List<CloudyTableRow> _rows = [
  CloudyTableRow(
    key: 'api',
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
final Finder _seat = find.byKey(const ValueKey('cloudyTableFailure'));
final Finder _scrollable = find.descendant(
  of: _wrap,
  matching: find.byType(Scrollable),
);
Finder _head(int c) => find.byKey(ValueKey(('cloudyTableHead', c)));

Widget _app(
  Widget child, {
  TextDirection dir = TextDirection.ltr,
  double width = 300,
}) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
  home: Directionality(
    textDirection: dir,
    child: Align(
      alignment: Alignment.topCenter,
      child: SizedBox(width: width, child: child),
    ),
  ),
);

String _focusedText(WidgetTester t) {
  final ctx = FocusManager.instance.primaryFocus!.context!;
  return t
      .widget<RichText>(
        find
            .descendant(
              of: find.byElementPredicate((e) => identical(e, ctx)),
              matching: find.byType(RichText),
            )
            .first,
      )
      .text
      .toPlainText();
}

void main() {
  testWidgets('a horizontal drag across the failure band scrolls the table', (
    t,
  ) async {
    await t.pumpWidget(
      _app(
        const CloudyDataTable(
          columns: _cols,
          rows: _rows,
          failure: CloudyCallout(
            variant: CloudyCalloutVariant.danger,
            body: 'The services list did not load.',
          ),
        ),
        width: 220,
      ),
    );
    await t.pumpAndSettle();
    final seat = t.getRect(_seat);
    await t.dragFrom(
      Offset(seat.center.dx, seat.top + 6),
      const Offset(-80, 0),
    );
    await t.pumpAndSettle();
    expect(
      t.state<ScrollableState>(_scrollable).position.pixels,
      greaterThan(0),
    );
  });

  testWidgets('an app OrderedTraversalPolicy still orders focusable cells', (
    t,
  ) async {
    Widget ordered(double o, String label) => FocusTraversalOrder(
      order: NumericFocusOrder(o),
      child: TextButton(onPressed: () {}, child: Text(label)),
    );
    await t.pumpWidget(
      _app(
        FocusTraversalGroup(
          policy: OrderedTraversalPolicy(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ordered(0, 'first'),
              CloudyDataTable(
                columns: const [
                  CloudyTableColumn(label: 'A'),
                  CloudyTableColumn(label: 'B'),
                ],
                rows: [
                  CloudyTableRow(
                    key: 'r',
                    cells: [ordered(3, 'o3'), ordered(1, 'o1')],
                  ),
                  CloudyTableRow(
                    key: 's',
                    cells: [ordered(2, 'o2'), ordered(9, 'o9')],
                  ),
                ],
              ),
              ordered(4, 'o4'),
            ],
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    final seq = <String>[];
    for (var i = 0; i < 6; i++) {
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await t.pumpAndSettle();
      seq.add(_focusedText(t));
    }
    expect(seq, ['first', 'o1', 'o2', 'o3', 'o4', 'o9']);
  });

  testWidgets('a flip under a PageStorageKey opens on column 1', (t) async {
    Widget page(TextDirection dir) => _app(
      const KeyedSubtree(
        key: PageStorageKey<String>('tablePage'),
        child: CloudyDataTable(columns: _cols, rows: _rows),
      ),
      dir: dir,
    );
    await t.pumpWidget(page(TextDirection.ltr));
    await t.pumpAndSettle();
    t.state<ScrollableState>(_scrollable).position.jumpTo(100);
    await t.pumpAndSettle();
    await t.pumpWidget(page(TextDirection.rtl));
    await t.pumpAndSettle();
    final wrap = t.getRect(_wrap);
    final first = t.getRect(_head(0));
    expect(first.right, lessThanOrEqualTo(wrap.right + 0.01));
    expect(first.left, greaterThanOrEqualTo(wrap.left));
  });

  testWidgets('a wrapped numeric sort label right-aligns its lines', (t) async {
    t.view.physicalSize = const Size(400, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
        home: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 360,
            child: CloudyDataTable(
              columns: const [
                CloudyTableColumn(label: 'Service'),
                CloudyTableColumn(label: 'Last deploy', sortKey: 'deploy'),
                CloudyTableColumn(label: 'Region'),
                CloudyTableColumn(label: 'Owner team'),
                CloudyTableColumn(
                  label: 'P99 latency',
                  minWidth: 0,
                  numeric: true,
                  sortKey: 'p99',
                ),
              ],
              rows: const [
                CloudyTableRow(
                  key: 'a',
                  cells: [
                    Text('api-gateway'),
                    Text('2026-11-08 21:50'),
                    Text('us-east-1'),
                    Text('platform'),
                    Text('84ms'),
                  ],
                ),
              ],
              onSortChanged: (_) {},
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    final para = t.renderObject<RenderParagraph>(
      find.descendant(of: _head(4), matching: find.byType(RichText)).first,
    );
    final text = para.text.toPlainText();
    final lines = para.getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: text.length),
    );
    expect(lines.length, 2, reason: 'the label wraps');
    // Each word's own ink: a wrapped line's box keeps the trailing space,
    // which Flutter hangs past the aligned edge and Chrome drops.
    final space = text.indexOf(' ');
    final first = para.getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: space),
    );
    final last = para.getBoxesForSelection(
      TextSelection(baseOffset: space + 1, extentOffset: text.length),
    );
    expect(first.single.right, closeTo(last.single.right, 0.5));
  });

  List<CloudyTableRow> farRows(Widget farCell) => [
    CloudyTableRow(
      key: 'api',
      cells: [
        const Text('api-gateway'),
        const Text('live'),
        const Text('us-east-1'),
        const Text('12ms'),
        farCell,
      ],
    ),
  ];
  ScrollPosition pos(WidgetTester t) =>
      t.state<ScrollableState>(_scrollable.first).position;

  testWidgets('a mouse click that focuses a cut field in a cell does not '
      'scroll the wrap', (t) async {
    await t.pumpWidget(
      _app(
        CloudyDataTable(
          columns: _cols,
          rows: farRows(
            const SizedBox(
              width: 80,
              child: Material(
                type: MaterialType.transparency,
                child: TextField(key: ValueKey('cellField')),
              ),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    final wrap = t.getRect(_wrap);
    final field = t.getRect(find.byKey(const ValueKey('cellField')));
    pos(
      t,
    ).jumpTo((field.center.dx - wrap.right).clamp(0.0, pos(t).maxScrollExtent));
    await t.pump();
    final before = pos(t).pixels;
    final visible = t
        .getRect(find.byKey(const ValueKey('cellField')))
        .intersect(wrap);
    final g = await t.createGesture(kind: PointerDeviceKind.mouse);
    await g.addPointer(location: visible.center);
    addTearDown(g.removePointer);
    await g.down(visible.center);
    await g.up();
    await t.pumpAndSettle();
    expect(
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<TextField>(),
      isNotNull,
      reason: 'the click focused the field',
    );
    expect(pos(t).pixels, before);
  });

  testWidgets('Tab onto a control inside a cell that scrolls horizontally '
      'shows it under RTL', (t) async {
    await t.pumpWidget(
      _app(
        CloudyDataTable(
          columns: _cols,
          rows: farRows(
            SizedBox(
              width: 60,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: TextButton(onPressed: () {}, child: const Text('go')),
              ),
            ),
          ),
          onSortChanged: (_) {},
        ),
        dir: TextDirection.rtl,
      ),
    );
    await t.pumpAndSettle();
    bool inCellScroller() =>
        FocusManager.instance.primaryFocus?.context
            ?.findAncestorWidgetOfExactType<SingleChildScrollView>() !=
        null;
    for (var i = 0; i < 8 && !inCellScroller(); i++) {
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await t.pumpAndSettle();
    }
    expect(inCellScroller(), isTrue, reason: 'Tab reaches the cell button');
    final r = FocusManager.instance.primaryFocus!.rect;
    final w = t.getRect(_wrap);
    expect(r.left, greaterThanOrEqualTo(w.left));
    expect(r.right, lessThanOrEqualTo(w.right));
  });

  testWidgets('a flip under an app ScrollNotification listener that sets '
      'state throws nothing', (t) async {
    late StateSetter outer;
    var dir = TextDirection.ltr;
    var count = 0;
    await t.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) {
          outer = setState;
          return _app(
            NotificationListener<ScrollNotification>(
              onNotification: (_) {
                setState(() => count++);
                return false;
              },
              child: CloudyDataTable(
                columns: _cols,
                rows: farRows(const Text('84ms')),
              ),
            ),
            dir: dir,
          );
        },
      ),
    );
    await t.pumpAndSettle();
    pos(t).jumpTo(60);
    await t.pumpAndSettle();
    outer(() => dir = TextDirection.rtl);
    await t.pump();
    expect(t.takeException(), isNull);
    expect(count, greaterThan(0));
  });

  for (final dir in TextDirection.values) {
    testWidgets('a flip during a fling settles on column 1 (${dir.name})', (
      t,
    ) async {
      final cols = [
        for (var i = 0; i < 14; i++) CloudyTableColumn(label: 'Column $i'),
      ];
      final rows = [
        CloudyTableRow(
          key: 'a',
          cells: [for (var i = 0; i < 14; i++) Text('value-$i')],
        ),
      ];
      Widget page(TextDirection d) => _app(
        CloudyDataTable(columns: cols, rows: rows),
        dir: d,
      );
      final other = dir == TextDirection.ltr
          ? TextDirection.rtl
          : TextDirection.ltr;
      await t.pumpWidget(page(dir));
      await t.pumpAndSettle();
      await t.fling(
        _wrap,
        Offset(dir == TextDirection.ltr ? -120 : 120, 0),
        2500,
      );
      await t.pump(const Duration(milliseconds: 16));
      await t.pump(const Duration(milliseconds: 16));
      expect(pos(t).pixels, greaterThan(0), reason: 'the fling is running');
      await t.pumpWidget(page(other));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      final w = t.getRect(_wrap);
      final c1 = t.getRect(_head(0));
      expect(c1.left, greaterThanOrEqualTo(w.left - 0.01));
      expect(c1.right, lessThanOrEqualTo(w.right + 0.01));
    });
  }
}
