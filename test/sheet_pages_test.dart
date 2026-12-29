// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Several pages in one sheet: each keeps its own place, back goes page by page
// and then closes, a drag down closes from any page, a page turns round where
// it stands, and the keyboard reaches the handle and scrolls the open page.
//
// ignore_for_file: unnecessary_type_name_in_constructor
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/back_gesture.dart';
import 'helpers/glide_oracle.dart';

const Duration _frame = Duration(milliseconds: 16);

final Finder _sheet = find.byKey(const ValueKey('cloudySheetPane'));
final Finder _handle = find.byKey(const ValueKey('cloudySheetGrabberPill'));

/// The app's own state: which step is open.
class _Steps extends StatefulWidget {
  const _Steps();

  @override
  State<_Steps> createState() => _StepsState();
}

class _StepsState extends State<_Steps> {
  int? open;
  int joined = 0;

  bool keeps = false;

  void show(int? step) => setState(() => open = step);
  void join() => setState(() => joined++);

  @override
  Widget build(BuildContext context) => CloudySheetPages(
    onBack: () {
      if (!keeps) show(null);
    },
    pages: [
      CloudySheetPage(
        id: 'steps',
        title: '${40 + joined} steps',
        body: (context, scroll) => ListView.builder(
          controller: scroll,
          itemExtent: 48,
          itemCount: 40 + joined,
          itemBuilder: (context, i) => CloudyBlockRow.pressable(
            onPressed: () => show(i),
            semanticLabel: 'Step $i',
            child: Text('Step $i'),
          ),
        ),
      ),
      if (open case final step?)
        CloudySheetPage(
          id: step,
          title: 'Page of $step',
          body: (context, scroll) => ListView.builder(
            controller: scroll,
            itemExtent: 48,
            itemCount: 40,
            itemBuilder: (context, i) =>
                i == 0 ? const TextField() : Text('Line $i of $step'),
          ),
        ),
    ],
  );
}

Future<void> _open(
  WidgetTester tester, {
  TargetPlatform platform = TargetPlatform.android,
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = const Size(400, 800);
  addTearDown(tester.view.reset);
  late BuildContext page;
  await tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme().copyWith(platform: platform),
      home: Builder(
        builder: (context) {
          page = context;
          return const SizedBox.expand();
        },
      ),
    ),
  );
  unawaited(
    showCloudySheet<void>(
      context: page,
      builder: (context, scroll) => const _Steps(),
    ),
  );
  await tester.pumpAndSettle();
}

_StepsState _steps(WidgetTester tester) => tester.state(find.byType(_Steps));

/// How far the page of [step] has come in over the list.
double _in(WidgetTester tester, int step) {
  final page = find.ancestor(
    of: find.text('Page of $step'),
    matching: find.byType(CloudySheetHead),
  );
  // The sheet is 384 wide, 8 off the left edge.
  return 1 - (tester.getTopLeft(page).dx - 8) / 384;
}

void main() {
  testWidgets('the list keeps its place under a page, and the page has its '
      'own', (tester) async {
    await _open(tester);
    await tester.tapAt(tester.getCenter(_handle));
    await tester.pumpAndSettle();
    await tester.drag(find.text('Step 8'), const Offset(0, -500));
    await tester.pumpAndSettle();
    final at = tester.getTopLeft(find.text('Step 12'));
    await tester.tap(find.text('Step 12'));
    await tester.pumpAndSettle();
    expect(find.text('Step 12').hitTestable(), findsNothing);
    expect(tester.getTopLeft(find.text('Line 1 of 12')).dy, lessThan(200));
    await tester.drag(find.text('Line 5 of 12'), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(find.text('Line 1 of 12').hitTestable(), findsNothing);
    // A step joins the list meanwhile.
    _steps(tester).join();
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Step 12')), at);
    expect(find.text('41 steps'), findsOneWidget);
  });

  testWidgets('back goes to the list, then out: the button and Escape', (
    tester,
  ) async {
    for (final back in <Future<void> Function()>[
      () => tester.binding.handlePopRoute(),
      () => tester.sendKeyEvent(LogicalKeyboardKey.escape),
    ]) {
      await _open(tester);
      await tester.tap(find.text('Step 2'));
      await tester.pumpAndSettle();
      await back();
      await tester.pumpAndSettle();
      expect(find.text('Page of 2'), findsNothing);
      expect(find.text('Step 2').hitTestable(), findsOneWidget);
      await back();
      await tester.pumpAndSettle();
      expect(_sheet, findsNothing);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a drag down and a tap beside the sheet close it from any page', (
    tester,
  ) async {
    for (final close in <Future<void> Function()>[
      () => tester.fling(find.text('Line 3 of 2'), const Offset(0, 200), 2000),
      () => tester.tapAt(const Offset(200, 40)),
    ]) {
      await _open(tester);
      await tester.tap(find.text('Step 2'));
      await tester.pumpAndSettle();
      await close();
      await tester.pumpAndSettle();
      expect(_sheet, findsNothing);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a page sent back half way turns round, and picked again while '
      'it leaves comes back with what was typed', (tester) async {
    await _open(tester);
    _steps(tester).show(3);
    await tester.pump();
    for (var i = 1; i <= 6; i++) {
      await tester.pump(_frame);
      expect(
        _in(tester, 3),
        closeTo(glideFrom(pageSpring, 0, 1, 0, _frame * i).at, 0.002),
      );
    }
    await tester.enterText(find.byType(TextField), 'draft');
    final up = glideFrom(pageSpring, 0, 1, 0, _frame * 7);
    _steps(tester).show(null);
    await tester.pump();
    expect(_in(tester, 3), greaterThan(0.2));
    var last = _in(tester, 3);
    for (var i = 0; i < 4; i++) {
      await tester.pump(_frame);
      expect((_in(tester, 3) - last).abs(), lessThan(0.09));
      last = _in(tester, 3);
    }
    expect(last, lessThan(up.at + 0.1));
    _steps(tester).show(3);
    await tester.pump();
    expect(_in(tester, 3), closeTo(last, 0.002));
    await tester.pumpAndSettle();
    expect(_in(tester, 3), 1);
    expect(find.text('draft'), findsOneWidget);
  });

  testWidgets('one page goes while another comes: only the last one opened is '
      'left, and it can be read', (tester) async {
    await _open(tester);
    _steps(tester).show(1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    _steps(tester).show(5);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Page of 1'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('Page of 1'), findsNothing);
    expect(find.text('Line 3 of 5').hitTestable(), findsOneWidget);
  });

  testWidgets("Android's back gesture holds the page, not the sheet", (
    tester,
  ) async {
    await _open(tester);
    await tester.tap(find.text('Step 2'));
    await tester.pumpAndSettle();
    final sheet = tester.getRect(_sheet);
    await backGesture(tester, 'startBackGesture');
    await backGesture(tester, 'updateBackGestureProgress', progress: 0.4);
    expect(_in(tester, 2), closeTo(0.6, 1e-6));
    expect(tester.getRect(_sheet), sheet);
    await backGesture(tester, 'cancelBackGesture');
    await tester.pumpAndSettle();
    expect(_in(tester, 2), 1);
    await backGesture(tester, 'startBackGesture');
    await backGesture(tester, 'updateBackGestureProgress', progress: 0.4);
    // An app that keeps the page has it back in its place.
    _steps(tester).keeps = true;
    await backGesture(tester, 'commitBackGesture');
    await tester.pumpAndSettle();
    expect(_in(tester, 2), 1);
    _steps(tester).keeps = false;
    await backGesture(tester, 'startBackGesture');
    await backGesture(tester, 'updateBackGestureProgress', progress: 0.4);
    await backGesture(tester, 'commitBackGesture');
    await tester.pumpAndSettle();
    expect(find.text('Page of 2'), findsNothing);
    expect(tester.getRect(_sheet), sheet);
  });

  testWidgets('on iOS a swipe from the edge holds the page: let go early it '
      'comes back, past the half or flicked it goes, and the sheet stays', (
    tester,
  ) async {
    await _open(tester, platform: TargetPlatform.iOS);
    final sheet = tester.getRect(_sheet);
    // From the margin beside the card, where a finger from the edge lands.
    Future<TestGesture> grab([double from = 3]) async {
      final finger = await tester.startGesture(Offset(from, 600));
      await finger.moveBy(const Offset(20, 0));
      return finger;
    }

    // On the first page there is nothing to go back to.
    var finger = await grab();
    await finger.moveBy(const Offset(300, 0));
    await finger.up();
    await tester.pumpAndSettle();
    expect(tester.getRect(_sheet), sheet);

    await tester.tap(find.text('Step 2'));
    await tester.pumpAndSettle();
    // In the middle of the page a swipe is the page's own.
    finger = await grab(60);
    await finger.moveBy(const Offset(192, 0));
    await tester.pump();
    expect(_in(tester, 2), 1);
    await finger.up();

    finger = await grab();
    await finger.moveBy(const Offset(96, 0));
    await tester.pump(const Duration(milliseconds: 200));
    expect(_in(tester, 2), closeTo(0.75, 1e-6));
    await finger.up();
    await tester.pumpAndSettle();
    expect(_in(tester, 2), 1);

    finger = await grab();
    await finger.moveBy(const Offset(230, 0));
    await tester.pump(const Duration(milliseconds: 200));
    await finger.up();
    await tester.pumpAndSettle();
    expect(find.text('Page of 2'), findsNothing);
    expect(tester.getRect(_sheet), sheet);

    // Taken all the way off it is gone, too.
    await tester.tap(find.text('Step 3'));
    await tester.pumpAndSettle();
    finger = await grab();
    await finger.moveBy(const Offset(390, 0));
    await tester.pump(const Duration(milliseconds: 200));
    await finger.up();
    await tester.pumpAndSettle();
    expect(find.text('Page of 3'), findsNothing);

    await tester.tap(find.text('Step 4'));
    await tester.pumpAndSettle();
    await tester.flingFrom(const Offset(3, 600), const Offset(90, 0), 1500);
    await tester.pumpAndSettle();
    expect(find.text('Page of 4'), findsNothing);
    expect(tester.getRect(_sheet), sheet);
  });

  testWidgets('a back gesture on a page that is still coming takes it from '
      'where it stands, and one the app takes away meanwhile is gone', (
    tester,
  ) async {
    await _open(tester);
    _steps(tester).show(2);
    await tester.pump();
    for (var i = 0; i < 6; i++) {
      await tester.pump(_frame);
    }
    final at = _in(tester, 2);
    expect(at, inExclusiveRange(0.2, 0.8));
    await backGesture(tester, 'startBackGesture');
    expect(_in(tester, 2), closeTo(at, 1e-6));
    await backGesture(tester, 'updateBackGestureProgress', progress: 0.5);
    expect(_in(tester, 2), closeTo(at / 2, 1e-6));
    _steps(tester).show(null);
    await tester.pumpAndSettle();
    await backGesture(tester, 'updateBackGestureProgress', progress: 0.1);
    await backGesture(tester, 'commitBackGesture');
    await tester.pumpAndSettle();
    expect(find.text('Page of 2'), findsNothing);
    expect(find.text('Step 2').hitTestable(), findsOneWidget);
    expect(_sheet, findsOneWidget);
  });

  testWidgets('from the handle the keyboard moves the sheet and scrolls the '
      'open page', (tester) async {
    await _open(tester);
    await tester.tap(find.text('Step 2'));
    await tester.pumpAndSettle();
    Focus.of(tester.element(_handle)).requestFocus();
    await tester.pump();
    final half = tester.getRect(_sheet).top;
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(tester.getRect(_sheet).top, 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pumpAndSettle();
    expect(find.text('Line 39 of 2').hitTestable(), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.pumpAndSettle();
    expect(find.text('Line 1 of 2').hitTestable(), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pumpAndSettle();
    expect(find.text('Line 1 of 2').hitTestable(), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(tester.getRect(_sheet).top, half);
    // The list under the page has not moved.
    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Step 0').hitTestable(), findsOneWidget);
  });

  // The home bar is 34 high, a row 48.
  testWidgets('a sheet that fits is as high as the page in front, goes with a '
      'finger that takes one off the other, with a row that joins or leaves '
      'and with the keyboard', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(400, 800)
      ..padding = const FakeViewPadding(bottom: 34);
    addTearDown(tester.view.reset);
    late BuildContext page;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme().copyWith(platform: TargetPlatform.android),
        home: Builder(
          builder: (context) {
            page = context;
            return const SizedBox.expand();
          },
        ),
      ),
    );
    var rows = 3;
    var over = false;
    late StateSetter change;
    Widget list(int count) => ListView(
      children: [
        for (var i = 0; i < count; i++)
          SizedBox(key: ValueKey((count, i)), height: 48),
      ],
    );
    unawaited(
      showCloudySheet<void>(
        context: page,
        fits: true,
        builder: (context, _) => StatefulBuilder(
          builder: (context, setState) {
            change = setState;
            return CloudySheetPages(
              onBack: () => setState(() => over = false),
              pages: [
                CloudySheetPage(
                  id: 'under',
                  title: 'Under',
                  body: (_, _) => list(rows),
                ),
                if (over)
                  CloudySheetPage(
                    id: 'over',
                    title: 'Over',
                    body: (_, _) => list(6),
                  ),
              ],
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    double high() => tester.getSize(_sheet).height;
    final three = high();
    // The list has 34 at its end by itself, and the card stands 8 up.
    expect(
      tester.getRect(find.byKey(const ValueKey((3, 2)))).bottom,
      800 - 34 - 8,
    );

    change(() => over = true);
    await tester.pumpAndSettle();
    expect(high(), closeTo(three + 3 * 48, 0.01));
    await backGesture(tester, 'startBackGesture');
    await backGesture(tester, 'updateBackGestureProgress', progress: 0.5);
    expect(high(), closeTo(three + 1.5 * 48, 0.01));
    await backGesture(tester, 'commitBackGesture');
    await tester.pumpAndSettle();
    expect(high(), closeTo(three, 0.01));

    for (final now in [5, 2, 30, 3]) {
      change(() => rows = now);
      await tester.pumpAndSettle();
      expect(
        high(),
        // Half the screen is the most, 0.5556 of it.
        closeTo(now == 30 ? 0.5556 * 800 : three + (now - 3) * 48, 0.01),
        reason: '$now rows',
      );
    }

    // In every frame the last row stands 8 over the keyboard, or 34 and 8
    // over the screen's edge.
    for (final keyboard in [20.0, 60.0, 200.0, 40.0, 10.0, 0.0]) {
      final bar = keyboard > 34 ? 0.0 : 34 - keyboard;
      tester.view
        ..viewInsets = FakeViewPadding(bottom: keyboard)
        ..padding = FakeViewPadding(bottom: bar);
      await tester.pump(_frame);
      final foot = 800 - keyboard - 8;
      final last = tester.getRect(find.byKey(const ValueKey((3, 2)))).bottom;
      expect(
        [tester.getRect(_sheet).bottom, last],
        [closeTo(foot, 0.01), closeTo(foot - bar, 0.01)],
        reason: 'the keyboard at $keyboard',
      );
    }
  });

  // The home bar is 34 high, a row 48.
  testWidgets('with a field over its pages, or none, a sheet that fits gets '
      'lower with them, its last row clear of the home bar at either stop', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(400, 800)
      ..padding = const FakeViewPadding(bottom: 34);
    addTearDown(tester.view.reset);
    late BuildContext page;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme().copyWith(platform: TargetPlatform.android),
        home: Builder(
          builder: (context) {
            page = context;
            return const SizedBox.expand();
          },
        ),
      ),
    );
    // How many rows each open page has, and how high the field is.
    late List<int> pages;
    late double over;
    var scrolls = true;
    late StateSetter change;
    Future<void> open({required bool list}) async {
      Widget body(List<Widget> rows) => !scrolls
          ? Column(children: rows)
          : list
          ? ListView(padding: EdgeInsets.zero, children: rows)
          : SingleChildScrollView(child: Column(children: rows));
      unawaited(
        showCloudySheet<void>(
          context: page,
          fits: true,
          builder: (context, _) => StatefulBuilder(
            builder: (context, setState) {
              change = setState;
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(height: over),
                  Flexible(
                    child: CloudySheetPages(
                      onBack: () {},
                      pages: [
                        for (final (at, count) in pages.indexed)
                          CloudySheetPage(
                            id: at,
                            title: 'Page $at',
                            body: (_, _) => body([
                              for (var i = 0; i < count; i++)
                                SizedBox(
                                  key: ValueKey((at, i)),
                                  height: 48,
                                  child: Text('Row $i'),
                                ),
                            ]),
                          ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    double high() => tester.getSize(_sheet).height;
    Future<void> clear(String reason, {bool scrolls = false}) async {
      final list = tester
          .state<ScrollableState>(find.byType(Scrollable).last)
          .position;
      expect(
        list.maxScrollExtent,
        scrolls ? greaterThan(0) : closeTo(0, 0.01),
        reason: reason,
      );
      list.jumpTo(list.maxScrollExtent);
      await tester.pumpAndSettle();
      final last = find.byKey(ValueKey((pages.length - 1, pages.last - 1)));
      expect(
        tester.getRect(last).bottom,
        closeTo(800 - 34 - 8, 0.01),
        reason: reason,
      );
    }

    for (final list in [true, false]) {
      (pages, over) = ([20], 60);
      await open(list: list);
      await clear('at the half stop, a list $list', scrolls: true);
      await tester.tapAt(tester.getCenter(_handle));
      await tester.pumpAndSettle();
      expect(high(), 800);
      await clear('at the full stop, a list $list', scrolls: true);
      Navigator.of(page).pop();
      await tester.pumpAndSettle();

      pages = [3];
      await open(list: list);
      final three = high();
      for (final (now, field, higher) in [
        ([3], 60.0, 0),
        ([3, 1], 60.0, -2 * 48),
        ([3], 60.0, 0),
        ([3], 0.0, -60),
      ]) {
        change(() => (pages, over) = (now, field));
        await tester.pumpAndSettle();
        final reason = '$now under $field, a list $list';
        expect(high(), closeTo(three + higher, 0.01), reason: reason);
        await clear(reason);
      }
      // A page may lose its list and keep its rows.
      change(() => scrolls = false);
      await tester.pumpAndSettle();
      expect(high(), closeTo(three - 60, 0.01));
      scrolls = true;
      Navigator.of(page).pop();
      await tester.pumpAndSettle();
    }
  });
}
