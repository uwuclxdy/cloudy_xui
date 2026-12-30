// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The page a sheet pushes up as it rises: it stands where the sheet's height
// has it, it is back in its place however the sheet goes, it keeps its state
// and builds nothing meanwhile, and a tap on it lands on what it hits.
import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/pushed.dart' show CloudyPushed;
import 'package:cloudy_xui/src/sheet.dart' show CloudySheetRoute;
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

// The status-bar fade: a phone 393 x 852 with a 59 px status bar.

const Size _phone = Size(393, 852);
const double _bar = 59;
const Color _lime = Color(0xFF00FF00);
const ValueKey<String> _fadeKey = ValueKey('clockFadePage');

void _phoneView(WidgetTester tester) {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = _phone
    ..padding = const FakeViewPadding(top: _bar)
    ..viewPadding = const FakeViewPadding(top: _bar);
  addTearDown(tester.view.reset);
}

Widget _fadedApp(Widget page) => MaterialApp(
  navigatorKey: _key,
  debugShowCheckedModeBanner: false,
  theme: buildCloudyTheme().copyWith(platform: TargetPlatform.android),
  home: page,
);

/// The page ground [bg] with a lime block, 720 high, holding words from the
/// top of the block, or from under the status bar when [belowBar].
Widget _limePage(Color bg, {bool belowBar = true}) => Material(
  color: bg,
  child: ListView(
    padding: EdgeInsets.zero,
    children: [
      if (belowBar) const SizedBox(height: _bar),
      SizedBox(
        height: 720,
        child: ColoredBox(
          color: _lime,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!belowBar) const SizedBox(height: _bar),
              for (var i = 0; i < 30; i++)
                SizedBox(height: 20, child: Text('word $i')),
            ],
          ),
        ),
      ),
      const SizedBox(height: 300),
    ],
  ),
);

/// A page whose own colours run up behind the clock: amber, a blue square
/// beside the clock, grey blocks and bare ground.
Widget _picturePage(Color bg) => Material(
  color: bg,
  child: Column(
    children: [
      const SizedBox(
        height: 140,
        width: double.infinity,
        child: Stack(
          children: [
            Positioned.fill(child: ColoredBox(color: Color(0xFFE0A030))),
            Positioned(
              left: 220,
              top: 18,
              width: 80,
              height: 40,
              child: ColoredBox(color: Color(0xFF2070D0)),
            ),
          ],
        ),
      ),
      for (var i = 0; i < 6; i++)
        const SizedBox(
          height: 48,
          width: double.infinity,
          child: ColoredBox(color: Color(0xFF406050)),
        ),
      Expanded(child: ColoredBox(color: bg)),
    ],
  ),
);

Future<void> _sheetOver(
  WidgetTester tester,
  Finder page, {
  Widget? body,
}) async {
  unawaited(
    showCloudySheet<void>(
      context: tester.element(page),
      builder: (_, _) => body ?? ListView(),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _closeSheet(WidgetTester tester) async {
  Navigator.of(tester.element(_sheet)).pop();
  await tester.pumpAndSettle();
}

Future<ByteData> _screenOf(WidgetTester tester) async {
  final layer = tester.binding.renderViews.single.debugLayer! as OffsetLayer;
  final image = layer.toImageSync(Offset.zero & _phone);
  final bytes = (await tester.runAsync(image.toByteData))!;
  image.dispose();
  return bytes;
}

/// The picture the route of [page] painted, whatever lies over it.
Future<ByteData> _routeOf(WidgetTester tester, Finder page) async {
  final pushed = find.ancestor(of: page, matching: find.byType(CloudyPushed));
  final boundary = find.ancestor(
    of: pushed,
    matching: find.byType(RepaintBoundary),
  );
  final box = tester.renderObject<RenderRepaintBoundary>(boundary.first);
  final image = box.toImageSync();
  final bytes = (await tester.runAsync(image.toByteData))!;
  image.dispose();
  return bytes;
}

int _rgb(ByteData b, int x, int y) {
  final o = (y * 393 + x) * 4;
  return (b.getUint8(o) << 16) | (b.getUint8(o + 1) << 8) | b.getUint8(o + 2);
}

int _hash(ByteData b) {
  var h = 0x811c9dc5;
  for (var i = 0; i < b.lengthInBytes; i++) {
    h = ((h ^ b.getUint8(i)) * 0x01000193) & 0xffffffff;
  }
  return h;
}

int _colorOf(Color c) => c.toARGB32() & 0xffffff;

void _near(ByteData pic, int x, int y, int rgb, [int tolerance = 0]) {
  final px = _rgb(pic, x, y);
  for (var shift = 16; shift >= 0; shift -= 8) {
    final a = (px >> shift) & 0xff;
    final b = (rgb >> shift) & 0xff;
    expect(
      (a - b).abs(),
      lessThanOrEqualTo(tolerance),
      reason:
          'x=$x y=$y: 0x${px.toRadixString(16)} '
          'against 0x${rgb.toRadixString(16)}',
    );
  }
}

/// Every pixel of the status bar band is [rgb], within [tolerance] levels.
void _expectBar(ByteData pic, int rgb, {int tolerance = 0}) {
  for (var y = 0; y < _bar.floor(); y++) {
    for (var x = 0; x < 393; x++) {
      final px = _rgb(pic, x, y);
      if (px == rgb) continue;
      if (tolerance > 0) {
        var near = true;
        for (var shift = 16; shift >= 0; shift -= 8) {
          if ((((px >> shift) & 0xff) - ((rgb >> shift) & 0xff)).abs() >
              tolerance) {
            near = false;
          }
        }
        if (near) continue;
      }
      fail(
        'status bar at $x,$y: 0x${px.toRadixString(16)}, '
        'expected 0x${rgb.toRadixString(16)}',
      );
    }
  }
}

/// Counts its subtree's layouts, to show a paint costs none.
class _Counted extends SingleChildRenderObjectWidget {
  const new({required this.layouts, required super.child});

  final List<int> layouts;

  @override
  _RenderCounted createRenderObject(BuildContext context) =>
      _RenderCounted(layouts);

  @override
  void updateRenderObject(BuildContext context, _RenderCounted renderObject) =>
      renderObject.layouts = layouts;
}

class _RenderCounted extends RenderProxyBox {
  new(this.layouts);

  List<int> layouts;

  @override
  void performLayout() {
    layouts[0]++;
    super.performLayout();
  }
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

  testWidgets('a sheet pushing a page leaves its ground in the status bar', (
    tester,
  ) async {
    _phoneView(tester);
    final p = buildCloudyTheme().extension<CloudyTokens>()!.palette;
    Future<void> show(Widget content, {required bool fits}) async {
      unawaited(
        showCloudySheet<void>(
          context: tester.element(find.byKey(_fadeKey)),
          fits: fits,
          builder: (_, _) => content,
        ),
      );
      await tester.pumpAndSettle();
    }

    Widget bare() =>
        Material(key: _fadeKey, color: p.bg, child: const SizedBox.expand());
    Future<int> barOverBare({required bool fits}) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_fadedApp(bare()));
      await tester.pumpAndSettle();
      await show(fits ? const SizedBox(height: 80) : ListView(), fits: fits);
      return _rgb(await _screenOf(tester), 200, 10);
    }

    Future<void> overLime({required bool fits}) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _fadedApp(KeyedSubtree(key: _fadeKey, child: _limePage(p.bg))),
      );
      await tester.pumpAndSettle();
      await show(fits ? const SizedBox(height: 80) : ListView(), fits: fits);
    }

    // Two stops at half: the page stands under the sheet's scrim.
    await overLime(fits: false);
    _expectBar(await _screenOf(tester), await barOverBare(fits: false));

    // Two stops at full: the opaque sheet covers the screen; the page's own
    // picture shows its ground across the bar.
    await overLime(fits: false);
    await tester.tap(_handle, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(tester.getRect(_sheet).top, closeTo(0, 0.01));
    final pic = await _routeOf(tester, find.byKey(_fadeKey));
    _expectBar(pic, _colorOf(p.bg));
    expect(_rgb(pic, 200, 150), _colorOf(_lime));

    // A fitting sheet of one row pushes the page a little, and the ground
    // fills the bar all the same.
    await overLime(fits: true);
    _expectBar(await _screenOf(tester), await barOverBare(fits: true));
  });

  testWidgets('while nothing pushes, a page whose colours run behind the '
      'clock stands as it did, and stands so again after a sheet', (
    tester,
  ) async {
    _phoneView(tester);
    final p = buildCloudyTheme().extension<CloudyTokens>()!.palette;
    await tester.pumpWidget(
      _fadedApp(KeyedSubtree(key: _fadeKey, child: _picturePage(p.bg))),
    );
    await tester.pumpAndSettle();
    final rest = await _screenOf(tester);
    // Captured from the commit before the fade.
    expect(_hash(rest), 592221733);
    expect(_rgb(rest, 200, 10), 0xE0A030);
    expect(_rgb(rest, 240, 30), 0x2070D0);
    await _sheetOver(tester, find.byKey(_fadeKey));
    await _closeSheet(tester);
    final back = await _screenOf(tester);
    expect(_hash(back), _hash(rest));
    expect(_rgb(back, 200, 10), 0xE0A030);
    expect(_rgb(back, 240, 30), 0x2070D0);
  });

  testWidgets('a finger pulling the sheet lays out the page behind nothing', (
    tester,
  ) async {
    _phoneView(tester);
    final p = buildCloudyTheme().extension<CloudyTokens>()!.palette;
    final layouts = [0];
    await tester.pumpWidget(
      _fadedApp(
        _Counted(
          layouts: layouts,
          child: KeyedSubtree(
            key: _fadeKey,
            child: _limePage(p.bg, belowBar: false),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _sheetOver(tester, find.byKey(_fadeKey));
    layouts[0] = 0;
    final page = find.byKey(_fadeKey);
    double up() => -tester.getRect(page).top;
    final finger = await tester.startGesture(tester.getCenter(_handle));
    var high = 0.0;
    var steps = 0;
    Future<void> step(double dy) async {
      await finger.moveBy(Offset(0, dy));
      await tester.pump(_frame);
      high = math.max(high, up());
    }

    // Down from the half stop to the foot, up to the full stop and back.
    while (up() > 0.3 && steps++ < 80) {
      await step(8);
    }
    while (up() < 197 && steps++ < 220) {
      await step(-8);
    }
    while (up() > 0.3 && steps++ < 340) {
      await step(8);
    }
    await finger.up();
    await tester.pumpAndSettle();
    expect(high, greaterThan(190));
    expect(layouts[0], 0);
  });

  testWidgets('a page that came in by CloudyOpening fades the same', (
    tester,
  ) async {
    _phoneView(tester);
    final p = buildCloudyTheme().extension<CloudyTokens>()!.palette;
    const opened = ValueKey('openedPage');
    await tester.pumpWidget(
      _fadedApp(const Material(child: SizedBox.expand())),
    );
    await tester.pumpAndSettle();
    _navigator.push(
      CloudyPageRoute<void>(
        builder: (_) => KeyedSubtree(key: opened, child: _limePage(p.bg)),
      ),
    );
    await tester.pumpAndSettle();
    await _sheetOver(tester, find.byKey(opened));
    final screen = await _screenOf(tester);
    final route =
        ModalRoute.of(tester.element(_sheet))! as CloudySheetRoute<void>;
    final dim = route.dim;
    final scrim = p.backdrop.withValues(
      alpha: (p.backdrop.a * dim).clamp(0.0, 1.0),
    );
    final ground = _colorOf(Color.alphaBlend(scrim, p.bg));
    _expectBar(screen, ground, tolerance: 2);
  });

  testWidgets('the card of a lower sheet under a second sheet fades the same', (
    tester,
  ) async {
    _phoneView(tester);
    final p = buildCloudyTheme().extension<CloudyTokens>()!.palette;
    const home = ValueKey('fadeHome');
    await tester.pumpWidget(
      _fadedApp(
        Material(key: home, color: p.bg, child: const SizedBox.expand()),
      ),
    );
    await tester.pumpAndSettle();
    final lower = ListView(
      padding: EdgeInsets.zero,
      children: [
        for (var i = 0; i < 3; i++) SizedBox(height: 20, child: Text('row $i')),
        const SizedBox(height: 140, child: ColoredBox(color: _lime)),
        for (var i = 0; i < 30; i++)
          SizedBox(height: 20, child: Text('row $i')),
      ],
    );
    await _sheetOver(tester, find.byKey(home), body: lower);
    await tester.tap(_handle, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(tester.getRect(_sheet).top, closeTo(0, 0.01));
    await _sheetOver(tester, find.byKey(home));
    final screen = await _screenOf(tester);
    final ground = _rgb(screen, 350, 250);
    _expectBar(screen, ground);
  });

  testWidgets('a page on its way in fades under the clock while the sheet '
      'pushes it', (tester) async {
    _phoneView(tester);
    final p = buildCloudyTheme().extension<CloudyTokens>()!.palette;
    const pageKey = ValueKey('arrivingPage');
    await tester.pumpWidget(_fadedApp(const SizedBox()));
    await tester.pumpAndSettle();
    _navigator.push(
      MaterialPageRoute<bool>(
        builder: (_) => Material(
          key: pageKey,
          color: p.bg,
          child: const Column(
            children: [
              SizedBox(height: _bar),
              SizedBox(
                height: 600,
                width: double.infinity,
                child: ColoredBox(color: _lime),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    unawaited(
      showCloudySheet<void>(
        context: tester.element(find.byKey(pageKey, skipOffstage: false)),
        builder: (_, _) => ListView(),
      ),
    );
    await tester.pump();
    final route = ModalRoute.of(tester.element(find.byKey(pageKey)))!;
    var solid = false;
    final ground = _colorOf(p.bg);
    for (var i = 0; i < 40 && !route.animation!.isCompleted; i++) {
      await tester.pump(_frame);
      final up = -tester.getRect(find.byKey(pageKey)).top;
      if (route.animation!.isCompleted) break;
      if (!solid && up >= CloudySpace.section) {
        final pic = await _routeOf(tester, find.byKey(pageKey));
        for (final x in [0, 100, 200, 300, 392]) {
          for (final y in [0, 30, 58]) {
            expect(_rgb(pic, x, y), ground, reason: 'x=$x y=$y');
          }
        }
        solid = true;
      }
    }
    expect(solid, isTrue);
  });

  testWidgets('a page in a navigator below the top of the screen fades only '
      'as far as the status bar reaches it', (tester) async {
    _phoneView(tester);
    final p = buildCloudyTheme().extension<CloudyTokens>()!.palette;
    const key = ValueKey('nestedPage');
    Widget app(double top) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildCloudyTheme().copyWith(platform: TargetPlatform.android),
      home: Column(
        children: [
          SizedBox(
            height: top,
            width: double.infinity,
            child: const ColoredBox(color: Color(0xFF202020)),
          ),
          Expanded(
            child: Navigator(
              onGenerateRoute: (_) => MaterialPageRoute<void>(
                builder: (_) => KeyedSubtree(key: key, child: _limePage(p.bg)),
              ),
            ),
          ),
        ],
      ),
    );

    await tester.pumpWidget(app(40));
    await tester.pumpAndSettle();
    await _sheetOver(tester, find.byKey(key));
    final screen = await _screenOf(tester);
    final route =
        ModalRoute.of(tester.element(_sheet))! as CloudySheetRoute<void>;
    final dim = route.dim;
    Color scrimmed(Color over) => Color.alphaBlend(
      p.backdrop.withValues(alpha: (p.backdrop.a * dim).clamp(0.0, 1.0)),
      over,
    );
    final ground = _colorOf(scrimmed(p.bg));
    for (var y = 0; y < 40; y++) {
      _near(screen, 200, y, 0x202020);
    }
    for (var y = 40; y < _bar.floor(); y++) {
      for (var x = 0; x < 393; x += 7) {
        _near(screen, x, y, ground, 2);
      }
    }

    // 80 px down: the status bar reaches the page not at all.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(app(80));
    await tester.pumpAndSettle();
    await _sheetOver(tester, find.byKey(key));
    expect(80 - tester.getRect(find.byKey(key)).top, greaterThan(50));
    final below = await _screenOf(tester);
    final route2 =
        ModalRoute.of(tester.element(_sheet))! as CloudySheetRoute<void>;
    final dim2 = route2.dim;
    final lime = _colorOf(
      Color.alphaBlend(
        p.backdrop.withValues(alpha: (p.backdrop.a * dim2).clamp(0.0, 1.0)),
        _lime,
      ),
    );
    _near(below, 200, 82, lime, 2);
    expect((lime - ground).abs(), greaterThan(20));
  });

  testWidgets('a screen with no status bar inset does not fade', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = _phone;
    addTearDown(tester.view.reset);
    final p = buildCloudyTheme().extension<CloudyTokens>()!.palette;
    await tester.pumpWidget(
      _fadedApp(
        KeyedSubtree(key: _fadeKey, child: _limePage(p.bg, belowBar: false)),
      ),
    );
    await tester.pumpAndSettle();
    await _sheetOver(tester, find.byKey(_fadeKey));
    expect(-tester.getRect(find.byKey(_fadeKey)).top, greaterThan(100));
    final pic = await _routeOf(tester, find.byKey(_fadeKey));
    expect(_rgb(pic, 200, 0), _colorOf(_lime));
    expect(_rgb(pic, 200, 30), _colorOf(_lime));
    expect(_rgb(pic, 200, 58), _colorOf(_lime));
  });
}
