// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// While an Android back swipe runs from the drawer's edge of a CloudyScaffold
// page with a drawer, the drawer's edge strip glows in the accent colour:
// 0.35 alpha at the edge at its peak, reached at a quarter of the drag's
// progress, fading out over 72ms on the standard curve at the commit or the
// cancel, motion on or reduced alike. The glow paints at the strip's place
// on screen whatever the page's own back drag does to the page. Exactly one
// back runs per committed swipe: the page's own back drag's pop when it
// takes the swipe, else the back the binding runs for a swipe nobody takes.
import 'dart:ui' as ui;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/menu.dart' show CloudyAnchoredMenu;
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';
import 'helpers/os_flags.dart';

final Finder _glow = find.byKey(const ValueKey('cloudyScaffoldEdgeGlow'));
final Finder _body = find.byKey(const ValueKey('body'));
final Finder _drawer = find.text('Drawer content');
final Finder _endContent = find.text('End content');

/// The strip on a 400x800 window, padding 24 top and 16 bottom, no bars.
const Rect _strip = Rect.fromLTRB(0, 494, 20, 694);

/// The glow's alpha at the strip's edge at its peak.
const double _peak = 0.35;

void _window(WidgetTester tester) {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = const Size(400, 800)
    // An Android phone's own touch slop.
    ..gestureSettings = const ui.GestureSettings(physicalTouchSlop: 8)
    ..padding = const FakeViewPadding(top: 24, bottom: 16)
    ..viewPadding = const FakeViewPadding(top: 24, bottom: 16)
    ..systemGestureInsets = const FakeViewPadding(
      left: 30,
      right: 30,
      bottom: 16,
    );
  addTearDown(tester.view.reset);
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('cloudy_xui'),
    (call) async => null,
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('cloudy_xui'),
      null,
    ),
  );
}

/// The OS back gesture through Flutter's own channel, from [edge] (0 left,
/// 1 right), or shaped as the back button's when [button].
Future<void> _gesture(
  WidgetTester tester,
  String method, {
  double progress = 0,
  int edge = 0,
  bool button = false,
}) async {
  final arguments =
      method == 'startBackGesture' || method == 'updateBackGestureProgress'
      ? <String, Object?>{
          'touchOffset': button ? null : [if (edge == 0) 4.0 else 396.0, 300.0],
          'progress': progress,
          'swipeEdge': edge,
        }
      : null;
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/backgesture',
    const StandardMethodCodec().encodeMethodCall(MethodCall(method, arguments)),
    (_) {},
  );
  await tester.pump();
}

/// Counts the pops the app's navigator runs.
final class _Pops extends NavigatorObserver {
  int count = 0;
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => count++;
}

Widget _page({
  Widget? child,
  bool drawer = true,
  bool endDrawer = false,
  Key? key,
}) => CloudyScaffold(
  key: key,
  drawer: drawer
      ? const SizedBox(width: 240, child: Text('Drawer content'))
      : null,
  endDrawer: endDrawer
      ? const SizedBox(width: 240, child: Text('End content'))
      : null,
  body: SizedBox.expand(
    key: const ValueKey('body'),
    child: Center(child: child),
  ),
);

/// Home, then a page named A, then [page] pushed over A.
Widget _app(
  Widget page,
  _Pops pops, {
  TextDirection direction = TextDirection.ltr,
}) => MaterialApp(
  theme: buildCloudyTheme(),
  navigatorObservers: [pops],
  builder: (context, child) =>
      Directionality(textDirection: direction, child: child!),
  home: Builder(
    builder: (context) => Scaffold(
      body: Center(
        child: TextButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              settings: const RouteSettings(name: 'A'),
              builder: (context) => Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        settings: const RouteSettings(name: 'page'),
                        builder: (_) => page,
                      ),
                    ),
                    child: const Text('Open page'),
                  ),
                ),
              ),
            ),
          ),
          child: const Text('Open A'),
        ),
      ),
    ),
  ),
);

Future<_Pops> _open(
  WidgetTester tester,
  Widget page, {
  TextDirection direction = TextDirection.ltr,
}) async {
  final pops = _Pops();
  await tester.pumpWidget(_app(page, pops, direction: direction));
  await tester.tap(find.text('Open A'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Open page'));
  await tester.pumpAndSettle();
  expect(_body, findsWidgets);
  return pops;
}

/// The name of the route on top of the app's navigator.
String? _topName(WidgetTester tester) {
  String? name;
  Navigator.of(tester.element(find.text('Open page', skipOffstage: false)))
      .popUntil((route) {
        name = route.settings.name;
        return true;
      });
  return name;
}

/// The straight RGBA at [at], in logical pixels on the 1x window, of the
/// most opaque glow mounted there, or transparent when none is.
Future<Color> _glowAt(WidgetTester tester, Offset at) async {
  var most = const Color(0x00000000);
  for (final element in _glow.evaluate()) {
    final boundary = element.renderObject! as RenderRepaintBoundary;
    final width = boundary.size.width.round();
    final bytes = await tester.runAsync(() async {
      final image = await boundary.toImage();
      final data = await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      );
      image.dispose();
      return data!;
    });
    final local = at - boundary.localToGlobal(Offset.zero);
    final i = (local.dy.floor() * width + local.dx.floor()) * 4;
    final data = bytes!;
    final colour = Color.fromARGB(
      data.getUint8(i + 3),
      data.getUint8(i),
      data.getUint8(i + 1),
      data.getUint8(i + 2),
    );
    if (colour.a > most.a) most = colour;
  }
  return most;
}

/// The glow's alpha at the strip's edge, at its vertical centre.
Future<int> _edgeAlpha(WidgetTester tester, {bool end = false}) async {
  final at = Offset(end ? 399.5 : 0.5, _strip.center.dy);
  return ((await _glowAt(tester, at)).a * 255).round();
}

/// The edge alpha at glow [strength] (0..1 of the peak).
int _alpha(double strength) => (_peak * strength * 255).round();

Matcher _near(int alpha) => inInclusiveRange(alpha - 2, alpha + 2);

/// The drag's glow: start, then three moves, pinned at each, ending at the
/// peak.
Future<void> _dragTo(WidgetTester tester, {int edge = 0}) async {
  await _gesture(tester, 'startBackGesture', edge: edge);
  expect(await _edgeAlpha(tester, end: edge == 1), 0);
  await _gesture(
    tester,
    'updateBackGestureProgress',
    progress: 0.1,
    edge: edge,
  );
  expect(await _edgeAlpha(tester, end: edge == 1), _near(_alpha(0.4)));
  await _gesture(
    tester,
    'updateBackGestureProgress',
    progress: 0.2,
    edge: edge,
  );
  expect(await _edgeAlpha(tester, end: edge == 1), _near(_alpha(0.8)));
  await _gesture(
    tester,
    'updateBackGestureProgress',
    progress: 0.5,
    edge: edge,
  );
  expect(await _edgeAlpha(tester, end: edge == 1), _near(_alpha(1)));
}

/// The fade from the peak after [method]: down without a step up, and gone
/// inside half a second.
Future<void> _fadesOut(
  WidgetTester tester,
  String method, {
  bool end = false,
}) async {
  await _gesture(tester, method);
  var last = await _edgeAlpha(tester, end: end);
  expect(last, _near(_alpha(1)));
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    final now = await _edgeAlpha(tester, end: end);
    expect(now, lessThanOrEqualTo(last));
    if (i == 0) expect(now, inExclusiveRange(0, last));
    last = now;
  }
  expect(last, 0);
}

void main() {
  group('the glow', () {
    testWidgets('fades in with the drag and out on the commit, in the '
        'accent colour', (tester) async {
      _window(tester);
      final pops = await _open(tester, _page());
      await _dragTo(tester);
      final colour = await _glowAt(tester, Offset(0.5, _strip.center.dy));
      final accent = CloudyTokens.of(tester.element(_body)).palette.accent;
      expect((colour.r * 255).round(), closeTo((accent.r * 255).round(), 3));
      expect((colour.g * 255).round(), closeTo((accent.g * 255).round(), 3));
      expect((colour.b * 255).round(), closeTo((accent.b * 255).round(), 3));
      // The glow holds the strip: nothing past its inner side or its ends.
      expect((await _glowAt(tester, Offset(25, _strip.center.dy))).a, 0);
      expect((await _glowAt(tester, Offset(0.5, _strip.top - 2))).a, 0);
      expect((await _glowAt(tester, Offset(0.5, _strip.bottom + 2))).a, 0);
      // Inside the strip the band feathers and fades: a fifth of the edge
      // alpha a tenth of the way down from its top, and half of it 70%
      // across, so neither end nor the inner side hard-cuts.
      expect(
        ((await _glowAt(tester, Offset(0.5, _strip.top + 10))).a * 255).round(),
        _near(19),
      );
      expect(
        ((await _glowAt(tester, Offset(14, _strip.center.dy))).a * 255).round(),
        _near(41),
      );
      await _fadesOut(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(pops.count, 1);
    });

    testWidgets('fades out on the cancel', (tester) async {
      _window(tester);
      final pops = await _open(tester, _page());
      await _dragTo(tester);
      await _fadesOut(tester, 'cancelBackGesture');
      await tester.pumpAndSettle();
      expect(pops.count, 0);
    });

    testWidgets('under reduced motion the glow and its fade stay', (
      tester,
    ) async {
      osRemoveAnimations(tester);
      _window(tester);
      final pops = await _open(tester, _page());
      final before = tester.getRect(_body);
      await _dragTo(tester);
      // No move plays.
      expect(tester.getRect(_body), before);
      await _fadesOut(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(pops.count, 1);
    });

    testWidgets('under reduced motion the cancel fades it and runs no back', (
      tester,
    ) async {
      osRemoveAnimations(tester);
      _window(tester);
      final pops = await _open(tester, _page());
      await _dragTo(tester);
      await _fadesOut(tester, 'cancelBackGesture');
      await tester.pumpAndSettle();
      expect(pops.count, 0);
      expect(_body, findsOneWidget);
    });

    testWidgets('a new swipe during the fade reuses the glow: the fade runs '
        'on until the drag passes it', (tester) async {
      _window(tester);
      osRemoveAnimations(tester);
      await _open(tester, _page());
      await _dragTo(tester);
      await _gesture(tester, 'cancelBackGesture');
      await tester.pump(const Duration(milliseconds: 50));
      final fading = await _edgeAlpha(tester);
      expect(fading, lessThan(_alpha(1)));
      expect(fading, greaterThan(0));
      await _gesture(tester, 'startBackGesture');
      // One glow picks the fading one up; it is not stacked on top of it.
      expect(_glow, findsOneWidget);
      expect(await _edgeAlpha(tester), lessThanOrEqualTo(fading));
      expect(await _edgeAlpha(tester), greaterThan(0));
      await _gesture(tester, 'updateBackGestureProgress', progress: 0.5);
      expect(await _edgeAlpha(tester), _near(_alpha(1)));
    });

    testWidgets('under RTL the glow lights the right edge', (tester) async {
      _window(tester);
      await _open(tester, _page(), direction: TextDirection.rtl);
      await _gesture(tester, 'startBackGesture', edge: 1);
      await _gesture(
        tester,
        'updateBackGestureProgress',
        progress: 0.5,
        edge: 1,
      );
      expect(await _edgeAlpha(tester, end: true), _near(_alpha(1)));
      expect(await _edgeAlpha(tester), 0);
    });

    testWidgets('a swipe from the other edge paints nothing', (tester) async {
      _window(tester);
      await _open(tester, _page());
      await _gesture(tester, 'startBackGesture', edge: 1);
      await _gesture(
        tester,
        'updateBackGestureProgress',
        progress: 0.5,
        edge: 1,
      );
      expect(await _edgeAlpha(tester), 0);
      expect(await _edgeAlpha(tester, end: true), 0);
    });

    testWidgets('the back button paints nothing', (tester) async {
      _window(tester);
      await _open(tester, _page());
      await _gesture(tester, 'startBackGesture', button: true);
      expect(await _edgeAlpha(tester), 0);
      // The strip declines the button, scoring nothing at all: a zero
      // strength glow would paint the same nothing.
      expect(_glow, findsNothing);
    });

    testWidgets('a swipe while a dialog covers the page paints nothing', (
      tester,
    ) async {
      _window(tester);
      await _open(tester, _page());
      showGeneralDialog<void>(
        context: tester.element(_body),
        pageBuilder: (_, _, _) => const SizedBox(width: 10, height: 10),
      );
      await tester.pumpAndSettle();
      await _gesture(tester, 'startBackGesture', progress: 0.1);
      await _gesture(tester, 'updateBackGestureProgress', progress: 0.6);
      expect(_glow, findsNothing);
      expect(await _edgeAlpha(tester), 0);
    });

    testWidgets('a page without a drawer paints nothing', (tester) async {
      _window(tester);
      await _open(tester, _page(drawer: false));
      await _gesture(tester, 'startBackGesture');
      await _gesture(tester, 'updateBackGestureProgress', progress: 0.5);
      expect(_glow, findsNothing);
    });

    testWidgets("a strip inside a page that is not at the view's edge glows "
        'at its own edge', (tester) async {
      _window(tester);
      await _open(
        tester,
        Row(
          children: [
            Expanded(child: _page()),
            Expanded(child: _page()),
          ],
        ),
      );
      await _gesture(tester, 'startBackGesture', progress: 0.1);
      await _gesture(tester, 'updateBackGestureProgress', progress: 0.6);
      // Both pages' strips claim the swipe from the view's left edge; each
      // paints at its own place, so the right page's strip is at x 200.
      expect(await _edgeAlpha(tester), _near(_alpha(1)));
      final right = await _glowAt(tester, const Offset(200.5, 594));
      expect((right.a * 255).round(), _near(_alpha(1)));
      await _gesture(tester, 'cancelBackGesture');
      await tester.pumpAndSettle();
    });

    testWidgets('a drawer page on iOS paints nothing', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      _window(tester);
      GlassNative(tester).install();
      await _open(tester, _page());
      await _gesture(tester, 'startBackGesture');
      await _gesture(tester, 'updateBackGestureProgress', progress: 0.5);
      expect(_glow, findsNothing);
      debugDefaultTargetPlatformOverride = null;
    });
  });

  testWidgets("with motion on, the page's own back drag plays as on a "
      'page without a drawer while the glow shows', (tester) async {
    Future<List<Rect>> run({required bool drawer}) async {
      _window(tester);
      await _open(tester, _page(drawer: drawer));
      final poses = <Rect>[];
      await _gesture(tester, 'startBackGesture', progress: 0.05);
      poses.add(tester.getRect(_body));
      for (final progress in [0.2, 0.4, 0.6]) {
        await _gesture(tester, 'updateBackGestureProgress', progress: progress);
        poses.add(tester.getRect(_body));
      }
      if (drawer) expect(await _edgeAlpha(tester), _near(_alpha(1)));
      await _gesture(tester, 'commitBackGesture');
      for (var frame = 0; frame < 30; frame++) {
        poses.add(_body.evaluate().isEmpty ? Rect.zero : tester.getRect(_body));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pumpWidget(const SizedBox());
      return poses;
    }

    final plain = await run(drawer: false);
    final withDrawer = await run(drawer: true);
    expect(plain.first, isNot(plain[3]));
    expect(withDrawer, plain);
  });

  testWidgets('the drawer edge drag the swipe starts with covers nothing: '
      'the glow paints', (tester) async {
    _window(tester);
    final pops = await _open(tester, _page());
    // A finger on the drawer's edge moves Material's edge drag first, which
    // takes a local history entry on the page's route; Android's back
    // gesture starts before the drawer's content mounts and cancels the
    // touch, as it does on a device.
    final finger = await tester.startGesture(const Offset(4, 300));
    await finger.moveBy(const Offset(8, 0));
    await finger.moveBy(const Offset(16, 0));
    await _gesture(tester, 'startBackGesture');
    await finger.cancel();
    await tester.pump();
    await _gesture(tester, 'updateBackGestureProgress', progress: 0.5);
    expect(await _edgeAlpha(tester), _near(_alpha(1)));
    await _gesture(tester, 'commitBackGesture');
    await tester.pumpAndSettle();
    expect(pops.count, 1);
    expect(_topName(tester), 'A');
  });

  testWidgets("an open menu the swipe's own touch closes covers nothing: "
      'the glow paints', (tester) async {
    _window(tester);
    final asked = <bool>[];
    final pops = await _open(tester, _page(child: _Menu(asked)));
    await tester.tap(find.text('Actions'));
    await tester.pumpAndSettle();
    expect(find.text('Rename'), findsOneWidget);
    // The finger lands outside the menu, which closes it (and gives up its
    // claim) before the back gesture starts: nothing holds the back, so the
    // strip claims and glows.
    final finger = await tester.startGesture(const Offset(4, 300));
    await tester.pumpAndSettle();
    expect(find.text('Rename'), findsNothing);
    await finger.moveBy(const Offset(8, 0));
    await finger.moveBy(const Offset(16, 0));
    await _gesture(tester, 'startBackGesture');
    await finger.cancel();
    await tester.pump();
    await _gesture(tester, 'updateBackGestureProgress', progress: 0.5);
    expect(await _edgeAlpha(tester), _near(_alpha(1)));
    await _gesture(tester, 'commitBackGesture');
    await tester.pumpAndSettle();
    expect(pops.count, 1);
    expect(_topName(tester), 'A');
  });

  group('an end drawer keeps the edge', () {
    testWidgets('an end drawer on screen paints nothing: the back dismisses '
        'it and the page stays', (tester) async {
      _window(tester);
      final pops = await _open(tester, _page(endDrawer: true));
      tester
          .state<ScaffoldState>(find.bySubtype<Scaffold>().last)
          .openEndDrawer();
      await tester.pumpAndSettle();
      expect(_endContent, findsOneWidget);
      await _gesture(tester, 'startBackGesture', progress: 0.1);
      await _gesture(tester, 'updateBackGestureProgress', progress: 0.6);
      expect(_glow, findsNothing);
      expect(await _edgeAlpha(tester), 0);
      await _gesture(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(_endContent, findsNothing);
      expect(pops.count, 0);
      expect(_topName(tester), 'page');
    });

    testWidgets('under RTL an end drawer on screen paints nothing', (
      tester,
    ) async {
      _window(tester);
      await _open(tester, _page(endDrawer: true), direction: TextDirection.rtl);
      tester
          .state<ScaffoldState>(find.bySubtype<Scaffold>().last)
          .openEndDrawer();
      await tester.pumpAndSettle();
      expect(_endContent, findsOneWidget);
      await _gesture(tester, 'startBackGesture', progress: 0.1, edge: 1);
      await _gesture(
        tester,
        'updateBackGestureProgress',
        progress: 0.6,
        edge: 1,
      );
      expect(_glow, findsNothing);
      await _gesture(tester, 'cancelBackGesture');
      await tester.pumpAndSettle();
    });

    testWidgets('an end drawer present and closed changes nothing: the glow '
        'paints and one back runs', (tester) async {
      _window(tester);
      final pops = await _open(tester, _page(endDrawer: true));
      expect(_endContent, findsNothing);
      await _dragTo(tester);
      await _fadesOut(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(pops.count, 1);
      expect(_topName(tester), 'A');
    });
  });

  group("a slow finger's drawer drag before the back start", () {
    for (final reduce in [false, true]) {
      final mode = reduce ? 'under reduced motion' : 'with motion on';
      for (final frames in [1, 2, 4]) {
        for (final direction in [TextDirection.ltr, TextDirection.rtl]) {
          final rtl = direction == TextDirection.rtl;
          final way = rtl ? 'RTL' : 'LTR';
          testWidgets('$mode, $way: the drawer is up part way for $frames '
              'frame(s) before the start, and the glow paints with one back', (
            tester,
          ) async {
            if (reduce) osRemoveAnimations(tester);
            _window(tester);
            final pops = await _open(tester, _page(), direction: direction);
            final edge = rtl ? 1 : 0;
            final finger = await tester.startGesture(
              Offset(rtl ? 396 : 4, 300),
            );
            // The menu's drag runs before Android's start: it is up from the
            // first move's frame, part way, and nothing opened it.
            expect(_drawer, findsNothing);
            for (var frame = 0; frame < frames; frame++) {
              await finger.moveBy(Offset(rtl ? -8 : 8, 0));
              await tester.pump(const Duration(milliseconds: 16));
              expect(_drawer, findsOneWidget);
            }
            expect(
              tester
                  .state<ScaffoldState>(find.bySubtype<Scaffold>().last)
                  .isDrawerOpen,
              isFalse,
            );
            await _gesture(tester, 'startBackGesture', edge: edge);
            await finger.cancel();
            await tester.pump();
            await _gesture(
              tester,
              'updateBackGestureProgress',
              progress: 0.6,
              edge: edge,
            );
            expect(await _edgeAlpha(tester, end: rtl), _near(_alpha(1)));
            if (!reduce) {
              expect(
                tester.getRect(_body).left.abs(),
                greaterThan(20),
                reason: 'the page is at the finger',
              );
            }
            await _fadesOut(tester, 'commitBackGesture', end: rtl);
            await tester.pumpAndSettle();
            expect(pops.count, 1);
            expect(_topName(tester), 'A');
          });
        }
      }
    }

    testWidgets('a drawer the cancelled touch left closing is no open drawer: '
        'the glow paints with one back', (tester) async {
      _window(tester);
      final pops = await _open(tester, _page());
      final finger = await tester.startGesture(const Offset(4, 300));
      for (var frame = 0; frame < 2; frame++) {
        await finger.moveBy(const Offset(8, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      // Android takes the touch before its back start: the drawer settles
      // shut, its content still on screen.
      await finger.cancel();
      await tester.pump(const Duration(milliseconds: 16));
      expect(_drawer, findsOneWidget);
      await _gesture(tester, 'startBackGesture');
      await _gesture(tester, 'updateBackGestureProgress', progress: 0.6);
      expect(await _edgeAlpha(tester), _near(_alpha(1)));
      await _fadesOut(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(pops.count, 1);
      expect(_topName(tester), 'A');
    });

    for (final end in [false, true]) {
      final which = end ? 'end' : 'start';
      testWidgets('the $which drawer opened after the start leaves the glow '
          'lit until the swipe ends', (tester) async {
        _window(tester);
        await _open(tester, _page(endDrawer: true));
        await _dragTo(tester);
        final scaffold = tester.state<ScaffoldState>(
          find.bySubtype<Scaffold>().last,
        );
        end ? scaffold.openEndDrawer() : scaffold.openDrawer();
        await tester.pumpAndSettle();
        expect(end ? _endContent : _drawer, findsOneWidget);
        await _fadesOut(tester, 'cancelBackGesture');
      });
    }

    testWidgets('a drawer held past its half when the back starts '
        'paints nothing', (tester) async {
      _window(tester);
      await _open(tester, _page());
      final finger = await tester.startGesture(const Offset(4, 300));
      // Past half the menu's 320.
      await finger.moveBy(const Offset(20, 0));
      await finger.moveBy(const Offset(180, 0));
      await tester.pump(const Duration(milliseconds: 16));
      expect(
        tester
            .state<ScaffoldState>(find.bySubtype<Scaffold>().last)
            .isDrawerOpen,
        isTrue,
      );
      await _gesture(tester, 'startBackGesture');
      await _gesture(tester, 'updateBackGestureProgress', progress: 0.6);
      expect(_glow, findsNothing);
      expect(await _edgeAlpha(tester), 0);
      await _gesture(tester, 'cancelBackGesture');
      await finger.cancel();
      await tester.pumpAndSettle();
      expect(_drawer, findsOneWidget);
    });
  });

  group('exactly one back per committed swipe', () {
    for (final reduce in [false, true]) {
      final mode = reduce ? 'under reduced motion' : 'with motion on';

      testWidgets('$mode a commit pops the page alone', (tester) async {
        if (reduce) osRemoveAnimations(tester);
        _window(tester);
        final pops = await _open(tester, _page());
        await _gesture(tester, 'startBackGesture', progress: 0.1);
        await _gesture(tester, 'updateBackGestureProgress', progress: 0.6);
        expect(await _edgeAlpha(tester), _near(_alpha(1)));
        await _gesture(tester, 'commitBackGesture');
        await tester.pumpAndSettle();
        expect(pops.count, 1);
        expect(_topName(tester), 'A');
      });

      testWidgets('$mode a PopScope veto hears the back and the page stays', (
        tester,
      ) async {
        if (reduce) osRemoveAnimations(tester);
        _window(tester);
        final heard = <bool>[];
        final pops = await _open(
          tester,
          PopScope<void>(
            canPop: false,
            onPopInvokedWithResult: (didPop, _) => heard.add(didPop),
            child: _page(),
          ),
        );
        await _gesture(tester, 'startBackGesture', progress: 0.1);
        await _gesture(tester, 'updateBackGestureProgress', progress: 0.6);
        expect(await _edgeAlpha(tester), _near(_alpha(1)));
        await _gesture(tester, 'commitBackGesture');
        await tester.pumpAndSettle();
        expect(heard, [false]);
        expect(pops.count, 0);
        expect(_topName(tester), 'page');
      });

      testWidgets('$mode an open drawn menu closes and the page stays', (
        tester,
      ) async {
        if (reduce) osRemoveAnimations(tester);
        _window(tester);
        final asked = <bool>[];
        final pops = await _open(tester, _page(child: _Menu(asked)));
        await tester.tap(find.text('Actions'));
        await tester.pumpAndSettle();
        expect(find.text('Rename'), findsOneWidget);
        await _gesture(tester, 'startBackGesture', progress: 0.1);
        await _gesture(tester, 'updateBackGestureProgress', progress: 0.6);
        // The menu holds the back, so the strip leaves the swipe to it.
        // No glow, and the menu's close is the one back.
        expect(_glow, findsNothing);
        expect(await _edgeAlpha(tester), 0);
        await _gesture(tester, 'commitBackGesture');
        await tester.pumpAndSettle();
        expect(find.text('Rename'), findsNothing);
        expect(asked.last, isFalse);
        expect(pops.count, 0);
        expect(_topName(tester), 'page');
      });
    }

    for (final reduce in [false, true]) {
      final mode = reduce ? 'under reduced motion' : 'with motion on';
      testWidgets("$mode a page under Material's own predictive transition "
          'pops once', (tester) async {
        if (reduce) osRemoveAnimations(tester);
        _window(tester);
        final pops = _Pops();
        final navigator = GlobalKey<NavigatorState>();
        await tester.pumpWidget(
          MaterialApp(
            navigatorKey: navigator,
            navigatorObservers: [pops],
            theme: buildCloudyTheme().copyWith(
              pageTransitionsTheme: const PageTransitionsTheme(
                builders: {
                  TargetPlatform.android:
                      PredictiveBackPageTransitionsBuilder(),
                },
              ),
            ),
            home: const Scaffold(),
          ),
        );
        for (final page in [const Scaffold(), _page()]) {
          navigator.currentState!.push(
            MaterialPageRoute<void>(builder: (_) => page),
          );
          await tester.pumpAndSettle();
        }
        await _gesture(tester, 'startBackGesture');
        await _gesture(tester, 'updateBackGestureProgress', progress: 0.6);
        expect(await _edgeAlpha(tester), _near(_alpha(1)));
        await _gesture(tester, 'commitBackGesture');
        await tester.pumpAndSettle();
        expect(pops.count, 1);
      });
    }

    testWidgets("an app's own local history entry: the commit pops the entry "
        'and the page stays', (tester) async {
      _window(tester);
      final pops = await _open(tester, _page());
      final route = ModalRoute.of(tester.element(_body))!;
      var removed = 0;
      final entry = LocalHistoryEntry(
        impliesAppBarDismissal: false,
        onRemove: () => removed++,
      );
      route.addLocalHistoryEntry(entry);
      await tester.pump();
      await _gesture(tester, 'startBackGesture', progress: 0.1);
      await _gesture(tester, 'updateBackGestureProgress', progress: 0.6);
      expect(await _edgeAlpha(tester), _near(_alpha(1)));
      await _gesture(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(removed, 1);
      expect(pops.count, 0);
      expect(_topName(tester), 'page');
    });

    testWidgets('a page drag removed mid-swipe leaves the strip to run the '
        "binding's back", (tester) async {
      _window(tester);
      final exits = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'SystemNavigator.pop') exits.add(call);
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final inner = GlobalKey<NavigatorState>();
      final innerPage = MaterialPageRoute<void>(
        builder: (_) => const SizedBox.expand(key: ValueKey('inner page')),
      );
      // A drawer page on the first route holding a nested navigator whose
      // pushed page's own drag takes the swipe.
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(),
          home: CloudyScaffold(
            drawer: const SizedBox(width: 240, child: Text('Drawer content')),
            body: NavigatorPopHandler<void>(
              onPopWithResult: (_) => inner.currentState!.maybePop(),
              child: Navigator(
                key: inner,
                onGenerateRoute: (_) => MaterialPageRoute<void>(
                  builder: (_) => const SizedBox.expand(),
                ),
              ),
            ),
          ),
        ),
      );
      inner.currentState!.push(innerPage);
      await tester.pumpAndSettle();
      await _gesture(tester, 'startBackGesture', progress: 0.1);
      await _gesture(tester, 'updateBackGestureProgress', progress: 0.6);
      expect(await _edgeAlpha(tester), _near(_alpha(1)));
      inner.currentState!.removeRoute(innerPage);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('inner page')), findsNothing);
      await _gesture(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      // With the drag gone no observer of the app holds the swipe, and the
      // binding's own back for it, on a first route with nothing to pop,
      // hands the app to the system.
      expect(exits, hasLength(1));
    });

    testWidgets('two drawer pages side by side on one route: one pop', (
      tester,
    ) async {
      osRemoveAnimations(tester);
      _window(tester);
      final pops = await _open(
        tester,
        Row(
          children: [
            Expanded(child: _page(key: const ValueKey('left'))),
            Expanded(child: _page(key: const ValueKey('right'))),
          ],
        ),
      );
      await _gesture(tester, 'startBackGesture', progress: 0.1);
      await _gesture(tester, 'updateBackGestureProgress', progress: 0.6);
      expect(await _edgeAlpha(tester), _near(_alpha(1)));
      await _gesture(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(pops.count, 1);
      expect(_topName(tester), 'A');
    });

    testWidgets('two drawer pages side by side and a vetoed page: the veto '
        'hears the back once', (tester) async {
      osRemoveAnimations(tester);
      _window(tester);
      final heard = <bool>[];
      final pops = await _open(
        tester,
        PopScope<void>(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) => heard.add(didPop),
          child: Row(
            children: [
              Expanded(child: _page(key: const ValueKey('left'))),
              Expanded(child: _page(key: const ValueKey('right'))),
            ],
          ),
        ),
      );
      await _gesture(tester, 'startBackGesture', progress: 0.1);
      await _gesture(tester, 'updateBackGestureProgress', progress: 0.6);
      expect(await _edgeAlpha(tester), _near(_alpha(1)));
      await _gesture(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(heard, [false]);
      expect(pops.count, 0);
      expect(_topName(tester), 'page');
    });
  });

  group('any other swipe is left to the claimers of today', () {
    testWidgets('a swipe from the other edge under reduced motion runs the '
        "binding's back, unglowing", (tester) async {
      osRemoveAnimations(tester);
      _window(tester);
      final pops = await _open(tester, _page());
      await _gesture(tester, 'startBackGesture', progress: 0.1, edge: 1);
      await _gesture(
        tester,
        'updateBackGestureProgress',
        progress: 0.6,
        edge: 1,
      );
      expect(await _edgeAlpha(tester), 0);
      await _gesture(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(pops.count, 1);
      expect(_topName(tester), 'A');
    });

    testWidgets('with the drawer open a swipe closes it, unglowing', (
      tester,
    ) async {
      _window(tester);
      final pops = await _open(tester, _page());
      tester.state<ScaffoldState>(find.bySubtype<Scaffold>().last).openDrawer();
      await tester.pumpAndSettle();
      expect(_drawer, findsOneWidget);
      await _gesture(tester, 'startBackGesture', progress: 0.1);
      await _gesture(tester, 'updateBackGestureProgress', progress: 0.6);
      expect(await _edgeAlpha(tester), 0);
      await _gesture(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(_drawer, findsNothing);
      expect(pops.count, 0);
      expect(_topName(tester), 'page');
    });

    testWidgets('a route over the page takes the swipe, unglowing', (
      tester,
    ) async {
      osRemoveAnimations(tester);
      _window(tester);
      final pops = await _open(tester, _page());
      Navigator.of(tester.element(_body)).push(
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: 'over'),
          builder: (_) => const Scaffold(),
        ),
      );
      await tester.pumpAndSettle();
      await _gesture(tester, 'startBackGesture', progress: 0.1);
      await _gesture(tester, 'updateBackGestureProgress', progress: 0.6);
      expect(await _edgeAlpha(tester), 0);
      await _gesture(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(pops.count, 1);
      expect(_topName(tester), 'page');
    });
  });
}

/// A menu the page holds open, logging every ask.
class _Menu extends StatefulWidget {
  const new(this.log);
  final List<bool> log;
  @override
  State<_Menu> createState() => _MenuState();
}

class _MenuState extends State<_Menu> {
  bool _open = false;
  @override
  Widget build(BuildContext context) => CloudyAnchoredMenu(
    open: _open,
    onOpenChanged: (value) {
      widget.log.add(value);
      setState(() => _open = value);
    },
    anchor: CloudyButton(
      label: 'Actions',
      onPressed: () => setState(() => _open = !_open),
    ),
    items: [CloudyMenuItem(label: 'Rename', onPressed: () {})],
  );
}
