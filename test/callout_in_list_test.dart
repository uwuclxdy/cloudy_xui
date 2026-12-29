// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A notice comes and goes in a list that somebody reads, drags or flings: the
// row under the finger stays under it, the row that is read stays where it is,
// and a fling goes as far as it would have gone.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/work.dart';

const Duration _frame = Duration(milliseconds: 16);

/// Which notices are away, by the row they stand over.
class _List extends StatefulWidget {
  const new({super.key, this.reverse = false});

  final bool reverse;

  @override
  State<_List> createState() => _ListState();
}

class _ListState extends State<_List> {
  final ScrollController scroll = ScrollController();
  final Set<int> away = {};

  void put(int over, {required bool shown}) =>
      setState(() => shown ? away.remove(over) : away.add(over));

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListView(
    controller: scroll,
    reverse: widget.reverse,
    children: [
      for (var i = 0; i < 80; i++) ...[
        if (i % 10 == 5)
          CloudyCallout(
            key: ValueKey('notice $i'),
            title: 'Over row $i',
            body: 'It takes some room of its own.',
            shown: !away.contains(i),
          ),
        SizedBox(key: ValueKey(i), height: 48, child: Text('Row $i')),
      ],
    ],
  );
}

Future<_ListState> _pump(
  WidgetTester tester, {
  bool reverse = false,
  double at = 0,
  Set<int> away = const {},
}) async {
  final key = GlobalKey<_ListState>();
  await tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme(),
      home: _List(key: key, reverse: reverse),
    ),
  );
  final list = key.currentState!;
  for (final over in away) {
    list.put(over, shown: false);
  }
  await tester.pumpAndSettle();
  list.scroll.jumpTo(at);
  await tester.pump();
  return list;
}

double _y(WidgetTester tester, int row) =>
    tester.getTopLeft(find.byKey(ValueKey(row))).dy;

void main() {
  for (final reverse in [false, true]) {
    for (final shown in [false, true]) {
      final way = shown ? 'opens' : 'closes';
      testWidgets('a notice $way beyond the finger of somebody who drags '
          '(reverse: $reverse): the row stays under the finger', (
        tester,
      ) async {
        final list = await _pump(
          tester,
          reverse: reverse,
          at: shown ? 300 : 460,
          away: shown ? {5, 15} : {},
        );
        // The notice over row 15 lies between the finger and the end the list
        // starts at; that over row 5 is out of sight there.
        const held = 17;
        final row = find.byKey(const ValueKey(held));
        final finger = await tester.startGesture(tester.getCenter(row));
        final before = _y(tester, held);
        // Past the slop, so that the list is at the finger from here on.
        await finger.moveBy(const Offset(0, -30));
        await tester.pump(_frame);
        final grip = _y(tester, held) - before;
        list
          ..put(5, shown: shown)
          ..put(15, shown: shown);
        var way = 0.0;
        for (var i = 0; i < 40; i++) {
          final step = i.isEven ? -3.0 : 1.0;
          way += step;
          await finger.moveBy(Offset(0, step));
          await tester.pump(_frame);
          expect(
            _y(tester, held) - before,
            moreOrLessEquals(grip + way, epsilon: 0.1),
            reason: 'frame $i',
          );
        }
        await finger.up();
        await tester.pumpAndSettle();
      });
    }

    testWidgets('a notice out of sight leaves (reverse: $reverse): what is '
        'read does not move', (tester) async {
      final list = await _pump(tester, reverse: reverse, at: 700);
      const read = 20;
      final before = _y(tester, read);
      list.put(5, shown: false);
      for (var i = 0; i < 40; i++) {
        await tester.pump(_frame);
        expect(_y(tester, read), moreOrLessEquals(before, epsilon: 0.01));
      }
    });
  }

  testWidgets('at the start of the list a row stays under a finger that rests '
      'on it, and glides home when the finger lets go', (tester) async {
    final list = await _pump(tester);
    const held = 7;
    final before = _y(tester, held);
    final finger = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey(held))),
    );
    list.put(5, shown: false);
    for (var i = 0; i < 40; i++) {
      await tester.pump(_frame);
      expect(_y(tester, held), moreOrLessEquals(before, epsilon: 0.1));
    }
    await finger.up();
    var last = before;
    while (tester.binding.hasScheduledFrame) {
      await tester.pump(_frame);
      final now = _y(tester, held);
      expect(last - now, inInclusiveRange(-0.5, 14), reason: 'no leap');
      last = now;
    }
    // Seven rows of 48, and nothing left of the notice.
    expect(last, moreOrLessEquals(7 * 48, epsilon: 0.1));
  });

  testWidgets('a notice that says more takes its room little by little, and a '
      'row under a finger stays there', (tester) async {
    late StateSetter change;
    var more = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: StatefulBuilder(
          builder: (context, set) {
            change = set;
            return ListView(
              children: [
                CloudyCallout(
                  title: 'A disk has failed',
                  body: more ? 'It stopped. ' * 60 : 'It stopped.',
                  actions: [if (more) const SizedBox(width: 80, height: 40)],
                ),
                for (var i = 0; i < 40; i++)
                  SizedBox(key: ValueKey(i), height: 48),
              ],
            );
          },
        ),
      ),
    );
    final small = _y(tester, 0);
    change(() => more = true);
    var last = small;
    for (var i = 0; i < 60; i++) {
      await tester.pump(_frame);
      final now = _y(tester, 0);
      expect(now, greaterThanOrEqualTo(last - 0.01));
      expect(now - last, lessThan(0.2 * 150), reason: 'frame $i');
      last = now;
    }
    expect(last - small, greaterThan(60));
    final finger = await tester.startGesture(Offset(100, _y(tester, 3) + 20));
    final held = _y(tester, 3);
    change(() => more = false);
    for (var i = 0; i < 40; i++) {
      await tester.pump(_frame);
      expect(_y(tester, 3), moreOrLessEquals(held, epsilon: 0.1));
    }
    await finger.up();
    await tester.pumpAndSettle();
    expect(_y(tester, 0), moreOrLessEquals(small, epsilon: 0.1));
  });

  testWidgets('a frame of its way builds nothing and lays out no row and no '
      'text', (tester) async {
    // It opens, so that no row comes into sight, which has to be built.
    final list = await _pump(tester, away: {5});
    list.put(5, shown: true);
    await tester.pump();
    await tester.pump(_frame);
    for (var i = 0; i < 4; i++) {
      final work = await workOf(tester, _frame);
      expect(work.builds, isEmpty, reason: '${tally(work.builds)}');
      expect(
        work.layouts.whereType<RenderParagraph>(),
        isEmpty,
        reason: '${tally(work.layouts)}',
      );
      // The fold, what holds it, and the list.
      expect(work.layouts.length, lessThan(12));
    }
  });

  testWidgets('a fling goes as far while a notice under it leaves', (
    tester,
  ) async {
    // Where a row is in every frame until the list stands.
    Future<List<double>> way({required bool folds}) async {
      await tester.pumpWidget(const SizedBox());
      final list = await _pump(tester, at: 200);
      await tester.flingFrom(const Offset(200, 500), const Offset(0, -80), 900);
      if (folds) list.put(5, shown: false);
      final way = <double>[];
      while (tester.binding.hasScheduledFrame) {
        await tester.pump(_frame);
        way.add(_y(tester, 14));
      }
      return way;
    }

    final alone = await way(folds: false);
    expect(alone.first - alone.last, greaterThan(60), reason: 'it flies');
    final beside = await way(folds: true);
    for (final (i, y) in alone.indexed) {
      expect(
        beside[i.clamp(0, beside.length - 1)],
        moreOrLessEquals(y, epsilon: 2),
        reason: 'frame $i',
      );
    }
  });
}
