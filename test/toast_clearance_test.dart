// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The toast stack's tab bar clearance past the plain page: the keyboard up
// under a tab bar page, Apple's reported bar extent, a kept-alive PageView
// page scrolled away, and the page dropping its bar or leaving the tree, each
// moving the toast over time to its new offset.
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/bar_item.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/bar_samples.dart';
import 'helpers/glass_native.dart';

/// `sizeWindow`'s default window height.
const double _height = 844;

Widget _app(Widget home) => MaterialApp(
  theme: buildCloudyTheme(),
  builder: (context, child) => CloudyToastStack(child: child!),
  home: home,
);

CloudyScaffold _page({required bool tabBar}) => CloudyScaffold(
  tabBar: tabBar
      ? CloudyTabBar(items: tabItems, selectedIndex: 0, onSelected: (_) {})
      : null,
  body: const SizedBox.expand(key: ValueKey('page')),
);

Future<void> _show(WidgetTester tester) async {
  CloudyToast.show(
    tester.element(find.byKey(const ValueKey('page'))),
    title: 'Busy',
    message: 'Switching account.',
  );
  await tester.pumpAndSettle();
}

double _toastBottom(WidgetTester tester) =>
    tester.getRect(find.byType(CloudyToast)).bottom;

Rect _bar(WidgetTester tester) => tester.getRect(find.byType(CloudyTabBar));

/// Pumps the move a change of lift starts: some frame shows the toast
/// strictly between [from] and [to], and it settles on [to].
Future<void> _expectMove(WidgetTester tester, double from, double to) async {
  final samples = <double>[];
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 16));
    samples.add(_toastBottom(tester));
  }
  final low = math.min(from, to);
  final high = math.max(from, to);
  expect(
    samples.where((b) => b > low && b < high),
    isNotEmpty,
    reason: 'the toast passes between the two offsets: $samples',
  );
  await tester.pumpAndSettle();
  expect(_toastBottom(tester), to);
}

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets('with the keyboard up the toast sits 24 above the tab bar that '
      'rides on it', (tester) async {
    sizeWindow(tester, bottom: 0);
    tester.view
      ..viewPadding = const FakeViewPadding(top: osTop, bottom: osBottom)
      ..viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpWidget(_app(_page(tabBar: true)));
    await tester.pumpAndSettle();
    expect(_bar(tester).bottom, _height - 300, reason: 'the bar rides up');
    await _show(tester);
    expect(_toastBottom(tester), _bar(tester).top - CloudySpace.s6);
  });

  testWidgets("iOS 26+: the toast sits 24 above Apple's reported tab bar", (
    tester,
  ) async {
    sizeWindow(tester);
    final native = GlassNative(tester)..install();
    await tester.runAsync(
      () => cloudyBarGlyphs([for (final item in tabItems) item.icon]),
    );
    await tester.pumpWidget(_app(_page(tabBar: true)));
    await tester.pumpAndSettle();
    await native.barEvent('cloudy_xui/tabbar', 'extent', {'extent': 83.0});
    await tester.pumpAndSettle();
    await _show(tester);
    expect(_toastBottom(tester), _height - 83 - CloudySpace.s6);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('the tab bar keeps its taps where the toast would hang without '
      'the lift', (tester) async {
    sizeWindow(tester);
    final picked = <int>[];
    await tester.pumpWidget(
      _app(
        CloudyScaffold(
          tabBar: CloudyTabBar(
            items: tabItems,
            selectedIndex: 0,
            onSelected: picked.add,
          ),
          body: const SizedBox.expand(key: ValueKey('page')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _show(tester);
    final toast = tester.getRect(find.byType(CloudyToast));
    final unlifted = toast.translate(
      0,
      _height - osBottom - CloudySpace.s6 - toast.bottom,
    );
    final files = Offset(tester.getCenter(find.text('Files')).dx, 770);
    expect(unlifted.contains(files), isTrue, reason: 'the old toast spot');
    expect(_bar(tester).contains(files), isTrue);
    await tester.tapAt(files);
    await tester.pumpAndSettle();
    expect(picked, [2]);
  });

  testWidgets('a page that drops its tab bar moves the toast down to its own '
      'offset', (tester) async {
    sizeWindow(tester);
    await tester.pumpWidget(_app(_page(tabBar: true)));
    await tester.pumpAndSettle();
    await _show(tester);
    final lifted = _bar(tester).top - CloudySpace.s6;
    expect(_toastBottom(tester), lifted);
    await tester.pumpWidget(_app(_page(tabBar: false)));
    await _expectMove(tester, lifted, _height - osBottom - CloudySpace.s6);
  });

  testWidgets('a tab bar page leaving the tree moves the toast down to its '
      'own offset', (tester) async {
    sizeWindow(tester);
    await tester.pumpWidget(_app(_page(tabBar: true)));
    await tester.pumpAndSettle();
    await _show(tester);
    final lifted = _bar(tester).top - CloudySpace.s6;
    expect(_toastBottom(tester), lifted);
    await tester.pumpWidget(
      _app(const SizedBox.expand(key: ValueKey('other'))),
    );
    expect(find.byType(CloudyScaffold), findsNothing);
    await _expectMove(tester, lifted, _height - osBottom - CloudySpace.s6);
  });

  // A bar arriving under a shown toast lifts it over time, never in one
  // frame (no visible hard cut), while the bar keeps every tap under the
  // rising toast.
  testWidgets('a tab bar page under a LayoutBuilder lifts the toast over its '
      'bar over time', (tester) async {
    sizeWindow(tester);
    Widget home({required bool tabBar}) =>
        LayoutBuilder(builder: (context, _) => _page(tabBar: tabBar));
    await tester.pumpWidget(_app(home(tabBar: false)));
    await tester.pumpAndSettle();
    await _show(tester);
    const low = _height - osBottom - CloudySpace.s6;
    expect(_toastBottom(tester), low);
    await tester.pumpWidget(_app(home(tabBar: true)));
    expect(tester.takeException(), isNull);
    final lifted = _bar(tester).top - CloudySpace.s6;
    // The frame the bar arrives the toast has not jumped.
    expect(_toastBottom(tester), greaterThan(lifted));
    final samples = <double>[_toastBottom(tester)];
    for (var i = 0; i < 60 && samples.last != lifted; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      samples.add(_toastBottom(tester));
    }
    expect(samples.last, lifted, reason: 'it settles over the bar: $samples');
    final total = low - lifted;
    for (var i = 1; i < samples.length; i++) {
      final step = samples[i - 1] - samples[i];
      // The default test platform is Android, where the rise rides the M3
      // spring: it may overshoot its rest by a little and settle back.
      expect(
        step,
        greaterThanOrEqualTo(-0.02 * total),
        reason: 'rises, a spring settle aside: $samples',
      );
      expect(step, lessThanOrEqualTo(total / 3), reason: 'frame $i: $samples');
    }
  });

  testWidgets('the bar keeps its taps under a toast still rising over it', (
    tester,
  ) async {
    sizeWindow(tester);
    final picked = <int>[];
    Widget home({required bool tabBar}) => CloudyScaffold(
      tabBar: tabBar
          ? CloudyTabBar(
              items: tabItems,
              selectedIndex: 0,
              onSelected: picked.add,
            )
          : null,
      body: const SizedBox.expand(key: ValueKey('page')),
    );
    await tester.pumpWidget(_app(home(tabBar: false)));
    await tester.pumpAndSettle();
    await _show(tester);
    await tester.pumpWidget(_app(home(tabBar: true)));
    await tester.pump(const Duration(milliseconds: 16));
    final toast = tester.getRect(find.byType(CloudyToast));
    final bar = _bar(tester);
    final files = tester.getCenter(find.text('Files'));
    // A spot inside both the bar and the rising toast.
    // 6px in: the bar's top 3px hold no item's hit area even with no toast.
    final spot = Offset(files.dx, math.max(bar.top, toast.top) + 6);
    expect(
      toast.contains(spot) && bar.contains(spot),
      isTrue,
      reason: 'the toast still overlaps the bar: toast $toast, bar $bar',
    );
    await tester.tapAt(spot);
    await tester.pumpAndSettle();
    expect(picked, [2]);
  });

  testWidgets('a push over the tab bar page keeps the toast clear of the bar '
      'while it still shows, then moves it down', (tester) async {
    sizeWindow(tester);
    await tester.pumpWidget(
      MaterialApp(
        // The iOS page transition slides the covered page, bar and all,
        // across the screen for 500ms.
        theme: buildCloudyTheme().copyWith(platform: TargetPlatform.iOS),
        builder: (context, child) => CloudyToastStack(child: child!),
        home: _page(tabBar: true),
      ),
    );
    await tester.pumpAndSettle();
    await _show(tester);
    final lifted = _bar(tester).top - CloudySpace.s6;
    Navigator.of(tester.element(find.byKey(const ValueKey('page')))).push(
      MaterialPageRoute<void>(
        builder: (_) => const ColoredBox(color: Color(0xFF000000)),
      ),
    );
    final bar = find.byType(CloudyTabBar, skipOffstage: false);
    var seen = 0;
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      if (bar.evaluate().isEmpty) break;
      final rect = tester.getRect(bar);
      if (rect.right <= 0) break;
      seen++;
      expect(_toastBottom(tester), lifted, reason: 'frame $i, bar at $rect');
    }
    expect(seen, greaterThan(10), reason: 'the push plays over many frames');
    await tester.pumpAndSettle();
    expect(_toastBottom(tester), _height - osBottom - CloudySpace.s6);
  });

  testWidgets('a bar shrinking over several frames bends the descent each '
      'frame, on the clock its first frame started', (tester) async {
    sizeWindow(tester);
    var scale = 1.6;
    late StateSetter rescale;
    await tester.pumpWidget(
      MaterialApp(
        // The web's cubic over a fixed token, so the descent's end is known.
        theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
        builder: (context, child) => CloudyToastStack(
          child: StatefulBuilder(
            builder: (context, setState) {
              rescale = setState;
              return MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              );
            },
          ),
        ),
        home: _page(tabBar: true),
      ),
    );
    await tester.pumpAndSettle();
    await _show(tester);
    final start = _bar(tester).top;
    rescale(() => scale = 1.0);
    final bars = <double>[];
    final toasts = <double>[];
    for (var i = 0; i < 24; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      bars.add(_bar(tester).top);
      toasts.add(_toastBottom(tester));
    }
    expect(bars[3], greaterThan(bars[1]), reason: 'the bar shrinks: $bars');
    for (var i = 2; i < 5; i++) {
      expect(
        toasts[i],
        greaterThan(toasts[i - 1]),
        reason: 'frame $i moves down: $toasts',
      );
    }
    // The bar's first move starts a `near` descent (its first step is under
    // 12px); a restart per frame would end it near after the bar's last.
    final moved = bars.indexWhere((top) => top != start);
    final rest = bars.last - CloudySpace.s6;
    final settled = toasts.indexWhere((bottom) => bottom == rest);
    expect(
      settled - moved,
      lessThanOrEqualTo((CloudyMotion.near.inMilliseconds / 16).ceil() + 1),
      reason: 'bar moved at frame $moved, toast settled at $settled: $toasts',
    );
  });

  testWidgets(
    'a kept-alive PageView tab bar page scrolled away lifts nothing',
    (tester) async {
      sizeWindow(tester);
      final pages = PageController();
      addTearDown(pages.dispose);
      await tester.pumpWidget(
        _app(
          PageView(
            controller: pages,
            children: [
              _KeptAlive(child: _page(tabBar: true)),
              const CloudyScaffold(
                body: SizedBox.expand(key: ValueKey('shown')),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      pages.jumpToPage(1);
      await tester.pumpAndSettle();
      expect(find.byType(CloudyTabBar, skipOffstage: false), findsOneWidget);
      CloudyToast.show(
        tester.element(find.byKey(const ValueKey('shown'))),
        title: 'Busy',
        message: 'Switching account.',
      );
      await tester.pumpAndSettle();
      expect(_toastBottom(tester), _height - osBottom - CloudySpace.s6);
    },
  );

  testWidgets('a tab bar page under an Offstage lifts nothing', (tester) async {
    sizeWindow(tester);
    await tester.pumpWidget(
      _app(
        Stack(
          children: [
            Offstage(child: _page(tabBar: true)),
            const CloudyScaffold(body: SizedBox.expand(key: ValueKey('shown'))),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(CloudyTabBar, skipOffstage: false), findsOneWidget);
    CloudyToast.show(
      tester.element(find.byKey(const ValueKey('shown'))),
      title: 'Busy',
      message: 'Switching account.',
    );
    await tester.pumpAndSettle();
    expect(_toastBottom(tester), _height - osBottom - CloudySpace.s6);
  });
}

class _KeptAlive extends StatefulWidget {
  /// Constructs the page.
  // ignore: unnecessary_type_name_in_constructor
  const _KeptAlive({required this.child});

  final Widget child;

  @override
  State<_KeptAlive> createState() => _KeptAliveState();
}

class _KeptAliveState extends State<_KeptAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
