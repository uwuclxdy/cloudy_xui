// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Which lists give at their ends, and what else touches them: what fits, what
// an app or Material keeps, what code moves, what two lists do at once, a
// refresh that goes away, a Mac's refresh, and the corners at a cut in a chat.
import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/flight.dart' show CloudyFlightGround;
import 'package:cloudy_xui/src/list_end.dart' show CloudyEnd;
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/end_lists.dart';
import 'helpers/haptics.dart';

Widget _app(Widget home, {ScrollBehavior? behavior}) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: buildCloudyTheme().copyWith(platform: TargetPlatform.android),
  scrollBehavior: behavior,
  home: home,
);

/// A plain screen holding nothing else.
Widget _screen(Widget body) => CloudyScreen(body: (context, padding) => body);

class _AsOnIPhone extends MaterialScrollBehavior {
  @override
  TargetPlatform getPlatform(BuildContext context) => TargetPlatform.iOS;
}

Matcher _near(double to, [double by = 0.05]) =>
    moreOrLessEquals(to, epsilon: by);

ScrollPosition _under(WidgetTester tester, Key key) => tester
    .state<ScrollableState>(
      find
          .descendant(of: find.byKey(key), matching: find.byType(Scrollable))
          .first,
    )
    .position;

void main() {
  testWidgets("a list that fits gives only as a page's or a sheet's own", (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = phone;
    addTearDown(tester.view.reset);
    final played = recordHaptics(tester);

    // A sheet's own list gives at its foot though it fits.
    await tester.pumpWidget(_app(const Material()));
    unawaited(
      showCloudySheet<void>(
        context: tester.element(find.byType(Material).last),
        builder: (context, scroll) => ListView(
          controller: scroll,
          children: [
            for (var i = 0; i < 4; i++)
              SizedBox(height: 50, key: ValueKey('s$i')),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    final pane = find.byKey(const ValueKey('cloudySheetPane'));
    final grabber = await tester.startGesture(
      Offset(tester.getSize(pane).width / 2, tester.getTopLeft(pane).dy + 12),
    );
    await grabber.moveBy(const Offset(0, -300));
    await tester.pump();
    await grabber.up();
    await tester.pumpAndSettle();
    final sheetList = tester
        .state<ScrollableState>(find.byType(Scrollable).last)
        .position;
    played.clear();
    var hand = await Hand.on(
      tester,
      at: const Offset(196, 700),
      list: sheetList,
    );
    await hand.move(-64);
    expect(outOf(sheetList), _near(awayFor(64, sheetList.viewportDimension)));
    expect(played, [snap]);
    await hand.up();
    await tester.pumpAndSettle();

    // A dialog's short list takes no drag.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_app(const Material()));
    unawaited(
      showCloudyModal<void>(
        context: tester.element(find.byType(Material).last),
        builder: (context) => CloudyModal(
          body: SizedBox(
            width: 300,
            height: 200,
            child: ListView(
              children: [
                for (var i = 0; i < 4; i++)
                  SizedBox(height: 40, key: ValueKey('d$i')),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final dialogList = tester
        .state<ScrollableState>(find.byType(Scrollable).last)
        .position;
    played.clear();
    hand = await Hand.on(
      tester,
      at:
          tester.getTopLeft(find.byKey(const ValueKey('d0'))) +
          const Offset(50, 20),
      list: dialogList,
    );
    await hand.move(100);
    expect(dialogList.pixels, 0);
    expect(played, isEmpty);
    await hand.up();
    await tester.pumpAndSettle();

    // A panel's short list takes no drag.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      _app(
        _screen(
          CloudyBlock(
            children: [
              CloudyRow(
                'Open',
                panel: (_) => SizedBox(
                  width: 260,
                  height: 220,
                  child: ListView(
                    children: [
                      for (var i = 0; i < 4; i++)
                        SizedBox(height: 40, key: ValueKey('p$i')),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    final panelList = tester
        .state<ScrollableState>(find.byType(Scrollable).last)
        .position;
    played.clear();
    hand = await Hand.on(
      tester,
      at:
          tester.getTopLeft(find.byKey(const ValueKey('p1'))) +
          const Offset(40, 10),
      list: panelList,
    );
    await hand.move(100);
    expect(panelList.pixels, 0);
    expect(played, isEmpty);
    await hand.up();
    await tester.pumpAndSettle();

    // A short list one part of a column takes no drag and parts no row.
    const col = ValueKey('col');
    final cells = [
      for (var i = 0; i < 5; i++)
        SizedBox(height: 40, width: 300, key: ValueKey('c$i')),
    ];
    for (final part in [
      ListView(key: col, shrinkWrap: true, children: cells),
      SingleChildScrollView(
        key: col,
        child: Column(children: cells),
      ),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _app(_screen(Column(children: [part, const Text('Below')]))),
      );
      await tester.pumpAndSettle();
      final colList = _under(tester, col);
      final before = tester.getTopLeft(find.byKey(const ValueKey('c0'))).dy;
      played.clear();
      hand = await Hand.on(
        tester,
        at: tester.getCenter(find.byKey(col)),
        list: colList,
      );
      await hand.move(100);
      expect(colList.pixels, 0);
      expect(tester.getTopLeft(find.byKey(const ValueKey('c0'))).dy, before);
      expect(played, isEmpty);
      await hand.up();
      await tester.pumpAndSettle();
    }

    // A short list inside another list takes no drag; one longer than its
    // window gives at its ends.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      _app(
        _screen(
          ListView(
            children: [
              const SizedBox(height: 100),
              SizedBox(
                height: 200,
                child: ListView(
                  key: const ValueKey('inner'),
                  shrinkWrap: true,
                  children: [
                    for (var i = 0; i < 2; i++)
                      SizedBox(height: 40, key: ValueKey('i$i')),
                  ],
                ),
              ),
              SizedBox(
                height: 200,
                child: ListView(
                  key: const ValueKey('long'),
                  children: [
                    for (var i = 0; i < 10; i++) const SizedBox(height: 40),
                  ],
                ),
              ),
              for (var i = 0; i < 20; i++) const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final inner = _under(tester, const ValueKey('inner'));
    played.clear();
    hand = await Hand.on(
      tester,
      at:
          tester.getTopLeft(find.byKey(const ValueKey('i0'))) +
          const Offset(40, 10),
      list: inner,
    );
    await hand.move(100);
    expect(inner.pixels, 0);
    expect(played, isEmpty);
    await hand.up();
    await tester.pumpAndSettle();
    final long = _under(tester, const ValueKey('long'));
    long.jumpTo(long.maxScrollExtent);
    await tester.pump();
    played.clear();
    hand = await Hand.on(
      tester,
      at: tester.getCenter(find.byKey(const ValueKey('long'))),
      list: long,
    );
    await hand.move(-64);
    expect(outOf(long), _near(awayFor(64, 200)));
    expect(played, [snap]);
    await hand.up();
    await tester.pumpAndSettle();

    // Under a fitting list that cannot take the drag, the outer list scrolls.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      _app(
        _screen(
          ListView(
            key: const ValueKey('outer'),
            children: [
              const SizedBox(height: 100),
              SizedBox(
                height: 200,
                child: SingleChildScrollView(
                  key: const ValueKey('view'),
                  child: Column(
                    children: [
                      for (var i = 0; i < 2; i++)
                        SizedBox(height: 40, key: ValueKey('v$i')),
                    ],
                  ),
                ),
              ),
              for (var i = 0; i < 20; i++) const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final outer = _under(tester, const ValueKey('outer'));
    final view = _under(tester, const ValueKey('view'));
    outer.jumpTo(100);
    await tester.pump();
    played.clear();
    hand = await Hand.on(
      tester,
      at:
          tester.getTopLeft(find.byKey(const ValueKey('v0'))) +
          const Offset(40, 10),
      list: view,
    );
    await hand.move(60);
    expect(view.pixels, 0);
    expect(outer.pixels, lessThan(40));
    expect(outer.pixels, greaterThan(0));
    expect(played, isEmpty);
    await hand.up();
    await tester.pumpAndSettle();
  });

  testWidgets("under Material's refresh, material sheet or nested view a list "
      'ends as ever', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = phone;
    addTearDown(tester.view.reset);
    final played = recordHaptics(tester);

    var refreshed = 0;
    await tester.pumpWidget(
      _app(
        _screen(
          RefreshIndicator(
            onRefresh: () async {
              refreshed++;
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                for (var i = 0; i < 40; i++)
                  SizedBox(height: 40, key: ValueKey('r$i')),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final rList = tester
        .state<ScrollableState>(find.byType(Scrollable).last)
        .position;
    played.clear();
    var hand = await Hand.on(
      tester,
      at:
          tester.getTopLeft(find.byKey(const ValueKey('r0'))) +
          const Offset(50, 20),
      list: rList,
    );
    await hand.move(200);
    expect(outOf(rList), 0);
    expect(played, isEmpty);
    await hand.up();
    await tester.pumpAndSettle();
    expect(refreshed, 1);
    expect(played, isEmpty);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      _app(
        _screen(
          DraggableScrollableSheet(
            builder: (context, scroll) => ListView(
              controller: scroll,
              children: [
                for (var i = 0; i < 40; i++) const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final dList =
        tester.state<ScrollableState>(find.byType(Scrollable).last).position
          ..jumpTo(5);
    await tester.pump();
    played.clear();
    hand = await Hand.on(tester, at: const Offset(196, 450), list: dList);
    await hand.move(60);
    expect(dList.pixels, 0);
    expect(played, isEmpty);
    await hand.up();
    await tester.pumpAndSettle();

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      _app(
        _screen(
          NestedScrollView(
            headerSliverBuilder: (context, inner) => [
              const SliverToBoxAdapter(child: SizedBox(height: 200)),
            ],
            body: ListView(
              children: [
                for (var i = 0; i < 60; i++) const SizedBox(height: 50),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final inner = tester
        .stateList<ScrollableState>(find.byType(Scrollable))
        .last
        .position;
    played.clear();
    hand = await Hand.on(tester, at: const Offset(196, 400), list: inner);
    await hand.move(120);
    expect(inner.pixels, 0);
    expect(played, isEmpty);
    await hand.up();
    await tester.pumpAndSettle();
    expect(inner.pixels, 0);
    expect(played, isEmpty);
  });

  testWidgets(
    'physics an app gave by a ScrollBehavior or a ScrollConfiguration '
    'count as its own',
    (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = phone;
      addTearDown(tester.view.reset);
      final played = recordHaptics(tester);
      final bouncing = const ScrollBehavior().copyWith(
        physics: const BouncingScrollPhysics(),
      );
      Future<double> pull(Widget list, {ScrollBehavior? behavior}) async {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(_app(list, behavior: behavior));
        await tester.pumpAndSettle();
        final scroll = tester
            .stateList<ScrollableState>(find.byType(Scrollable))
            .last
            .position;
        played.clear();
        final hand = await Hand.on(
          tester,
          at: const Offset(196, 300),
          list: scroll,
        );
        await hand.move(120, step: 4);
        final pixels = scroll.pixels;
        expect(played, isEmpty);
        await hand.up();
        await tester.pumpAndSettle();
        return pixels;
      }

      ListView rows() => ListView(
        children: [for (var i = 0; i < 40; i++) const SizedBox(height: 40)],
      );
      // Over the page, as the app's ScrollBehavior.
      final control = await pull(rows(), behavior: bouncing);
      expect(control, lessThan(-50));
      expect(control, isNot(_near(-awayFor(120, 852), 3)));
      final over = await pull(_screen(rows()), behavior: bouncing);
      expect(over, _near(control));
      // Above the page, as a ScrollConfiguration.
      final above = await pull(
        ScrollConfiguration(behavior: bouncing, child: _screen(rows())),
      );
      expect(above, _near(control));
      // In the page.
      final inside = await pull(
        _screen(
          Builder(
            builder: (context) => ScrollConfiguration(
              behavior: ScrollConfiguration.of(context)
                  .copyWith(physics: const BouncingScrollPhysics()),
              child: rows(),
            ),
          ),
        ),
      );
      expect(inside, _near(control));
      // An iPhone's, asked for on another phone.
      final apples = await pull(rows(), behavior: _AsOnIPhone());
      expect(apples, lessThan(-50));
      final kept = await pull(_screen(rows()), behavior: _AsOnIPhone());
      expect(kept, _near(apples));
    },
  );

  testWidgets('what code does is no pull: jump, glide and a correction part no '
      'row and tick nothing', (tester) async {
    final played = recordHaptics(tester);
    final page = await showEnds(tester, const EndPage(EndList.long));
    final scroll = scrollOf(tester) as ScrollPositionWithSingleContext;
    double gap(Map<int, Rect> stood) {
      final now = itemsOf(tester);
      if (!now.containsKey(39) || !now.containsKey(38)) return 0;
      return (now[39]!.top - now[38]!.top) - (stood[39]!.top - stood[38]!.top);
    }

    // A jump to an end that is still an estimate.
    scroll.jumpTo(scroll.maxScrollExtent);
    await tester.pump();
    var stood = itemsOf(tester);
    played.clear();
    for (var i = 0; i < 60; i++) {
      await tester.pump(frame);
      expect(gap(stood).abs(), lessThan(0.01), reason: 'jump frame $i');
    }
    expect(played, isEmpty);
    expect(scroll.pixels, _near(scroll.maxScrollExtent));

    // An animation past the end.
    played.clear();
    stood = itemsOf(tester);
    final part = CloudyEnd.of(scroll.context);
    unawaited(
      scroll.animateTo(
        scroll.maxScrollExtent + 90,
        duration: const Duration(milliseconds: 120),
        curve: Curves.linear,
      ),
    );
    for (var i = 0; i < 30; i++) {
      await tester.pump(frame);
      expect(outOf(scroll), 0, reason: 'animate frame $i');
      expect((part.out, part.pulled), (0, 0), reason: 'animate frame $i');
    }
    await tester.pumpAndSettle();
    expect(played, isEmpty);
    expect(scroll.pixels, _near(scroll.maxScrollExtent));

    // A correction past the end.
    played.clear();
    stood = itemsOf(tester);
    scroll.correctBy(100);
    page.change(() => page.view -= 10);
    await tester.pump();
    for (var i = 0; i < 40; i++) {
      await tester.pump(frame);
      expect(gap(stood).abs(), lessThan(0.01), reason: 'correct frame $i');
    }
    await tester.pumpAndSettle();
    expect(played, isEmpty);
    expect(scroll.pixels, _near(scroll.maxScrollExtent));
  });

  testWidgets('two lists at one offset each keep their own', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = phone;
    addTearDown(tester.view.reset);
    final a = ScrollController();
    final b = ScrollController();
    addTearDown(a.dispose);
    addTearDown(b.dispose);
    late StateSetter change;
    var bHigh = 300.0;
    var rowsA = 40;
    await tester.pumpWidget(
      _app(
        _screen(
          StatefulBuilder(
            builder: (context, setState) {
              change = setState;
              return Column(
                children: [
                  SizedBox(
                    height: 300,
                    child: ListView(
                      key: const ValueKey('a'),
                      controller: a,
                      children: [
                        for (var i = 0; i < rowsA; i++)
                          const SizedBox(height: 40),
                      ],
                    ),
                  ),
                  SizedBox(
                    height: bHigh,
                    child: ListView(
                      key: const ValueKey('b'),
                      controller: b,
                      children: [
                        for (var i = 0; i < 80; i++) const SizedBox(height: 40),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // A held pull of A; B at A's place changes its height: B stays.
    a.jumpTo(a.position.maxScrollExtent);
    await tester.pump();
    final hand = await Hand.on(
      tester,
      at: tester.getCenter(find.byKey(const ValueKey('a'))),
      list: a.position,
    );
    await hand.move(-120);
    final outA = outOf(a.position);
    expect(outA, greaterThan(30));
    b.jumpTo(a.position.pixels);
    await tester.pump();
    final bWas = b.position.pixels;
    change(() => bHigh = 250);
    await tester.pump(frame);
    expect(b.position.pixels, _near(bWas, 0.01));
    expect(outOf(b.position), 0);
    expect(outOf(a.position), _near(outA));

    // While B is on its way home, a row comes to A: it fills the room that A's
    // pull has opened, and A stays.
    b.jumpTo(b.position.maxScrollExtent - 60);
    await tester.pump();
    (b.position as ScrollPositionWithSingleContext).goBallistic(2000);
    for (var i = 0; i < 6 && outOf(b.position) == 0; i++) {
      await tester.pump(frame);
    }
    expect(outOf(b.position), greaterThan(0));
    final aWas = a.position.pixels;
    change(() => rowsA++);
    await tester.pump(frame);
    expect(a.position.pixels, _near(aWas, 0.01));
    expect(outOf(a.position), _near(math.max(0, outA - 40)));
    await hand.up();
    await tester.pumpAndSettle();

    // As B comes home, A at B's place changes its height: A stays.
    a.jumpTo(a.position.maxScrollExtent - 60);
    await tester.pump();
    (a.position as ScrollPositionWithSingleContext).goBallistic(2000);
    for (var i = 0; i < 10 && outOf(a.position) == 0; i++) {
      await tester.pump(frame);
    }
    expect(outOf(a.position), greaterThan(0));
    b.jumpTo(a.position.pixels);
    await tester.pump();
    final bPlace = b.position.pixels;
    change(() => bHigh = 200);
    await tester.pump(frame);
    expect(b.position.pixels, _near(bPlace, 0.01));
    expect(outOf(b.position), 0);
    expect(outOf(a.position), greaterThan(0));
    await tester.pumpAndSettle();
  });

  testWidgets(
    'a refresh taken away or given another key leaves the rows shut',
    (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = phone;
      addTearDown(tester.view.reset);
      for (final anotherKey in [false, true]) {
        await tester.pumpWidget(const SizedBox());
        final listKey = GlobalKey();
        late StateSetter change;
        var on = true;
        var k = 0;
        double gap() =>
            tester.getTopLeft(find.text('row 1')).dy -
            tester.getTopLeft(find.text('row 0')).dy;
        await tester.pumpWidget(
          _app(
            _screen(
              StatefulBuilder(
                builder: (context, setState) {
                  change = setState;
                  final list = CloudyGlideList<int>(
                    key: listKey,
                    items: [for (var i = 0; i < 10; i++) i],
                    idOf: (i) => i,
                    builder: (context, i) =>
                        SizedBox(height: 50, child: Text('row $i')),
                  );
                  if (!on) return list;
                  return CloudyPullToRefresh(
                    key: anotherKey ? ValueKey(k) : null,
                    onRefresh: () async => true,
                    child: list,
                  );
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final rest = gap();
        final hand = await Hand.on(
          tester,
          at: const Offset(196, 200),
          list: _under(tester, listKey),
        );
        await hand.move(120);
        expect(gap(), greaterThan(rest + 2));
        if (anotherKey) {
          change(() => k++);
        } else {
          change(() => on = false);
        }
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(gap(), _near(rest), reason: 'anotherKey $anotherKey');
        await hand.up();
        await tester.pumpAndSettle();
      }
    },
  );

  testWidgets('a Mac refresh opens no gaps, an iPhone one does', (
    tester,
  ) async {
    for (final platform in [TargetPlatform.macOS, TargetPlatform.iOS]) {
      await tester.pumpWidget(const SizedBox());
      await showEnds(tester, EndPage(EndList.refresh, platform: platform));
      final stood = itemsOf(tester);
      double gap() {
        final now = itemsOf(tester);
        return now[1]!.top -
            now[0]!.bottom -
            (stood[1]!.top - stood[0]!.bottom);
      }

      final hand = await Hand.on(tester);
      for (var i = 0; i < 16; i++) {
        await hand.move(8);
        if (platform == TargetPlatform.macOS) {
          expect(gap(), 0, reason: 'macOS frame $i');
        }
      }
      final room = itemsOf(tester)[6]!.top - stood[6]!.top;
      if (platform == TargetPlatform.iOS) {
        expect(gap(), _near(gapAt(room), 0.3));
        expect(gap(), greaterThan(5));
      }
      await hand.up();
      await tester.pump(const Duration(seconds: 3));
    }
  });

  testWidgets('joined messages round the corners at a cut their pull opens', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = phone;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(
      _app(
        RepaintBoundary(
          key: key,
          child: _screen(
            Builder(
              builder: (context) => CloudyChatView(
                itemCount: 3,
                idAt: (i) => i,
                padding: MediaQuery.paddingOf(context),
                itemBuilder: (context, i) => CloudyMessage(
                  text: 'Hello number $i',
                  joinsAbove: i > 0,
                  joinsBelow: i < 2,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final grounds = find.byType(CloudyFlightGround);
    Future<int> pixel(double x, double y) async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await tester.runAsync(boundary.toImage);
      final bytes = await tester.runAsync(image!.toByteData);
      return bytes!.getUint32((y.round() * image.width + x.round()) * 4) &
          0xffffff;
    }

    // The grounds are built newest first: the bottom message first.
    final bottom = tester.getRect(grounds.at(0));
    final middle = tester.getRect(grounds.at(1));
    final bg = await pixel(bottom.left - 10, bottom.top + 5);
    final bubble = await pixel(bottom.right - 10, bottom.bottom - 10);
    expect(bg, isNot(bubble));
    // Joined corners are square at rest.
    expect(await pixel(bottom.right - 1, bottom.top + 1), bubble);
    expect(await pixel(middle.right - 1, middle.bottom - 1), bubble);

    final chat = tester
        .stateList<ScrollableState>(find.byType(Scrollable))
        .last
        .position;
    final hand = await Hand.on(tester, at: const Offset(380, 700), list: chat);
    await hand.move(-184);
    await tester.pump(frame);
    final nowBottom = tester.getRect(grounds.at(0));
    final nowMiddle = tester.getRect(grounds.at(1));
    // Both corners at the cut round; the last message's outer one stays square.
    expect(await pixel(nowBottom.right - 1, nowBottom.top + 1), isNot(bubble));
    expect(
      await pixel(nowMiddle.right - 1, nowMiddle.bottom - 1),
      isNot(bubble),
    );
    expect(await pixel(nowBottom.right - 1, nowBottom.bottom - 1), bubble);
    expect(await pixel(nowMiddle.right - 10, nowMiddle.bottom - 10), bubble);
    await hand.up();
    await tester.pumpAndSettle();
    final rested = tester.getRect(grounds.at(0));
    expect(await pixel(rested.right - 1, rested.top + 1), bubble);
  });

  testWidgets("a cut in a chat rounds no further than the message's radius", (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = phone;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(
      _app(
        RepaintBoundary(
          key: key,
          child: _screen(
            Builder(
              builder: (context) => CloudyChatView(
                itemCount: 2,
                idAt: (i) => i,
                padding: MediaQuery.paddingOf(context),
                itemBuilder: (context, i) => CloudyMessage(
                  text: 'Hello number $i',
                  joinsAbove: i > 0,
                  joinsBelow: i < 1,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final grounds = find.byType(CloudyFlightGround);
    Future<({int width, ByteData bytes})> shot() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await tester.runAsync(boundary.toImage);
      final bytes = await tester.runAsync(image!.toByteData);
      return (width: image.width, bytes: bytes!);
    }

    int at(({int width, ByteData bytes}) pic, double x, double y) =>
        pic.bytes.getUint32((y.round() * pic.width + x.round()) * 4) & 0xffffff;

    final still = await shot();
    final bottom = tester.getRect(grounds.at(0));
    final bg = at(still, bottom.left - 10, bottom.top + 5);
    final bubble = at(still, bottom.right - 10, bottom.bottom - 10);
    final chat = tester
        .stateList<ScrollableState>(find.byType(Scrollable))
        .last
        .position;
    final hand = await Hand.on(tester, at: const Offset(380, 300), list: chat);
    await hand.move(20000, step: 1000);
    await tester.pump(frame);
    final gap = gapAt(outOf(chat).abs());
    expect(gap, greaterThan(19.5));
    final now = tester.getRect(grounds.at(0));
    expect(now.top, greaterThan(0));
    expect(now.bottom, lessThan(852));
    final pulled = await shot();
    // The cut area of a corner with radius 18 is (1 - pi/4) * 18^2 ~ 69 px;
    // the whole opening as a radius would be about 90 px.
    int dist(int a, int b) {
      var d = 0;
      for (var i = 0; i < 3; i++) {
        d += (((a >> (8 * i)) & 0xff) - ((b >> (8 * i)) & 0xff)).abs();
      }
      return d;
    }

    var cutPixels = 0;
    for (var x = now.right.round() - 20; x < now.right.round(); x++) {
      for (var y = now.top.round(); y < now.top.round() + 20; y++) {
        final p = at(pulled, x.toDouble(), y.toDouble());
        if (dist(p, bg) < dist(p, bubble)) cutPixels++;
      }
    }
    expect(cutPixels, inInclusiveRange(60, 78));
    await hand.up();
    await tester.pumpAndSettle();
  });
}
