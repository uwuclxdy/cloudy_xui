// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// On Android with gesture navigation, a CloudyScaffold with a drawer claims a
// 200 tall strip of the drawer's screen edge from the system back gesture,
// through the plugin's `setGestureExclusion` on the `cloudy_xui` channel.
// The fake below models Android's view: one list of rects, replaced whole by
// each call, so "no rect" is an empty list sent after a claim. The strip is
// the width Material's edge drag takes, centred on the lower half of the
// body between the bars and kept inside it, and is held only while it can
// open the drawer.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/menu.dart' show CloudyAnchoredMenu;
import 'package:cloudy_xui/src/panel_back.dart' show CloudyPanelBack;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';
import 'helpers/os_flags.dart';

const MethodChannel _channel = MethodChannel('cloudy_xui');
final Finder _body = find.byKey(const ValueKey('body'));
final Finder _drawer = find.text('Drawer content');
final Finder _endContent = find.text('End content');
final Finder _glow = find.byKey(const ValueKey('cloudyScaffoldEdgeGlow'));

/// Android's view as the plugin sets it: the rects the last call sent.
final class _AndroidView {
  List<Rect>? _held;
  int calls = 0;
  Exception? error;

  /// The rects Android holds: none until a call sets some.
  List<Rect> get rects => _held ?? const [];

  void install(WidgetTester tester) {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(_channel, (
      call,
    ) async {
      if (call.method != 'setGestureExclusion') return null;
      calls++;
      final failure = error;
      if (failure != null) throw failure;
      final arguments = call.arguments as Map<Object?, Object?>;
      _held = [
        for (final rect in arguments['rects']! as List<Object?>)
          switch (rect! as List<Object?>) {
            [final num l, final num t, final num r, final num b] =>
              Rect.fromLTRB(
                l.toDouble(),
                t.toDouble(),
                r.toDouble(),
                b.toDouble(),
              ),
            _ => throw ArgumentError.value(rect, 'rect'),
          },
      ];
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        _channel,
        null,
      ),
    );
  }
}

/// A [logical] window at [dpr] with gesture navigation's side insets (or
/// three-button navigation's none), and [padding] in logical pixels.
void _window(
  WidgetTester tester, {
  Size logical = const Size(400, 800),
  double dpr = 1,
  bool gestures = true,
  EdgeInsets padding = const EdgeInsets.only(top: 24, bottom: 16),
}) {
  tester.view
    ..devicePixelRatio = dpr
    ..physicalSize = logical * dpr
    ..padding = FakeViewPadding(
      left: padding.left * dpr,
      top: padding.top * dpr,
      right: padding.right * dpr,
      bottom: padding.bottom * dpr,
    )
    ..viewPadding = FakeViewPadding(
      left: padding.left * dpr,
      top: padding.top * dpr,
      right: padding.right * dpr,
      bottom: padding.bottom * dpr,
    )
    ..systemGestureInsets = gestures
        ? FakeViewPadding(left: 30 * dpr, right: 30 * dpr, bottom: 16 * dpr)
        : FakeViewPadding.zero;
  addTearDown(tester.view.reset);
}

/// A drawer page with no bars, or with both when [bars], holding [child] in
/// its body when given, and an end drawer when [endDrawer].
Widget _page({
  bool bars = false,
  bool drawer = true,
  bool endDrawer = false,
  Widget? child,
}) => CloudyScaffold(
  topBar: bars ? const CloudyTopBar(title: 'Page') : null,
  tabBar: bars
      ? CloudyTabBar(
          selectedIndex: 0,
          onSelected: (_) {},
          items: const [
            CloudyTabBarItem(icon: CloudyIcons.grid, label: 'Home'),
            CloudyTabBarItem(icon: CloudyIcons.bell, label: 'Inbox'),
          ],
        )
      : null,
  drawer: drawer
      ? const SizedBox(width: 240, child: Text('Drawer content'))
      : null,
  endDrawer: endDrawer
      ? const SizedBox(width: 240, child: Text('End content'))
      : null,
  body: SizedBox.expand(
    key: const ValueKey('body'),
    child: child == null ? null : Center(child: child),
  ),
);

/// An app whose home opens [page] as a pushed route, or shows it as its
/// first route when [first].
Widget _app(
  Widget page, {
  TextDirection direction = TextDirection.ltr,
  bool first = false,
  TargetPlatform? platform,
}) => MaterialApp(
  theme: platform == null
      ? buildCloudyTheme()
      : buildCloudyTheme().copyWith(platform: platform),
  builder: (context, child) =>
      Directionality(textDirection: direction, child: child!),
  home: first
      ? page
      : Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () =>
                    Navigator.of(context)
                        .push(MaterialPageRoute<void>(builder: (_) => page)),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
);

Future<void> _open(WidgetTester tester, Widget app) async {
  await tester.pumpWidget(app);
  if (find.text('Open').evaluate().isNotEmpty) {
    await tester.tap(find.text('Open'));
  }
  await tester.pumpAndSettle();
}

/// The OS back gesture through Flutter's own channel, from the left edge.
Future<void> _back(
  WidgetTester tester,
  String method, {
  double progress = 0,
}) async {
  final arguments =
      method == 'startBackGesture' || method == 'updateBackGestureProgress'
      ? <String, Object?>{
          'touchOffset': [4.0, 300.0],
          'progress': progress,
          'swipeEdge': 0,
        }
      : null;
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/backgesture',
    const StandardMethodCodec().encodeMethodCall(MethodCall(method, arguments)),
    (_) {},
  );
  await tester.pump();
}

/// The strip expected on the page whose body is [_body]: 200 tall,
/// centred on the lower half of the body between the bars' reach (the
/// page's padding), kept inside it, [width] wide on the drawer's edge.
Rect _expected(WidgetTester tester, {required double width, bool end = false}) {
  final padding = MediaQuery.paddingOf(tester.element(_body));
  final page = tester.getRect(_body);
  final top = page.top + padding.top;
  final bottom = page.bottom - padding.bottom;
  final centre = top + (bottom - top) * 3 / 4;
  var stripTop = centre - 100;
  if (stripTop + 200 > bottom) stripTop = bottom - 200;
  if (stripTop < top) stripTop = top;
  final stripBottom = bottom - top <= 200 ? bottom : stripTop + 200;
  final left = end ? page.right - width : page.left;
  return Rect.fromLTRB(left, stripTop, left + width, stripBottom);
}

/// Pops the route on top and lets it settle.
Future<void> _pop(WidgetTester tester) async {
  Navigator.of(tester.element(find.byType(Overlay).first)).pop();
  await tester.pumpAndSettle();
}

void main() {
  group('the rect Android holds', () {
    testWidgets('a pushed drawer page with no bars: 20 wide at the left '
        'edge, 200 tall, centred on the lower half of the body', (
      tester,
    ) async {
      _window(tester);
      final view = _AndroidView()..install(tester);
      await _open(tester, _app(_page()));
      // Body [24, 784]: centre 24 + 760 * 3/4 = 594.
      expect(view.rects, [const Rect.fromLTRB(0, 494, 20, 694)]);
    });

    testWidgets('with both bars the strip sits between their reach', (
      tester,
    ) async {
      _window(tester);
      final view = _AndroidView()..install(tester);
      await _open(tester, _app(_page(bars: true)));
      expect(view.rects, [_expected(tester, width: 20)]);
      expect(view.rects.single.height, 200);
    });

    testWidgets('the same logical rect at a large display density', (
      tester,
    ) async {
      _window(tester, dpr: 3.5);
      final view = _AndroidView()..install(tester);
      await _open(tester, _app(_page()));
      expect(view.rects, [const Rect.fromLTRB(0, 494, 20, 694)]);
    });

    testWidgets('a body 210 tall: the strip is pushed up to stay inside', (
      tester,
    ) async {
      _window(tester, logical: const Size(400, 250));
      final view = _AndroidView()..install(tester);
      await _open(tester, _app(_page()));
      // Body [24, 234]: centre 181.5 puts the strip at [81.5, 281.5], past
      // the body's bottom, so it moves up to end there.
      expect(view.rects, [const Rect.fromLTRB(0, 34, 20, 234)]);
    });

    testWidgets('a body under 200 tall: the strip is the whole body', (
      tester,
    ) async {
      _window(tester, logical: const Size(400, 200));
      final view = _AndroidView()..install(tester);
      await _open(tester, _app(_page()));
      expect(view.rects, [const Rect.fromLTRB(0, 24, 20, 184)]);
    });

    testWidgets('a left safe inset widens the strip as it widens '
        "Material's edge drag", (tester) async {
      _window(
        tester,
        logical: const Size(800, 400),
        padding: const EdgeInsets.only(left: 48, bottom: 16),
      );
      final view = _AndroidView()..install(tester);
      await _open(tester, _app(_page()));
      // Body [0, 384]: centre 288, strip [188, 388] moved up to end at 384.
      expect(view.rects, [const Rect.fromLTRB(0, 184, 68, 384)]);
    });

    testWidgets("the strip's width is the drag the drawer takes there: a "
        "swipe starting inside it opens the drawer, one just past it doesn't", (
      tester,
    ) async {
      _window(
        tester,
        logical: const Size(800, 400),
        padding: const EdgeInsets.only(left: 48, bottom: 16),
      );
      final view = _AndroidView()..install(tester);
      await _open(tester, _app(_page()));
      final strip = view.rects.single;
      await tester.dragFrom(
        Offset(strip.right + 1, strip.center.dy),
        const Offset(300, 0),
      );
      await tester.pumpAndSettle();
      expect(_drawer, findsNothing);
      await tester.dragFrom(
        Offset(strip.right - 1, strip.center.dy),
        const Offset(300, 0),
      );
      await tester.pumpAndSettle();
      expect(_drawer, findsOneWidget);
    });

    testWidgets('two drawer pages side by side: both strips go out in one '
        "list, at the view's place for each page", (tester) async {
      _window(tester);
      final view = _AndroidView()..install(tester);
      await _open(
        tester,
        _app(
          Row(
            children: [
              Expanded(child: _page()),
              Expanded(child: _page()),
            ],
          ),
        ),
      );
      // Android replaces the whole list per call, so the last one holds both
      // pages' strips: the left page's at the view's edge, the right page's
      // at its own.
      expect(view.rects, [
        const Rect.fromLTRB(0, 494, 20, 694),
        const Rect.fromLTRB(200, 494, 220, 694),
      ]);
    });
  });

  group('held only while it can open the drawer', () {
    testWidgets('the drawer open holds none; closed again, the strip', (
      tester,
    ) async {
      _window(tester);
      final view = _AndroidView()..install(tester);
      await _open(tester, _app(_page(bars: true)));
      final strip = _expected(tester, width: 20);
      expect(view.rects, [strip]);
      tester.state<ScaffoldState>(find.bySubtype<Scaffold>().last).openDrawer();
      await tester.pump();
      await tester.pump();
      expect(view.rects, isEmpty);
      await tester.pumpAndSettle();
      expect(_drawer, findsOneWidget);
      expect(view.rects, isEmpty);
      Navigator.of(tester.element(_drawer)).pop();
      await tester.pumpAndSettle();
      expect(_drawer, findsNothing);
      expect(view.rects, [strip]);
    });

    testWidgets('a route pushed over the page holds none until it pops', (
      tester,
    ) async {
      _window(tester);
      final view = _AndroidView()..install(tester);
      await _open(tester, _app(_page()));
      final strip = view.rects.single;
      Navigator.of(tester.element(_body))
          .push(MaterialPageRoute<void>(builder: (_) => const Scaffold()));
      await tester.pump();
      await tester.pump();
      expect(view.rects, isEmpty);
      await tester.pumpAndSettle();
      expect(view.rects, isEmpty);
      await _pop(tester);
      expect(view.rects, [strip]);
    });

    testWidgets('a route leaving holds none until it is at rest', (
      tester,
    ) async {
      _window(tester);
      final view = _AndroidView()..install(tester);
      await _open(tester, _app(_page()));
      final strip = view.rects.single;
      final navigator = Navigator.of(tester.element(_body))
        ..push(MaterialPageRoute<void>(builder: (_) => const Scaffold()));
      await tester.pumpAndSettle();
      expect(view.rects, isEmpty);
      navigator.pop();
      await tester.pump();
      // The page is current again while its cover's exit still runs: the
      // strip waits for the route to rest.
      expect(view.rects, isEmpty);
      await tester.pumpAndSettle();
      expect(view.rects, [strip]);
    });

    testWidgets('a dialog over the page holds none', (tester) async {
      _window(tester);
      final view = _AndroidView()..install(tester);
      await _open(tester, _app(_page()));
      final strip = view.rects.single;
      showGeneralDialog<void>(
        context: tester.element(_body),
        pageBuilder: (_, _, _) => const SizedBox(width: 10, height: 10),
      );
      await tester.pumpAndSettle();
      expect(view.rects, isEmpty);
      await _pop(tester);
      expect(view.rects, [strip]);
    });

    testWidgets('a root dialog over the page in a nested navigator holds '
        'none until it pops', (tester) async {
      _window(tester);
      final view = _AndroidView()..install(tester);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(),
          home: Scaffold(
            key: const ValueKey('root'),
            body: Navigator(
              onGenerateRoute: (_) =>
                  MaterialPageRoute<void>(builder: (_) => _page()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final strip = _expected(tester, width: 20);
      expect(view.rects, [strip]);
      showDialog<void>(
        context: tester.element(find.byKey(const ValueKey('root'))),
        builder: (_) => const SizedBox(width: 10, height: 10),
      );
      await tester.pumpAndSettle();
      expect(view.rects, isEmpty);
      // The strip leaves the swipe to the back the dialog's page runs.
      await _back(tester, 'startBackGesture');
      await _back(tester, 'updateBackGestureProgress', progress: 0.5);
      expect(_glow, findsNothing);
      await _back(tester, 'cancelBackGesture');
      await tester.pumpAndSettle();
      await _pop(tester);
      expect(view.rects, [strip]);
    });

    testWidgets('a root non-opaque page route over the page in a nested '
        'navigator holds none until it pops', (tester) async {
      _window(tester);
      final view = _AndroidView()..install(tester);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(),
          home: Scaffold(
            key: const ValueKey('root'),
            body: Navigator(
              onGenerateRoute: (_) =>
                  MaterialPageRoute<void>(builder: (_) => _page()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final strip = _expected(tester, width: 20);
      expect(view.rects, [strip]);
      final root = tester.state<NavigatorState>(find.byType(Navigator).first)
        ..push(
          PageRouteBuilder<void>(
            opaque: false,
            pageBuilder: (_, _, _) => const SizedBox.expand(),
          ),
        );
      await tester.pumpAndSettle();
      expect(view.rects, isEmpty);
      await _back(tester, 'startBackGesture');
      await _back(tester, 'updateBackGestureProgress', progress: 0.5);
      expect(_glow, findsNothing);
      await _back(tester, 'cancelBackGesture');
      await tester.pumpAndSettle();
      root.pop();
      await tester.pumpAndSettle();
      expect(view.rects, [strip]);
    });

    testWidgets('an open drawn menu over the page holds none until it closes', (
      tester,
    ) async {
      _window(tester);
      final view = _AndroidView()..install(tester);
      await _open(tester, _app(_page(child: const _Menu())));
      final strip = view.rects.single;
      await tester.tap(find.text('Actions'));
      await tester.pumpAndSettle();
      expect(find.text('Rename'), findsOneWidget);
      expect(view.rects, isEmpty);
      // The swipe while the menu holds back is the menu's close, not the
      // strip's: it paints nothing, and the strip comes back with the close.
      await _back(tester, 'startBackGesture');
      await _back(tester, 'updateBackGestureProgress', progress: 0.5);
      expect(_glow, findsNothing);
      await _back(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(find.text('Rename'), findsNothing);
      expect(view.rects, [strip]);
    });

    testWidgets('a drawn panel claim on the page route, taken outside a '
        'frame, holds none until it is released', (tester) async {
      _window(tester);
      final view = _AndroidView()..install(tester);
      await _open(tester, _app(_page()));
      final strip = view.rects.single;
      // A panel's claim, taken with no build: only the strip's own frame
      // re-read can show it.
      final panel = CloudyPanelBack(() {})..hold(tester.element(_body));
      await tester.pump();
      expect(view.rects, isEmpty);
      panel.release();
      await tester.pump();
      expect(view.rects, [strip]);
    });

    testWidgets('a drawn panel claim held on a route outside the page is no '
        'cover: the strip stays', (tester) async {
      _window(tester);
      final view = _AndroidView()..install(tester);
      // The page beside a navigator of its own: the side route is on top of
      // no route of the page's chain, so its claim answers for itself alone.
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(),
          home: Scaffold(
            body: Row(
              children: [
                Expanded(child: _page()),
                Expanded(
                  child: Navigator(
                    onGenerateRoute: (_) => MaterialPageRoute<void>(
                      builder: (_) =>
                          const SizedBox.expand(key: ValueKey('side page')),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final strip = view.rects.single;
      final panel = CloudyPanelBack(() {})
        ..hold(tester.element(find.byKey(const ValueKey('side page'))));
      addTearDown(panel.release);
      await tester.pump();
      expect(view.rects, [strip]);
      panel.release();
      await tester.pump();
      expect(view.rects, [strip]);
    });

    testWidgets("an app's own local history entry is no cover: the drawer's "
        'edge drag takes one with every swipe', (tester) async {
      _window(tester);
      final view = _AndroidView()..install(tester);
      await _open(tester, _app(_page()));
      final strip = view.rects.single;
      final route = ModalRoute.of(tester.element(_body))!;
      final entry = LocalHistoryEntry(impliesAppBarDismissal: false);
      route.addLocalHistoryEntry(entry);
      await tester.pump();
      expect(view.rects, [strip]);
      route.removeLocalHistoryEntry(entry);
      await tester.pump();
      expect(view.rects, [strip]);
    });

    testWidgets('the page on an offstage tab holds none', (tester) async {
      _window(tester);
      final view = _AndroidView()..install(tester);
      final tab = ValueNotifier(0);
      addTearDown(tab.dispose);
      await _open(
        tester,
        _app(
          ValueListenableBuilder(
            valueListenable: tab,
            builder: (context, index, _) => IndexedStack(
              index: index,
              children: [_page(), const SizedBox()],
            ),
          ),
          first: true,
        ),
      );
      final strip = view.rects.single;
      tab.value = 1;
      await tester.pumpAndSettle();
      expect(view.rects, isEmpty);
      tab.value = 0;
      await tester.pumpAndSettle();
      expect(view.rects, [strip]);
    });

    testWidgets('the scaffold disposed holds none', (tester) async {
      _window(tester);
      final view = _AndroidView()..install(tester);
      await _open(tester, _app(_page()));
      expect(view.rects, hasLength(1));
      await _pop(tester);
      expect(find.text('Open'), findsOneWidget);
      expect(view.rects, isEmpty);
    });

    testWidgets('a scaffold that loses its drawer holds none; no drawer '
        'never claims', (tester) async {
      _window(tester);
      final view = _AndroidView()..install(tester);
      final drawer = ValueNotifier(false);
      addTearDown(drawer.dispose);
      await _open(
        tester,
        _app(
          ValueListenableBuilder(
            valueListenable: drawer,
            builder: (context, on, _) => _page(drawer: on),
          ),
          first: true,
        ),
      );
      expect(view.calls, 0);
      drawer.value = true;
      await tester.pumpAndSettle();
      expect(view.rects, [const Rect.fromLTRB(0, 494, 20, 694)]);
      drawer.value = false;
      await tester.pumpAndSettle();
      expect(view.calls, 2);
      expect(view.rects, isEmpty);
    });

    testWidgets('the rect follows a rotation', (tester) async {
      _window(tester);
      final view = _AndroidView()..install(tester);
      await _open(tester, _app(_page()));
      expect(view.rects, [const Rect.fromLTRB(0, 494, 20, 694)]);
      _window(
        tester,
        logical: const Size(800, 400),
        padding: const EdgeInsets.only(left: 48, bottom: 16),
      );
      await tester.pumpAndSettle();
      expect(view.rects, [const Rect.fromLTRB(0, 184, 68, 384)]);
    });

    testWidgets('the rect follows a window resize', (tester) async {
      _window(tester);
      final view = _AndroidView()..install(tester);
      await _open(tester, _app(_page()));
      _window(tester, logical: const Size(400, 600));
      await tester.pumpAndSettle();
      // Body [24, 584]: centre 444.
      expect(view.rects, [const Rect.fromLTRB(0, 344, 20, 544)]);
    });

    testWidgets("the rect follows the bars' height on a text-size change", (
      tester,
    ) async {
      _window(tester);
      final view = _AndroidView()..install(tester);
      await _open(tester, _app(_page(bars: true)));
      final before = view.rects.single;
      expect(before, _expected(tester, width: 20));
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      final after = _expected(tester, width: 20);
      expect(after, isNot(before));
      expect(view.rects, [after]);
    });

    testWidgets('a nav mode switch to three buttons drops the rect', (
      tester,
    ) async {
      _window(tester);
      final view = _AndroidView()..install(tester);
      await _open(tester, _app(_page()));
      expect(view.rects, hasLength(1));
      tester.view.systemGestureInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      expect(view.rects, isEmpty);
    });

    testWidgets('a route entering holds none until it is at rest', (
      tester,
    ) async {
      _window(tester);
      final view = _AndroidView()..install(tester);
      await tester.pumpWidget(_app(_page()));
      await tester.pumpAndSettle();
      expect(view.calls, 0);
      await tester.tap(find.text('Open'));
      await tester.pump();
      expect(view.rects, isEmpty);
      await tester.pumpAndSettle();
      expect(view.rects, [const Rect.fromLTRB(0, 494, 20, 694)]);
    });

    testWidgets('a body resized by its parent moves the rect with no '
        'MediaQuery change', (tester) async {
      _window(tester);
      final view = _AndroidView()..install(tester);
      final height = ValueNotifier<double>(800);
      addTearDown(height.dispose);
      final page = _page();
      await tester.pumpWidget(
        _app(
          ValueListenableBuilder<double>(
            valueListenable: height,
            builder: (context, value, _) => Align(
              alignment: Alignment.topCenter,
              child: SizedBox(height: value, child: page),
            ),
          ),
          first: true,
        ),
      );
      await tester.pumpAndSettle();
      expect(view.rects, [const Rect.fromLTRB(0, 494, 20, 694)]);
      height.value = 500;
      await tester.pumpAndSettle();
      expect(view.rects, [const Rect.fromLTRB(0, 269, 20, 469)]);
    });

    testWidgets('a direction flip re-reads the gesture inset from the new '
        'edge', (tester) async {
      _window(tester);
      // Gesture navigation only on the left edge: the right edge is not a
      // back-swipe zone, so the RTL drawer's edge has no strip to claim.
      tester.view.systemGestureInsets = const FakeViewPadding(left: 30);
      final view = _AndroidView()..install(tester);
      final direction = ValueNotifier(TextDirection.ltr);
      addTearDown(direction.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(),
          builder: (context, child) => ValueListenableBuilder<TextDirection>(
            valueListenable: direction,
            builder: (context, value, _) =>
                Directionality(textDirection: value, child: child!),
          ),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => Navigator.of(context)
                      .push(MaterialPageRoute<void>(builder: (_) => _page())),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(view.rects, [const Rect.fromLTRB(0, 494, 20, 694)]);
      direction.value = TextDirection.rtl;
      await tester.pumpAndSettle();
      expect(view.rects, isEmpty);
    });

    testWidgets('a view narrower than the strip keeps the rect inside it', (
      tester,
    ) async {
      _window(
        tester,
        logical: const Size(30, 800),
        padding: const EdgeInsets.only(top: 24, bottom: 16, left: 11),
      );
      final view = _AndroidView()..install(tester);
      await _open(tester, _app(_page()));
      // 20 + 11 wide would run past the 30 wide view.
      expect(view.rects, [const Rect.fromLTRB(0, 494, 30, 694)]);
    });

    testWidgets('a rebuild that moves nothing sends nothing', (tester) async {
      _window(tester);
      final view = _AndroidView()..install(tester);
      final rebuild = ValueNotifier(0);
      addTearDown(rebuild.dispose);
      await _open(
        tester,
        _app(
          ValueListenableBuilder<int>(
            valueListenable: rebuild,
            builder: (context, value, _) => _page(),
          ),
          first: true,
        ),
      );
      expect(view.calls, 1);
      rebuild.value++;
      await tester.pumpAndSettle();
      expect(view.calls, 1);
    });

    testWidgets('a back swipe the strip holds keeps its rect while the '
        'gesture inset reads empty', (tester) async {
      osRemoveAnimations(tester);
      _window(tester);
      final view = _AndroidView()..install(tester);
      await _open(tester, _app(_page()));
      final strip = view.rects.single;
      await _back(tester, 'startBackGesture');
      await _back(tester, 'updateBackGestureProgress', progress: 0.1);
      tester.view.systemGestureInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      expect(view.rects, [strip]);
      await _back(tester, 'cancelBackGesture');
      await tester.pumpAndSettle();
    });
  });

  group('either drawer on screen holds no rect', () {
    testWidgets('an end drawer opened from its button holds none until a tap '
        'on the scrim dismisses it', (tester) async {
      _window(tester);
      final view = _AndroidView()..install(tester);
      await _open(tester, _app(_page(endDrawer: true)));
      final strip = view.rects.single;
      expect(strip, const Rect.fromLTRB(0, 494, 20, 694));
      tester
          .state<ScaffoldState>(find.bySubtype<Scaffold>().last)
          .openEndDrawer();
      await tester.pump();
      expect(_endContent, findsOneWidget);
      await tester.pump();
      expect(view.rects, isEmpty);
      await tester.tapAt(const Offset(100, 400));
      await tester.pumpAndSettle();
      expect(_endContent, findsNothing);
      expect(view.rects, [strip]);
    });

    testWidgets('an end drawer dragged open holds none until a back dismisses '
        'it', (tester) async {
      _window(tester);
      final view = _AndroidView()..install(tester);
      await _open(tester, _app(_page(endDrawer: true)));
      final strip = view.rects.single;
      await tester.dragFrom(const Offset(396, 300), const Offset(-220, 0));
      await tester.pumpAndSettle();
      expect(_endContent, findsOneWidget);
      expect(view.rects, isEmpty);
      await _back(tester, 'startBackGesture');
      await _back(tester, 'updateBackGestureProgress', progress: 0.5);
      await _back(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(_endContent, findsNothing);
      expect(view.rects, [strip]);
    });

    testWidgets('an end drawer dragged shut brings the strip back', (
      tester,
    ) async {
      _window(tester);
      final view = _AndroidView()..install(tester);
      await _open(tester, _app(_page(endDrawer: true)));
      final strip = view.rects.single;
      await tester.dragFrom(const Offset(396, 300), const Offset(-220, 0));
      await tester.pumpAndSettle();
      expect(view.rects, isEmpty);
      await tester.dragFrom(const Offset(200, 300), const Offset(220, 0));
      await tester.pumpAndSettle();
      expect(_endContent, findsNothing);
      expect(view.rects, [strip]);
    });

    testWidgets('under RTL an end drawer on the left holds none until it is '
        'dismissed', (tester) async {
      _window(
        tester,
        logical: const Size(800, 400),
        padding: const EdgeInsets.only(right: 48, bottom: 16),
      );
      final view = _AndroidView()..install(tester);
      await _open(
        tester,
        _app(_page(endDrawer: true), direction: TextDirection.rtl),
      );
      const strip = Rect.fromLTRB(732, 184, 800, 384);
      expect(view.rects, [strip]);
      tester
          .state<ScaffoldState>(find.bySubtype<Scaffold>().last)
          .openEndDrawer();
      await tester.pumpAndSettle();
      expect(_endContent, findsOneWidget);
      expect(view.rects, isEmpty);
      await tester.tapAt(const Offset(400, 200));
      await tester.pumpAndSettle();
      expect(_endContent, findsNothing);
      expect(view.rects, [strip]);
    });
  });

  testWidgets('under RTL the strip sits on the right edge', (tester) async {
    _window(
      tester,
      logical: const Size(800, 400),
      padding: const EdgeInsets.only(right: 48, bottom: 16),
    );
    final view = _AndroidView()..install(tester);
    await _open(tester, _app(_page(), direction: TextDirection.rtl));
    expect(view.rects, [const Rect.fromLTRB(732, 184, 800, 384)]);
    await tester.dragFrom(const Offset(799, 284), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(_drawer, findsOneWidget);
  });

  testWidgets('a drawer page on the first route keeps its strip, while '
      'the app leaves the back gesture to Android there', (tester) async {
    _window(tester);
    final view = _AndroidView()..install(tester);
    final handlesBack = <bool>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemNavigator.setFrameworkHandlesBack') {
          handlesBack.add(call.arguments as bool);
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
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await _open(tester, _app(_page(), first: true));
    Navigator.of(tester.element(_body))
        .push(MaterialPageRoute<void>(builder: (_) => const Scaffold()));
    await tester.pumpAndSettle();
    await _pop(tester);
    // The pushed route made the app take back; on the first route again it
    // hands back to Android, which then sends no back gesture.
    expect(handlesBack, contains(true));
    expect(handlesBack.last, isFalse);
    expect(view.rects, [const Rect.fromLTRB(0, 494, 20, 694)]);
  });

  group('no rect off Android gesture navigation', () {
    testWidgets('three-button navigation sends nothing', (tester) async {
      _window(tester, gestures: false);
      final view = _AndroidView()..install(tester);
      await _open(tester, _app(_page()));
      expect(find.byType(CloudyScaffold), findsOneWidget);
      expect(view.calls, 0);
    });

    testWidgets('iOS sends nothing', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      _window(tester);
      final glass = GlassNative(tester)..install();
      await _open(tester, _app(_page()));
      expect(find.byType(CloudyScaffold), findsOneWidget);
      expect(
        glass.supportCalls.map((call) => call.method),
        isNot(contains('setGestureExclusion')),
      );
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets("a desktop theme, where Material's drawer takes no edge "
        'drag, sends nothing', (tester) async {
      _window(tester);
      final view = _AndroidView()..install(tester);
      await _open(tester, _app(_page(), platform: TargetPlatform.macOS));
      expect(find.byType(CloudyScaffold), findsOneWidget);
      expect(view.calls, 0);
    });
  });

  testWidgets("a failed set reports through the package's error path", (
    tester,
  ) async {
    _window(tester);
    final view = _AndroidView()
      ..install(tester)
      ..error = PlatformException(
        code: 'no-view',
        message: 'setGestureExclusion found no FlutterView',
      );
    final reported = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = reported.add;
    try {
      await _open(tester, _app(_page()));
      expect(view.calls, 1);
      expect(reported, hasLength(1));
      // The page's dispose sends its drop with nothing failing.
      view.error = null;
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    } finally {
      FlutterError.onError = previous;
    }
    expect(view.calls, 2);
    expect(reported, hasLength(1));
    expect(reported.single.library, 'cloudy_xui');
    final exception = reported.single.exception as PlatformException;
    expect(exception.code, 'no-view');
    expect(exception.message, 'setGestureExclusion found no FlutterView');
  });
}

/// A menu the page holds open.
class _Menu extends StatefulWidget {
  const new();
  @override
  State<_Menu> createState() => _MenuState();
}

class _MenuState extends State<_Menu> {
  bool _open = false;
  @override
  Widget build(BuildContext context) => CloudyAnchoredMenu(
    open: _open,
    onOpenChanged: (value) => setState(() => _open = value),
    anchor: CloudyButton(
      label: 'Actions',
      onPressed: () => setState(() => _open = !_open),
    ),
    items: [CloudyMenuItem(label: 'Rename', onPressed: () {})],
  );
}
