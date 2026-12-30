// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

import 'dart:ui' as ui;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/tab_bar.dart' show debugCloudyTabTile;
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/haptics.dart';

const _frame = Duration(milliseconds: 16);

class _Tabs {
  new(this.tester, {required this.rtl});

  final WidgetTester tester;
  final bool rtl;
  final menu = CloudySideMenuController();
  final pages = CloudyTabPagesController();
  final picked = <int>[];
  final built = <int>[];
  late final List<Object?> played = recordHaptics(tester);
  int open = 0;
  double get sign => rtl ? -1 : 1;

  Future<void> show({
    int tab = 0,
    bool accept = true,
    bool paired = true,
    bool swipes = true,
    bool still = false,
    bool back = false,
    Widget? child,
  }) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(360, 740)
      ..gestureSettings = const ui.GestureSettings(physicalTouchSlop: 8)
      ..systemGestureInsets = back
          ? const FakeViewPadding(left: 24, right: 24)
          : FakeViewPadding.zero;
    addTearDown(tester.view.reset);
    addTearDown(menu.dispose);
    open = tab;
    played.clear();
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: still),
            child: Directionality(
              textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
              child: Material(
                child: CloudySideMenu(
                  controller: menu,
                  menu: const Text('Folders'),
                  child: StatefulBuilder(
                    builder: (context, set) => Column(
                      children: [
                        Expanded(
                          child: CloudyTabPages(
                            controller: pages,
                            swipes: swipes,
                            selectedIndex: open,
                            children: [
                              for (var i = 0; i < 3; i++)
                                Builder(
                                  key: ValueKey('page$i'),
                                  builder: (_) {
                                    built.add(i);
                                    return i == tab && child != null
                                        ? child
                                        : const ColoredBox(color: Colors.blue);
                                  },
                                ),
                            ],
                          ),
                        ),
                        CloudyTabBar(
                          selectedIndex: open,
                          pages: paired ? pages : null,
                          items: const [
                            CloudyTabBarItem(
                              icon: CloudyIcons.home,
                              label: 'A',
                            ),
                            CloudyTabBarItem(
                              icon: CloudyIcons.user,
                              label: 'B',
                            ),
                            CloudyTabBarItem(
                              icon: CloudyIcons.grid,
                              label: 'C',
                            ),
                          ],
                          onSelected: (i) {
                            picked.add(i);
                            if (accept) set(() => open = i);
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  double left(int i) =>
      tester.getTopLeft(find.byKey(ValueKey('page$i'))).dx * sign;

  double get light {
    final tile = debugCloudyTabTile(
      tester.renderObject(find.byKey(const ValueKey('cloudyTabBarTiles'))),
    ).inflate(2);
    return rtl ? 2 - tile.left / tile.width : tile.left / tile.width;
  }

  Future<TestGesture> push(double dx, {double x = 180, double y = 200}) async {
    final finger = await tester.startGesture(Offset(rtl ? 360 - x : x, y));
    await finger.moveBy(Offset(10 * dx.sign * sign, 0));
    await finger.moveBy(Offset((dx - 10 * dx.sign) * sign, 0));
    await tester.pump();
    return finger;
  }
}

void main() {
  for (final rtl in [false, true]) {
    group(rtl ? 'RTL' : 'LTR', () {
      testWidgets('one light follows a page, even caught on the way', (
        tester,
      ) async {
        final tabs = _Tabs(tester, rtl: rtl);
        await tabs.show();
        expect(tabs.built, [0]);
        final finger = await tabs.push(-210, x: 300);
        expect(tabs.left(0), -210);
        expect(tabs.built, [0, 1]);
        expect(tabs.light, closeTo(210 / 360, 0.001));
        expect(tabs.played, isEmpty);
        await finger.up();
        await tester.pump();
        await tester.pump(_frame);
        expect(tabs.picked, [1]);
        expect(tabs.played, [tick]);
        final before = tabs.left(1);
        expect(before, inExclusiveRange(0, 150));
        final back = await tabs.push(110);
        expect(tabs.left(1), closeTo(before + 110, 0.001));
        expect(tabs.light, closeTo(1 - tabs.left(1) / 360, 0.001));
        await back.up();
        await tester.pumpAndSettle();
        expect(tabs.picked, [1, 0]);
        expect(tabs.played, [tick, tick]);
        expect(tabs.menu.isOpen, isFalse);
      });

      testWidgets('a short drag returns; a flick and a reverse flick decide', (
        tester,
      ) async {
        final tabs = _Tabs(tester, rtl: rtl);
        await tabs.show();
        await (await tabs.push(-150)).up();
        await tester.pumpAndSettle();
        expect(tabs.picked, isEmpty);
        expect(tabs.played, isEmpty);
        final reverse = await tabs.push(-260, x: 300);
        for (var i = 1; i <= 4; i++) {
          await reverse.moveBy(
            Offset(tabs.sign * 10, 0),
            timeStamp: _frame * (10 + i),
          );
        }
        await reverse.up(timeStamp: _frame * 15);
        await tester.pumpAndSettle();
        expect(tabs.picked, isEmpty);
        await tester.flingFrom(
          const Offset(180, 200),
          Offset(-80 * tabs.sign, 0),
          700,
        );
        await tester.pumpAndSettle();
        expect(tabs.picked, [1]);
        expect(tabs.played, [tick]);
      });

      testWidgets('a refusal brings the pages and light back without a tick', (
        tester,
      ) async {
        final tabs = _Tabs(tester, rtl: rtl);
        await tabs.show(accept: false);
        await (await tabs.push(-245, x: 300)).up();
        await tester.pumpAndSettle();
        expect(tabs.picked, [1]);
        expect(tabs.left(0), 0);
        expect(tabs.light, closeTo(0, 0.001));
        expect(tabs.played, isEmpty);
      });

      testWidgets('reduced motion still follows, then fades in place', (
        tester,
      ) async {
        final tabs = _Tabs(tester, rtl: rtl);
        await tabs.show(still: true);
        final finger = await tabs.push(-220, x: 300);
        expect(tabs.left(1), closeTo(140, 0.001));
        await finger.up();
        await tester.pump();
        await tester.pump(_frame);
        expect(tabs.left(0), 0);
        expect(tabs.left(1), 0);
        await tester.pumpAndSettle();
        expect(tabs.picked, [1]);
        expect(find.byKey(const ValueKey(0)), findsNothing);
      });

      for (final paired in [true, false]) {
        testWidgets('no swipe when ${paired ? 'disabled' : 'unpaired'}', (
          tester,
        ) async {
          final tabs = _Tabs(tester, rtl: rtl);
          await tabs.show(paired: paired, swipes: !paired);
          final finger = await tabs.push(-250, x: 290);
          expect(tabs.left(0), 0);
          await finger.up();
          await tester.pumpAndSettle();
          expect(tabs.picked, isEmpty);
        });
      }

      testWidgets('the list and its sideways controls keep their drags', (
        tester,
      ) async {
        final tabs = _Tabs(tester, rtl: rtl);
        final scroll = ScrollController(initialScrollOffset: 40);
        addTearDown(scroll.dispose);
        await tabs.show(
          tab: 1,
          child: ListView(
            controller: scroll,
            children: [
              const SizedBox(height: 50),
              CloudyDataTable(
                columns: [
                  for (var i = 0; i < 8; i++)
                    CloudyTableColumn(label: 'Column $i'),
                ],
                rows: [
                  CloudyTableRow(
                    key: 'a',
                    cells: [for (var i = 0; i < 8; i++) Text('Number $i')],
                  ),
                ],
              ),
              CloudyCodeBlock(code: 'x' * 150, wraps: false),
              CloudySlider(value: 50, onChanged: (_) {}),
              CloudySegmented(
                segments: const ['A', 'B'],
                selectedIndex: 0,
                onSelected: (_) {},
              ),
              const SizedBox(height: 1000),
            ],
          ),
        );
        for (final type in [
          CloudyDataTable,
          CloudyCodeBlock,
          CloudySlider,
          CloudySegmented,
        ]) {
          final y = tester.getCenter(find.byType(type)).dy;
          final finger = await tabs.push(100, y: y);
          expect(tabs.left(1), 0, reason: '$type');
          await finger.up();
          await tester.pumpAndSettle();
        }
        final finger = await tester.startGesture(const Offset(180, 540));
        await finger.moveBy(Offset(30 * tabs.sign, 40));
        await finger.moveBy(const Offset(0, 20));
        await tester.pump();
        expect(scroll.offset, lessThan(40));
        expect(tabs.left(1), 0);
        await finger.up();
        await tester.pumpAndSettle();
      });

      for (final tab in [0, 1, 2]) {
        testWidgets('menu and page divide the edge and middle at tab $tab', (
          tester,
        ) async {
          final tabs = _Tabs(tester, rtl: rtl);
          await tabs.show(tab: tab);
          for (final x in [4.0, 100.0]) {
            final finger = await tabs.push(80, x: x);
            if (tab == 0) {
              expect(find.text('Folders'), findsOneWidget);
            } else {
              expect(tabs.left(tab), closeTo(80, 0.001));
              expect(find.text('Folders'), findsNothing);
            }
            await finger.up();
            await tester.pumpAndSettle();
          }
          final next = await tabs.push(-90);
          expect(tabs.left(tab), tab == 2 ? 0 : -90);
          await next.up();
          await tester.pumpAndSettle();
          expect(tabs.picked, isEmpty);
        });
      }

      testWidgets(
        'a row claims only its direction; both back strips stay free',
        (tester) async {
          final tabs = _Tabs(tester, rtl: rtl);
          await tabs.show(
            tab: 1,
            back: true,
            child: CloudySwipeActions(
              end: [
                CloudySwipeAction(
                  icon: CloudyIcons.folder,
                  label: 'Archive',
                  onPressed: () {},
                ),
              ],
              child: const ColoredBox(key: ValueKey('row'), color: Colors.blue),
            ),
          );
          final row = find.byKey(const ValueKey('row'));
          for (final x in [4.0, 356.0]) {
            final finger = await tabs.push(x == 4 ? 90 : -90, x: x);
            expect(tester.getTopLeft(row).dx, 0);
            expect(find.text('Folders'), findsNothing);
            await finger.up();
          }
          final next = await tabs.push(-100);
          expect(tabs.left(1), 0);
          expect(tester.getTopLeft(row).dx * tabs.sign, lessThan(-40));
          await next.moveBy(Offset(100 * tabs.sign, 0));
          await next.up();
          await tester.pumpAndSettle();
          final previous = await tabs.push(100);
          expect(tabs.left(1), 100);
          await previous.up();
          await tester.pumpAndSettle();
        },
      );

      testWidgets('where a push took the last row the menu opens after a rest, '
          'and a list taken away leaves no timer', (tester) async {
        final tabs = _Tabs(tester, rtl: rtl);
        final rows = [0];
        var there = true;
        late StateSetter change;
        await tabs.show(
          child: StatefulBuilder(
            builder: (context, set) {
              change = set;
              if (!there) return const SizedBox.expand();
              return CloudyGlideList<int>(
                items: rows,
                idOf: (row) => row,
                builder: (context, row) => CloudySwipeActions(
                  start: [
                    CloudySwipeAction(
                      icon: CloudyIcons.folder,
                      label: 'Archive',
                      farPush: true,
                      onPressed: () => set(() => rows.remove(row)),
                    ),
                  ],
                  child: SizedBox(height: 60, child: Text('Row $row')),
                ),
              );
            },
          ),
        );
        Future<void> push() async {
          await (await tabs.push(230, x: 100, y: 30)).up();
          await tester.pumpAndSettle();
        }

        await push();
        expect(rows, isEmpty);
        await tester.pump(const Duration(milliseconds: 700));
        await push();
        expect(tabs.menu.isOpen, isTrue);
        tabs.menu.close();
        change(() => rows.add(1));
        await tester.pumpAndSettle();
        await push();
        expect(rows, isEmpty);
        change(() => there = false);
        await tester.pump();
        // The test itself fails on a timer that is still pending at its end.
      });
    });
  }

  testWidgets('in a page the pages and the bar find each other, and those of a '
      'page in it keep to themselves', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(360, 740)
      ..gestureSettings = const ui.GestureSettings(physicalTouchSlop: 8);
    addTearDown(tester.view.reset);
    final toStart = CloudyTabPagesController();
    final open = {'out': 0, 'in': 0};
    Widget bar(String of, StateSetter set) => CloudyTabBar(
      key: ValueKey('bar $of'),
      selectedIndex: open[of]!,
      onSelected: (to) => set(() => open[of] = to),
      items: [
        for (final icon in [CloudyIcons.home, CloudyIcons.user])
          CloudyTabBarItem(icon: icon, label: icon.name),
      ],
    );
    Widget page(String name) =>
        ColoredBox(key: ValueKey(name), color: Colors.blue);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: StatefulBuilder(
          builder: (context, set) => CloudyScreen(
            body: (context, padding) => CloudyTabPages(
              controller: toStart,
              selectedIndex: open['out']!,
              children: [
                Padding(
                  key: const ValueKey('out 0'),
                  // The outer bar floats over the page.
                  padding: EdgeInsets.only(bottom: padding.bottom),
                  child: Column(
                    children: [
                      Expanded(
                        child: CloudyTabPages(
                          selectedIndex: open['in']!,
                          children: [page('in 0'), page('in 1')],
                        ),
                      ),
                      bar('in', set),
                    ],
                  ),
                ),
                page('out 1'),
              ],
            ),
            foot: CloudyFoot(children: [bar('out', set)]),
          ),
        ),
      ),
    );
    double left(String name) =>
        tester.getTopLeft(find.byKey(ValueKey(name))).dx;
    Future<void> slide(Offset from, String moves, String stays) async {
      final finger = await tester.startGesture(from);
      await finger.moveBy(const Offset(-10, 0));
      await finger.moveBy(const Offset(-200, 0));
      await tester.pump();
      expect(left('$moves 0'), lessThan(-150), reason: moves);
      expect(left('$stays 0'), stays == 'out' ? 0 : isNonZero);
      await finger.up();
      await tester.pumpAndSettle();
    }

    await slide(const Offset(300, 200), 'in', 'out');
    expect(open, {'out': 0, 'in': 1});
    final inner = tester.getRect(find.byKey(const ValueKey('bar in')));
    final back = await tester.startGesture(
      inner.centerRight - const Offset(60, 0),
    );
    await back.moveBy(const Offset(-10, 0));
    await back.moveBy(const Offset(-160, 0));
    await tester.pumpAndSettle();
    expect(left('in 0'), greaterThan(-100));
    expect(left('out 0'), 0);
    await back.up();
    await tester.pumpAndSettle();
    expect(open, {'out': 0, 'in': 0});

    final outer = tester.getRect(find.byKey(const ValueKey('bar out')));
    final there = await tester.startGesture(
      outer.centerLeft + const Offset(60, 0),
    );
    await there.moveBy(const Offset(10, 0));
    await there.moveBy(const Offset(170, 0));
    await tester.pumpAndSettle();
    expect(left('out 0'), lessThan(-250));
    await there.up();
    await tester.pumpAndSettle();
    expect(open, {'out': 1, 'in': 0});
    await tester.dragFrom(const Offset(60, 200), const Offset(250, 0));
    await tester.pumpAndSettle();
    expect(open, {'out': 0, 'in': 0});
  });
}
