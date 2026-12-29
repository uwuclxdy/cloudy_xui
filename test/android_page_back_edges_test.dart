// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Android's predictive back drag on a page, at its edges: the opacity of both
// pages against the back button's pop, a short drag's commit and cancel, a
// start event carrying progress, a route the app pushes or pops mid-drag,
// the gesture's release on every end, a nested navigator, the pages a back
// would not pop, and reduced motion. The drag's slide is pinned in
// android_page_back_test.dart.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _frame = Duration(milliseconds: 16);
const ValueKey<String> _pageKey = ValueKey('pageBox');
const ValueKey<String> _homeKey = ValueKey('homeBox');

final Finder _pageBox = find.byKey(_pageKey);
// The home page sits offstage once a push settles.
final Finder _homeBox = find.byKey(_homeKey, skipOffstage: false);

Widget _box(Key key) => Scaffold(
  body: Align(
    alignment: Alignment.topLeft,
    child: SizedBox(key: key, width: 100, height: 100),
  ),
);

Widget _app(GlobalKey<NavigatorState> nav) => MaterialApp(
  navigatorKey: nav,
  theme: buildCloudyTheme().copyWith(platform: TargetPlatform.android),
  home: _box(_homeKey),
);

MaterialPageRoute<void> _route(Widget page) =>
    MaterialPageRoute<void>(builder: (_) => page);

Widget _same(Widget widget) => widget;

/// Pumps the app and settles a page pushed over home.
Future<GlobalKey<NavigatorState>> _openPage(
  WidgetTester tester, {
  Widget? page,
  bool maintainState = true,
}) async {
  final nav = GlobalKey<NavigatorState>();
  await tester.pumpWidget(_app(nav));
  nav.currentState!.push(
    MaterialPageRoute<void>(
      maintainState: maintainState,
      builder: (_) => page ?? _box(_pageKey),
    ),
  );
  await tester.pumpAndSettle();
  return nav;
}

/// The OS back gesture through Flutter's own channel, from the left edge.
Future<void> _gesture(
  WidgetTester tester,
  String method, {
  double progress = 0,
}) async {
  final arguments =
      method == 'startBackGesture' || method == 'updateBackGestureProgress'
      ? <String, Object?>{
          'touchOffset': <double>[4, 300],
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

/// What the eye gets of [box]: every fade above it multiplied.
double _opacity(WidgetTester tester, Finder box) {
  var opacity = 1.0;
  final fades = find.ancestor(
    of: box,
    matching: find.byWidgetPredicate(
      (w) => w is FadeTransition || w is Opacity,
    ),
  );
  for (final element in fades.evaluate()) {
    opacity *= switch (element.widget) {
      FadeTransition(:final opacity) => opacity.value,
      Opacity(:final opacity) => opacity,
      _ => 1.0,
    };
  }
  return opacity;
}

ModalRoute<Object?> _routeOf(WidgetTester tester, Finder box) =>
    ModalRoute.of(tester.element(box))!;

/// One sampled frame: the page route's value, both boxes' left edges and
/// opacities.
typedef _Pose = ({
  double value,
  double left,
  double opacity,
  double homeLeft,
  double homeOpacity,
});

_Pose _pose(WidgetTester tester) => (
  value: _routeOf(tester, _pageBox).animation!.value,
  left: tester.getRect(_pageBox).left,
  opacity: _opacity(tester, _pageBox),
  homeLeft: tester.getRect(_homeBox).left,
  homeOpacity: _opacity(tester, _homeBox),
);

/// The back button's pop, sampled every 1ms until the page is gone.
Future<List<_Pose>> _buttonPop(WidgetTester tester) async {
  await _openPage(tester);
  final samples = <_Pose>[_pose(tester)];
  await tester.binding.handlePopRoute();
  await tester.pump();
  while (_pageBox.evaluate().isNotEmpty) {
    samples.add(_pose(tester));
    await tester.pump(const Duration(milliseconds: 1));
  }
  return samples;
}

/// The pose the back button's pop draws at [value], interpolated on its
/// samples (its route value falls monotonically from 1 to 0).
_Pose _at(List<_Pose> pop, double value) {
  double lerp(double a, double b, double t) => a + (b - a) * t;
  for (var i = 1; i < pop.length; i++) {
    final a = pop[i - 1];
    final b = pop[i];
    if (value <= a.value && value >= b.value) {
      final t = a.value == b.value
          ? 0.0
          : (a.value - value) / (a.value - b.value);
      return (
        value: value,
        left: lerp(a.left, b.left, t),
        opacity: lerp(a.opacity, b.opacity, t),
        homeLeft: lerp(a.homeLeft, b.homeLeft, t),
        homeOpacity: lerp(a.homeOpacity, b.homeOpacity, t),
      );
    }
  }
  fail('route value $value outside the back button pop');
}

/// The furthest the back button's pop moves the page, and changes its
/// opacity, in any 16ms of its 1ms samples, each plus a margin: a frame
/// phase other than a test's own moves the same pop further in one frame.
({double left, double opacity}) _frameBounds(List<_Pose> pop) {
  var left = 0.0;
  var opacity = 0.0;
  for (var i = 16; i < pop.length; i++) {
    final a = pop[i - 16];
    final b = pop[i];
    if ((b.left - a.left).abs() > left) left = (b.left - a.left).abs();
    if ((b.opacity - a.opacity).abs() > opacity) {
      opacity = (b.opacity - a.opacity).abs();
    }
  }
  return (left: left + 1, opacity: opacity + 0.01);
}

void _expectPose(_Pose now, _Pose oracle, String reason) {
  expect(now.left, closeTo(oracle.left, 1), reason: '$reason: left');
  expect(now.opacity, closeTo(oracle.opacity, 0.02), reason: '$reason: fade');
  expect(now.homeLeft, closeTo(oracle.homeLeft, 1), reason: '$reason: home');
  expect(
    now.homeOpacity,
    closeTo(oracle.homeOpacity, 0.02),
    reason: '$reason: home fade',
  );
}

void main() {
  testWidgets('the drag fades both pages as the back button pop does', (
    tester,
  ) async {
    final pop = await _buttonPop(tester);
    await _openPage(tester);
    await _gesture(tester, 'startBackGesture');
    for (final progress in [0.1, 0.25, 0.5]) {
      await _gesture(tester, 'updateBackGestureProgress', progress: progress);
      final now = _pose(tester);
      _expectPose(now, _at(pop, now.value), 'at progress $progress');
    }
    // The fade is in play: at a tenth of the drag both pages are part faded.
    await _gesture(tester, 'updateBackGestureProgress', progress: 0.1);
    expect(_pose(tester).opacity, inExclusiveRange(0.1, 0.9));
    expect(_pose(tester).homeOpacity, inExclusiveRange(0.1, 0.9));
  });

  testWidgets('a drag whose start carries progress draws the pop there', (
    tester,
  ) async {
    final pop = await _buttonPop(tester);
    await _openPage(tester);
    await _gesture(tester, 'startBackGesture', progress: 0.3);
    final now = _pose(tester);
    expect(now.value, closeTo(0.7, 1e-9));
    _expectPose(now, _at(pop, now.value), 'at the start');
  });

  testWidgets('a short drag commits from the pose, no frame jumping', (
    tester,
  ) async {
    final bounds = _frameBounds(await _buttonPop(tester));
    await _openPage(tester);
    await _gesture(tester, 'startBackGesture');
    await _gesture(tester, 'updateBackGestureProgress', progress: 0.1);
    final samples = <_Pose>[_pose(tester)];
    expect(samples.first.left, greaterThan(0), reason: 'the drag moved');
    await _gesture(tester, 'commitBackGesture');
    while (_pageBox.evaluate().isNotEmpty) {
      final now = _pose(tester);
      final last = samples.last;
      expect(now.left, greaterThanOrEqualTo(last.left - 0.01));
      expect(now.opacity, lessThanOrEqualTo(last.opacity + 0.001));
      expect((now.left - last.left).abs(), lessThanOrEqualTo(bounds.left));
      expect(
        (now.opacity - last.opacity).abs(),
        lessThanOrEqualTo(bounds.opacity),
      );
      samples.add(now);
      await tester.pump(_frame);
    }
    expect(_homeBox, findsOneWidget);
  });

  testWidgets('a short drag cancels back from the pose, no frame jumping', (
    tester,
  ) async {
    final bounds = _frameBounds(await _buttonPop(tester));
    await _openPage(tester);
    await _gesture(tester, 'startBackGesture');
    await _gesture(tester, 'updateBackGestureProgress', progress: 0.1);
    final samples = <_Pose>[_pose(tester)];
    expect(samples.first.opacity, lessThan(0.9), reason: 'the drag faded');
    await _gesture(tester, 'cancelBackGesture');
    // A fixed run of frames, so a cancel that snaps is sampled too.
    for (var i = 0; i < 40; i++) {
      final now = _pose(tester);
      final last = samples.last;
      expect(now.left, lessThanOrEqualTo(last.left + 0.01));
      expect(now.opacity, greaterThanOrEqualTo(last.opacity - 0.001));
      expect((now.left - last.left).abs(), lessThanOrEqualTo(bounds.left));
      expect(
        (now.opacity - last.opacity).abs(),
        lessThanOrEqualTo(bounds.opacity),
      );
      samples.add(now);
      await tester.pump(_frame);
    }
    final rest = _pose(tester);
    expect((rest.value, rest.left, rest.opacity), (1.0, 0.0, 1.0));
  });

  testWidgets('a route the app pushes mid-drag plays its own push', (
    tester,
  ) async {
    const pushedKey = ValueKey('pushedBox');
    // A pushed route's first frame builds it offstage.
    final pushed = find.byKey(pushedKey, skipOffstage: false);
    Future<List<({double left, double opacity})>> pushOver(
      GlobalKey<NavigatorState> nav,
    ) async {
      nav.currentState!.push(_route(_box(pushedKey)));
      await tester.pump();
      final samples = <({double left, double opacity})>[];
      for (var i = 0; i < 29; i++) {
        samples.add((
          left: tester.getRect(pushed).left,
          opacity: _opacity(tester, pushed),
        ));
        await tester.pump(_frame);
      }
      await tester.pumpAndSettle();
      return samples;
    }

    final plain = await pushOver(await _openPage(tester));
    // The plain push fades in, so the comparison binds.
    expect(plain[14].opacity, inExclusiveRange(0.5, 1));

    final nav = await _openPage(tester);
    await _gesture(tester, 'startBackGesture');
    await _gesture(tester, 'updateBackGestureProgress', progress: 0.5);
    final midDrag = await pushOver(nav);
    // A plain push's first frame is offstage, at rest, for the hero
    // controller to measure; under a held drag the hero controller skips
    // that, and the frame draws value 0, at opacity 0. Unseen both ways.
    expect(midDrag.first.opacity, 0);
    for (var i = 1; i < plain.length; i++) {
      expect(midDrag[i].left, closeTo(plain[i].left, 1), reason: 'frame $i');
      expect(
        midDrag[i].opacity,
        closeTo(plain[i].opacity, 0.02),
        reason: 'frame $i fade',
      );
    }
    await _gesture(tester, 'commitBackGesture');
    await tester.pumpAndSettle();
    expect(nav.currentState!.userGestureInProgress, isFalse);
  });

  // The app covers the page mid-drag; the gesture ends under the cover; the
  // cover leaves. The page comes back from the pose the drag left, on the
  // route's clock, ends at rest, and drags again.
  for (final (cover, maintainState) in [
    ('page', true),
    ('dialog', true),
    ('modal', true),
    ('sheet', true),
    ('fullscreen dialog', true),
    ('page', false),
  ]) {
    final kept = maintainState ? '' : ', its page not kept,';
    testWidgets('a page a $cover covered mid-drag$kept comes back from the '
        'pose', (tester) async {
      final bounds = _frameBounds(await _buttonPop(tester));
      final nav = await _openPage(tester, maintainState: maintainState);
      await _gesture(tester, 'startBackGesture');
      await _gesture(tester, 'updateBackGestureProgress', progress: 0.5);
      final context = tester.element(_pageBox);
      const coverText = Text('cover');
      switch (cover) {
        case 'page':
          nav.currentState!.push(_route(_box(const ValueKey('cover'))));
        case 'dialog':
          showDialog<void>(context: context, builder: (_) => coverText);
        case 'modal':
          unawaited(
            showCloudyModal<void>(context: context, builder: (_) => coverText),
          );
        case 'sheet':
          unawaited(
            showCloudySheet<void>(
              context: context,
              builder: (_, _) => coverText,
            ),
          );
        case 'fullscreen dialog':
          nav.currentState!.push(
            MaterialPageRoute<void>(
              fullscreenDialog: true,
              builder: (_) => _box(const ValueKey('cover')),
            ),
          );
      }
      await tester.pumpAndSettle();
      await _gesture(tester, 'commitBackGesture');
      if (maintainState) {
        await tester.pumpAndSettle();
        expect(nav.currentState!.userGestureInProgress, isFalse);
        nav.currentState!.pop();
        await tester.pump();
      } else {
        // The cover unmounted the page's State, which left the binding's
        // claimers, so the commit ran as a plain back: the cover is leaving.
        expect(find.byKey(const ValueKey('cover')), findsOneWidget);
        expect(_routeOf(tester, _pageBox).isCurrent, isTrue);
      }
      final samples = [_pose(tester)];
      for (var i = 0; i < 40; i++) {
        await tester.pump(_frame);
        final now = _pose(tester);
        final last = samples.last;
        final reason = 'frame $i';
        // A page cover's own pop also slides this page in, so only the
        // steps bind there; a popup or a fullscreen dialog moves it not.
        if (cover != 'page') {
          expect(now.left, lessThanOrEqualTo(last.left + 0.01), reason: reason);
        }
        expect(
          now.opacity,
          greaterThanOrEqualTo(last.opacity - 0.001),
          reason: reason,
        );
        expect(
          (now.left - last.left).abs(),
          lessThanOrEqualTo(bounds.left),
          reason: reason,
        );
        expect(
          (now.opacity - last.opacity).abs(),
          lessThanOrEqualTo(bounds.opacity),
          reason: reason,
        );
        samples.add(now);
      }
      await tester.pumpAndSettle();
      final rest = _pose(tester);
      expect((rest.value, rest.left, rest.opacity), (1.0, 0.0, 1.0));
      final route = _routeOf(tester, _pageBox);
      expect(route.isCurrent, isTrue);
      expect(route.popGestureEnabled, isTrue);
      expect(nav.currentState!.userGestureInProgress, isFalse);

      // It takes the next drag.
      await _gesture(tester, 'startBackGesture');
      await _gesture(tester, 'updateBackGestureProgress', progress: 0.5);
      expect(_routeOf(tester, _pageBox).animation!.value, closeTo(0.5, 1e-9));
      await _gesture(tester, 'cancelBackGesture');
      await tester.pumpAndSettle();
    });
  }

  for (final end in ['commitBackGesture', 'cancelBackGesture']) {
    testWidgets('an app pop mid-drag, then $end, releases the gesture', (
      tester,
    ) async {
      final nav = await _openPage(tester);
      await _gesture(tester, 'startBackGesture');
      await _gesture(tester, 'updateBackGestureProgress', progress: 0.3);
      nav.currentState!.pop();
      await tester.pumpAndSettle();
      expect(_pageBox, findsNothing);
      await _gesture(tester, 'updateBackGestureProgress', progress: 0.6);
      await _gesture(tester, end);
      await tester.pumpAndSettle();
      expect(nav.currentState!.userGestureInProgress, isFalse);
      expect(find.byKey(_homeKey), findsOneWidget);
    });
  }

  testWidgets('a route removed mid-drag releases the gesture', (tester) async {
    final nav = await _openPage(tester);
    await _gesture(tester, 'startBackGesture');
    await _gesture(tester, 'updateBackGestureProgress', progress: 0.5);
    nav.currentState!.removeRoute(_routeOf(tester, _pageBox));
    await tester.pumpAndSettle();
    expect(nav.currentState!.userGestureInProgress, isFalse);
    // The commit that follows pops nothing: the root page stays.
    await _gesture(tester, 'commitBackGesture');
    await tester.pumpAndSettle();
    expect(nav.currentState!.userGestureInProgress, isFalse);
    expect(find.byKey(_homeKey), findsOneWidget);
  });

  testWidgets('a route removed while its cancel runs releases the gesture', (
    tester,
  ) async {
    final nav = await _openPage(tester);
    await _gesture(tester, 'startBackGesture');
    await _gesture(tester, 'updateBackGestureProgress', progress: 0.5);
    await _gesture(tester, 'cancelBackGesture');
    await tester.pump(const Duration(milliseconds: 50));
    expect(_routeOf(tester, _pageBox).animation!.isAnimating, isTrue);
    nav.currentState!.removeRoute(_routeOf(tester, _pageBox));
    await tester.pumpAndSettle();
    expect(nav.currentState!.userGestureInProgress, isFalse);
  });

  // A page holding a nested navigator of two pages, wrapped by [wrap].
  Widget nested(
    GlobalKey<NavigatorState> inner, {
    Widget Function(Widget navigator) wrap = _same,
  }) => wrap(
    Navigator(
      key: inner,
      onGenerateInitialRoutes: (_, _) => [
        _route(_box(const ValueKey('in1'))),
        _route(_box(const ValueKey('in2'))),
      ],
    ),
  );

  testWidgets('a plain nested navigator: the drag pops its holder, as the '
      'back button does', (tester) async {
    final in2 = find.byKey(const ValueKey('in2'));
    // The back button pops the holder, nested navigator and all.
    var inner = GlobalKey<NavigatorState>();
    await _openPage(tester, page: nested(inner));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(inner.currentState, isNull);
    expect(find.byKey(_homeKey), findsOneWidget);

    inner = GlobalKey<NavigatorState>();
    final nav = await _openPage(tester, page: nested(inner));
    final holder = ModalRoute.of(inner.currentContext!)!;
    await _gesture(tester, 'startBackGesture');
    await _gesture(tester, 'updateBackGestureProgress', progress: 0.5);
    expect(holder.animation!.value, closeTo(0.5, 1e-9));
    expect(_routeOf(tester, in2).animation!.value, 1);
    expect(inner.currentState!.userGestureInProgress, isFalse);

    await _gesture(tester, 'commitBackGesture');
    await tester.pumpAndSettle();
    expect(inner.currentState, isNull);
    expect(find.byKey(_homeKey), findsOneWidget);
    expect(nav.currentState!.userGestureInProgress, isFalse);
  });

  testWidgets('behind a NavigatorPopHandler the nested page takes the drag, '
      'as the back button pops it', (tester) async {
    final in1 = find.byKey(const ValueKey('in1'), skipOffstage: false);
    final in2 = find.byKey(const ValueKey('in2'));
    Widget handled(GlobalKey<NavigatorState> inner) => nested(
      inner,
      wrap: (navigator) => NavigatorPopHandler(
        onPopWithResult: (_) => inner.currentState!.maybePop(),
        child: navigator,
      ),
    );
    // The back button pops the nested page only.
    var inner = GlobalKey<NavigatorState>();
    await _openPage(tester, page: handled(inner));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(inner.currentState, isNotNull);
    expect(in2, findsNothing);

    inner = GlobalKey<NavigatorState>();
    final nav = await _openPage(tester, page: handled(inner));
    final holder = ModalRoute.of(inner.currentContext!)!;
    await _gesture(tester, 'startBackGesture');
    await _gesture(tester, 'updateBackGestureProgress', progress: 0.5);
    expect(holder.animation!.value, 1);
    expect(nav.currentState!.userGestureInProgress, isFalse);
    expect(_routeOf(tester, in2).animation!.value, closeTo(0.5, 1e-9));

    await _gesture(tester, 'commitBackGesture');
    await tester.pumpAndSettle();
    expect(inner.currentState, isNotNull);
    expect(holder.isCurrent, isTrue);
    expect(in2, findsNothing);
    expect(in1, findsOneWidget);
    expect(nav.currentState!.userGestureInProgress, isFalse);
    expect(inner.currentState!.userGestureInProgress, isFalse);
  });

  testWidgets('a nested navigator in a covered page takes no drag', (
    tester,
  ) async {
    const in1Key = ValueKey('in1');
    const in2Key = ValueKey('in2');
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: nav,
        theme: buildCloudyTheme().copyWith(platform: TargetPlatform.android),
        home: Navigator(
          onGenerateInitialRoutes: (_, _) => [
            _route(_box(in1Key)),
            _route(_box(in2Key)),
          ],
        ),
      ),
    );
    nav.currentState!.push(_route(_box(_pageKey)));
    await tester.pumpAndSettle();
    await _gesture(tester, 'startBackGesture');
    await _gesture(tester, 'updateBackGestureProgress', progress: 0.5);
    await _gesture(tester, 'commitBackGesture');
    await tester.pumpAndSettle();
    expect(_pageBox, findsNothing);
    expect(find.byKey(in2Key), findsOneWidget);
  });

  testWidgets('a page a PopScope keeps takes no drag; the commit asks it', (
    tester,
  ) async {
    var asked = 0;
    final nav = await _openPage(
      tester,
      page: PopScope<Object?>(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) asked++;
        },
        child: _box(_pageKey),
      ),
    );
    await _gesture(tester, 'startBackGesture');
    await _gesture(tester, 'updateBackGestureProgress', progress: 0.5);
    expect(_routeOf(tester, _pageBox).animation!.value, 1);
    expect(nav.currentState!.userGestureInProgress, isFalse);
    await _gesture(tester, 'commitBackGesture');
    await tester.pumpAndSettle();
    expect(asked, 1);
    expect(_pageBox, findsOneWidget);
  });

  for (final back in ['drag', 'button']) {
    testWidgets('a home page holding a nested navigator with no '
        'NavigatorPopHandler: the $back leaves the app', (tester) async {
      final calls = <String>[];
      final messenger = tester.binding.defaultBinaryMessenger
        ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
          calls.add(call.method);
          return null;
        });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      final inner = GlobalKey<NavigatorState>();
      final in2 = find.byKey(const ValueKey('in2'));
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme().copyWith(platform: TargetPlatform.android),
          home: Navigator(
            key: inner,
            onGenerateInitialRoutes: (_, _) => [
              _route(_box(const ValueKey('in1'))),
              _route(_box(const ValueKey('in2'))),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      if (back == 'drag') {
        await _gesture(tester, 'startBackGesture');
        await _gesture(tester, 'updateBackGestureProgress', progress: 0.5);
        expect(_routeOf(tester, in2).animation!.value, 1);
        expect(inner.currentState!.userGestureInProgress, isFalse);
        await _gesture(tester, 'commitBackGesture');
      } else {
        await tester.binding.handlePopRoute();
      }
      await tester.pumpAndSettle();
      expect(in2, findsOneWidget);
      expect(calls.where((c) => c == 'SystemNavigator.pop'), hasLength(1));
    });
  }

  testWidgets('the root page takes no drag; the commit leaves the app', (
    tester,
  ) async {
    final calls = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
        calls.add(call.method);
        return null;
      });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(_app(nav));
    await _gesture(tester, 'startBackGesture');
    await _gesture(tester, 'updateBackGestureProgress', progress: 0.5);
    expect(tester.getRect(find.byKey(_homeKey)).left, 0);
    expect(nav.currentState!.userGestureInProgress, isFalse);
    await _gesture(tester, 'commitBackGesture');
    await tester.pumpAndSettle();
    expect(calls, contains('SystemNavigator.pop'));
  });

  testWidgets('under reduced motion the drag moves nothing; the commit pops', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final nav = await _openPage(tester);
    await _gesture(tester, 'startBackGesture');
    await _gesture(tester, 'updateBackGestureProgress', progress: 0.5);
    final still = _pose(tester);
    expect((still.value, still.left, still.opacity), (1.0, 0.0, 1.0));
    expect(nav.currentState!.userGestureInProgress, isFalse);
    await _gesture(tester, 'commitBackGesture');
    await tester.pumpAndSettle();
    expect(_pageBox, findsNothing);
    expect(find.byKey(_homeKey), findsOneWidget);
  });
}
