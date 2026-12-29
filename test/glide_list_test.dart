// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The gliding list: what is read stays where it is whatever changes, a finger
// stops everything, a tap never lands on a row that is on its way, only the
// rows in sight are built, and a page finds its row again.
//
// ignore_for_file: unnecessary_type_name_in_constructor
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/whole_things.dart';

const Size _screen = Size(400, 800);
const Duration _frame = Duration(milliseconds: 16);
const double _head = CloudyControls.head;

/// The rows' heights by id: mixed, so an estimate is never right by chance.
double _heightOf(int id) => 60.0 + id % 4 * 14;

/// A row nothing happens to when a finger is on it.
Widget _plain(int id) =>
    SizedBox(height: _heightOf(id), child: Text('Row $id'));

class _List extends StatefulWidget {
  const _List({
    this.count = 60,
    this.reduce = false,
    this.blocks = false,
    this.row,
    this.same,
  });

  final int count;
  final bool reduce;
  final bool blocks;
  final Widget Function(int id)? row;
  final bool Function(int was, int now)? same;

  @override
  State<_List> createState() => _ListState();
}

class _ListState extends State<_List> {
  final ScrollController scroll = ScrollController();
  final GlobalKey<NavigatorState> navigator = GlobalKey();
  late List<int> _rows = [for (var i = 0; i < widget.count; i++) i];
  final List<int> pressed = [];
  final Map<int, int> builds = {};

  List<int> get rows => _rows;
  set rows(List<int> value) => setState(() => _rows = value);

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  Widget _row(BuildContext context, int id) {
    builds[id] = (builds[id] ?? 0) + 1;
    return widget.row?.call(id) ??
        CloudyBlockRow.pressable(
          id: id,
          minHeight: _heightOf(id),
          onPressed: () {
            pressed.add(id);
            navigator.currentState!.push(
              CloudyPageRoute<void>(
                from: id,
                builder: (_) =>
                    CloudyScreen(body: (context, padding) => Text('Page $id')),
              ),
            );
          },
          semanticLabel: 'Row $id',
          child: Text('Row $id'),
        );
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    navigatorKey: navigator,
    theme: buildCloudyTheme(),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: widget.reduce),
      child: child!,
    ),
    home: Builder(
      builder: (context) => CloudyScreen(
        head: const SizedBox(),
        body: (context, padding) => CloudyGlideList<int>(
          items: rows,
          idOf: (id) => id,
          // Blocks in the tests of what stays, bare rows where heights count.
          toneOf: widget.blocks
              ? (id) => id % 7 < 3 ? CloudyTone.plain : null
              : null,
          same: widget.same,
          controller: scroll,
          padding: padding,
          builder: _row,
        ),
      ),
    ),
  );
}

Future<_ListState> _pump(WidgetTester tester, [_List list = const _List()]) {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = _screen;
  addTearDown(tester.view.reset);
  return tester
      .pumpWidget(list)
      .then((_) => tester.state<_ListState>(find.byType(_List)));
}

Future<void> _run(WidgetTester tester, [int frames = 60]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(_frame);
  }
}

/// Where the words of row [id] stand on the screen; null when nobody sees it.
double? _top(int id) {
  final found = find.text('Row $id').evaluate();
  if (found.isEmpty) return null;
  final box = found.single.renderObject! as RenderBox;
  return box.localToGlobal(Offset.zero).dy;
}

void main() {
  group('what is read stays', () {
    // Row 12 lies in the middle of the screen in every case.
    List<int> without(List<int> rows, List<int> ids) =>
        rows.where((id) => !ids.contains(id)).toList();
    for (final (name, change) in <(String, List<int> Function(List<int>))>[
      ('a row comes on top', (rows) => [100, ...rows]),
      (
        'forty come on top',
        (rows) => [for (var i = 100; i < 140; i++) i, ...rows],
      ),
      ('rows above are gone', (rows) => without(rows, [1, 3, 4])),
      ('the row cut by the top edge is gone', (rows) => without(rows, [7])),
      (
        'a row above goes below',
        (rows) => [
          ...without(rows, [2]),
          2,
        ],
      ),
      (
        'one from below goes to the top',
        (rows) => [
          50,
          ...without(rows, [50]),
        ],
      ),
      (
        'rows below come and go',
        (rows) {
          final some = without(rows, [15, 40]);
          return [...some.take(17), 200, 201, ...some.skip(17)];
        },
      ),
    ]) {
      testWidgets(name, (tester) async {
        final list = await _pump(tester, const _List(blocks: true));
        list.scroll.jumpTo(620);
        await tester.pump();
        final before = _top(12);
        expect(before, isNotNull);
        list.rows = change(list.rows);
        for (var i = 0; i < 50; i++) {
          await tester.pump(i == 0 ? Duration.zero : _frame);
          expect(_top(12), moreOrLessEquals(before!, epsilon: 0.01));
        }
      });
    }

    testWidgets('under a finger that scrolls while all of it happens', (
      tester,
    ) async {
      final list = await _pump(tester, const _List(blocks: true));
      list.scroll.jumpTo(620);
      await tester.pump();
      final random = math.Random(4);
      final finger = await tester.startGesture(const Offset(200, 400));
      await finger.moveBy(const Offset(0, -30));
      await tester.pump(_frame);
      final before = _top(12)!;
      var way = 0.0;
      for (var i = 0; i < 60; i++) {
        final step = (random.nextInt(9) - 4).toDouble();
        way += step;
        await finger.moveBy(Offset(0, step));
        if (i % 6 == 0) {
          final next = [...list.rows, 300 + i]..shuffle(random);
          list.rows = next.where((id) => id != 3 + i ~/ 6).toList();
        }
        await tester.pump(_frame);
        expect(_top(12), moreOrLessEquals(before + way, epsilon: 0.01));
      }
      await finger.up();
      await _run(tester);
    });
  });

  testWidgets(
    'in every frame a thing in a row is whole or not there: under one '
    'that passes over it, and in one that goes or comes',
    (tester) async {
      const picture = Key('picture');
      var rows = [0, 1, 2];
      late StateSetter set;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(),
          home: RepaintBoundary(
            key: picture,
            child: StatefulBuilder(
              builder: (context, setState) {
                set = setState;
                return CloudyGlideList<int>(
                  items: rows,
                  idOf: (id) => id,
                  toneOf: (id) => CloudyTone.plain,
                  builder: (context, id) => CloudyBlockRow(
                    child: Column(
                      children: [
                        const SizedBox(height: 6),
                        Thing(2 * id),
                        const SizedBox(height: 14),
                        Thing(2 * id + 1),
                        const SizedBox(height: 6),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
      Future<Map<int, int>> go(List<int> to) {
        set(() => rows = to);
        return expectWholeThings(tester, find.byKey(picture));
      }

      // Row 0 travels over the other two, and is there in every frame.
      final passed = await go([1, 2, 0]);
      expect([passed[0], passed[1]], [30, 30]);
      // Gone, its things are away long before its room has closed.
      final left = await go([1, 0]);
      expect([left[4] ?? 0, left[5] ?? 0], everyElement(lessThan(8)));
      final came = await go([1, 2, 0]);
      expect(came[4], inExclusiveRange(20, 30));
      expect(await thingsSeen(tester, find.byKey(picture)), hasLength(6));
    },
  );

  testWidgets('at its very top the list shows what comes', (tester) async {
    final list = await _pump(tester);
    final first = _top(0)!;
    list.rows = [100, ...list.rows];
    await tester.pump();
    expect(_top(0), first);
    await _run(tester, 4);
    expect(_top(0), greaterThan(first + 5));
    await _run(tester);
    expect(_top(100), first);
    // Rows are as high as they say; the words stand in the middle of them.
    expect(
      tester.getTopLeft(find.bySemanticsLabel('Row 0')).dy,
      _head + CloudySpace.edge + _heightOf(100),
    );
  });

  group('a finger comes first', () {
    testWidgets('every row stops, and goes on a third of a second after', (
      tester,
    ) async {
      final list = await _pump(tester, const _List(row: _plain));
      list.rows = [...list.rows.skip(1).take(5), 0, ...list.rows.skip(6)];
      await tester.pump();
      await _run(tester, 6);
      final finger = await tester.startGesture(const Offset(200, 700));
      await tester.pump(_frame);
      final stood = [for (var id = 0; id < 7; id++) _top(id)];
      // What changes in the meantime waits as well.
      list.rows = list.rows.reversed.toList();
      await _run(tester, 30);
      expect([for (var id = 0; id < 7; id++) _top(id)], stood);
      await finger.up();
      await _run(tester, 19);
      expect([for (var id = 0; id < 7; id++) _top(id)], stood);
      await _run(tester);
      expect(_top(59), isNotNull);
      expect(_top(0), isNull);
    });

    testWidgets('a tap on a row on its way only stops it', (tester) async {
      final list = await _pump(tester);
      list.rows = [...list.rows.skip(1).take(6), 0, ...list.rows.skip(7)];
      await tester.pump();
      await _run(tester, 6);
      for (var i = 0; i < 10; i++) {
        await tester.tapAt(Offset(200, _top(0)! + 5));
        await tester.pump(_frame);
      }
      expect(list.pressed, isEmpty);
      await _run(tester);
      await tester.tap(find.text('Row 0'));
      await _run(tester);
      expect(list.pressed, [0]);
    });
  });

  testWidgets('a row keeps its state on the way, and a field its focus out of '
      'sight', (tester) async {
    final list = await _pump(
      tester,
      _List(
        row: (id) => SizedBox(
          height: _heightOf(id),
          child: Material(
            type: MaterialType.transparency,
            child: id == 2 ? const TextField() : Text('Row $id'),
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'half a thought');
    list.rows = [...list.rows.where((id) => id != 2).take(7), 2, 3000];
    await _run(tester);
    list.rows = [2, for (var i = 5; i < 60; i++) i];
    await _run(tester);
    list.scroll.jumpTo(2500);
    await _run(tester, 3);
    list.scroll.jumpTo(0);
    await _run(tester, 3);
    final field = tester.state<EditableTextState>(find.byType(EditableText));
    expect(field.textEditingValue.text, 'half a thought');
    expect(field.widget.focusNode.hasFocus, isTrue);
  });

  group('only what is in sight is built', () {
    testWidgets(
      '500 rows whose order changes ten times a second still scroll',
      (tester) async {
        final list = await _pump(tester, const _List(count: 500));
        final random = math.Random(1);
        list.scroll.jumpTo(9000);
        await _run(tester, 3);
        var most = 0;
        for (var i = 0; i < 120; i++) {
          if (i == 40) {
            await tester.fling(
              find.byType(CloudyGlideList<int>),
              const Offset(0, -200),
              3000,
            );
          }
          if (i % 6 == 0) list.rows = [...list.rows]..shuffle(random);
          await tester.pump(_frame);
          most = math.max(
            most,
            find.byType(CloudyBlockRow, skipOffstage: false).evaluate().length,
          );
        }
        // 800 of screen and 250 over and under it hold 16 of these rows at the
        // most; those on their way out of sight come on top.
        expect(most, lessThan(60));
        expect(list.scroll.offset, greaterThan(9400));
        await _run(tester);
        expect(
          find.byType(CloudyBlockRow, skipOffstage: false).evaluate().length,
          lessThan(22),
        );
      },
    );

    testWidgets('a fling through 5,000 rows builds no more than through 50', (
      tester,
    ) async {
      final most = <int>[];
      for (final count in [50, 5000]) {
        await tester.pumpWidget(const SizedBox());
        final list = await _pump(tester, _List(count: count));
        expect(list.builds.length, lessThan(20));
        list.builds.clear();
        await tester.fling(
          find.byType(CloudyGlideList<int>),
          const Offset(0, -300),
          4000,
        );
        var built = 0;
        for (var i = 0; i < 40; i++) {
          final before = list.builds.length;
          await tester.pump(_frame);
          built = math.max(built, list.builds.length - before);
        }
        most.add(built);
      }
      expect(most.last, lessThanOrEqualTo(most.first));
      expect(most.last, lessThan(4));
    });

    testWidgets('a change builds what changed when the app says what is the '
        'same', (tester) async {
      final list = await _pump(tester, const _List(same: identical));
      list.builds.clear();
      list.rows = [...list.rows.skip(1).take(4), 0, ...list.rows.skip(5)];
      await _run(tester);
      expect(list.builds, isEmpty);
    });
  });

  testWidgets('under reduced motion nothing travels', (tester) async {
    final list = await _pump(tester, const _List(reduce: true));
    list.rows = [100, ...list.rows.skip(1).take(4), 0, ...list.rows.skip(5)];
    await tester.pump();
    final stood = [
      for (final id in [100, 1, 2, 3, 4, 0, 5]) _top(id),
    ];
    await _run(tester);
    expect([
      for (final id in [100, 1, 2, 3, 4, 0, 5]) _top(id),
    ], stood);
  });

  testWidgets('a page closes into where its row is while the list is flung and '
      'the row changes its place', (tester) async {
    final list = await _pump(tester);
    list.scroll.jumpTo(300);
    await _run(tester, 3);
    await tester.tap(find.text('Row 9'));
    await _run(tester);
    expect(find.text('Page 9'), findsOneWidget);
    list.navigator.currentState!.pop();
    await tester.pump(_frame);
    // The list rolls by itself, as after a fling, and the row goes up by four.
    (list.scroll.position as ScrollPositionWithSingleContext).goBallistic(500);
    final rows = [...list.rows]..remove(9);
    list.rows = [...rows.take(5), 9, ...rows.skip(5)];
    Rect? card;
    double? gap;
    for (var i = 0; i < 60; i++) {
      await tester.pump(_frame);
      final found = find.text('Page 9', skipOffstage: false).evaluate();
      if (found.isEmpty) break;
      card = _card(tester);
      final row = tester.getRect(find.bySemanticsLabel('Row 9'));
      gap = (card.topLeft - row.topLeft).distance;
    }
    expect(card, isNotNull);
    expect(gap, lessThan(1));
    expect(list.scroll.offset, greaterThan(320));
  });

  testWidgets('a row under a finger stays there while one over it folds, and a '
      'fling goes its way', (tester) async {
    late StateSetter set;
    var open = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: Material(
          child: StatefulBuilder(
            builder: (context, setState) {
              set = setState;
              return CloudyGlideList<int>(
                items: [for (var i = 0; i < 40; i++) i],
                idOf: (i) => i,
                builder: (context, i) => Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(height: 56, child: Text('row $i')),
                    CloudyFold(
                      open: open && i == 2,
                      child: const SizedBox(height: 160),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
    final row = find.text('row 6');
    double y() => tester.getTopLeft(row).dy;
    for (final opens in [true, false]) {
      final finger = await tester.startGesture(tester.getCenter(row));
      await finger.moveBy(const Offset(0, -20));
      await tester.pump(_frame);
      final at = y();
      set(() => open = opens);
      for (var i = 1; i <= 24; i++) {
        await finger.moveBy(const Offset(0, -1), timeStamp: _frame * i);
        await tester.pump(_frame);
        expect(y(), closeTo(at - i, 0.01), reason: 'open $opens, frame $i');
      }
      if (!opens) {
        set(() => open = true);
        for (var i = 1; i <= 4; i++) {
          await finger.moveBy(
            const Offset(0, 10),
            timeStamp: _frame * (24 + i),
          );
          await tester.pump(_frame);
        }
        await finger.up(timeStamp: _frame * 28);
        await tester.pump(_frame);
        // A fling only slows down.
        var (last, step) = (y(), double.infinity);
        for (var i = 0; i < 20; i++) {
          await tester.pump(_frame);
          final now = y() - last;
          expect(now, inInclusiveRange(0, step + 0.01), reason: 'frame $i');
          (last, step) = (y(), now);
        }
      } else {
        await finger.moveBy(const Offset(0, 44));
        await finger.up();
      }
      await tester.pumpAndSettle();
    }
  });
}

/// The rectangle the page on top is seen through.
Rect _card(WidgetTester tester) {
  Rect? card;
  void visit(Layer layer) {
    if (layer is ClipRRectLayer && layer.clipRRect!.width > 300) {
      card = layer.clipRRect!.outerRect;
    }
    if (layer is ContainerLayer) {
      for (var at = layer.firstChild; at != null; at = at.nextSibling) {
        visit(at);
      }
    }
  }

  visit(tester.binding.renderViews.first.debugLayer!);
  return card!;
}
