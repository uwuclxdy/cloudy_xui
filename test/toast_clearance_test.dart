// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// What the toasts stand over: the block at the bottom the person sees, on
// whatever page and under whatever covers it, never one that is out of sight.
// What moves by itself carries them, what changes at once they glide after,
// and the block keeps every touch.
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/bar_item.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/bar_samples.dart';
import 'helpers/glass_native.dart';

/// `sizeWindow`'s default window height.
const double _height = 844;

/// Where a toast stands with no block under it: 10 over the safe area.
const double _floor = _height - osBottom - 10;

const ValueKey<String> _body = ValueKey('body');

Widget _app(
  Widget home, {
  Widget Function(Widget)? wrap,
  ThemeData? theme,
  bool still = false,
}) => MaterialApp(
  theme: theme ?? buildCloudyTheme(),
  builder: (context, child) => CloudyToastStack(
    child: MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: still),
      child: wrap?.call(child!) ?? child!,
    ),
  ),
  home: home,
);

Widget _tabs({
  bool bar = true,
  ValueChanged<int>? onSelected,
  Key body = _body,
}) => barPage(
  tabBar: bar
      ? CloudyTabBar(
          items: tabItems,
          selectedIndex: 0,
          onSelected: onSelected ?? (_) {},
        )
      : null,
  body: SizedBox.expand(key: body),
);

Widget _screen(Widget foot) => CloudyScreen(
  body: (context, padding) => const SizedBox.expand(key: _body),
  foot: foot,
);

/// A push that is there at once.
Route<void> _cover(Widget page) => PageRouteBuilder<void>(
  transitionDuration: Duration.zero,
  reverseTransitionDuration: Duration.zero,
  pageBuilder: (_, _, _) => page,
);

BuildContext _context(WidgetTester tester) => tester.element(find.byKey(_body));

VoidCallback _show(BuildContext context) =>
    CloudyToast.show(context, title: 'Busy');

double _bottom(WidgetTester tester) =>
    tester.getRect(find.byType(CloudyToast)).bottom;

double _over(WidgetTester tester, Finder block) =>
    tester.getRect(block).top - 10;

/// Pumps [frames] and gives where the toast stood in each.
Future<List<double>> _watch(WidgetTester tester, [int frames = 40]) async => [
  _bottom(tester),
  for (var i = 0; i < frames; i++)
    await tester
        .pump(const Duration(milliseconds: 16))
        .then((_) => _bottom(tester)),
];

/// Checks that the toast went from where it was to [to] and never hopped.
void _expectGlide(List<double> stood, double to) {
  final way = (stood.first - to).abs();
  expect(way, greaterThan(4), reason: 'it had to move');
  expect(stood.last, closeTo(to, 0.2));
  for (var i = 1; i < stood.length; i++) {
    final step = (stood[i] - stood[i - 1]).abs();
    expect(step, lessThan(way / 4), reason: 'frame $i: $stood');
  }
}

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  final box = CloudyComposerController();
  Widget typing() => CloudyComposer(controller: box, onSend: () {});
  final bar = find.byType(CloudyTabBar);
  final typed = find.byType(CloudyComposer);
  final foot = find.byType(CloudyFoot);

  // What it stands over; null for nothing.
  final places = <String, (Finder?, Widget Function())>{
    'the tabs of a page': (bar, () => _app(_tabs())),
    'the tabs over a strip under the navigator': (
      bar,
      () => _app(
        _tabs(),
        wrap: (app) => Column(
          children: [
            Expanded(child: app),
            const SizedBox(height: 64),
          ],
        ),
      ),
    ),
    'the tabs in a safe area': (
      bar,
      () => _app(_tabs(), wrap: (app) => SafeArea(child: app)),
    ),
    'the foot of a page': (
      foot,
      () => _app(
        _screen(
          CloudyFoot(
            children: [
              typing(),
              CloudyTabBar(
                items: tabItems,
                selectedIndex: 0,
                onSelected: (_) {},
              ),
            ],
          ),
        ),
      ),
    ),
    'a row over the typing box': (
      find.byKey(const ValueKey('row')),
      () => _app(
        _screen(
          CloudyFoot(
            children: [
              const SizedBox(key: ValueKey('row'), height: 40),
              typing(),
            ],
          ),
        ),
      ),
    ),
    'a typing box alone': (typed, () => _app(_screen(typing()))),
    'nothing': (null, () => _app(_tabs(bar: false))),
    'nothing: the tabs are on another tab': (
      null,
      () => _app(
        IndexedStack(
          index: 1,
          children: [
            _tabs(body: const ValueKey('other')),
            _tabs(bar: false),
          ],
        ),
      ),
    ),
    'nothing: the foot is empty': (
      null,
      () => _app(_screen(const SizedBox(width: double.infinity))),
    ),
    'nothing: the tabs are offstage': (
      null,
      () => _app(
        Stack(
          children: [
            Offstage(child: _tabs(body: const ValueKey('other'))),
            _tabs(bar: false),
          ],
        ),
      ),
    ),
  };
  for (final MapEntry(key: name, value: (under, app)) in places.entries) {
    testWidgets('it stands 10 over $name', (tester) async {
      sizeWindow(tester);
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      _show(_context(tester));
      await tester.pumpAndSettle();
      expect(_bottom(tester), under == null ? _floor : _over(tester, under));
    });
  }

  testWidgets('tabs under a page that covers them, or scrolled away, count no '
      'more; under a dialog of another package they do', (tester) async {
    sizeWindow(tester);
    // The inner navigator's page knows nothing of the one over both.
    await tester.pumpWidget(
      _app(Navigator(onGenerateRoute: (_) => _cover(_tabs()))),
    );
    await tester.pumpAndSettle();
    _show(_context(tester));
    await tester.pumpAndSettle();
    final over = _over(tester, bar);
    final root = Navigator.of(_context(tester), rootNavigator: true);
    showDialog<void>(
      context: _context(tester),
      builder: (_) => const Dialog(child: SizedBox(height: 100)),
    ).ignore();
    await tester.pump(const Duration(milliseconds: 500));
    expect(_bottom(tester), over);
    root.pop();
    await tester.pump(const Duration(milliseconds: 500));
    root.push(_cover(const SizedBox.expand())).ignore();
    await tester.pumpAndSettle();
    expect(_bottom(tester), _floor);
    root.pop();
    await tester.pumpAndSettle();
    expect(_bottom(tester), over);

    await tester.pumpWidget(const SizedBox());
    final pages = PageController();
    addTearDown(pages.dispose);
    await tester.pumpWidget(
      _app(
        PageView(
          controller: pages,
          children: [
            _KeptAlive(child: _tabs(body: const ValueKey('first'))),
            _tabs(bar: false),
          ],
        ),
      ),
    );
    pages.jumpToPage(1);
    await tester.pumpAndSettle();
    expect(find.byType(CloudyTabBar, skipOffstage: false), findsOneWidget);
    _show(_context(tester));
    await tester.pumpAndSettle();
    expect(_bottom(tester), _floor);
  });

  testWidgets("iOS 26+: it stands over what Apple's tab bar says it takes", (
    tester,
  ) async {
    sizeWindow(tester);
    final native = GlassNative(tester)..install();
    await tester.runAsync(
      () => cloudyBarGlyphs([for (final item in tabItems) item.icon]),
    );
    await tester.pumpWidget(_app(_tabs()));
    await tester.pumpAndSettle();
    await native.barEvent('cloudy_xui/tabbar', 'extent', {'extent': 83.0});
    await tester.pumpAndSettle();
    _show(_context(tester));
    await tester.pumpAndSettle();
    expect(_bottom(tester), _height - 83 - 10);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('the tabs keep their touches while a toast comes out from behind '
      'them or glides up over them', (tester) async {
    sizeWindow(tester);
    final picked = <int>[];
    Widget page({required bool bar}) =>
        _app(_tabs(bar: bar, onSelected: picked.add));
    await tester.pumpWidget(page(bar: true));
    await tester.pumpAndSettle();
    final drop = _show(_context(tester));
    Offset spot() {
      final toast = tester.getRect(find.byType(CloudyToast));
      final tabs = tester.getRect(bar);
      final at = Offset(
        tester.getCenter(find.text('Inbox')).dx,
        math.max(tabs.top, toast.top) + 6,
      );
      expect(toast.contains(at) && tabs.contains(at), isTrue);
      return at;
    }

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    await tester.tapAt(spot());
    drop();
    await tester.pumpAndSettle();
    await tester.pumpWidget(page(bar: false));
    await tester.pumpAndSettle();
    _show(_context(tester));
    await tester.pumpAndSettle();
    await tester.pumpWidget(page(bar: true));
    await tester.pump(const Duration(milliseconds: 16));
    await tester.tapAt(spot());
    await tester.pumpAndSettle();
    expect(picked, [1, 1]);
  });

  testWidgets('another block under it: it glides over, on from where it stands '
      'when that turns round; at once under reduced motion', (tester) async {
    sizeWindow(tester);
    await tester.pumpWidget(_app(_tabs()));
    await tester.pumpAndSettle();
    _show(_context(tester));
    await tester.pumpAndSettle();
    final over = _over(tester, bar);
    final pages = Navigator.of(_context(tester));
    // Unanimated: the tabs are gone, and back, from one picture to the next.
    pages.push(_cover(const SizedBox.expand())).ignore();
    await tester.pump();
    _expectGlide(await _watch(tester), _floor);
    pages.pop();
    await tester.pump();
    final up = await _watch(tester, 5);
    expect(up.last, inExclusiveRange(over, _floor));
    pages.push(_cover(const SizedBox.expand())).ignore();
    await tester.pump();
    final down = await _watch(tester);
    // It still goes up for a moment at the speed it had.
    expect((down[1] - down[0]).abs(), lessThan(20));
    expect(down.last, closeTo(_floor, 0.2));
    pages.pop();
    await tester.pumpAndSettle();

    await tester.pumpWidget(_app(_tabs(), still: true));
    await tester.pumpAndSettle();
    pages.push(_cover(const SizedBox.expand())).ignore();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(_bottom(tester), _floor);
  });

  testWidgets('tabs that grow at once: it glides after them', (tester) async {
    sizeWindow(tester);
    Widget page(double scale) => _app(
      _tabs(),
      wrap: (app) => Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: app,
        ),
      ),
    );
    await tester.pumpWidget(page(1));
    await tester.pumpAndSettle();
    _show(_context(tester));
    await tester.pumpAndSettle();
    await tester.pumpWidget(page(1.6));
    _expectGlide(await _watch(tester), _over(tester, bar));
  });

  // The block of a page on its way is far from its place: at its start in the
  // row it grows out of, or under the screen.
  for (final (name, route) in <(String, Route<void> Function(Widget))>[
    (
      'out of a row',
      (page) => CloudyPageRoute<void>(from: 'row', builder: (_) => page),
    ),
    (
      'up from below',
      (page) => PageRouteBuilder<void>(
        pageBuilder: (_, _, _) => page,
        transitionsBuilder: (_, animation, _, child) => SlideTransition(
          position: animation.drive(
            Tween(begin: const Offset(0, 1), end: Offset.zero),
          ),
          child: child,
        ),
      ),
    ),
  ]) {
    testWidgets('a page that opens $name: it glides at once to where the block '
        'of that page will stand, and back with it', (tester) async {
      sizeWindow(tester);
      await tester.pumpWidget(
        _app(
          CloudyScreen(
            body: (context, padding) => ListView(
              key: _body,
              padding: padding,
              children: [
                CloudyPressable(
                  id: 'row',
                  onPressed: () {},
                  semanticLabel: 'Row',
                  child: const SizedBox(height: 60),
                ),
              ],
            ),
            foot: CloudyTabBar(
              items: tabItems,
              selectedIndex: 0,
              onSelected: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      _show(_context(tester));
      await tester.pumpAndSettle();
      final before = _bottom(tester);
      final pages = Navigator.of(_context(tester));
      pages
          .push(
            route(
              CloudyScreen(
                body: (context, padding) => const SizedBox.expand(),
                foot: CloudyFoot(
                  children: [const SizedBox(height: 90), typing()],
                ),
              ),
            ),
          )
          .ignore();
      await tester.pump();
      final open = await _watch(tester);
      final over = _over(tester, foot);
      _expectGlide(open, over);
      // Most of the way in the time that a glide takes, however long the page.
      expect((open[12] - before) / (over - before), greaterThan(0.75));
      pages.pop();
      await tester.pump();
      _expectGlide(await _watch(tester), before);
    });
  }

  testWidgets('a page without tabs that slides over some: it stays clear of '
      'them while they are seen', (tester) async {
    sizeWindow(tester);
    await tester.pumpWidget(
      // Apple's move slides the covered page, tabs and all, for 500 ms.
      _app(
        _tabs(),
        theme: buildCloudyTheme().copyWith(platform: TargetPlatform.iOS),
      ),
    );
    await tester.pumpAndSettle();
    _show(_context(tester));
    await tester.pumpAndSettle();
    final over = _over(tester, bar);
    Navigator.of(_context(tester))
        .push(
          MaterialPageRoute<void>(
            builder: (_) => const ColoredBox(color: Color(0xFF000000)),
          ),
        )
        .ignore();
    await tester.pump();
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(_bottom(tester), over, reason: 'frame $i');
    }
    await tester.pumpAndSettle();
    expect(_bottom(tester), _floor);
  });

  testWidgets(
    'a typing box carries it, whatever moves the box: the keyboard or '
    'its own growing',
    (tester) async {
      sizeWindow(tester);
      await tester.pumpWidget(_app(_screen(typing())));
      await tester.pumpAndSettle();
      _show(_context(tester));
      await tester.pumpAndSettle();
      var highest = _height;
      Future<void> frame(String when) async {
        await tester.pump(const Duration(milliseconds: 16));
        expect(
          _bottom(tester),
          moreOrLessEquals(_over(tester, typed), epsilon: 0.01),
          reason: when,
        );
        highest = math.min(highest, _bottom(tester));
      }

      await tester.tap(find.byType(EditableText));
      for (var keyboard = 0.0; keyboard <= 300; keyboard += 20) {
        tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
        await frame('keyboard at $keyboard');
      }
      box.text.text = 'one\ntwo\nthree\nfour';
      for (var i = 0; i < 30; i++) {
        await frame('frame $i of its growing');
      }
      expect(highest, lessThan(_height - 300 - 100));
      for (var keyboard = 300.0; keyboard >= 0; keyboard -= 20) {
        tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
        await frame('keyboard back at $keyboard');
      }
      box.text.clear();
    },
  );

  testWidgets('a foot that folds a row of its own away carries it', (
    tester,
  ) async {
    sizeWindow(tester);
    Widget page({required bool row}) => _app(
      _screen(
        CloudyFoot(
          children: [
            if (row) const SizedBox(height: 60),
            CloudyTabBar(items: tabItems, selectedIndex: 0, onSelected: (_) {}),
          ],
        ),
      ),
    );
    await tester.pumpWidget(page(row: true));
    await tester.pumpAndSettle();
    _show(_context(tester));
    await tester.pumpAndSettle();
    final before = _bottom(tester);
    await tester.pumpWidget(page(row: false));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(_bottom(tester), moreOrLessEquals(_over(tester, foot)));
    }
    expect(_bottom(tester), greaterThan(before + 55));
  });

  testWidgets('the keyboard carries it on any page, and never lets it down '
      'first', (tester) async {
    sizeWindow(tester);
    const field = SizedBox(key: ValueKey('field'), height: 52);
    for (final page in [const SizedBox.expand(key: _body), _screen(field)]) {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_app(page));
      _show(_context(tester));
      await tester.pumpAndSettle();
      final lies = _height - _bottom(tester);
      for (var keyboard = 0.0; keyboard <= 300; keyboard += 12) {
        // Android takes the safe area back as the keyboard covers it.
        tester.view
          ..viewInsets = FakeViewPadding(bottom: keyboard)
          ..padding = FakeViewPadding(
            top: osTop,
            bottom: math.max(0, osBottom - keyboard),
          );
        await tester.pump(const Duration(milliseconds: 16));
        // It lies on the safe area until the keyboard is over that.
        expect(
          _height - _bottom(tester),
          lies + math.max(0, keyboard - osBottom),
          reason: 'keyboard at $keyboard, $page',
        );
      }
      tester.view
        ..viewInsets = FakeViewPadding.zero
        ..padding = const FakeViewPadding(top: osTop, bottom: osBottom);
    }
  });
}

class _KeptAlive extends StatefulWidget {
  const new({required this.child});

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
