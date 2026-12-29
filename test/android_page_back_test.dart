// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// On Android a page's predictive back drag scrubs the same transition the
// back button plays (material_ui's `FadeForwardsPageTransitionsBuilder`: the
// top page slides out and fades, the page under it slides back in), instead
// of the shared-element shrink `PredictiveBackPageTransitionsBuilder` draws
// during the drag before cutting into that transition at the commit. A commit
// finishes from the pose on screen and a cancel springs back from it, with
// no frame jumping further than the back button's own pop ever moves in one
// frame. The oracle is the back button's pop on the same app, sampled frame
// by frame: the page's position at a given route value.
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// The home page sits offstage once a push settles.
final Finder _homeBox = find.byKey(
  const ValueKey('homeBox'),
  skipOffstage: false,
);
final Finder _pageBox = find.byKey(const ValueKey('pageBox'));

const _frame = Duration(milliseconds: 16);

Widget _app() => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: TargetPlatform.android),
  home: Builder(
    builder: (context) => Scaffold(
      body: Align(
        alignment: Alignment.topLeft,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(key: ValueKey('homeBox'), width: 100, height: 100),
            TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const Scaffold(
                    body: Align(
                      alignment: Alignment.topLeft,
                      child: SizedBox(
                        key: ValueKey('pageBox'),
                        width: 100,
                        height: 100,
                      ),
                    ),
                  ),
                ),
              ),
              child: const Text('Open'),
            ),
          ],
        ),
      ),
    ),
  ),
);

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

Future<void> _openPage(WidgetTester tester) async {
  await tester.pumpWidget(_app());
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
  expect(_pageBox, findsOneWidget);
}

double _routeValue(WidgetTester tester) =>
    ModalRoute.of(tester.element(_pageBox))!.animation!.value;

/// One sampled frame: the pushed route's value and both boxes' rects.
typedef _Sample = ({double value, Rect page, Rect home});

_Sample _sample(WidgetTester tester) => (
  value: _routeValue(tester),
  page: tester.getRect(_pageBox),
  home: tester.getRect(_homeBox),
);

/// The back button's pop, one sample per [step], until the page is gone.
Future<List<_Sample>> _buttonPop(
  WidgetTester tester, {
  Duration step = _frame,
}) async {
  await _openPage(tester);
  final samples = <_Sample>[_sample(tester)];
  await tester.binding.handlePopRoute();
  await tester.pump();
  while (_pageBox.evaluate().isNotEmpty) {
    samples.add(_sample(tester));
    await tester.pump(step);
  }
  return samples;
}

/// The furthest the back button's pop moves the page in any 16ms, at any
/// frame phase (sampled every 1ms), plus 1px: a frame phase other than the
/// test's own moves the same pop further in one frame.
Future<double> _popBound(WidgetTester tester) async {
  final fine = await _buttonPop(tester, step: const Duration(milliseconds: 1));
  var most = 0.0;
  for (var i = 16; i < fine.length; i++) {
    final step = (fine[i].page.left - fine[i - 16].page.left).abs();
    if (step > most) most = step;
  }
  return most + 1;
}

/// The page's and home's left edges at [value], interpolated on the back
/// button's samples (its route value falls monotonically from 1 to 0).
({double page, double home}) _at(List<_Sample> pop, double value) {
  for (var i = 1; i < pop.length; i++) {
    final a = pop[i - 1];
    final b = pop[i];
    if (value <= a.value && value >= b.value) {
      final t = a.value == b.value
          ? 0.0
          : (a.value - value) / (a.value - b.value);
      return (
        page: a.page.left + (b.page.left - a.page.left) * t,
        home: a.home.left + (b.home.left - a.home.left) * t,
      );
    }
  }
  fail('route value $value outside the back button pop');
}

/// The largest move of the page's left edge in one frame of [samples].
double _maxStep(List<_Sample> samples) {
  var most = 0.0;
  for (var i = 1; i < samples.length; i++) {
    final step = (samples[i].page.left - samples[i - 1].page.left).abs();
    if (step > most) most = step;
  }
  return most;
}

void main() {
  testWidgets('the back drag scrubs the back button pop, never shrinking', (
    tester,
  ) async {
    final pop = await _buttonPop(tester);
    // The back button's pop moves the page, so the comparison binds.
    expect(pop[pop.length ~/ 2].page.left, greaterThan(0));

    await _openPage(tester);
    await _gesture(tester, 'startBackGesture');
    var last = 1.0;
    for (final progress in [0.25, 0.5, 0.75]) {
      await _gesture(tester, 'updateBackGestureProgress', progress: progress);
      final now = _sample(tester);
      final reason = 'at progress $progress';
      // The page keeps its size: no shrink.
      expect(now.page.size, const Size(100, 100), reason: reason);
      // The drag drives the route back.
      expect(now.value, lessThan(last), reason: reason);
      last = now.value;
      // Both pages sit where the back button's pop puts them at that value.
      final oracle = _at(pop, now.value);
      expect(now.page.left, closeTo(oracle.page, 1), reason: reason);
      expect(now.home.left, closeTo(oracle.home, 1), reason: reason);
    }
  });

  testWidgets('a committed drag finishes from the pose, no frame jumping', (
    tester,
  ) async {
    final bound = await _popBound(tester);

    await _openPage(tester);
    await _gesture(tester, 'startBackGesture');
    await _gesture(tester, 'updateBackGestureProgress', progress: 0.5);
    final samples = <_Sample>[_sample(tester)];
    await _gesture(tester, 'commitBackGesture');
    while (_pageBox.evaluate().isNotEmpty) {
      final now = _sample(tester);
      expect(now.page.size, const Size(100, 100));
      expect(
        now.page.left,
        greaterThanOrEqualTo(samples.last.page.left - 0.01),
        reason: 'the page keeps leaving',
      );
      samples.add(now);
      await tester.pump(_frame);
    }
    expect(_maxStep(samples), lessThanOrEqualTo(bound));
    expect(_homeBox, findsOneWidget);
  });

  testWidgets('a cancelled drag springs back from the pose', (tester) async {
    final bound = await _popBound(tester);

    await _openPage(tester);
    await _gesture(tester, 'startBackGesture');
    await _gesture(tester, 'updateBackGestureProgress', progress: 0.5);
    final samples = <_Sample>[_sample(tester)];
    expect(samples.first.page.left, greaterThan(0), reason: 'the drag moved');
    await _gesture(tester, 'cancelBackGesture');
    // A fixed run of frames: a guard on the route value would skip the loop
    // whole for a cancel that snaps the value to 1 in one frame.
    for (var i = 0; i < 40; i++) {
      final now = _sample(tester);
      expect(now.page.size, const Size(100, 100));
      expect(
        now.page.left,
        lessThanOrEqualTo(samples.last.page.left + 0.01),
        reason: 'the page keeps returning',
      );
      samples.add(now);
      await tester.pump(_frame);
    }
    await tester.pumpAndSettle();
    expect(_maxStep(samples), lessThanOrEqualTo(bound));
    expect(tester.getRect(_pageBox).left, 0);
    expect(_routeValue(tester), 1);
  });
}
