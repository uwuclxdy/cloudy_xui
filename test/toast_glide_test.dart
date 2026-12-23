// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The toast stack's moves past the plain arrival and gap close: a toast's
// own height change moves no toast, an arrival is one column move (the new
// toast enters one slot below and rises with the stack, no two toasts ever
// overlapping), only a painted toast takes a tap, a page's reduced-motion
// reading leaves with its bar, a second target mid-move keeps the toast's
// speed and spreads its travel, and a move keeps its token's timing.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/bar_samples.dart';
import 'helpers/spring_oracle.dart';

const _frame = Duration(milliseconds: 16);

/// The window every case runs in: a 412x915 phone with no insets, so the
/// stack's edge (the newest toast's bottom) sits 24 up from the window's.
const double _width = 412;
const double _height = 915;
const double _edge = _height - 24;

final Finder _body = find.byKey(const ValueKey('cloudyToastBody'));
final Finder _close = find.byKey(const ValueKey('cloudyToastClose'));

/// [title]'s painted body: the entrance's own fade, 4px and 0.98 included.
Finder _toast(String title) =>
    find.ancestor(of: find.text(title), matching: _body);

/// [title]'s place in the stack, outside its entrance's own transform.
Finder _slot(String title) =>
    find.ancestor(of: find.text(title), matching: find.byType(CloudyToast));

Finder _closeOf(String title) =>
    find.descendant(of: _toast(title), matching: _close);

double _opacity(WidgetTester tester, String title) => tester
    .widget<Opacity>(
      find.ancestor(of: _toast(title), matching: find.byType(Opacity)).first,
    )
    .opacity;

void _window(WidgetTester tester) =>
    sizeWindow(tester, width: _width, height: _height, top: 0, bottom: 0);

/// The app at [scale] text over the whole app, the stack included.
Widget _app({
  TargetPlatform platform = TargetPlatform.macOS,
  double scale = 1,
  Widget? home,
}) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: platform),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: CloudyToastStack(child: child!),
  ),
  home: home ?? const SizedBox.expand(key: ValueKey('page')),
);

CloudyScaffold _barPage({required bool tabBar}) => CloudyScaffold(
  tabBar: tabBar
      ? CloudyTabBar(items: tabItems, selectedIndex: 0, onSelected: (_) {})
      : null,
  body: const SizedBox.expand(key: ValueKey('page')),
);

VoidCallback _show(
  WidgetTester tester,
  String title, {
  VoidCallback? onLeave,
}) => CloudyToast.show(
  tester.element(find.byKey(const ValueKey('page'))),
  title: title,
  message: 'Production updated to v3.2.1.',
  onLeave: onLeave,
);

/// Lets every toast still up leave, so no timer outlives the case.
Future<void> _drain(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 6));
  await tester.pumpAndSettle();
}

void main() {
  for (final platform in [TargetPlatform.macOS, TargetPlatform.android]) {
    for (final (from, to) in [(1.0, 1.6), (1.6, 1.0)]) {
      testWidgets('${platform.name}: a text size change from $from to $to '
          'keeps the newest toast on the edge and every gap 8px, each '
          'frame', (tester) async {
        _window(tester);
        await tester.pumpWidget(_app(platform: platform, scale: from));
        _show(tester, 'A');
        _show(tester, 'B');
        await tester.pumpAndSettle();
        final height = tester.getSize(_slot('B')).height;
        await tester.pumpWidget(_app(platform: platform, scale: to));
        for (var i = 0; i < 30; i++) {
          final a = tester.getRect(_slot('A'));
          final b = tester.getRect(_slot('B'));
          expect(b.bottom, closeTo(_edge, 0.01), reason: 'frame $i: B $b');
          expect(
            b.top - a.bottom,
            closeTo(8, 0.01),
            reason: 'frame $i: A $a, B $b',
          );
          await tester.pump(_frame);
        }
        expect(
          tester.getSize(_slot('B')).height,
          isNot(closeTo(height, 1)),
          reason: 'the toast reflowed',
        );
        await _drain(tester);
      });
    }

    testWidgets('${platform.name}: an arriving toast enters one slot below '
        'and rises with the stack, fading in, no two toasts overlapping', (
      tester,
    ) async {
      _window(tester);
      await tester.pumpWidget(_app(platform: platform));
      _show(tester, 'A');
      await tester.pumpAndSettle();
      expect(tester.getRect(_slot('A')).bottom, _edge);
      _show(tester, 'B');
      await tester.pump();
      final travel = tester.getSize(_slot('B')).height + 8;
      expect(
        tester.getRect(_slot('B')).bottom,
        closeTo(_edge + travel, 0.01),
        reason: 'B starts one slot below the edge',
      );
      expect(
        tester.getRect(_slot('A')).bottom,
        closeTo(_edge, 0.01),
        reason: 'A starts where it stood',
      );
      final bottoms = <double>[];
      for (var i = 0; i < 60; i++) {
        final a = tester.getRect(_slot('A'));
        final b = tester.getRect(_slot('B'));
        bottoms.add(b.bottom);
        expect(b.top - a.bottom, closeTo(8, 0.01), reason: 'frame $i');
        expect(
          tester.getRect(_toast('B')).top,
          greaterThanOrEqualTo(tester.getRect(_toast('A')).bottom),
          reason: 'frame $i: the painted toasts overlap',
        );
        if (i == 6) {
          expect(
            _opacity(tester, 'B'),
            greaterThan(0.5),
            reason: 'the entrance fades in on its own timing',
          );
        }
        await tester.pump(_frame);
      }
      expect(bottoms.last, closeTo(_edge, 0.01), reason: '$bottoms');
      for (var i = 1; i < bottoms.length; i++) {
        expect(
          (bottoms[i] - bottoms[i - 1]).abs(),
          lessThanOrEqualTo(travel / 3),
          reason: 'frame $i: $bottoms',
        );
      }
      await _drain(tester);
    });
  }

  testWidgets('a toast dropping through a gap close takes its own taps, and '
      'the gaps and the sides pass taps to the page', (tester) async {
    _window(tester);
    var pageTaps = 0;
    final left = <String>[];
    await tester.pumpWidget(
      _app(
        home: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => pageTaps++,
          child: const SizedBox.expand(key: ValueKey('page')),
        ),
      ),
    );
    for (final title in ['A', 'B', 'C']) {
      _show(tester, title, onLeave: () => left.add(title));
      await tester.pumpAndSettle();
    }
    await tester.tap(_closeOf('B'));
    // B's 108ms exit, then the gap starts closing.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 112));
    await tester.pump(_frame);
    expect(find.text('B'), findsNothing);
    final a = tester.getRect(_slot('A'));
    final c = tester.getRect(_slot('C'));
    expect(c.top - a.bottom, greaterThan(8 + 20), reason: 'mid-drop: A $a');
    await tester.tapAt(tester.getCenter(_closeOf('A')));
    await tester.pumpAndSettle();
    expect(left, ['B', 'A'], reason: 'the tap dismissed the dropping toast');
    expect(pageTaps, 0);
    _show(tester, 'D', onLeave: () => left.add('D'));
    await tester.pumpAndSettle();
    final upper = tester.getRect(_slot('C'));
    final lower = tester.getRect(_slot('D'));
    expect(lower.top - upper.bottom, 8);
    await tester.tapAt(Offset(upper.center.dx, upper.bottom + 4));
    await tester.tapAt(Offset(upper.left / 2, upper.center.dy));
    await tester.pumpAndSettle();
    expect(pageTaps, 2, reason: 'the gap and the side are the page');
    expect(left, ['B', 'A']);
    await _drain(tester);
  });

  testWidgets('a tab bar page under reduced motion leaves no reading behind: '
      'a later arrival moves over time', (tester) async {
    _window(tester);
    await tester.pumpWidget(
      _app(
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: _barPage(tabBar: true),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    _show(tester, 'A');
    await tester.pumpAndSettle();
    final tops = <double>[tester.getRect(_slot('A')).top];
    _show(tester, 'B');
    for (var i = 0; i < 30; i++) {
      await tester.pump(_frame);
      tops.add(tester.getRect(_slot('A')).top);
    }
    final travel = tops.first - tops.last;
    expect(travel, greaterThan(40), reason: 'A made room: $tops');
    for (var i = 1; i < tops.length; i++) {
      expect(
        (tops[i] - tops[i - 1]).abs(),
        lessThanOrEqualTo(travel / 3),
        reason: 'frame $i: $tops',
      );
    }
    await _drain(tester);
  });

  testWidgets('a second lift target late in a descent spreads its travel '
      'over frames', (tester) async {
    _window(tester);
    var scale = 1.6;
    var bar = true;
    // The page's text alone scales, so the bar shrinks and the toast keeps
    // its size.
    Widget app() => MaterialApp(
      theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
      builder: (context, child) => CloudyToastStack(
        child: MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
      ),
      home: _barPage(tabBar: bar),
    );
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    _show(tester, 'A');
    await tester.pumpAndSettle();
    final bottoms = <double>[tester.getRect(_slot('A')).bottom];
    scale = 1.0;
    await tester.pumpWidget(app());
    for (var i = 0; i < 60; i++) {
      if (i == 12) {
        // Late in the shrink's `near` descent, the bar goes.
        bar = false;
        await tester.pumpWidget(app());
      } else {
        await tester.pump(_frame);
      }
      bottoms.add(tester.getRect(_slot('A')).bottom);
    }
    expect(bottoms.last, _edge, reason: '$bottoms');
    final travel = bottoms.last - bottoms.first;
    expect(travel, greaterThan(40), reason: '$bottoms');
    for (var i = 1; i < bottoms.length; i++) {
      expect(
        bottoms[i] - bottoms[i - 1],
        lessThanOrEqualTo(travel / 3),
        reason: 'frame $i: $bottoms',
      );
    }
    await _drain(tester);
  });

  for (final platform in [TargetPlatform.macOS, TargetPlatform.android]) {
    testWidgets('${platform.name}: a second drop mid-drop carries the speed '
        'the toasts had, and sinks no further than the spring would', (
      tester,
    ) async {
      _window(tester);
      await tester.pumpWidget(_app(platform: platform));
      final dismiss = <String, VoidCallback>{};
      for (final title in ['A', 'B', 'C']) {
        dismiss[title] = _show(tester, title);
        await tester.pumpAndSettle();
      }
      final tops = <double>[tester.getRect(_slot('A')).top];
      var second = -1;
      dismiss['C']!();
      for (var i = 0; i < 90; i++) {
        // C's exit, then the stack drops; B goes near that drop's fastest,
        // its own exit first.
        if (i == 4) dismiss['B']!();
        await tester.pump(_frame);
        if (second < 0 && find.text('B').evaluate().isEmpty) {
          second = tops.length;
        }
        tops.add(tester.getRect(_slot('A')).top);
      }
      final rest = tops.last;
      expect(rest, closeTo(_edge - tester.getSize(_slot('A')).height, 0.01));
      expect(second, greaterThan(0), reason: 'B left: $tops');
      final before = tops[second] - tops[second - 1];
      final after = tops[second + 1] - tops[second];
      expect(before, greaterThan(2), reason: 'the first drop is under way');
      // Entered at the speed it had, the second drop never slows by more
      // than a fifth across the swap; started from rest it would.
      expect(
        after,
        greaterThanOrEqualTo(0.8 * before),
        reason: 'frame $second carries its speed on: $tops',
      );
      final travel = rest - tops.first;
      final deepest = tops.reduce((a, b) => a > b ? a : b);
      expect(
        deepest - rest,
        lessThanOrEqualTo(0.02 * travel),
        reason: 'the overshoot past the rest: $tops',
      );
      await _drain(tester);
    });

    testWidgets('${platform.name}: the stack rises for an arrival on `far`: '
        "the web's standard cubic over 260ms, on Android its default "
        'spring', (tester) async {
      _window(tester);
      await tester.pumpWidget(_app(platform: platform));
      _show(tester, 'A');
      await tester.pumpAndSettle();
      _show(tester, 'B');
      await tester.pump();
      final travel = tester.getSize(_slot('B')).height + 8;
      double share(Duration elapsed) => platform == TargetPlatform.android
          ? springAt(m3Default, elapsed)
          : webStandard.transform(elapsed.inMicroseconds / 260000);
      var elapsed = Duration.zero;
      for (final step in [16, 48, 64, 80]) {
        await tester.pump(Duration(milliseconds: step));
        elapsed += Duration(milliseconds: step);
        expect(
          tester.getRect(_slot('A')).bottom,
          closeTo(_edge - travel * share(elapsed), 0.01),
          reason: '${elapsed.inMilliseconds}ms into the rise',
        );
      }
      await _drain(tester);
    });
  }

  testWidgets('a safe area too narrow for 340 and 24 beside it narrows the '
      'toast, keeping 24 on each side', (tester) async {
    tester.view
      ..physicalSize = const Size(700, 800)
      ..devicePixelRatio = 1
      ..padding = const FakeViewPadding(left: 200, right: 150)
      ..viewPadding = const FakeViewPadding(left: 200, right: 150);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app());
    _show(tester, 'A');
    await tester.pumpAndSettle();
    final body = tester.getRect(_toast('A'));
    expect(body.left, 200 + 24);
    expect(body.right, 700 - 150 - 24);
    expect(body.width, 302);
    await _drain(tester);
  });

  testWidgets('a text size change over the whole app, a tab bar page under '
      'it: the toast only rises, over time, to 24 above the grown bar', (
    tester,
  ) async {
    _window(tester);
    await tester.pumpWidget(_app(home: _barPage(tabBar: true)));
    await tester.pumpAndSettle();
    _show(tester, 'A');
    await tester.pumpAndSettle();
    final bottoms = <double>[tester.getRect(_slot('A')).bottom];
    await tester.pumpWidget(_app(scale: 1.6, home: _barPage(tabBar: true)));
    bottoms.add(tester.getRect(_slot('A')).bottom);
    for (var i = 0; i < 60; i++) {
      await tester.pump(_frame);
      bottoms.add(tester.getRect(_slot('A')).bottom);
    }
    final lifted =
        tester.getRect(find.byType(CloudyTabBar)).top - CloudySpace.s6;
    expect(bottoms.last, closeTo(lifted, 0.01), reason: '$bottoms');
    final travel = bottoms.first - lifted;
    expect(travel, greaterThan(1), reason: 'the bar grew');
    for (var i = 1; i < bottoms.length; i++) {
      final rise = bottoms[i - 1] - bottoms[i];
      expect(rise, greaterThanOrEqualTo(-0.01), reason: 'frame $i: $bottoms');
      expect(rise, lessThanOrEqualTo(travel / 3), reason: 'frame $i: $bottoms');
    }
    await _drain(tester);
  });
}
