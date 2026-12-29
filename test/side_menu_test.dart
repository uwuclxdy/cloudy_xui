// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The side menu: which finger opens it and which is left to the page, where it
// goes when the finger lets go, the edge that bends round the finger and
// straightens when it rests, a way out that takes its line and its shadow
// along, and a page that can be scrolled while the menu still leaves.
// ignore_for_file: unnecessary_type_name_in_constructor
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/side_menu.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const Duration _frame = Duration(milliseconds: 16);
const double _width = 320;

void _window(WidgetTester tester) {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = const Size(393, 852)
    // An Android phone's own touch slop, not the framework's 18.
    ..gestureSettings = const ui.GestureSettings(physicalTouchSlop: 8);
  addTearDown(tester.view.reset);
}

class _Page extends StatelessWidget {
  const _Page({
    super.key,
    this.controller,
    this.onRow,
    this.onEntry,
    this.chips = false,
  });

  final CloudySideMenuController? controller;
  final VoidCallback? onRow;
  final VoidCallback? onEntry;
  final bool chips;

  @override
  Widget build(BuildContext context) => CloudySideMenu(
    controller: controller,
    menu: ListView(
      children: [
        for (var i = 0; i < 6; i++)
          CloudyBlockRow.pressable(
            onPressed: onEntry ?? () {},
            semanticLabel: 'entry $i',
            child: Text('entry $i'),
          ),
      ],
    ),
    child: CloudyScreen(
      head: const CloudyTopBar(title: 'Page'),
      body: (context, padding) => Column(
        children: [
          if (chips)
            SizedBox(
              height: 60,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (var i = 0; i < 20; i++)
                    SizedBox(width: 90, child: Text('chip $i')),
                ],
              ),
            ),
          Expanded(
            child: ListView(
              padding: padding,
              children: [
                for (var i = 0; i < 60; i++)
                  CloudyBlockRow.pressable(
                    onPressed: onRow ?? () {},
                    semanticLabel: 'row $i',
                    child: Text('row $i'),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

Widget _app(Widget home, {TargetPlatform platform = TargetPlatform.android}) =>
    MaterialApp(
      theme: buildCloudyTheme().copyWith(platform: platform),
      home: home,
    );

RenderObject _box(WidgetTester tester) =>
    tester.renderObject(find.byWidgetPredicate(debugCloudyIsMenuBox).first);

double _way(WidgetTester tester) => debugCloudyMenuEdge(_box(tester), 0).way;

double _edge(WidgetTester tester, double y) =>
    debugCloudyMenuEdge(_box(tester), y).edge;

final Finder _entry = find.text('entry 0');

/// A finger that opens the menu to [way], at the height [y], 8px a frame.
Future<TestGesture> _pull(
  WidgetTester tester, {
  double way = 160,
  double y = 400,
  double from = 60,
}) async {
  final finger = await tester.startGesture(Offset(from, y));
  await finger.moveBy(const Offset(9, 0));
  await tester.pump(_frame);
  for (var x = 0.0; x < way; x += 8) {
    await finger.moveBy(Offset(math.min(8, way - x), 0));
    await tester.pump(_frame);
  }
  return finger;
}

/// How far the edge hangs back at [y] from a finger at [at], with the menu
/// [way] open on its way open: `min(48, 0.9x) * s(x / M)`, `s` up to 1 at 0.35
/// and down to 0 at 1, times `1 - exp(-0.5 (d / 144.39)^2)`.
double _behind(double way, double y, double at) {
  final share = way / _width;
  final s = share < 0.35 ? share / 0.35 : (1 - share) / 0.65;
  final d = (y - at) / 144.39;
  return math.min(48, 0.9 * way) * s * (1 - math.exp(-0.5 * d * d));
}

void main() {
  testWidgets('the edge stands at the finger and hangs back round it, '
      'straightens while the finger rests, and bends again when it moves on', (
    tester,
  ) async {
    _window(tester);
    await tester.pumpWidget(_app(const _Page()));
    final finger = await _pull(tester);
    expect(_edge(tester, 400), closeTo(160, 0.01));
    for (final y in [0.0, 230.0, 600.0]) {
      expect(
        _edge(tester, y),
        closeTo(160 - _behind(160, y, 400), 0.1),
        reason: 'at $y',
      );
    }
    // Less than 3px round one spot is a rest: 160 ms, then half a second.
    await tester.pump(const Duration(milliseconds: 100));
    await finger.moveBy(const Offset(1, 1));
    await tester.pump(const Duration(milliseconds: 60));
    for (var i = 0; i < 45; i++) {
      await tester.pump(_frame);
    }
    expect(_edge(tester, 0), closeTo(161, 0.01), reason: 'straight');
    await finger.moveBy(const Offset(9, 0));
    await tester.pump(_frame);
    expect(
      _edge(tester, 401),
      closeTo(170, 0.1),
      reason: 'the finger, at once',
    );
    for (var i = 0; i < 8; i++) {
      await finger.moveBy(const Offset(4, 0));
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(
      _edge(tester, 0),
      closeTo(202 - _behind(202, 0, 401), 0.5),
      reason: 'bent again',
    );
    // Past full open 100px of finger are worth 12.
    await finger.moveBy(const Offset(118 + 100, 0));
    await tester.pump(_frame);
    expect(_way(tester), closeTo(_width + 12, 0.1));
    await finger.up();
    await tester.pumpAndSettle();
    expect(_way(tester), _width);
  });

  testWidgets('turned round, the edge bends the other way once the finger is '
      '16px back', (tester) async {
    _window(tester);
    await tester.pumpWidget(_app(const _Page()));
    final finger = await _pull(tester);
    await finger.moveBy(const Offset(-14, 0));
    await tester.pump(_frame);
    expect(_edge(tester, 0), lessThan(146));
    await finger.moveBy(const Offset(-6, 0));
    for (var i = 0; i < 9; i++) {
      await finger.moveBy(const Offset(-4, 0));
      await tester.pump(_frame);
    }
    expect(_edge(tester, 0), greaterThan(_way(tester) + 5));
    await finger.up();
    await tester.pumpAndSettle();
  });

  group('let go', () {
    for (final (what, way, speed, open) in [
      ('slowly past half', 200.0, 0.0, true),
      ('slowly before half', 120.0, 0.0, false),
      ('flicked open before half', 60.0, 24.0, true),
      ('flicked shut past half', 260.0, -24.0, false),
    ]) {
      testWidgets('$what it ${open ? 'opens' : 'closes'}', (tester) async {
        _window(tester);
        await tester.pumpWidget(_app(const _Page()));
        final finger = await _pull(tester, way: way);
        if (speed == 0) {
          await tester.pump(const Duration(milliseconds: 300));
        } else {
          for (var i = 0; i < 3; i++) {
            await finger.moveBy(
              Offset(speed, 0),
              timeStamp: Duration(milliseconds: 1000 + 16 * i),
            );
            await tester.pump(_frame);
          }
        }
        await finger.up(timeStamp: const Duration(milliseconds: 1040));
        await tester.pumpAndSettle();
        expect(_entry, open ? findsOneWidget : findsNothing);
      });
    }

    testWidgets('caught again on its way it goes on from its place, and its '
        'line and its shadow are off the screen before it goes', (
      tester,
    ) async {
      _window(tester);
      await tester.pumpWidget(_app(const _Page()));
      final finger = await _pull(tester, way: 240);
      await tester.pump(const Duration(milliseconds: 300));
      await finger.up();
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(380, 600));
      await tester.pump();
      for (var i = 0; i < 7; i++) {
        await tester.pump(_frame);
      }
      final going = _way(tester);
      expect(going, inExclusiveRange(20, 300));
      final caught = await tester.startGesture(const Offset(200, 400));
      await caught.moveBy(const Offset(9, 0));
      await tester.pump();
      final at = _way(tester);
      await caught.moveBy(const Offset(12, 0));
      await tester.pump(_frame);
      expect(_way(tester), closeTo(at + 12, 0.01), reason: 'at the finger');
      await caught.moveBy(const Offset(-20, 0));
      await tester.pump(const Duration(milliseconds: 300));
      await caught.moveBy(Offset(-(_way(tester) - 100), 0));
      await tester.pump(const Duration(milliseconds: 300));
      await caught.up();
      var last = double.infinity;
      var frames = 0;
      while (_entry.evaluate().isNotEmpty) {
        // The furthest any of its edge reaches, the shadow's 6px past it.
        last = [for (var y = 0.0; y <= 852; y += 50) _edge(tester, y)]
            .reduce(math.max);
        await tester.pump(_frame);
        expect(frames++, lessThan(100));
      }
      expect(last + 6 + 1, lessThanOrEqualTo(0.5));
    });
  });

  group('the finger', () {
    testWidgets('keeps what swipes sideways under it, at its end too; a '
        'swipe from the edge opens the menu over it', (tester) async {
      _window(tester);
      await tester.pumpWidget(_app(const _Page(chips: true)));
      await tester.dragFrom(const Offset(100, 80), const Offset(200, 0));
      await tester.pumpAndSettle();
      expect(_entry, findsNothing);
      await tester.dragFrom(const Offset(10, 80), const Offset(260, 0));
      await tester.pumpAndSettle();
      expect(_entry, findsOneWidget);
    });

    testWidgets('scrolls the page up and down as before', (tester) async {
      _window(tester);
      await tester.pumpWidget(_app(const _Page()));
      final before = tester.getTopLeft(find.text('row 9')).dy;
      await tester.dragFrom(const Offset(200, 600), const Offset(12, -120));
      await tester.pump();
      expect(tester.getTopLeft(find.text('row 9')).dy, lessThan(before - 90));
      expect(_entry, findsNothing);
      await tester.pumpAndSettle();
    });

    for (final (platform, opens) in [
      (TargetPlatform.android, true),
      (TargetPlatform.iOS, false),
    ]) {
      testWidgets('${platform.name}: on a page that goes back the page is left '
          'alone, its edge ${opens ? 'opens the menu' : 'goes back'}, and the '
          'button opens it', (tester) async {
        _window(tester);
        await tester.pumpWidget(
          _app(const Scaffold(body: Text('first')), platform: platform),
        );
        Navigator.of(tester.element(find.text('first')))
            .push(MaterialPageRoute<void>(builder: (_) => const _Page()))
            .ignore();
        await tester.pumpAndSettle();
        await tester.dragFrom(const Offset(100, 400), const Offset(260, 0));
        await tester.pumpAndSettle();
        expect(_entry, findsNothing);
        expect(find.text('Page'), findsOneWidget);
        await tester.tap(find.bySemanticsLabel('Menu'));
        await tester.pumpAndSettle();
        expect(_entry, findsOneWidget);
        await tester.tapAt(const Offset(380, 600));
        await tester.pumpAndSettle();
        await tester.dragFrom(const Offset(8, 400), const Offset(300, 0));
        await tester.pumpAndSettle();
        expect(_entry, opens ? findsOneWidget : findsNothing);
      });
    }

    testWidgets('does not open it from the page while a keyboard is up, and a '
        'mouse never drags it', (tester) async {
      _window(tester);
      await tester.pumpWidget(_app(const _Page()));
      final mouse = await tester.startGesture(
        const Offset(60, 400),
        kind: PointerDeviceKind.mouse,
      );
      await mouse.moveBy(const Offset(200, 0));
      await tester.pump(_frame);
      expect(_entry, findsNothing);
      await mouse.up();
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      await tester.dragFrom(const Offset(60, 300), const Offset(260, 0));
      await tester.pumpAndSettle();
      expect(_entry, findsNothing);
    });

    testWidgets('scrolls the page while the menu leaves it: the row under it '
        'stays under it, and neither page nor menu is built or laid out', (
      tester,
    ) async {
      _window(tester);
      await tester.pumpWidget(_app(const _Page()));
      await tester.tap(find.bySemanticsLabel('Menu'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(380, 500));
      await tester.pump();
      await tester.pump(_frame);
      // Beside the menu, on the very spot of the tap: it is no second tap.
      final finger = await tester.startGesture(const Offset(380, 500));
      await finger.moveBy(const Offset(0, -10));
      await tester.pump(_frame);
      final row = find.text('row 9');
      for (var i = 0; i < 12; i++) {
        final was = tester.getTopLeft(row).dy;
        final built = <String>[];
        debugOnRebuildDirtyWidget = (element, _) =>
            built.add('${element.widget.runtimeType}');
        await finger.moveBy(const Offset(0, -7));
        await tester.pump(_frame);
        debugOnRebuildDirtyWidget = null;
        expect(tester.getTopLeft(row).dy, closeTo(was - 7, 1e-6));
        // Only the row that comes in at the bottom.
        expect(
          built.where((w) => w == 'CloudyBlockRow').length,
          lessThanOrEqualTo(1),
        );
        expect(built.where((w) => w.contains('SideMenu')), isEmpty);
      }
      expect(_way(tester), lessThan(200));
      await finger.up();
      await tester.pumpAndSettle();
      expect(_entry, findsNothing);
    });

    testWidgets('that flings the page while the menu leaves it flings it as '
        'on a page alone', (tester) async {
      _window(tester);
      Future<List<double>> run({required bool leaving}) async {
        await tester.pumpWidget(_app(_Page(key: UniqueKey())));
        if (leaving) {
          await tester.tap(find.bySemanticsLabel('Menu'));
          await tester.pumpAndSettle();
          await tester.tapAt(const Offset(380, 500));
          await tester.pump();
          await tester.pump(_frame);
        }
        await tester.flingFrom(
          const Offset(380, 700),
          const Offset(0, -80),
          900,
        );
        if (leaving) expect(_way(tester), greaterThan(20));
        final list = Scrollable.of(tester.element(find.text('row 9')));
        final offsets = <double>[];
        for (var i = 0; i < 40; i++) {
          await tester.pump(_frame);
          offsets.add(list.position.pixels);
        }
        await tester.pumpAndSettle();
        return offsets;
      }

      final alone = await run(leaving: false);
      expect(alone.last, greaterThan(alone.first + 50), reason: 'it flies');
      expect(await run(leaving: true), alone);
    });

    testWidgets('that taps twice opens or closes it once: no entry and no row '
        'takes the second tap', (tester) async {
      _window(tester);
      var entries = 0;
      var rows = 0;
      await tester.pumpWidget(
        _app(_Page(onEntry: () => entries++, onRow: () => rows++)),
      );
      final button = tester.getCenter(find.bySemanticsLabel('Menu'));
      await tester.tapAt(button);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tapAt(button);
      await tester.pumpAndSettle();
      expect((_entry.evaluate().length, entries), (1, 0));
      await tester.tapAt(const Offset(380, 500));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tapAt(const Offset(380, 500));
      await tester.pumpAndSettle();
      expect((_entry.evaluate().length, rows), (0, 0));
      await tester.tapAt(const Offset(380, 500));
      expect(rows, 1);
      await tester.pumpAndSettle();
    });
  });

  testWidgets('an entry that closes the menu, tapped twice, closes it once and '
      'leaves the page', (tester) async {
    _window(tester);
    await tester.pumpWidget(_app(const Scaffold(body: Text('first'))));
    Navigator.of(tester.element(find.text('first')))
        .push(
          MaterialPageRoute<void>(
            builder: (context) => _Page(onEntry: () => Navigator.pop(context)),
          ),
        )
        .ignore();
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Menu'));
    await tester.pumpAndSettle();
    final at = tester.getCenter(_entry);
    await tester.tapAt(at);
    await tester.pump(const Duration(milliseconds: 40));
    await tester.tapAt(at);
    await tester.pumpAndSettle();
    expect(_entry, findsNothing);
    expect(find.text('Page'), findsOneWidget);
  });

  for (final (what, close) in [
    ('a back', (WidgetTester t) => t.binding.handlePopRoute()),
    (
      'Enter itself',
      (WidgetTester t) => t.sendKeyEvent(LogicalKeyboardKey.enter),
    ),
  ]) {
    testWidgets('Enter on an entry after $what has closed the menu leaves the '
        'page', (tester) async {
      _window(tester);
      await tester.pumpWidget(_app(const Scaffold(body: Text('first'))));
      Navigator.of(tester.element(find.text('first')))
          .push(
            MaterialPageRoute<void>(
              builder: (context) =>
                  _Page(onEntry: () => Navigator.pop(context)),
            ),
          )
          .ignore();
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Menu'));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await close(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(_entry, findsNothing);
      expect(find.text('Page'), findsOneWidget);
    });
  }

  testWidgets(
    'Enter in the very frame a finger opens the menu leaves the page',
    (tester) async {
      _window(tester);
      late BuildContext page;
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) {
              page = context;
              return _Page(onEntry: () => Navigator.pop(page));
            },
          ),
        ),
      );
      // An entry had the focus the last time, and gets it back.
      await tester.tap(find.bySemanticsLabel('Menu'));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      final finger = await _pull(tester, way: 200);
      await finger.up();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('Page'), findsOneWidget);
    },
  );

  testWidgets("Android's back closes it on the app's first page, and the app "
      'hears of the back only while it is open', (tester) async {
    _window(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final handles = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemNavigator.setFrameworkHandlesBack') {
          handles.add(call.arguments);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final controller = CloudySideMenuController();
    addTearDown(controller.dispose);
    final heard = <bool>[];
    controller.addListener(() => heard.add(controller.isOpen));
    await tester.pumpWidget(_app(_Page(controller: controller)));
    controller.open();
    await tester.pumpAndSettle();
    expect(handles.last, isTrue);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_entry, findsNothing);
    expect(find.text('Page'), findsOneWidget);
    expect(handles.last, isFalse);
    expect(heard, [true, false]);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('open, a screen reader finds the menu and the way out of it, '
      'and nothing of the page', (tester) async {
    _window(tester);
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(const _Page()));
    Iterable<String> read() => tester.semantics
        .simulatedAccessibilityTraversal()
        .map((node) => node.label);
    expect(read(), contains('row 0'));
    expect(read(), isNot(contains('entry 0')));
    await tester.tap(find.bySemanticsLabel('Menu'));
    await tester.pumpAndSettle();
    expect(read(), containsAll(<String>['entry 0', 'Dismiss']));
    expect(read(), isNot(contains('row 0')));
    handle.dispose();
  });

  testWidgets('under reduced motion the page stands, the edge is straight at '
      'the finger, and the menu fades', (tester) async {
    _window(tester);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(_app(const _Page()));
    final row = tester.getTopLeft(find.text('row 3'));
    final finger = await _pull(tester, way: 200);
    expect(_edge(tester, 0), 200);
    expect(tester.getTopLeft(find.text('row 3')), row);
    await tester.pump(const Duration(milliseconds: 300));
    await finger.up();
    await tester.pump();
    await tester.pump(_frame);
    expect(_way(tester), _width, reason: 'where it ends, from the first frame');
    expect(tester.binding.hasScheduledFrame, isTrue, reason: 'fading');
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(380, 600));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(_way(tester), _width);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    expect(_entry, findsNothing);
  });

  testWidgets('a page that rebuilds costs a closed menu nothing, and a menu '
      'opened later shows what is there by then', (tester) async {
    _window(tester);
    final controller = CloudySideMenuController();
    addTearDown(controller.dispose);
    var built = 0;
    Widget app(int unread) => _app(
      CloudySideMenu(
        controller: controller,
        menu: Builder(
          builder: (context) {
            built++;
            return Text('unread $unread');
          },
        ),
        child: const Scaffold(),
      ),
    );
    await tester.pumpWidget(app(1));
    expect(built, 0);
    controller.open();
    await tester.pumpAndSettle();
    controller.close();
    await tester.pumpAndSettle();
    built = 0;
    await tester.pumpWidget(app(2));
    await tester.pumpWidget(app(3));
    expect(built, 0);
    controller.open();
    await tester.pumpAndSettle();
    expect(find.text('unread 3'), findsOneWidget);
  });
}
