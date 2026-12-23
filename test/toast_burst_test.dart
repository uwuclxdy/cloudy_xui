// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A burst of arrivals (six toasts 48ms apart), and the reversal's carry.
// While the stack lags below its resting edge it catches up at its moves'
// own speed: no newcomer starts deeper than one slot plus the lag a lone
// arrival's eased start leaves after 48ms, none sits opaque over a tab bar,
// no frame steps more than half a slot, no two toasts overlap, and each late
// newcomer comes into view still fading in. A turn carries the speed it had
// on over the whole clock, so it coasts on past where it turned.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/bar_samples.dart';
import 'helpers/spring_oracle.dart';

const _frame = Duration(milliseconds: 16);

const double _height = 915;

/// Arrivals in a burst come this far apart.
const _apart = Duration(milliseconds: 48);

final Finder _body = find.byKey(const ValueKey('cloudyToastBody'));

Finder _toast(String title) =>
    find.ancestor(of: find.text(title), matching: _body);

Finder _slot(String title) =>
    find.ancestor(of: find.text(title), matching: find.byType(CloudyToast));

double _opacity(WidgetTester tester, String title) => tester
    .widget<Opacity>(
      find.ancestor(of: _toast(title), matching: find.byType(Opacity)).first,
    )
    .opacity;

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

/// The share of its travel a lone `far` arrival on [platform] covers in
/// [elapsed]: the web's standard cubic over 260ms, Android's default spring.
double _share(TargetPlatform platform, Duration elapsed) =>
    platform == TargetPlatform.android
    ? springAt(m3Default, elapsed)
    : webStandard.transform(elapsed.inMicroseconds / 260000);

/// The web's standard cubic's slope at share [x], from its control points
/// (0.2, 0) and (0, 1): `Cubic.transform` searches only to 1e-3, too coarse
/// to difference.
double _standardSlope(double x) {
  double bezier(double p1, double p2, double t) =>
      3 * p1 * (1 - t) * (1 - t) * t + 3 * p2 * (1 - t) * t * t + t * t * t;
  double rate(double p1, double p2, double t) =>
      3 * p1 * (1 - t) * (1 - 3 * t) + 3 * p2 * t * (2 - 3 * t) + 3 * t * t;
  var low = 0.0;
  var high = 1.0;
  for (var i = 0; i < 52; i++) {
    final mid = (low + high) / 2;
    bezier(0.2, 0, mid) < x ? low = mid : high = mid;
  }
  final t = (low + high) / 2;
  return rate(0, 1, t) / rate(0.2, 0, t);
}

void main() {
  for (final platform in [TargetPlatform.macOS, TargetPlatform.android]) {
    for (final bar in [false, true]) {
      testWidgets('${platform.name}${bar ? ', a tab bar page' : ''}: six '
          'arrivals 48ms apart catch up within one slot and a lone '
          "arrival's lag, none opaque over the bar, every step under half a "
          'slot, no overlap, each fading in as it comes into view', (
        tester,
      ) async {
        sizeWindow(tester, width: 412, height: _height, top: 0, bottom: 0);
        await tester.pumpWidget(_app(platform, bar: bar));
        await tester.pumpAndSettle();
        final barRect = bar ? tester.getRect(find.byType(CloudyTabBar)) : null;
        // The stack's resting edge: the newest toast's bottom at rest.
        final edge = (barRect?.top ?? _height) - 24;
        final titles = [for (var i = 0; i < 6; i++) 'T$i'];
        final first = <String, Rect>{};
        final inView = <String, double>{};
        final last = <String, Rect>{};
        for (var i = 0; i < 90; i++) {
          if (i % 3 == 0 && i ~/ 3 < 6) _show(tester, titles[i ~/ 3]);
          await tester.pump(_frame);
          Rect? above;
          for (final t in titles) {
            if (_slot(t).evaluate().isEmpty) continue;
            final slot = tester.getRect(_slot(t));
            final body = tester.getRect(_toast(t));
            final opacity = _opacity(tester, t);
            final s = slot.height + 8;
            first.putIfAbsent(t, () => slot);
            if (body.top < _height) inView.putIfAbsent(t, () => opacity);
            final before = last[t];
            if (before != null) {
              expect(
                (slot.top - before.top).abs(),
                lessThanOrEqualTo(s / 2),
                reason: '$t frame $i steps more than half a slot',
              );
            }
            last[t] = slot;
            if (above != null) {
              expect(
                body.top,
                greaterThanOrEqualTo(above.bottom - 0.01),
                reason: '$t overlaps the toast above at frame $i',
              );
            }
            above = body;
            if (barRect != null && opacity >= 0.99) {
              expect(
                body.bottom,
                lessThanOrEqualTo(barRect.top + 0.01),
                reason: '$t is opaque over the bar at frame $i: $body',
              );
            }
          }
        }
        for (final t in titles.skip(1)) {
          final slot = first[t]!;
          final s = slot.height + 8;
          // What a lone arrival leaves of its slot 48ms in: on macOS
          // 80 * (1 - 0.455) = 43.6px, on Android 80 * (1 - 0.264) = 58.9px,
          // for an 80px slot.
          final lag = s * (1 - _share(platform, _apart));
          expect(
            slot.bottom - edge,
            lessThanOrEqualTo(s + lag + 0.01),
            reason: '$t starts ${slot.bottom - edge} below the edge',
          );
          expect(
            inView[t],
            lessThan(0.99),
            reason: '$t comes into view already opaque',
          );
        }
        // At most three show: the three oldest left through their exits.
        final up = [
          for (final t in titles)
            if (_slot(t).evaluate().isNotEmpty) t,
        ];
        expect(up, titles.sublist(3));
        for (var i = 1; i < up.length; i++) {
          expect(
            tester.getRect(_slot(up[i])).top -
                tester.getRect(_slot(up[i - 1])).bottom,
            8,
          );
        }
        expect(tester.getRect(_slot(titles.last)).bottom, closeTo(edge, 0.01));
        await _drain(tester);
      });
    }
  }

  testWidgets('macOS: a turn carries the speed it had over the whole clock, '
      'coasting on past where it turned', (tester) async {
    sizeWindow(tester, width: 412, height: _height, top: 0);
    await tester.pumpWidget(_app(TargetPlatform.macOS, bar: true));
    await tester.pumpAndSettle();
    _show(tester, 'A');
    await tester.pumpAndSettle();
    final tops = <double>[tester.getRect(_slot('A')).top];
    _show(tester, 'B');
    for (var i = 0; i < 40; i++) {
      if (i == 3) {
        // Two frames into the arrival's rise, the bar goes.
        await tester.pumpWidget(
          _app(TargetPlatform.macOS, bar: false),
          duration: _frame,
        );
      } else {
        await tester.pump(_frame);
      }
      tops.add(tester.getRect(_slot('A')).top);
    }
    // tops[4] is the frame the bar left, 48ms into the arrival: the lone
    // arrival rises its slot on the web's standard cubic over 260ms, so its
    // speed there is the slot times the cubic's slope over the clock.
    await tester.pumpAndSettle();
    final rest = tester.getRect(_slot('A')).top;
    final slot = tester.getSize(_slot('B')).height + 8;
    final speed = slot * _standardSlope(48 / 260) / 0.26;
    expect(tops[3] - tops[4], greaterThan(5), reason: 'rising fast: $tops');
    // The turn: the drop back to rest rides the cubic from rest over 260ms,
    // and the rise's speed carries on along u(1 - u)^2 over that whole clock
    // (slope 1 at its start), coasting the toast on up before it comes down.
    for (final k in [1, 2, 4, 8, 12]) {
      final u = k * 16 / 260;
      final carried = speed * 0.26 * u * (1 - u) * (1 - u);
      expect(
        tops[4 + k],
        closeTo(
          tops[4] + (rest - tops[4]) * webStandard.transform(u) - carried,
          0.05,
        ),
        reason: '${k * 16}ms into the turn: $tops',
      );
    }
    expect(
      tops.skip(4).reduce((a, b) => a < b ? a : b),
      lessThan(tops[4] - 10),
      reason: 'it coasts on up past where it turned: $tops',
    );
    await _drain(tester);
  });

  testWidgets("the column's intrinsic widths are a Column's of the same "
      'toasts', (tester) async {
    sizeWindow(tester, width: 412, height: _height, top: 0, bottom: 0);
    await tester.pumpWidget(_app(TargetPlatform.macOS, bar: false));
    CloudyToast.show(
      tester.element(find.byKey(const ValueKey('page'))),
      title: 'Deploy complete',
      message: 'Production updated to v3.2.1.',
    );
    CloudyToast.show(
      tester.element(find.byKey(const ValueKey('page'))),
      title: 'Check quota',
      message: 'Usage is at 91% of the monthly quota.',
    );
    await tester.pumpAndSettle();
    final column =
        tester.renderObject(_slot('Check quota')).parent!.parent! as RenderBox;
    final stacked = (
      column.getMinIntrinsicWidth(double.infinity),
      column.getMaxIntrinsicWidth(double.infinity),
    );
    await _drain(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
        home: Center(
          child: Column(
            key: const ValueKey('oracle'),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              CloudyToast(
                title: 'Deploy complete',
                message: 'Production updated to v3.2.1.',
                onDismiss: () {},
              ),
              CloudyToast(
                title: 'Check quota',
                message: 'Usage is at 91% of the monthly quota.',
                onDismiss: () {},
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final oracle = tester.renderObject<RenderBox>(
      find.byKey(const ValueKey('oracle')),
    );
    expect(stacked.$1, greaterThan(0));
    expect(stacked.$1, oracle.getMinIntrinsicWidth(double.infinity));
    expect(stacked.$2, oracle.getMaxIntrinsicWidth(double.infinity));
  });
}
