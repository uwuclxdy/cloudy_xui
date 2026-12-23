// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Ordinary arrivals keep a lone arrival's motion: a second toast shown while
// the first one's rise is near its end, and a tab bar arriving under a rise,
// ride the lone move's own timing, never the burst's fast catch-up. The
// catch-up is for a stack still lagging at least what a lone arrival leaves
// 48ms in. A move's top speed is read as how far a frame at a lone move's
// peak speed goes.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/bar_samples.dart';
import 'helpers/spring_oracle.dart';

const _frame = Duration(milliseconds: 16);

const double _height = 915;

Finder _slot(String title) =>
    find.ancestor(of: find.text(title), matching: find.byType(CloudyToast));

Widget _app(TargetPlatform platform, {required bool bar}) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: platform),
  builder: (context, child) => CloudyToastStack(child: child!),
  home: CloudyScaffold(
    tabBar: bar
        ? CloudyTabBar(items: tabItems, selectedIndex: 0, onSelected: (_) {})
        : null,
    body: const SizedBox.expand(key: ValueKey('page')),
  ),
);

void _show(WidgetTester tester, String title) => CloudyToast.show(
  tester.element(find.byKey(const ValueKey('page'))),
  title: title,
  message: 'Production updated to v3.2.1.',
);

Future<void> _drain(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 6));
  await tester.pumpAndSettle();
}

/// The share of its travel a lone `far` move on [platform] covers in
/// [elapsed]: the web's standard cubic over 260ms, Android's default spring.
double _share(TargetPlatform platform, Duration elapsed) =>
    platform == TargetPlatform.android
    ? springAt(m3Default, elapsed)
    : webStandard.transform(
        (elapsed.inMicroseconds / 260000).clamp(0, 1).toDouble(),
      );

/// The web's standard cubic, (0.2, 0) and (0, 1), at [x], solved to the
/// double's precision: `Cubic.transform` searches only to 1e-3, too coarse
/// to difference.
double _standard(double x) {
  double bezier(double p1, double p2, double t) =>
      3 * p1 * (1 - t) * (1 - t) * t + 3 * p2 * (1 - t) * t * t + t * t * t;
  var low = 0.0;
  var high = 1.0;
  for (var i = 0; i < 52; i++) {
    final mid = (low + high) / 2;
    bezier(0.2, 0, mid) < x ? low = mid : high = mid;
  }
  return bezier(0, 1, (low + high) / 2);
}

/// How far a lone `far` move of [travel] goes in one frame at its top
/// speed: the speed a frame straddling that peak can reach.
double _lonePeak(TargetPlatform platform, double travel) {
  double at(double seconds) => platform == TargetPlatform.android
      ? springAt(m3Default, Duration(microseconds: (seconds * 1e6).round()))
      : _standard((seconds / 0.26).clamp(0, 1).toDouble());
  var top = 0.0;
  const h = 1e-4;
  for (var ms = 1; ms < 400; ms++) {
    final t = ms / 1000;
    final speed = (at(t + h) - at(t - h)) / (2 * h);
    if (speed > top) top = speed;
  }
  return travel * top * 0.016;
}

/// A lone `far` move's own overshoot past its rest, as a share of its
/// travel: none for the web's cubic, about 1.5% for Android's spring.
double _loneOvershoot(TargetPlatform platform) {
  var most = 1.0;
  for (var k = 1; k < 60; k++) {
    final share = _share(platform, _frame * k);
    if (share > most) most = share;
  }
  return most - 1;
}

void main() {
  for (final platform in [TargetPlatform.macOS, TargetPlatform.android]) {
    for (final apart in [160, 208, 304, 400]) {
      testWidgets('${platform.name}: a second toast ${apart}ms after the '
          "first keeps a lone arrival's overshoot and top speed", (
        tester,
      ) async {
        sizeWindow(tester, width: 412, height: _height, top: 0, bottom: 0);
        await tester.pumpWidget(_app(platform, bar: false));
        _show(tester, 'A');
        await tester.pumpAndSettle();
        _show(tester, 'B');
        await tester.pump();
        final slot = tester.getSize(_slot('B')).height + 8;
        for (var i = 0; i < apart ~/ 16; i++) {
          await tester.pump(_frame);
        }
        final tops = <double>[tester.getRect(_slot('A')).top];
        _show(tester, 'C');
        for (var i = 0; i < 60; i++) {
          await tester.pump(_frame);
          tops.add(tester.getRect(_slot('A')).top);
        }
        await tester.pumpAndSettle();
        final rest = tester.getRect(_slot('A')).top;
        final highest = tops.reduce((a, b) => a < b ? a : b);
        expect(
          rest - highest,
          lessThanOrEqualTo(_loneOvershoot(platform) * slot + 0.5),
          reason: 'the overshoot past rest: $tops',
        );
        final peak = _lonePeak(platform, slot);
        for (var i = 1; i < tops.length; i++) {
          expect(
            (tops[i] - tops[i - 1]).abs(),
            lessThanOrEqualTo(peak + 0.5),
            reason: "frame $i outruns a lone arrival's $peak: $tops",
          );
        }
        await _drain(tester);
      });
    }

    testWidgets('${platform.name}: a tab bar arriving under a rise keeps a '
        "lone move's top speed", (tester) async {
      sizeWindow(tester, width: 412, height: _height, top: 0, bottom: 0);
      await tester.pumpWidget(_app(platform, bar: false));
      _show(tester, 'A');
      await tester.pumpAndSettle();
      final tops = <double>[tester.getRect(_slot('A')).top];
      _show(tester, 'B');
      for (var i = 0; i < 60; i++) {
        if (i == 3) {
          await tester.pumpWidget(_app(platform, bar: true), duration: _frame);
        } else {
          await tester.pump(_frame);
        }
        tops.add(tester.getRect(_slot('A')).top);
      }
      await tester.pumpAndSettle();
      final slot = tester.getSize(_slot('B')).height + 8;
      final lift = _height - tester.getRect(find.byType(CloudyTabBar)).top;
      final peak = _lonePeak(platform, slot > lift ? slot : lift);
      for (var i = 1; i < tops.length; i++) {
        expect(
          (tops[i] - tops[i - 1]).abs(),
          lessThanOrEqualTo(peak + 0.5),
          reason: "frame $i outruns a lone move's $peak: $tops",
        );
      }
      await _drain(tester);
    });
  }
}
