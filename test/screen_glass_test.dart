// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The phone page under Apple's bars on iOS 26+ (faked): what scrolls runs under
// them, their heights in the body's padding, and nothing jumps as they report,
// come, go or grow. The icons of the system bars, and the report on a body that
// ignores its padding, on every platform.
import 'dart:ui' show SemanticsAction, SemanticsActionEvent;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/bar_item.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/bar_samples.dart';
import 'helpers/glass_native.dart';

final Finder _body = find.byKey(const ValueKey('probeBody'));
final TestVariant<Object?> _iOS = TargetPlatformVariant.only(
  TargetPlatform.iOS,
);

/// The top bar's height, the tab bar's with the home indicator, and the edge
/// kept free beside them.
const double _top = osTop + 54;
const double _tabs = osBottom + 49;
const double _edge = 8;

CloudyTabBar _tabBar() =>
    CloudyTabBar(items: tabItems, selectedIndex: 0, onSelected: (_) {});

Widget _rows(EdgeInsets padding, [ScrollController? scroll]) => ListView(
  controller: scroll,
  padding: padding,
  children: [
    for (var i = 0; i < 40; i++) SizedBox(height: 50, child: Text('row $i')),
  ],
);

double _y(WidgetTester tester, int row) =>
    tester.getRect(find.text('row $row')).top;

const Key _picture = ValueKey('picture');

/// The pixels of what stands under [_picture], 390 to a line.
Future<List<int>> _pixels(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_picture),
  );
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = await image.toByteData();
    image.dispose();
    return data!.buffer.asUint32List();
  });
  return bytes!;
}

Future<GlassNative> _install(WidgetTester tester) async {
  sizeWindow(tester);
  final native = GlassNative(tester)..install();
  await tester.runAsync(
    () => cloudyBarGlyphs([
      CloudyIcons.menu,
      ...tabItems.map((item) => item.icon),
    ]),
  );
  return native;
}

/// A tap on the clock, as iOS sends it.
Future<void> _tapClock(WidgetTester tester) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    SystemChannels.statusBar.name,
    SystemChannels.statusBar.codec.encodeMethodCall(
      const MethodCall('handleScrollToTop'),
    ),
    (_) {},
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  group('the icons of the system bars', () {
    testWidgets('stand out against the theme, a page over a page too', (
      tester,
    ) async {
      sizeWindow(tester);
      for (final theme in Brightness.values) {
        final icons = theme == Brightness.light
            ? Brightness.dark
            : Brightness.light;
        void check() {
          final style = SystemChrome.latestStyle!;
          expect(style.statusBarIconBrightness, icons);
          expect(style.systemNavigationBarIconBrightness, icons);
          // iOS names the ground, not the icons.
          expect(style.statusBarBrightness, theme);
          expect(style.statusBarColor, const Color(0x00000000));
          expect(style.systemNavigationBarColor, const Color(0x00000000));
        }

        await tester.pumpWidget(barApp(barPage(), brightness: theme));
        await tester.pumpAndSettle();
        check();
        Navigator.of(tester.element(_body))
            .push(CloudyPageRoute<void>(builder: (_) => barPage()));
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 40));
          check();
        }
        await tester.pumpAndSettle();
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  group('the body runs under both bars', () {
    for (final (name, wrap) in [
      ('bare', (Widget bar) => bar),
      (
        'wrapped',
        (Widget bar) => Builder(
          builder: (context) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [bar, const SizedBox()],
            ),
          ),
        ),
      ),
    ]) {
      testWidgets('$name, their reported heights in its padding', (
        tester,
      ) async {
        final native = await _install(tester);
        late EdgeInsets padding;
        await tester.pumpWidget(
          barApp(
            CloudyScreen(
              head: wrap(const CloudyTopBar(title: 'Library')),
              body: (context, given) {
                padding = given;
                return probeBody;
              },
              foot: wrap(_tabBar()),
            ),
          ),
        );
        await tester.pumpAndSettle();
        const screen = Rect.fromLTWH(0, 0, 390, 844);
        expect(tester.getRect(_body), screen);
        expect(
          padding,
          const EdgeInsets.fromLTRB(_edge, _top + _edge, _edge, _tabs + _edge),
        );
        expect(
          tester.getRect(find.byType(CloudyTabBar)),
          const Rect.fromLTRB(0, 844 - _tabs, 390, 844),
        );
        await native.barEvent('cloudy_xui/navbar', 'extent', {'extent': 60.0});
        await native.barEvent('cloudy_xui/tabbar', 'extent', {'extent': 90.0});
        await tester.pump();
        expect(tester.getRect(_body), screen);
        expect(padding.top, osTop + 60 + _edge);
        expect(padding.bottom, 90 + _edge);
      }, variant: _iOS);
    }

    testWidgets("a head and a foot of the app's own stand on their ground", (
      tester,
    ) async {
      await _install(tester);
      await tester.pumpWidget(
        barApp(
          CloudyScreen(
            head: const Text('Library'),
            body: (context, padding) => probeBody,
            foot: Column(
              mainAxisSize: MainAxisSize.min,
              children: [const Text('Now playing'), _tabBar()],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final body = tester.getRect(_body);
      expect(body.top, osTop + 52);
      final foot = tester.getRect(find.text('Now playing')).top;
      expect(body.bottom, lessThanOrEqualTo(foot));
    }, variant: _iOS);

    testWidgets('a keyboard comes over the tabs, and the body ends at it', (
      tester,
    ) async {
      await _install(tester);
      final probe = BodyProbe();
      await tester.pumpWidget(barApp(barPage(tabBar: _tabBar(), probe: probe)));
      await tester.pumpAndSettle();
      final tabs = tester.getRect(find.byType(CloudyTabBar));
      for (final up in [40.0, 300.0]) {
        tester.view
          ..viewInsets = FakeViewPadding(bottom: up)
          ..padding = const FakeViewPadding(top: osTop);
        await tester.pump();
        expect(tester.getRect(find.byType(CloudyTabBar)), tabs);
        // The body runs under the tabs until the keyboard passes their top.
        final over = up > _tabs ? up : 0.0;
        expect(tester.getRect(_body).bottom, 844 - over);
        expect(probe.padding!.bottom, up > _tabs ? _edge : _tabs + _edge);
      }
    }, variant: _iOS);

    testWidgets('a page in a page keeps its first and its last row clear of '
        'the outer bars', (tester) async {
      await _install(tester);
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpWidget(
        barApp(
          barPage(
            topBar: const CloudyTopBar(title: 'Library'),
            tabBar: _tabBar(),
            body: CloudyTabPages(
              selectedIndex: 0,
              children: [
                CloudyScreen(body: (_, padding) => _rows(padding, scroll)),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byType(ListView)).top, 0);
      expect(_y(tester, 0), greaterThanOrEqualTo(_top));
      scroll.jumpTo(scroll.position.maxScrollExtent);
      await tester.pump();
      expect(tester.getRect(find.byType(ListView)).bottom, 844);
      expect(
        tester.getRect(find.text('row 39')).bottom,
        lessThanOrEqualTo(844 - _tabs),
      );
    }, variant: _iOS);

    testWidgets("an empty page's button stands clear of the tabs", (
      tester,
    ) async {
      await _install(tester);
      await tester.pumpWidget(
        barApp(
          CloudyScreen(
            head: const CloudyTopBar(title: 'Library'),
            body: (context, padding) => ListView(
              padding: padding,
              children: [
                CloudyEmptyState(
                  title: 'Nothing here',
                  action: SizedBox(
                    key: const ValueKey('action'),
                    height: 40,
                    child: GestureDetector(),
                  ),
                ),
              ],
            ),
            foot: _tabBar(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final low = tester.getRect(find.byKey(const ValueKey('action'))).bottom;
      expect(low, inInclusiveRange(844 - _tabs - 40, 844 - _tabs));
    }, variant: _iOS);
  });

  testWidgets('words under a bar are not seen: a press on what they are about '
      'brings them out from under it, and the next one goes through', (
    tester,
  ) async {
    await _install(tester);
    // The words lie at 50 to 90 then, and the bar down to 101.
    final scroll = ScrollController(initialScrollOffset: 600 + _top + 8 - 50);
    addTearDown(scroll.dispose);
    var allowed = 0;
    const words = ValueKey('words');
    const allow = ValueKey('allow');
    await tester.pumpWidget(
      barApp(
        CloudyScreen(
          head: const CloudyTopBar(title: 'Library'),
          body: (context, padding) => ListView(
            controller: scroll,
            padding: padding,
            children: [
              CloudySeenScope(
                child: Column(
                  children: [
                    const SizedBox(height: 600),
                    const CloudySeenTarget(
                      child: SizedBox(
                        key: words,
                        height: 40,
                        width: double.infinity,
                        child: Text('rm -rf build'),
                      ),
                    ),
                    CloudySeenGate(
                      onPressed: () => allowed++,
                      builder: (context, seen, press) => GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: press,
                        child: const SizedBox(
                          key: allow,
                          height: 40,
                          width: 200,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 2000),
            ],
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    final under = tester.getRect(find.byKey(words));
    expect(under.top, greaterThan(osTop));
    expect(under.bottom, lessThan(_top), reason: 'they start under the bar');
    // What shows of the button.
    await tester.tapAt(
      Offset(195, tester.getRect(find.byKey(allow)).bottom - 5),
    );
    await tester.pumpAndSettle();
    expect(allowed, 0);
    expect(tester.getRect(find.byKey(words)).top, greaterThanOrEqualTo(_top));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tapAt(tester.getCenter(find.byKey(allow)));
    expect(allowed, 1);
  }, variant: _iOS);

  testWidgets('the mark of a pull comes in the room under the bar', (
    tester,
  ) async {
    await _install(tester);
    await tester.pumpWidget(
      RepaintBoundary(
        key: _picture,
        child: barApp(
          CloudyScreen(
            head: const CloudyTopBar(title: 'Library'),
            body: (context, padding) => CloudyPullToRefresh(
              onRefresh: () async => true,
              child: _rows(padding),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final rest = _y(tester, 0);
    final finger = await tester.startGesture(const Offset(200, 300));
    for (var i = 0; i < 12; i++) {
      await finger.moveBy(const Offset(0, 10));
      await tester.pump(const Duration(milliseconds: 16));
    }
    final first = _y(tester, 0);
    expect(first - rest, greaterThan(30));
    final bytes = await _pixels(tester);
    final ground = bytes[(first.round() - 2) * 390 + 2];
    final marked = [
      for (var y = 0; y < first.round(); y++)
        if ([for (var x = 180; x < 210; x++) bytes[y * 390 + x]]
            .any((pixel) => pixel != ground))
          y,
    ];
    expect(marked, isNotEmpty);
    expect(marked.first, greaterThanOrEqualTo(_top));
    await finger.up();
    await tester.pumpAndSettle();
  }, variant: _iOS);

  testWidgets('a scrolled list stays where it is as a bar reports, goes and '
      'comes, and one at its start goes along', (tester) async {
    final native = await _install(tester);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    Widget page({bool bar = true, CloudyScreenNotice? notice}) => barApp(
      CloudyScreen(
        head: bar ? const CloudyTopBar(title: 'Library') : null,
        notice: notice,
        body: (context, padding) => _rows(padding, scroll),
      ),
    );
    await tester.pumpWidget(page());
    await tester.pumpAndSettle();
    Future<void> report(double extent) async {
      await native.barEvent('cloudy_xui/navbar', 'extent', {'extent': extent});
      await tester.pump();
    }

    final rest = _y(tester, 0);
    await report(70);
    expect(_y(tester, 0), rest + 16);
    await report(54);
    expect(_y(tester, 0), rest);

    scroll.jumpTo(500);
    await tester.pump();
    final stood = _y(tester, 14);
    void stays() => expect(_y(tester, 14), closeTo(stood, 0.01));
    await report(70);
    stays();
    await tester.pumpWidget(page(notice: const CloudyScreenNotice('Off')));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      stays();
    }
    await tester.pumpWidget(page(bar: false));
    await tester.pump();
    stays();
    await tester.pumpWidget(page());
    await tester.pump();
    stays();
    await tester.pumpAndSettle();
    stays();
  }, variant: _iOS);

  testWidgets('rows show behind the bar alone; over a meta line and a notice '
      'lies the ground, which comes and goes with the notice', (tester) async {
    await _install(tester);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    Future<void> pump({Widget? meta, CloudyScreenNotice? notice}) =>
        tester.pumpWidget(
          RepaintBoundary(
            key: _picture,
            child: barApp(
              CloudyScreen(
                head: CloudyTopBar(title: 'Library', meta: meta),
                notice: notice,
                body: (context, padding) => ListView(
                  controller: scroll,
                  padding: padding.copyWith(left: 0, right: 0),
                  children: const [
                    ColoredBox(
                      color: Color(0xFFFF0000),
                      child: SizedBox(height: 4000),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
    // How much of the red shows at the lower end of Apple's bar, and whether
    // any does over it.
    Future<(int, bool)> red() async {
      final pixels = await _pixels(tester);
      int at(int y) => pixels[y * 390 + 5] & 0xFF;
      final ground = at(10);
      // One ground for the bar and the line: it has no edge between the two.
      expect(at(_top.round()), greaterThanOrEqualTo(at(_top.round() - 3)));
      return (
        at(_top.round() - 3) - ground,
        [for (var y = 0; y < _top; y++) at(y)].any((red) => red != ground),
      );
    }

    await pump();
    await tester.pumpAndSettle();
    scroll.jumpTo(500);
    await tester.pump();
    final (open, _) = await red();
    expect(open, greaterThan(150));

    await pump(meta: const Text('3 people'));
    await tester.pumpAndSettle();
    expect((await red()).$2, isFalse, reason: 'over a meta line');
    await pump();
    await tester.pumpAndSettle();
    expect((await red()).$1, open);

    final line = find.byType(CloudyScreenNotice);
    // How far under the bar the line has come.
    double room() => tester.getRect(line).bottom - _top;
    Future<List<int>> film() async {
      final shown = <int>[];
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        final (low, any) = await red();
        shown.add(low);
        if (line.evaluate().isNotEmpty && room() >= 16) {
          expect(any, isFalse, reason: 'picture $i, the line ${room()} down');
        }
      }
      return shown;
    }

    await pump(notice: const CloudyScreenNotice('No connection'));
    final coming = await film();
    expect(coming.last, 0);
    expect(coming.any((red) => red > 0 && red < open), isTrue);
    for (var i = 1; i < coming.length; i++) {
      expect(coming[i], lessThanOrEqualTo(coming[i - 1]), reason: '$coming');
    }
    await pump();
    final going = await film();
    expect(going.last, open);
    expect(going.any((red) => red > 0 && red < open), isTrue);
    for (var i = 1; i < going.length; i++) {
      expect(going[i], greaterThanOrEqualTo(going[i - 1]), reason: '$going');
    }
  }, variant: _iOS);

  testWidgets('no press reaches a row through the bar or the notice', (
    tester,
  ) async {
    await _install(tester);
    var pressed = 0;
    await tester.pumpWidget(
      barApp(
        CloudyScreen(
          head: const CloudyTopBar(title: 'Library'),
          notice: const CloudyScreenNotice('No connection'),
          body: (context, padding) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => pressed++,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final low = tester.getRect(find.byType(CloudyScreenNotice)).bottom;
    for (final y in [10.0, _top - 10, low - 1]) {
      await tester.tapAt(Offset(380, y));
      expect(pressed, 0, reason: 'at $y');
    }
    await tester.tapAt(Offset(380, low + 1));
    expect(pressed, 1);
  }, variant: _iOS);

  testWidgets('a screen reader goes from the head over the notice and the rows '
      'to the foot', (tester) async {
    await _install(tester);
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      barApp(
        CloudyScreen(
          head: Semantics(
            label: 'head',
            child: const CloudyTopBar(title: 'Library'),
          ),
          notice: const CloudyScreenNotice('No connection'),
          body: (context, padding) => _rows(padding),
          foot: Semantics(label: 'foot', child: _tabBar()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final heard = [
      for (final node in tester.semantics.simulatedAccessibilityTraversal())
        node.label,
    ].where((label) => label.isNotEmpty).toList();
    expect(heard.first, 'head');
    expect(heard[1], contains('No connection'));
    expect(heard[2], 'row 0');
    expect(heard.last, 'foot');
    handle.dispose();
  }, variant: _iOS);

  testWidgets('a tap on the clock takes the page in sight to its start', (
    tester,
  ) async {
    await _install(tester);
    final (shown, hidden) = (ScrollController(), ScrollController());
    addTearDown(shown.dispose);
    addTearDown(hidden.dispose);
    Widget page(ScrollController scroll) =>
        CloudyScreen(body: (context, padding) => _rows(padding, scroll));
    Widget tabs(int open) => barApp(
      barPage(
        tabBar: _tabBar(),
        body: CloudyTabPages(
          selectedIndex: open,
          children: [page(shown), page(hidden)],
        ),
      ),
    );
    await tester.pumpWidget(tabs(1));
    await tester.pumpAndSettle();
    hidden.jumpTo(300);
    await tester.pumpWidget(tabs(0));
    await tester.pumpAndSettle();
    shown.jumpTo(300);
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      SystemChannels.statusBar.name,
      SystemChannels.statusBar.codec.encodeMethodCall(
        const MethodCall('handleScrollToTop'),
      ),
      (_) {},
    );
    await tester.pumpAndSettle();
    expect(shown.offset, 0);
    // A list out of sight would move once it is in sight again.
    await tester.pumpWidget(tabs(1));
    await tester.pumpAndSettle();
    expect(hidden.offset, 300);
  }, variant: _iOS);

  testWidgets(
    'a page keeps its state as the bar is drawn by the package and is '
    "Apple's again",
    (tester) async {
      await _install(tester);
      CloudyGlassSupport.debugOverride(available: true);
      // A new bar each time, as an app's build makes one.
      Widget page() => barApp(
        CloudyScreen(
          head: CloudyTopBar(key: UniqueKey(), title: 'Library'),
          body: (context, padding) => _rows(padding),
        ),
      );
      await tester.pumpWidget(page());
      await tester.pumpAndSettle();
      final list = tester.state<ScrollableState>(find.byType(Scrollable));
      list.position.jumpTo(500);
      for (final glass in [false, true]) {
        CloudyGlassSupport.debugOverride(available: glass);
        await tester.pumpWidget(page());
        await tester.pumpAndSettle();
        expect(find.byType(UiKitView), glass ? findsOneWidget : findsNothing);
        expect(tester.state(find.byType(Scrollable)), same(list));
      }
    },
    variant: _iOS,
  );

  group('a body that ignores its padding', () {
    Future<List<Object>> reports(WidgetTester tester, Widget page) async {
      sizeWindow(tester);
      final heard = <Object>[];
      final previous = FlutterError.onError;
      FlutterError.onError = (details) => heard.add(details.exception);
      await tester.pumpWidget(barApp(page));
      await tester.pumpAndSettle();
      await tester.drag(
        find.byType(Scrollable).first,
        const Offset(0, -80),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();
      FlutterError.onError = previous;
      return heard;
    }

    const head = CloudyTopBar(title: 'Library');

    testWidgets('is reported once, on every platform', (tester) async {
      final heard = await reports(
        tester,
        CloudyScreen(head: head, body: (_, _) => _rows(EdgeInsets.zero)),
      );
      expect(heard, hasLength(1));
      expect(
        '${heard.single}',
        'The body of a CloudyScreen ignores its padding.\n'
            'On an iPhone with iOS 26+ the top bar would cover the first row '
            'of this list. Give it the padding: '
            'body: (context, padding) => ListView(padding: padding, ...).',
      );
    });

    testWidgets('is reported for words under the whole bar, not below it', (
      tester,
    ) async {
      // On glass the top bar reaches 101: the status bar's 47 and its 54.
      Future<List<Object>> heard(double header) async {
        await _install(tester);
        final errors = <Object>[];
        final previous = FlutterError.onError;
        FlutterError.onError = (details) => errors.add(details.exception);
        await tester.pumpWidget(
          barApp(
            KeyedSubtree(
              key: UniqueKey(),
              child: CloudyScreen(
                head: head,
                body: (_, _) => ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    SizedBox(height: header),
                    const Text('row'),
                    const SizedBox(height: 2000),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        FlutterError.onError = previous;
        return errors;
      }

      final under = await heard(60);
      expect(under, hasLength(1), reason: 'between the clock and the bar');
      expect(
        '${under.single}',
        'The body of a CloudyScreen ignores its padding.\n'
            'The top bar covers the first row of this list. Give it the '
            'padding: body: (context, padding) => ListView(padding: padding, '
            '...).',
      );
      expect(await heard(90), hasLength(1));
      expect(await heard(110), isEmpty);
      expect(await heard(0), hasLength(1));
    }, variant: _iOS);

    for (final (name, page) in [
      (
        'one that takes it',
        CloudyScreen(head: head, body: (_, padding) => _rows(padding)),
      ),
      (
        'one that takes it with a change',
        CloudyScreen(
          head: head,
          body: (_, padding) => _rows(padding.copyWith(left: 0)),
        ),
      ),
      (
        'pages that take it by themselves',
        CloudyScreen(
          head: head,
          body: (_, _) => CloudyTabPages(
            selectedIndex: 0,
            children: [CloudyScreen(body: (_, padding) => _rows(padding))],
          ),
        ),
      ),
      (
        'a picture that goes on under the bar',
        CloudyScreen(
          head: head,
          body: (_, _) => ListView(
            padding: EdgeInsets.zero,
            children: const [
              ColoredBox(
                color: Color(0xFF123456),
                child: SizedBox(height: 300),
              ),
              Text('A title'),
              SizedBox(height: 2000),
            ],
          ),
        ),
      ),
      (
        "a head of the app's own",
        CloudyScreen(
          head: const Text('Library'),
          body: (_, _) => _rows(EdgeInsets.zero),
        ),
      ),
    ]) {
      testWidgets('$name is not', (tester) async {
        expect(await reports(tester, page), isEmpty);
      });
    }
  });

  testWidgets(
    'a tap on the clock moves the vertical list in sight, the one last '
    'scrolled, and no other',
    (tester) async {
      await _install(tester);
      Future<void> fresh(Widget Function(EdgeInsets) body) => tester.pumpWidget(
        barApp(
          KeyedSubtree(
            key: UniqueKey(),
            child: CloudyScreen(
              head: const CloudyTopBar(title: 'Library'),
              body: (context, padding) => body(padding),
            ),
          ),
        ),
      );
      // Two lists under each other: the one scrolled last goes to its start.
      final a = ScrollController();
      final b = ScrollController();
      addTearDown(a.dispose);
      addTearDown(b.dispose);
      await fresh(
        (p) => Column(
          children: [
            Expanded(child: _rows(p, a)),
            Expanded(child: _rows(p, b)),
          ],
        ),
      );
      await tester.pumpAndSettle();
      a.jumpTo(300);
      await tester.pump();
      b.jumpTo(200);
      await tester.pump();
      await _tapClock(tester);
      expect(a.offset, 300);
      expect(b.offset, 0);
      b.jumpTo(150);
      await tester.pump();
      a.jumpTo(250);
      await tester.pump();
      await _tapClock(tester);
      expect(a.offset, 0);
      expect(b.offset, 150);
      // Two lists side by side: the one scrolled last goes to its start.
      final c = ScrollController();
      final d = ScrollController();
      addTearDown(c.dispose);
      addTearDown(d.dispose);
      await fresh(
        (p) => Row(
          children: [
            Expanded(child: _rows(p, c)),
            Expanded(child: _rows(p, d)),
          ],
        ),
      );
      await tester.pumpAndSettle();
      c.jumpTo(300);
      await tester.pump();
      d.jumpTo(200);
      await tester.pump();
      await _tapClock(tester);
      expect(c.offset, 300);
      expect(d.offset, 0);
      // A list that scrolls sideways takes no place: the one that scrolls up
      // and down still goes to its start.
      final v = ScrollController();
      final h = ScrollController();
      addTearDown(v.dispose);
      addTearDown(h.dispose);
      await fresh(
        (p) => Column(
          children: [
            Expanded(child: _rows(p, v)),
            SizedBox(
              height: 60,
              child: ListView(
                controller: h,
                scrollDirection: Axis.horizontal,
                children: [
                  for (var i = 0; i < 20; i++)
                    SizedBox(width: 80, child: Text('chip $i')),
                ],
              ),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      v.jumpTo(300);
      await tester.pump();
      h.jumpTo(10);
      await tester.pump();
      await _tapClock(tester);
      expect(v.offset, 0);
      expect(h.offset, 10);
      // A hidden stack page is no list in sight: the shown one goes, the
      // hidden one stays where it was scrolled to.
      final shown = ScrollController();
      final hidden = ScrollController();
      addTearDown(shown.dispose);
      addTearDown(hidden.dispose);
      await fresh(
        (p) => IndexedStack(children: [_rows(p, shown), _rows(p, hidden)]),
      );
      await tester.pumpAndSettle();
      shown.jumpTo(300);
      await tester.pump();
      hidden.jumpTo(300);
      await tester.pump();
      await _tapClock(tester);
      expect(shown.offset, 0);
      expect(hidden.offset, 300);
      // A chat starts at its end: the tap leaves it where it is.
      final chat = ScrollController();
      addTearDown(chat.dispose);
      await fresh(
        (p) => ListView(
          controller: chat,
          reverse: true,
          padding: p,
          children: [
            for (var i = 0; i < 40; i++)
              SizedBox(height: 50, child: Text('row $i')),
          ],
        ),
      );
      await tester.pumpAndSettle();
      chat.jumpTo(300);
      await tester.pump();
      await _tapClock(tester);
      expect(chat.offset, 300);
    },
    variant: _iOS,
  );

  testWidgets('a tap on the clock moves no list under an open side menu', (
    tester,
  ) async {
    await _install(tester);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final menu = CloudySideMenuController();
    addTearDown(menu.dispose);
    await tester.pumpWidget(
      barApp(
        CloudySideMenu(
          controller: menu,
          menu: const SizedBox(width: 200, child: Text('Menu')),
          child: CloudyScreen(
            head: const CloudyTopBar(title: 'Library'),
            body: (context, padding) => _rows(padding, scroll),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    scroll.jumpTo(300);
    await tester.pump();
    menu.open();
    await tester.pumpAndSettle();
    await _tapClock(tester);
    expect(scroll.offset, 300);
  }, variant: _iOS);

  testWidgets('a tap on the clock moves no list under an open bar menu', (
    tester,
  ) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      barApp(
        CloudyScreen(
          head: CloudyTopBar(
            title: 'Library',
            actions: [
              CloudyBarItem(
                icon: CloudyIcons.more,
                label: 'More',
                menu: [CloudyMenuItem(label: 'Copy', onPressed: () {})],
              ),
            ],
          ),
          body: (context, padding) => _rows(padding, scroll),
        ),
      ),
    );
    await tester.pumpAndSettle();
    scroll.jumpTo(300);
    await tester.pump();
    await tester.tap(
      find
          .byWidgetPredicate(
            (w) => w is CloudyIcon && w.icon == CloudyIcons.more,
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Copy'), findsOneWidget);
    await _tapClock(tester);
    expect(scroll.offset, 300);
  });

  testWidgets('a bar report holds a scrolled list after a sideways list '
      'scrolled last', (tester) async {
    final native = await _install(tester);
    final v = ScrollController();
    final h = ScrollController();
    addTearDown(v.dispose);
    addTearDown(h.dispose);
    await tester.pumpWidget(
      barApp(
        CloudyScreen(
          head: const CloudyTopBar(title: 'Library'),
          body: (context, padding) => Column(
            children: [
              Expanded(child: _rows(padding, v)),
              SizedBox(
                height: 60,
                child: ListView(
                  controller: h,
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (var i = 0; i < 20; i++)
                      SizedBox(width: 80, child: Text('chip $i')),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    v.jumpTo(300);
    await tester.pump();
    h.jumpTo(10);
    await tester.pump();
    final stood = _y(tester, 10);
    await native.barEvent('cloudy_xui/navbar', 'extent', {'extent': 70.0});
    await tester.pump();
    expect(_y(tester, 10), closeTo(stood, 0.01));
  }, variant: _iOS);

  testWidgets('the body is called once as a notice comes and goes, and the '
      'list keeps its place', (tester) async {
    await _install(tester);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    var calls = 0;
    Widget page({CloudyScreenNotice? notice}) => barApp(
      CloudyScreen(
        head: const CloudyTopBar(title: 'Library'),
        notice: notice,
        body: (context, padding) {
          calls++;
          return _rows(padding, scroll);
        },
      ),
    );
    await tester.pumpWidget(page());
    await tester.pumpAndSettle();
    scroll.jumpTo(500);
    await tester.pump();
    final stood = _y(tester, 14);
    calls = 0;
    await tester.pumpWidget(
      page(notice: const CloudyScreenNotice('No connection')),
    );
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(_y(tester, 14), closeTo(stood, 0.01), reason: 'coming, $i');
    }
    expect(calls, 1);
    calls = 0;
    await tester.pumpWidget(page());
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(_y(tester, 14), closeTo(stood, 0.01), reason: 'going, $i');
    }
    expect(calls, 1);
    // A list at its start goes down with the notice.
    await tester.pumpWidget(const SizedBox());
    calls = 0;
    await tester.pumpWidget(page());
    await tester.pumpAndSettle();
    final rest = _y(tester, 0);
    calls = 0;
    await tester.pumpWidget(
      page(notice: const CloudyScreenNotice('No connection')),
    );
    var last = rest;
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      final now = _y(tester, 0);
      expect(now, greaterThanOrEqualTo(last - 0.01), reason: 'frame $i');
      last = now;
    }
    await tester.pumpAndSettle();
    final line = tester.getRect(find.byType(CloudyScreenNotice)).height;
    expect(_y(tester, 0) - rest, closeTo(line, 0.01));
    expect(calls, 1);
  }, variant: _iOS);

  testWidgets('the body is called once as a keyboard rises over the tabs, '
      'and a list keeps its place', (tester) async {
    await _install(tester);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    var calls = 0;
    await tester.pumpWidget(
      barApp(
        CloudyScreen(
          head: const CloudyTopBar(title: 'Library'),
          foot: _tabBar(),
          body: (context, padding) {
            calls++;
            return _rows(padding, scroll);
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    final tabs = tester.getRect(find.byType(CloudyTabBar));
    scroll.jumpTo(300);
    await tester.pump();
    final stood = _y(tester, 10);
    calls = 0;
    for (var up = 8.0; up <= 344; up += 8) {
      tester.view.viewInsets = FakeViewPadding(bottom: up);
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.getRect(find.byType(CloudyTabBar)), tabs);
      expect(_y(tester, 10), closeTo(stood, 0.01), reason: 'at $up');
    }
    expect(calls, 1);
    // At the end of the scroll the last row stands clear of the keyboard.
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.pump();
    expect(
      tester.getRect(find.text('row 39')).bottom,
      lessThanOrEqualTo(844 - 344),
    );
    calls = 0;
    for (var up = 336.0; up >= 0; up -= 8) {
      tester.view.viewInsets = FakeViewPadding(bottom: up);
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(calls, 1);
  }, variant: _iOS);

  group('a list that has not moved since', () {
    // Two lists as the tabs of one page.
    Widget tabs(
      ScrollController scroll, {
      required int open,
      CloudyScreenNotice? notice,
    }) => barApp(
      CloudyScreen(
        head: const CloudyTopBar(title: 'Library'),
        notice: notice,
        foot: _tabBar(),
        body: (context, padding) => CloudyTabPages(
          selectedIndex: open,
          children: [
            _rows(padding, scroll),
            ListView(padding: padding),
          ],
        ),
      ),
    );

    // Scrolls the first tab, opens the other one and comes back.
    Future<void> comeBack(WidgetTester tester, ScrollController scroll) async {
      await tester.pumpWidget(tabs(scroll, open: 0));
      await tester.pumpAndSettle();
      scroll.jumpTo(300);
      await tester.pumpAndSettle();
      for (final open in [1, 0]) {
        await tester.pumpWidget(tabs(scroll, open: open));
        await tester.pumpAndSettle();
      }
    }

    testWidgets('its tab was left and opened again: the clock takes it to its '
        'start', (tester) async {
      await _install(tester);
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await comeBack(tester, scroll);
      expect(scroll.offset, 300);
      await _tapClock(tester);
      expect(scroll.offset, 0);
    }, variant: _iOS);

    testWidgets('its tab was left and opened again: a notice leaves it where '
        'it is', (tester) async {
      await _install(tester);
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await comeBack(tester, scroll);
      final stood = _y(tester, 10);
      const notice = CloudyScreenNotice('No connection');
      await tester.pumpWidget(tabs(scroll, open: 0, notice: notice));
      await tester.pumpAndSettle();
      expect(_y(tester, 10), closeTo(stood, 0.01));
    }, variant: _iOS);

    testWidgets('its page was opened in its middle: a notice leaves it where '
        'it is', (tester) async {
      await _install(tester);
      final scroll = ScrollController(initialScrollOffset: 300);
      addTearDown(scroll.dispose);
      final notice = ValueNotifier<CloudyScreenNotice?>(null);
      addTearDown(notice.dispose);
      await tester.pumpWidget(barApp(barPage()));
      Navigator.of(tester.element(_body)).push(
        CloudyPageRoute<void>(
          builder: (_) => ValueListenableBuilder(
            valueListenable: notice,
            builder: (context, notice, _) => CloudyScreen(
              head: const CloudyTopBar(title: 'Library'),
              notice: notice,
              body: (context, padding) => _rows(padding, scroll),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final stood = _y(tester, 10);
      notice.value = const CloudyScreenNotice('No connection');
      await tester.pumpAndSettle();
      expect(_y(tester, 10), closeTo(stood, 0.01));
    }, variant: _iOS);
  });

  group('what is brought into sight comes to rest clear of the bars', () {
    Widget page(CloudyScreenBody body, {CloudyScreenNotice? notice}) => barApp(
      CloudyScreen(
        head: const CloudyTopBar(title: 'Library'),
        notice: notice,
        foot: _tabBar(),
        body: body,
      ),
    );

    for (final (name, body) in <(String, CloudyScreenBody)>[
      ('a page', (context, padding) => _rows(padding)),
      (
        'a page in a page',
        (context, padding) => CloudyTabPages(
          selectedIndex: 0,
          children: [CloudyScreen(body: (context, padding) => _rows(padding))],
        ),
      ),
      (
        'a chat',
        (context, padding) => ListView(
          reverse: true,
          padding: padding,
          children: [
            for (var i = 39; i >= 0; i--)
              SizedBox(height: 50, child: Text('row $i')),
          ],
        ),
      ),
    ]) {
      testWidgets("a screen reader's next row in $name", (tester) async {
        await _install(tester);
        final reader = tester.ensureSemantics();
        await tester.pumpWidget(
          page(body, notice: const CloudyScreenNotice('No connection')),
        );
        await tester.pumpAndSettle();
        tester
            .state<ScrollableState>(find.byType(Scrollable).last)
            .position
            .jumpTo(600);
        await tester.pumpAndSettle();
        final notice = tester.getRect(find.byType(CloudyScreenNotice));
        expect(notice.top, _top);

        // A reader asks for a row it knows and nobody sees.
        Future<Rect> ask(
          bool Function(Rect) hides, {
          required bool last,
        }) async {
          final hidden = [
            for (var i = 0; i < 40; i++)
              if (find.text('row $i', skipOffstage: false) case final row
                  when row.evaluate().isNotEmpty && hides(tester.getRect(row)))
                row,
          ];
          final row = last ? hidden.last : hidden.first;
          final node = tester.getSemantics(row);
          expect(node.flagsCollection.isHidden, isTrue);
          tester.binding.platformDispatcher.onSemanticsActionEvent!(
            SemanticsActionEvent(
              type: SemanticsAction.showOnScreen,
              viewId: tester.view.viewId,
              nodeId: node.id,
            ),
          );
          await tester.pumpAndSettle();
          return tester.getRect(row);
        }

        final above = await ask(
          (row) => row.bottom <= notice.bottom,
          last: true,
        );
        expect(above.top, closeTo(notice.bottom, 0.01));
        final below = await ask((row) => row.top >= 844 - _tabs, last: false);
        expect(below.bottom, closeTo(844 - _tabs, 0.01));
        reader.dispose();
      }, variant: _iOS);
    }

    for (final (name, height, fromAbove) in [
      ('a block', 120.0, const Rect.fromLTRB(0, 641, 390, 761)),
      (
        'a block higher than the room between the bars',
        700.0,
        const Rect.fromLTRB(0, 101, 390, 801),
      ),
      (
        'a block higher than the page',
        900.0,
        const Rect.fromLTRB(0, 101, 390, 1001),
      ),
    ]) {
      testWidgets('$name an app asks for', (tester) async {
        await _install(tester);
        final scroll = ScrollController();
        addTearDown(scroll.dispose);
        const block = ValueKey('block');
        await tester.pumpWidget(
          page(
            (context, padding) => SingleChildScrollView(
              controller: scroll,
              padding: EdgeInsets.only(
                top: padding.top,
                bottom: padding.bottom,
              ),
              child: Column(
                children: [
                  const SizedBox(height: 2000),
                  SizedBox(key: block, height: height, width: 390),
                  const SizedBox(height: 2000),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        Future<Rect> show(double from) async {
          scroll.jumpTo(from);
          await tester.pump();
          tester.element(find.byKey(block)).findRenderObject()!.showOnScreen();
          await tester.pumpAndSettle();
          return tester.getRect(find.byKey(block));
        }

        expect(await show(0), fromAbove);
        final fromBelow = await show(scroll.position.maxScrollExtent);
        expect(
          fromBelow,
          // Its first line clear of the bar, as long as the screen holds it.
          height <= 844 - _top
              ? Rect.fromLTWH(0, _top, 390, height)
              : Rect.fromLTWH(0, 844 - _tabs - height, 390, height),
        );
      }, variant: _iOS);
    }

    testWidgets('a list under a header that folds with it keeps its place', (
      tester,
    ) async {
      await _install(tester);
      await tester.pumpWidget(
        page(
          (context, padding) => NestedScrollView(
            headerSliverBuilder: (_, _) => const [
              SliverToBoxAdapter(child: SizedBox(height: 300)),
            ],
            body: _rows(padding),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final list = tester
          .state<ScrollableState>(find.byType(Scrollable).last)
          .position;
      await tester.drag(find.byType(NestedScrollView), const Offset(0, -1100));
      await tester.pumpAndSettle();
      final was = list.pixels;
      expect(was, greaterThan(600));

      // The first row that nobody sees.
      final row = [
        for (var i = 0; i < 40; i++)
          if (find.text('row $i', skipOffstage: false) case final row
              when row.evaluate().isNotEmpty && tester.getRect(row).bottom <= 0)
            row,
      ].last;
      tester.renderObject(row).showOnScreen();
      await tester.pumpAndSettle();
      expect(list.pixels, inInclusiveRange(was - 150, was));
    }, variant: _iOS);

    for (final (name, field) in <(String, Widget)>[
      ("the package's own", const CloudyInput(semanticLabel: 'Name')),
      ("Material's", const TextField()),
    ]) {
      testWidgets('the caret of a field, $name, once', (tester) async {
        await _install(tester);
        final scroll = ScrollController();
        addTearDown(scroll.dispose);
        await tester.pumpWidget(
          page(
            (context, padding) => ListView(
              controller: scroll,
              padding: padding,
              children: [
                const SizedBox(height: 300),
                field,
                const SizedBox(height: 2000),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
        final words = find.byType(EditableText);
        await tester.tap(words);
        await tester.pumpAndSettle();
        double caret() {
          final box = tester.state<EditableTextState>(words).renderEditable;
          final at = box.getLocalRectForCaret(const TextPosition(offset: 0));
          return box.localToGlobal(at.topLeft).dy;
        }

        scroll.jumpTo(scroll.offset + caret() - 40);
        await tester.pump();
        for (final text in ['a', 'ab']) {
          tester.testTextInput.enterText(text);
          await tester.pumpAndSettle();
          // The field keeps 20 free round its caret.
          expect(caret(), closeTo(_top + 20, 1), reason: text);
        }
      }, variant: _iOS);
    }
  });

  group('a page that chooses the icons itself', () {
    const own = SystemUiOverlayStyle(
      statusBarColor: Color(0x00000000),
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: Color(0xFF000000),
      systemNavigationBarIconBrightness: Brightness.light,
    );
    void expectsOwn({required bool android}) {
      final style = SystemChrome.latestStyle!;
      expect(style.statusBarIconBrightness, Brightness.light);
      expect(style.statusBarBrightness, Brightness.dark);
      // Only Android takes the navigation bar's colours from a region.
      if (!android) return;
      expect(style.systemNavigationBarColor, const Color(0xFF000000));
      expect(style.systemNavigationBarIconBrightness, Brightness.light);
    }

    Widget page(CloudyTopBar head) => barApp(
      CloudyScreen(
        head: head,
        body: (context, padding) => AnnotatedRegion<SystemUiOverlayStyle>(
          value: own,
          child: _rows(padding),
        ),
      ),
      brightness: Brightness.light,
    );

    testWidgets('from the top of its body, on Android', (tester) async {
      sizeWindow(tester);
      await tester.pumpWidget(page(const CloudyTopBar(title: 'Library')));
      await tester.pumpAndSettle();
      expectsOwn(android: true);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('from the top of its body, on glass with a meta line', (
      tester,
    ) async {
      await _install(tester);
      await tester.pumpWidget(
        page(const CloudyTopBar(title: 'Library', meta: Text('3 people'))),
      );
      await tester.pumpAndSettle();
      expectsOwn(android: false);
    }, variant: _iOS);
  });
}
