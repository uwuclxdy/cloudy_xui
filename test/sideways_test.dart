// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A thumb that sets out to scroll may slip to the side first, and a quick push
// slants. Neither may be taken for the other: one archives, turns a page or
// moves a limit nobody meant to touch.
import 'dart:math' as math;
import 'dart:ui' show GestureSettings;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('a push that slants does what it says, and a scroll that slips '
      'first scrolls and does nothing else', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(400, 800)
      ..gestureSettings = const GestureSettings(physicalTouchSlop: 8);
    addTearDown(tester.view.reset);

    final did = <String>[];
    final list = ScrollController(initialScrollOffset: 600);
    final menu = CloudySideMenuController();
    final pages = CloudyTabPagesController();
    addTearDown(list.dispose);
    addTearDown(menu.dispose);
    menu.addListener(() => did.add(menu.isOpen ? 'menu' : 'shut'));

    Widget app(Widget Function(int row) row) => MaterialApp(
      key: UniqueKey(),
      theme: buildCloudyTheme(),
      home: Material(
        child: CloudySideMenu(
          controller: menu,
          menu: const Text('Folders'),
          child: Column(
            children: [
              Expanded(
                child: CloudyTabPages(
                  controller: pages,
                  selectedIndex: 0,
                  children: [
                    ListView(
                      controller: list,
                      children: [for (var i = 0; i < 40; i++) row(i)],
                    ),
                    const Text('Other page'),
                  ],
                ),
              ),
              CloudyTabBar(
                pages: pages,
                selectedIndex: 0,
                onSelected: (i) => did.add('page $i'),
                items: const [
                  CloudyTabBarItem(icon: CloudyIcons.home, label: 'Home'),
                  CloudyTabBarItem(icon: CloudyIcons.user, label: 'People'),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    Widget plain(int row) => SizedBox(height: 60, child: Text('Row $row'));
    Widget swiped(int row) => CloudySwipeActions(
      end: [
        CloudySwipeAction(
          icon: CloudyIcons.folder,
          label: 'Archive',
          farPush: true,
          onPressed: () => did.add('archive'),
        ),
      ],
      child: plain(row),
    );
    Widget limited(int row) => SizedBox(
      height: 100,
      child: CloudyMeter(
        label: 'Plan $row',
        value: 0.4,
        valueText: '40%',
        limit: 0.5,
        limitLabel: 'Switch $row',
        onLimitChanged: (_) {},
        onLimitChangeEnd: (_) => did.add('limit'),
      ),
    );

    Future<List<String>> goes(
      Widget Function(int row) row,
      List<Offset> moves,
    ) async {
      menu.close();
      await tester.pumpWidget(app(row));
      await tester.pumpAndSettle();
      list.jumpTo(600);
      await tester.pumpAndSettle();
      did.clear();
      final from = moves.first.dx < 0 ? 340.0 : 60.0;
      final lines = find.byKey(const ValueKey('cloudyMeterLine'));
      final high = row == limited ? tester.getCenter(lines.at(5)).dy : 342.0;
      final finger = await tester.startGesture(Offset(from, high));
      var at = Duration.zero;
      for (final move in moves) {
        at += const Duration(milliseconds: 16);
        await finger.moveBy(move, timeStamp: at);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await finger.up(timeStamp: at);
      await tester.pumpAndSettle();
      return did;
    }

    for (final (row, side, what) in [
      (swiped, -1, 'archive'),
      (plain, -1, 'page 1'),
      (plain, 1, 'menu'),
      (limited, -1, 'limit'),
    ]) {
      for (final slant in [-math.pi / 6, math.pi / 6]) {
        final step = Offset(side * 12 * math.cos(slant), 12 * math.sin(slant));
        expect(await goes(row, List.filled(24, step)), [
          what,
        ], reason: '$what, pushed at $slant');
        expect(list.offset, 600);
      }
      // A scroll that goes as far sideways, and as fast, as a push would have
      // to, and one that is over before the list has moved.
      for (final (count, up) in [(18, 30.0), (1, 8.0)]) {
        final moves = List.filled(count, Offset(side * 0.4 * up, -up));
        expect(
          await goes(row, [Offset(side * 10, 0), ...moves]),
          isEmpty,
          reason: '$what, after a slip and $count times $up up',
        );
        expect(list.offset, count == 1 ? 600 : greaterThan(740));
      }
    }
    // One that leans so far that it is a push at first: the climb undoes that
    // before the row has gone far enough to archive.
    const climb = Offset(-1.6, -2);
    expect(
      await goes(swiped, [const Offset(-10, 0), ...List.filled(110, climb)]),
      isEmpty,
    );
  });
}
