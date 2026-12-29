// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The page a sheet pushes up as it rises: it stands where the sheet's height
// has it, it is back in its place however the sheet goes, it keeps its state
// and builds nothing meanwhile, and a tap on it lands on what it hits.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const Size _screen = Size(400, 800);
const Duration _frame = Duration(milliseconds: 16);

/// The half stop: 0.5556 of the 800 high way and the 8 under the card.
const double _half = 0.5556 * 800 + 8;

final GlobalKey<NavigatorState> _key = GlobalKey();
NavigatorState get _navigator => _key.currentState!;

final Finder _page = find.byType(_Page, skipOffstage: false);
final Finder _sheet = find.byKey(const ValueKey('cloudySheetPane'));
final Finder _handle = find.byKey(const ValueKey('cloudySheetGrabberPill'));

int _builds = 0;
int _tapped = -1;

/// Rows 80 high, and a red line, 4 high, under the second of them.
class _Page extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    _builds++;
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          for (var i = 0; i < 20; i++) ...[
            if (i == 2)
              const ColoredBox(
                color: Color(0xFFFF0000),
                child: SizedBox(height: 4),
              ),
            CloudyPressable(
              id: i,
              onPressed: () => _tapped = i,
              semanticLabel: 'Row $i',
              child: SizedBox(height: 80, child: Text('Row $i')),
            ),
          ],
        ],
      ),
    );
  }
}

Future<void> _pump(
  WidgetTester tester, {
  Route<bool> Function(WidgetBuilder page)? route,
  TargetPlatform platform = TargetPlatform.android,
  bool settle = true,
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = _screen;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      navigatorKey: _key,
      // It is red too.
      debugShowCheckedModeBanner: false,
      theme: buildCloudyTheme().copyWith(platform: platform),
      home: route == null ? const _Page() : const SizedBox(),
    ),
  );
  if (route != null) {
    _navigator.push(route((_) => const _Page()));
    await tester.pump();
  }
  if (settle) await tester.pumpAndSettle();
  _builds = 0;
}

void _open({Object? from}) => unawaited(
  showCloudySheet<String>(
    context: _page.evaluate().single,
    from: from,
    builder: (context, scroll) => ListView(controller: scroll),
  ),
);

/// How far up the page stands.
double _up(WidgetTester tester) => -tester.getRect(_page).top;

/// How high the sheet that rises from the foot stands.
double _stands(WidgetTester tester) => 800 - tester.getRect(_handle).top + 6;

/// Where the red line is on the screen; null while it has not faded in.
Future<int?> _line(WidgetTester tester) async {
  final layer = tester.binding.renderViews.single.debugLayer!;
  final picture = (layer as OffsetLayer).toImageSync(Offset.zero & _screen);
  final bytes = (await tester.runAsync(picture.toByteData))!;
  picture.dispose();
  for (var y = 0; y < 200; y++) {
    final px = (y * 400 + 390) * 4;
    if (bytes.getUint8(px) > 60 && bytes.getUint8(px + 2) < 30) return y;
  }
  return null;
}

/// The colour at [at] in the last picture.
Future<(int, int, int)> _pixel(WidgetTester tester, Offset at) async {
  final layer = tester.binding.renderViews.single.debugLayer!;
  final picture = (layer as OffsetLayer).toImageSync(Offset.zero & _screen);
  final bytes = (await tester.runAsync(picture.toByteData))!;
  picture.dispose();
  final px = (at.dy.round() * _screen.width.round() + at.dx.round()) * 4;
  return (bytes.getUint8(px), bytes.getUint8(px + 1), bytes.getUint8(px + 2));
}

void main() {
  for (final (name, route) in <(String, Route<bool> Function(WidgetBuilder)?)>[
    ('the home of an app', null),
    ('a MaterialPageRoute', (page) => MaterialPageRoute<bool>(builder: page)),
    ('a CloudyPageRoute', (page) => CloudyPageRoute<bool>(builder: page)),
  ]) {
    testWidgets('$name goes up with the sheet and comes back however that '
        'goes, unbuilt', (tester) async {
      await _pump(tester, route: route);
      final list = tester.state<ScrollableState>(find.byType(Scrollable));
      list.position.jumpTo(100);
      for (final (leave, covers) in <(void Function(), bool)>[
        (() => _navigator.pop(), false),
        (
          () => _navigator.removeRoute(ModalRoute.of(tester.element(_sheet))!),
          false,
        ),
        (
          () => _navigator.pushReplacement(
            CloudyPageRoute<void>(builder: (_) => const Material()),
          ),
          true,
        ),
      ]) {
        for (final frames in [6, 60]) {
          _open();
          await tester.pump();
          for (var i = 0; i < frames; i++) {
            await tester.pump(_frame);
            expect(_up(tester), closeTo(_stands(tester) / 4, 0.5));
          }
          leave();
          await tester.pump();
          // Back in the same picture with one that is taken away.
          if (_sheet.evaluate().isEmpty) expect(await _line(tester), 60);
          await tester.pumpAndSettle();
          if (covers) {
            _navigator.pop();
            await tester.pumpAndSettle();
          }
          expect(tester.getRect(_page), Offset.zero & _screen);
          expect(await _line(tester), 60);
        }
      }
      expect(list.position.pixels, 100);
      expect(_builds, 0);
    });
  }

  testWidgets('under reduced motion it stands still', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await _pump(tester);
    _open();
    await tester.pumpAndSettle();
    expect(_stands(tester), closeTo(_half, 0.01));
    expect(_up(tester), 0);
  });

  testWidgets('on its way back a tap lands on the row it hits, and a screen '
      'reader has the row where it is', (tester) async {
    final semantics = tester.ensureSemantics();
    Rect read() {
      SemanticsNode? node = tester.getSemantics(find.bySemanticsLabel('Row 3'));
      var rect = node.rect;
      for (; node != null; node = node.parent) {
        rect = MatrixUtils.transformRect(
          node.transform ?? Matrix4.identity(),
          rect,
        );
      }
      return rect;
    }

    await _pump(tester);
    final was = read();
    _open();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    _navigator.pop();
    for (var i = 0; i < 4; i++) {
      await tester.pump(_frame);
    }
    expect(_up(tester), greaterThan(40));
    // Row 3 lies from 244 to 324 at rest: this is row 4 where nothing moves.
    await tester.tapAt(Offset(200, 330 - _up(tester) - 10));
    expect(_tapped, 3);
    await tester.pumpAndSettle();
    expect(read(), was);
    semantics.dispose();
  });

  testWidgets('a sheet goes back into a row it has pushed off the screen', (
    tester,
  ) async {
    // One round a tab: it cuts its pages off at its edge.
    await _pump(
      tester,
      route: (page) => MaterialPageRoute<bool>(
        builder: (_) => Navigator(
          onGenerateRoute: (_) => MaterialPageRoute<void>(builder: page),
        ),
      ),
    );
    _open(from: 0);
    await tester.pumpAndSettle();
    final row = find.text('Row 0', skipOffstage: false);
    expect(tester.getRect(row).bottom, lessThan(0));
    Navigator.of(tester.element(_sheet)).pop();
    var top = tester.getRect(_sheet).top;
    while (_sheet.evaluate().isNotEmpty) {
      top = tester.getRect(_sheet).top;
      await tester.pump(_frame);
    }
    expect(top, closeTo(0, 2));
  });

  // There Flutter's own page comes as one picture, taken as it sets out, so
  // where it is shows on the screen alone.
  for (final platform in [TargetPlatform.android, TargetPlatform.linux]) {
    testWidgets('a page still on its way goes up without a leap: '
        '${platform.name}', (tester) async {
      await _pump(
        tester,
        route: (page) => MaterialPageRoute<bool>(builder: page),
        platform: platform,
        settle: false,
      );
      _open();
      await tester.pump();
      var last = await _line(tester);
      for (var i = 0; i < 40; i++) {
        await tester.pump(_frame);
        final now = await _line(tester);
        if (last != null) expect(last - now!, lessThan(16), reason: '$i');
        last = now;
      }
      expect(last, closeTo(160 - _half / 4, 2));
    });
  }

  testWidgets('what opens out of a part hangs on it while its page returns', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = _screen
      ..viewInsets = FakeViewPadding.zero;
    addTearDown(tester.view.reset);
    const panel = ValueKey('panel');

    Widget page(ValueKey<String> key, Widget control) => Material(
      key: key,
      color: const Color(0xFF202020),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 150),
          child: control,
        ),
      ),
    );

    final cases = <(String, Widget Function(ValueKey<String>), Finder, Finder)>[
      (
        'panel',
        (key) => page(
          key,
          CloudyButton(
            id: 'btn',
            label: 'Panel',
            panel: (_) => const SizedBox(
              key: panel,
              width: 120,
              height: 80,
              child: Text('p'),
            ),
          ),
        ),
        find.text('Panel'),
        find.byKey(panel),
      ),
      (
        'menu',
        (key) => page(
          key,
          CloudyButton(
            id: 'mbtn',
            label: 'Menu',
            menu: [
              CloudyMenuItem(label: 'Row one', onPressed: () {}),
              CloudyMenuItem(label: 'Row two', onPressed: () {}),
            ],
          ),
        ),
        find.text('Menu'),
        find.text('Row one'),
      ),
      (
        'select',
        (key) => page(
          key,
          CloudySelect<String>(
            value: 'a',
            options: const [
              CloudySelectOption(value: 'a', label: 'Alpha'),
              CloudySelectOption(value: 'b', label: 'Beta'),
            ],
            onChanged: (_) {},
            semanticLabel: 'Pick',
          ),
        ),
        find.byType(CloudySelect<String>),
        find.text('Beta'),
      ),
      (
        'dialog',
        (key) => Builder(
          builder: (context) => page(
            key,
            CloudyButton(
              id: 'dbtn',
              label: 'Dialog',
              onPressed: () => unawaited(
                showCloudyModal<String>(
                  context: context,
                  from: 'dbtn',
                  builder: (_) => const CloudyModal(
                    head: Text('Title'),
                    body: SizedBox(height: 80, child: Text('Body')),
                  ),
                ),
              ),
            ),
          ),
        ),
        find.text('Dialog'),
        find.byKey(const ValueKey('cloudyModalPanel')),
      ),
    ];

    for (final (name, build, control, overlay) in cases) {
      final key = ValueKey('page $name');
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          debugShowCheckedModeBanner: false,
          theme: buildCloudyTheme().copyWith(platform: TargetPlatform.android),
          home: build(key),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(control);
      await tester.pumpAndSettle();
      final rest = tester.getRect(overlay).top - tester.getRect(control).top;
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      unawaited(
        showCloudySheet<void>(
          context: tester.element(find.byKey(key)),
          builder: (_, _) => ListView(),
        ),
      );
      await tester.pumpAndSettle();
      navigator.currentState!.pop();
      for (var i = 0; i < 3; i++) {
        await tester.pump(_frame);
      }
      expect(
        -tester.getRect(find.byKey(key)).top,
        greaterThan(40),
        reason: '$name: the page is still on its way back',
      );
      await tester.tap(control);
      var worst = 0.0;
      for (var i = 0; i < 25; i++) {
        await tester.pump(_frame);
        if (overlay.evaluate().isEmpty) break;
        final off =
            (tester.getRect(overlay).top - tester.getRect(control).top - rest)
                .abs();
        if (off > worst) worst = off;
      }
      expect(worst, lessThan(0.5), reason: '$name on the way');
      await tester.pumpAndSettle();
      expect(
        tester.getRect(overlay).top - tester.getRect(control).top,
        moreOrLessEquals(rest, epsilon: 0.5),
        reason: '$name once both stand still',
      );
    }
  });

  testWidgets('over a keyboard a fitting sheet pushes and darkens the page as '
      'it does without one', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = _screen
      ..viewInsets = FakeViewPadding.zero;
    addTearDown(tester.view.reset);
    const page = ValueKey('page');
    const pane = ValueKey('cloudySheetPane');
    // The page is pushed by a quarter of the sheet's own height, the 8 under
    // the card included: content + handle (14) + 8.
    double quarter(double content) => (content + 14 + 8) / 4;
    final cases =
        <
          (
            String,
            Widget Function(BuildContext, ScrollController),
            double,
            double,
          )
        >[
          (
            'a fitting sheet',
            (_, _) => const SizedBox(height: 142),
            quarter(142),
            quarter(142),
          ),
          (
            'a fitting sheet higher than half over the keyboard',
            (_, _) => const SizedBox(height: 250),
            quarter(250),
            quarter(250),
          ),
          (
            'a fitting sheet that changes its height',
            (_, _) => const SizedBox(height: 142),
            quarter(142),
            quarter(200),
          ),
        ];
    for (final (name, builder, before, grown) in cases) {
      final height = ValueNotifier<double>(142);
      addTearDown(height.dispose);
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey('app $name'),
          debugShowCheckedModeBanner: false,
          theme: buildCloudyTheme().copyWith(platform: TargetPlatform.android),
          home: const Material(
            key: page,
            color: Color(0xFFFFFFFF),
            child: SizedBox.expand(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      double up() => -tester.getRect(find.byKey(page)).top;
      unawaited(
        showCloudySheet<void>(
          context: tester.element(find.byKey(page)),
          fits: true,
          builder: name.endsWith('height')
              ? (_, _) => ValueListenableBuilder<double>(
                  valueListenable: height,
                  builder: (_, h, _) => SizedBox(height: h),
                )
              : builder,
        ),
      );
      await tester.pumpAndSettle();
      final atRest = up();
      expect(atRest, closeTo(before, 0.5), reason: '$name without a keyboard');
      final scrim = await _pixel(tester, const Offset(10, 100));
      final rect = tester.getRect(find.byKey(pane));
      final card = await _pixel(tester, rect.topLeft + const Offset(30, 8));
      expect(
        await _pixel(tester, rect.topLeft + const Offset(3, 3)),
        scrim,
        reason: '$name: corner before',
      );

      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pump();
      await tester.pumpAndSettle();
      expect(up(), closeTo(before, 0.5), reason: '$name over a keyboard');
      expect(
        await _pixel(tester, const Offset(10, 100)),
        scrim,
        reason: '$name: same scrim',
      );
      final moved = tester.getRect(find.byKey(pane));
      expect(moved.height, closeTo(rect.height, 0.5), reason: '$name: height');
      expect(moved.left, closeTo(8, 0.5), reason: '$name: edge');
      expect(
        await _pixel(tester, moved.topLeft + const Offset(3, 3)),
        scrim,
        reason: '$name: corner',
      );
      expect(
        await _pixel(tester, moved.topLeft + const Offset(30, 8)),
        card,
        reason: '$name: card',
      );
      if (name.endsWith('height')) {
        height.value = 200;
        await tester.pumpAndSettle();
        expect(up(), closeTo(grown, 0.5), reason: '$name: grows over it');
      }
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pump();
      await tester.pumpAndSettle();
      expect(
        up(),
        closeTo(name.endsWith('height') ? grown : before, 0.5),
        reason: '$name: keyboard gone',
      );
    }
  });

  testWidgets('a fitting sheet that a keyboard makes two stops fits again when '
      'it leaves', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = _screen
      ..viewInsets = FakeViewPadding.zero;
    addTearDown(tester.view.reset);
    const page = ValueKey('page');
    const pane = ValueKey('cloudySheetPane');
    // On its half stop over the keyboard it pushes by a quarter of its own
    // height still: 0.5556 of the 500 way, and the 8 under the card.
    const half = (0.5556 * 500 + 8) / 4;
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildCloudyTheme().copyWith(platform: TargetPlatform.android),
        home: const Material(
          key: page,
          color: Color(0xFFFFFFFF),
          child: SizedBox.expand(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    double up() => -tester.getRect(find.byKey(page)).top;
    Rect card() => tester.getRect(find.byKey(pane));
    unawaited(
      showCloudySheet<void>(
        context: tester.element(find.byKey(page)),
        fits: true,
        builder: (_, _) => const SizedBox(height: 280),
      ),
    );
    await tester.pumpAndSettle();
    expect(up(), closeTo((280 + 14 + 8) / 4, 0.5));
    expect(card().height, closeTo(294, 0.5));

    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pump();
    await tester.pumpAndSettle();
    expect(up(), closeTo(half, 0.5), reason: 'two stops over the keyboard');
    expect(card().height, closeTo(0.5556 * 500, 0.5));

    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pump();
    await tester.pumpAndSettle();
    expect(up(), closeTo((280 + 14 + 8) / 4, 0.5), reason: 'fits again');
    expect(card().height, closeTo(294, 0.5));

    // Pulled to the full stop over the keyboard, it comes back to its own
    // height when the keyboard leaves.
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pump();
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('cloudySheetGrabberPill')),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    expect(up(), closeTo(200, 0.5), reason: 'full');
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pump();
    await tester.pumpAndSettle();
    expect(
      up(),
      closeTo((280 + 14 + 8) / 4, 0.5),
      reason: 'back to its height',
    );
    expect(card().height, closeTo(294, 0.5));
  });

  /// Opens a sheet on the page, 280 high in all it holds if it [fits].
  Future<void> openHigh(WidgetTester tester, {required bool fits}) async {
    unawaited(
      showCloudySheet<void>(
        context: tester.element(_page),
        fits: fits,
        builder: (_, _) => const SizedBox(height: 280),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// A keyboard on its way over 12 pictures; [each] looks at one, with the
  /// screen's height less the keyboard.
  Future<void> keyboard(
    WidgetTester tester, {
    required bool comes,
    required void Function(double floor) each,
  }) async {
    for (var i = 1; i <= 12; i++) {
      // Fast at first, as a phone's.
      final done = Curves.easeOut.transform(i / 12);
      final high = 300 * (comes ? done : 1 - done);
      tester.view.viewInsets = FakeViewPadding(bottom: high);
      await tester.pump(_frame);
      each(800 - high);
    }
  }

  testWidgets('the page goes along with a fitting sheet in every picture of a '
      'keyboard that makes it two stops', (tester) async {
    await _pump(tester);
    await openHigh(tester, fits: true);
    // A quarter of what the sheet covers over the keyboard.
    void along(double floor) => expect(
      _up(tester),
      closeTo((floor - tester.getRect(_sheet).top) / 4, 0.01),
    );
    await keyboard(tester, comes: true, each: along);
    await keyboard(tester, comes: false, each: along);

    // From the full stop it comes down to its own height.
    await keyboard(tester, comes: true, each: along);
    await tester.tap(_handle, warnIfMissed: false);
    await tester.pumpAndSettle();
    var up = _up(tester);
    var top = tester.getRect(_sheet).top;
    var under = 500.0;
    expect(top, 0);
    void look(double floor) {
      final nowUp = _up(tester);
      final now = tester.getRect(_sheet).top;
      // It moves less than what moves it: the card's top and the keyboard's.
      expect(
        (nowUp - up).abs(),
        lessThanOrEqualTo((now - top).abs() + (floor - under).abs()),
      );
      expect((nowUp - up).abs(), lessThan(20));
      (up, top, under) = (nowUp, now, floor);
    }

    await keyboard(tester, comes: false, each: look);
    while (tester.binding.hasScheduledFrame) {
      await tester.pump(_frame);
      look(800);
    }
    expect(up, closeTo((280 + 14 + 8) / 4, 0.01));
  });

  testWidgets('a sheet whose content got shorter than its half stop goes down '
      'from where it stood as a keyboard moves', (tester) async {
    await _pump(tester);
    final content = ValueNotifier<double>(600);
    addTearDown(content.dispose);
    for (final (comes, inTab) in [
      (true, false),
      (false, false),
      (true, true),
      (false, true),
    ]) {
      // A navigator in a page that gets lower with the keyboard, as a tab's.
      if (inTab && comes) {
        // The key leaves the first app's navigator before it goes to this one.
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildCloudyTheme().copyWith(
              platform: TargetPlatform.android,
            ),
            home: Scaffold(
              body: Navigator(
                key: _key,
                onGenerateRoute: (_) =>
                    MaterialPageRoute<void>(builder: (_) => const _Page()),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }
      final reason = 'comes: $comes, in a tab: $inTab';
      content.value = 600;
      unawaited(
        showCloudySheet<void>(
          context: tester.element(_page),
          fits: true,
          builder: (_, _) => ValueListenableBuilder<double>(
            valueListenable: content,
            builder: (_, high, _) => SizedBox(height: high),
          ),
        ),
      );
      await tester.pumpAndSettle();
      if (!comes) {
        await keyboard(tester, comes: true, each: (_) {});
        await tester.pumpAndSettle();
      }
      content.value = 170;
      await tester.pumpAndSettle();

      var up = _up(tester);
      var first = true;
      void look(double floor) {
        final now = _up(tester);
        // The half stop of the room there is now, where that is lower.
        final from = math.min(up, (0.5556 * floor + 8) / 4);
        if (first) expect(now, closeTo(from, 0.01), reason: reason);
        expect((now - up).abs(), lessThan(12), reason: reason);
        (up, first) = (now, false);
      }

      await keyboard(tester, comes: comes, each: look);
      while (tester.binding.hasScheduledFrame) {
        await tester.pump(_frame);
        look(comes ? 500 : 800);
      }
      expect(up, closeTo((170 + 14 + 8) / 4, 0.01), reason: reason);
      _navigator.pop();
      await tester.pumpAndSettle();
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
    }
  });

  testWidgets('a row that joins a fitting sheet of pages in any picture of a '
      'keyboard on its way out leaves the sheet in its place', (tester) async {
    await _pump(tester);
    final rows = ValueNotifier<int>(5);
    addTearDown(rows.dispose);
    for (var joins = 1; joins <= 12; joins++) {
      rows.value = 5;
      unawaited(
        showCloudySheet<void>(
          context: tester.element(_page),
          fits: true,
          builder: (_, _) => ValueListenableBuilder<int>(
            valueListenable: rows,
            builder: (_, count, _) => CloudySheetPages(
              onBack: () {},
              pages: [
                CloudySheetPage(
                  id: 'list',
                  title: 'Shopping',
                  body: (_, _) => ListView(
                    children: [
                      for (var i = 0; i < count; i++)
                        SizedBox(height: 48, child: Text('$i')),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await keyboard(tester, comes: true, each: (_) {});
      await tester.pumpAndSettle();
      var picture = 0;
      await keyboard(
        tester,
        comes: false,
        // The row is in the picture after this one.
        each: (_) => ++picture == joins ? rows.value = 6 : null,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'picture $joins');
      final sheet = tester.getRect(_sheet);
      expect(sheet.bottom, closeTo(792, 0.01), reason: 'picture $joins');
      _navigator.pop();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('a sheet that needs two stops without the keyboard too stands on '
      'the one a person left it on once that has gone', (tester) async {
    await _pump(tester);
    unawaited(
      showCloudySheet<void>(
        context: tester.element(_page),
        fits: true,
        builder: (_, _) => CloudySheetPages(
          onBack: () {},
          pages: [
            CloudySheetPage(
              id: 'files',
              title: 'Files',
              body: (_, _) => ListView(
                children: [
                  for (var i = 0; i < 12; i++) const SizedBox(height: 50),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> press() async {
      await tester.tap(_handle, warnIfMissed: false);
      await tester.pumpAndSettle();
    }

    // Each round goes on from where the last one left the sheet.
    for (final (name, over, top) in [
      ('left at half', 0, 800 - _half),
      ('taken to full over it', 1, 0.0),
      ('left at full', 0, 0.0),
      ('taken to half over it', 1, 800 - _half),
      ('taken there and back', 2, 800 - _half),
    ]) {
      await keyboard(tester, comes: true, each: (_) {});
      await tester.pumpAndSettle();
      for (var i = 0; i < over; i++) {
        await press();
      }
      await keyboard(tester, comes: false, each: (_) {});
      await tester.pumpAndSettle();
      expect(tester.getRect(_sheet).top, closeTo(top, 0.01), reason: name);
    }
  });

  for (final fits in [true, false]) {
    testWidgets('a sheet stays at the finger that holds it as the keyboard '
        'goes, fits: $fits', (tester) async {
      await _pump(tester);
      await openHigh(tester, fits: fits);
      await keyboard(tester, comes: true, each: (_) {});
      await tester.pumpAndSettle();
      for (final full in [false, true]) {
        if (full) {
          await tester.tap(_handle, warnIfMissed: false);
          await tester.pumpAndSettle();
        }
        var at = tester.getCenter(_handle);
        final finger = await tester.startGesture(at);
        for (var i = 0; i < 4; i++) {
          await finger.moveBy(const Offset(0, 5));
          at += const Offset(0, 5);
        }
        await keyboard(
          tester,
          comes: false,
          each: (_) => expect(tester.getCenter(_handle).dy, closeTo(at.dy, 1)),
        );
        // Up again as well as down.
        for (final by in [-10.0, 20.0]) {
          await finger.moveBy(Offset(0, by));
          at += Offset(0, by);
          await tester.pump(_frame);
          expect(tester.getCenter(_handle).dy, closeTo(at.dy, 1));
        }
        await finger.up();
        await tester.pumpAndSettle();
        await keyboard(tester, comes: true, each: (_) {});
        await tester.pumpAndSettle();
      }
    });
  }

  testWidgets('a dialog comes out of the last one or out of a menu, and ends '
      'on their part while the page returns', (tester) async {
    late BuildContext page;
    Future<void> ask(String title) => showCloudyModal<void>(
      context: page,
      builder: (_) => CloudyModal(head: Text(title), body: const Text('body')),
    );
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = _screen;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: _key,
        theme: buildCloudyTheme().copyWith(platform: TargetPlatform.android),
        home: Material(
          child: Builder(
            builder: (context) {
              page = context;
              return Padding(
                padding: const EdgeInsets.only(top: 260),
                child: Column(
                  children: [
                    CloudyButton(
                      id: 'ask',
                      label: 'Ask',
                      onPressed: () async {
                        await ask('First');
                        await ask('Second');
                      },
                    ),
                    CloudyButton(
                      id: 'menu',
                      label: 'Menu',
                      menu: [
                        CloudyMenuItem(
                          label: 'Rename',
                          onPressed: () => unawaited(ask('Rename it')),
                        ),
                        CloudyMenuItem(label: 'Delete', onPressed: () {}),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
    final card = find.byKey(const ValueKey('cloudyModalPanel'));
    final ends = <String, double>{};
    for (final returns in [false, true]) {
      // What lies under a sheet that comes and goes, 4 pictures on.
      Future<void> under() async {
        if (!returns) return;
        unawaited(
          showCloudySheet<void>(
            context: page,
            builder: (_, _) => const SizedBox(),
          ),
        );
        await tester.pumpAndSettle();
        _navigator.pop();
        for (var i = 0; i < 4; i++) {
          await tester.pump(_frame);
        }
      }

      await tester.tap(find.text('Ask'));
      await tester.pumpAndSettle();
      await under();
      _navigator.pop();
      await tester.pump();
      // It is as wide as the last one from its first picture on.
      for (var i = 0; i < 12; i++) {
        await tester.pump(_frame);
        expect(tester.getRect(card).left, 8, reason: 'picture $i');
      }
      await tester.pumpAndSettle();
      final second = tester.getRect(card).top;
      expect(second, ends['second'] ??= second);
      _navigator.pop();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Menu'));
      await tester.pumpAndSettle();
      await under();
      await tester.tap(find.text('Rename'));
      await tester.pumpAndSettle();
      final renamed = tester.getRect(card).top;
      expect(renamed, ends['renamed'] ??= renamed);
      _navigator.pop();
      await tester.pumpAndSettle();
    }

    // Left again before it has arrived.
    await tester.tap(find.text('Menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rename'));
    for (var i = 0; i < 12; i++) {
      await tester.pump(_frame);
    }
    _navigator.pop();
    await tester.pumpAndSettle();
    expect(card, findsNothing);
  });
}
