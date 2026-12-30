// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The end of a list: how far a pull brings the content away, how the rows part,
// how all of it goes home, what ticks, and which lists keep an end of their
// own. Those over a second look at every picture of several whole moves, on
// lists that are long enough to have a middle.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/end_lists.dart';
import 'helpers/glide_oracle.dart';
import 'helpers/haptics.dart';

/// Real time goes by: a tick right after another one is not played.
Future<void> _wait(WidgetTester tester) => tester.binding.runAsync(
  () => Future<void>.delayed(const Duration(milliseconds: 45)),
);

Matcher _near(double to, [double by = 0.05]) =>
    moreOrLessEquals(to, epsilon: by);

void main() {
  for (final list in [
    EndList.long,
    EndList.short,
    EndList.tall,
    EndList.chat,
  ]) {
    testWidgets('a pull brings the ${list.name} list away with the finger, and '
        'its rows part from the edge inward', (tester) async {
      final page = await showEnds(tester, EndPage(list));
      final many = list == EndList.tall ? 4 : page.rows.length;
      for (final foot in [true, false]) {
        final scroll = await toEnd(tester, foot: foot);
        final stood = itemsOf(tester);
        final side = foot ? -1.0 : 1.0;
        final hand = await Hand.on(tester);
        var gone = 0.0;
        for (final way in [64.0, 100.0, 184.0]) {
          await hand.move(side * (way - gone));
          gone = way;
          final away = awayFor(way, 610);
          expect(outOf(scroll).abs(), _near(away), reason: '$way');
          for (final MapEntry(key: row, value: now) in itemsOf(
            tester,
          ).entries) {
            final deep = foot ? many - 1 - row : row;
            if (deep > 6) continue;
            final moved = (now.top - stood[row]!.top) * side;
            expect(
              moved,
              _near(away - behindAt(away, deep, many)),
              reason: '$way, foot $foot, row $row',
            );
            expect(now.height, _near(stood[row]!.height));
          }
        }
        await hand.up();
        await tester.pumpAndSettle();
        for (final MapEntry(key: row, value: now) in itemsOf(tester).entries) {
          expect(now.top, _near(stood[row]!.top));
        }
      }
    });
  }

  testWidgets('back goes 1:1, over the edge into the list, and out again from '
      'where it is', (tester) async {
    await showEnds(tester, const EndPage(EndList.long));
    final scroll = await toEnd(tester, foot: true);
    final end = scroll.pixels;
    final hand = await Hand.on(tester);
    await hand.move(-184);
    final back = awayFor(184, 610) - 40;
    await hand.move(40, step: 5);
    expect(scroll.pixels - end, _near(back));
    var way = 0.0;
    while (awayFor(way, 610) < back) {
      way += 0.001;
    }
    await hand.move(-30, step: 5);
    expect(scroll.pixels - end, _near(awayFor(way + 30, 610)));
    await hand.move(scroll.pixels - end + 25, step: 5);
    expect(scroll.pixels, _near(end - 25));
    await hand.up();
    await tester.pumpAndSettle();
  });

  testWidgets('let go, it is home in one move, whatever the speed, and can be '
      'caught and pressed on the way', (tester) async {
    final page = await showEnds(tester, const EndPage(EndList.long));
    final w = math.sqrt(420);
    for (final (pulled, left) in [(100.0, 0.0), (184.0, 9e3), (60.0, -4e3)]) {
      final scroll = await toEnd(tester, foot: true);
      final end = scroll.pixels;
      final hand = await Hand.on(tester);
      await hand.move(-pulled, step: 4);
      final away = scroll.pixels - end;
      (scroll as ScrollPositionWithSingleContext).goBallistic(left);
      final most = ((610 + 36) / 2 - away) * w * math.e;
      final speed = left.clamp(-w * away, most);
      for (var i = 1; i <= 40; i++) {
        await tester.pump(frame);
        final now = scroll.pixels - end;
        // A move that sets out from rest does so a picture later.
        final time = frame * (left == 0 ? i - 1 : i);
        expect(
          now,
          _near(glideFrom(travelSpring, away, 0, speed, time).at, 0.15),
          reason: '$pulled let go at $left, picture $i',
        );
        expect(now, inInclusiveRange(0, (610 + 36) / 2));
      }
      await hand.up();
      await tester.pumpAndSettle();
      expect(scroll.pixels, end);
    }
    final hand = await Hand.on(tester);
    await hand.move(-184);
    await hand.up();
    await pictures(tester, 4);
    page.pressed.clear();
    final lowest = itemsOf(tester)[39]!;
    final again = await tester.startGesture(
      lowest.bottomCenter - const Offset(0, 2),
    );
    final caught = hand.list.pixels;
    await pictures(tester, 10);
    expect(hand.list.pixels, caught);
    await again.up();
    await tester.pumpAndSettle();
    expect(outOf(hand.list), 0);
    expect(page.pressed, [39]);
  });

  // It lays out and scrolls through 600 rows twice.
  testWidgets('a pull and the way home build and lay out no row', (
    tester,
  ) async {
    for (final list in [EndList.long, EndList.chat]) {
      await tester.pumpWidget(const SizedBox());
      final page = await showEnds(tester, EndPage(list, count: 600));
      for (final foot in [true, false]) {
        await toEnd(tester, foot: foot);
        page.work.clear();
        final hand = await Hand.on(tester);
        await hand.move(foot ? -184 : 184);
        await hand.up();
        await pictures(tester, 60);
        expect(page.work, isEmpty, reason: '${list.name}, foot $foot');
      }
    }
  });

  testWidgets(
    'a flick scrolls as ever up to the end and bumps there once, with '
    'a tick in the picture that meets it',
    (tester) async {
      final played = recordHaptics(tester);
      for (final list in [EndList.long, EndList.chat]) {
        await showEnds(tester, EndPage(list));
        final scroll = scrollOf(tester) as ScrollPositionWithSingleContext;
        // It knows how long it is once it has seen every row.
        for (var i = 0; list == EndList.long && i < 9; i++) {
          scroll.jumpTo(math.min(i * 400, scroll.maxScrollExtent));
          await tester.pump();
        }
        await toEnd(tester, foot: true);
        final side = scroll.axisDirection == AxisDirection.down ? 1.0 : -1.0;
        for (final (from, speed) in [
          (60.0, 7e2),
          (250.0, 15e2),
          (600.0, 3e3),
        ]) {
          await _wait(tester);
          played.clear();
          final end = scroll.pixels;
          scroll.jumpTo(end - side * from);
          await tester.pump();
          scroll.goBallistic(side * speed);
          final slide = ClampingScrollSimulation(
            position: scroll.pixels,
            velocity: side * speed,
            tolerance: scroll.physics.toleranceFor(scroll),
          );
          var meets = 0.0;
          while ((end - slide.x(meets)) * side > 0) {
            meets += 1e-5;
          }
          final cap = 32 * math.sqrt(420) * math.e;
          final left = slide.dx(meets).abs();
          final bump = cap * (1 - math.exp(-left / cap));
          for (var i = 0; i < 90; i++) {
            await tester.pump(frame);
            final time = i * 0.016;
            final past = Duration(microseconds: ((time - meets) * 1e6).round());
            final want = time < meets
                ? (slide.x(time) - end) * side
                : glideFrom(travelSpring, 0, 0, bump, past).at;
            final where = '${list.name}, $from at $speed, picture $i';
            expect(
              (scroll.pixels - end) * side,
              _near(want, 0.11),
              reason: where,
            );
            expect(played, time < meets ? isEmpty : [snap], reason: where);
          }
          // From the end itself there is nowhere to go.
          scroll.goBallistic(side * speed);
          await tester.pump(frame);
          expect(scroll.isScrollingNotifier.value, isFalse);
        }
        // One that comes there with next to no speed left is not heard.
        played.clear();
        scroll
          ..jumpTo(scroll.pixels - side * 104.2)
          ..goBallistic(side * 700);
        await tester.pumpAndSettle();
        expect(outOf(scroll), 0);
        expect(played, isEmpty);
      }
    },
  );

  testWidgets('a pull ticks once where it has become half as light, on an '
      'iPhone too, and two ticks never come at once', (tester) async {
    final played = recordHaptics(tester);
    for (final platform in touchPlatforms) {
      for (final reduce in [false, true]) {
        await tester.pumpWidget(const SizedBox());
        await showEnds(
          tester,
          EndPage(EndList.long, platform: platform, reduce: reduce),
        );
        final scroll = await toEnd(tester, foot: true);
        await _wait(tester);
        played.clear();
        final hand = await Hand.on(tester);
        final where = '${platform.name}, reduced $reduce';
        await hand.move(-33, step: 1);
        expect(played, isEmpty, reason: where);
        // What an iPhone keeps of the first pixels is not the list's.
        await hand.move(platform == TargetPlatform.iOS ? -5 : -1, step: 1);
        expect(played, [snap], reason: where);
        for (var i = 0; i < 8; i++) {
          await hand.move(i.isEven ? 1 : -1, step: 1);
        }
        await _wait(tester);
        await hand.move(-60);
        await hand.up();
        await pictures(tester, 60);
        expect(played, [snap], reason: where);
        if (platform == TargetPlatform.iOS) continue;
        expect(outOf(scroll), 0);
        // Whoever else moves the list ends at its end, unheard.
        final wheel = TestPointer(9, PointerDeviceKind.mouse)
          ..hover(const Offset(200, 400));
        await tester.sendEventToBinding(wheel.scroll(const Offset(0, 90)));
        unawaited(
          scroll.animateTo(
            scroll.maxScrollExtent + 90,
            duration: const Duration(milliseconds: 90),
            curve: Curves.linear,
          ),
        );
        await pictures(
          tester,
          12,
          each: () => expect(outOf(scroll), 0, reason: where),
        );
        expect(played, [snap], reason: where);
      }
    }
    // Two lists meet their ends in one picture.
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme().copyWith(platform: TargetPlatform.android),
        home: CloudyScreen(
          body: (context, padding) => Column(
            children: [
              for (var i = 0; i < 2; i++)
                Expanded(
                  child: ListView(
                    children: [
                      for (var i = 0; i < 40; i++) const SizedBox(height: 40),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    await _wait(tester);
    played.clear();
    for (final list in tester.stateList<ScrollableState>(
      find.byType(Scrollable),
    )) {
      (list.position as ScrollPositionWithSingleContext)
        ..jumpTo(100)
        ..goBallistic(-2000);
    }
    await tester.pumpAndSettle();
    expect(played, [snap]);
  });

  testWidgets('under reduced motion the end holds and no row parts', (
    tester,
  ) async {
    for (final list in [EndList.long, EndList.chat, EndList.refresh]) {
      await tester.pumpWidget(const SizedBox());
      await showEnds(tester, EndPage(list, reduce: true));
      for (final foot in [if (list != EndList.refresh) true, false]) {
        final scroll = await toEnd(tester, foot: foot);
        final stood = itemsOf(tester);
        final hand = await Hand.on(tester);
        await hand.move(foot ? -120 : 120);
        expect(outOf(scroll), 0);
        final now = itemsOf(tester);
        final by = now.values.first.top - stood.values.first.top;
        if (list != EndList.refresh) expect(by, 0);
        for (final MapEntry(:key, :value) in stood.entries) {
          expect(now[key]!.top, _near(value.top + by));
        }
        await hand.up();
        await tester.pump(const Duration(seconds: 3));
      }
    }
  });

  testWidgets(
    'what is held keeps its distance, whatever comes, goes or turns',
    (tester) async {
      for (final list in [EndList.long, EndList.chat]) {
        for (final foot in [true, false]) {
          await tester.pumpWidget(const SizedBox());
          final page = await showEnds(tester, EndPage(list));
          final scroll = await toEnd(tester, foot: foot);
          final hand = await Hand.on(tester);
          await hand.move(foot ? -120 : 120);
          final away = outOf(scroll);
          expect(away.abs(), _near(awayFor(120, 610)));
          final before = itemsOf(tester);
          for (final (what, how) in <(String, VoidCallback)>[
            ('comes', () => page.rows.insert(foot ? page.rows.length : 0, 41)),
            ('goes', () => page.rows.removeAt(foot ? page.rows.length - 2 : 1)),
          ]) {
            page.change(how);
            await pictures(tester, 2);
            expect(outOf(scroll), _near(away), reason: '${list.name} $what');
            for (final MapEntry(:key, :value) in itemsOf(tester).entries) {
              if (key == 41 || !before.containsKey(key)) continue;
              // Over one that has gone the rows come down to the next one.
              if (list == EndList.chat && what == 'goes') continue;
              expect(value.top, _near(before[key]!.top), reason: '$key $what');
            }
          }
          page.change(() => page.view -= 200);
          await tester.pump(frame);
          expect(outOf(scroll), _near(away), reason: '${list.name} keyboard');
          page.change(() => page.width = 300);
          await tester.pump(frame);
          expect(outOf(scroll), _near(away), reason: '${list.name} turned');
          await hand.up();
          await tester.pumpAndSettle();
          expect(outOf(scroll), 0);
        }
      }
    },
  );

  testWidgets('a line that comes while a list is on its way home moves none of '
      'what is read', (tester) async {
    late StateSetter change;
    var lines = 40;
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme().copyWith(platform: TargetPlatform.android),
        home: CloudyScreen(
          body: (context, padding) => StatefulBuilder(
            builder: (context, setState) {
              change = setState;
              return ListView(
                controller: scroll,
                children: [
                  for (var i = 0; i < lines; i++) const SizedBox(height: 40),
                ],
              );
            },
          ),
        ),
      ),
    );
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.pump();
    final hand = await Hand.on(tester, list: scroll.position);
    await hand.move(-184);
    expect(outOf(scroll.position), greaterThan(50));
    await hand.up();
    await pictures(tester, 6);
    final was = scroll.offset;
    change(() => lines++);
    await tester.pump(frame);
    expect(scroll.offset, inInclusiveRange(was - 8, was));
    // Nor does the speed it went home at carry it on into the list.
    await tester.pumpAndSettle();
    expect(scroll.offset, inInclusiveRange(was - 8, was));
  });

  testWidgets('a page that comes in the picture in which the window changes '
      'throws nobody past it', (tester) async {
    const strip = 48.0;
    late StateSetter change;
    for (final (glides, held) in [
      (false, true),
      (false, false),
      (true, true),
    ]) {
      var lines = 40;
      var loads = true;
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme().copyWith(platform: TargetPlatform.android),
          home: CloudyScreen(
            body: (context, padding) => StatefulBuilder(
              builder: (context, setState) {
                change = setState;
                Widget row(int i) => SizedBox(key: ValueKey(i), height: 40);
                return Column(
                  children: [
                    Expanded(
                      child: glides
                          ? CloudyGlideList(
                              controller: scroll,
                              items: [for (var i = 0; i < lines; i++) i],
                              idOf: (i) => i,
                              builder: (context, i) => row(i),
                            )
                          : ListView(
                              controller: scroll,
                              children: [
                                for (var i = 0; i < lines; i++) row(i),
                              ],
                            ),
                    ),
                    if (loads) const SizedBox(height: strip),
                  ],
                );
              },
            ),
          ),
        ),
      );
      scroll.jumpTo(scroll.position.maxScrollExtent);
      await tester.pump();
      final hand = await Hand.on(
        tester,
        at: const Offset(380, 300),
        list: scroll.position,
      );
      await hand.move(-120);
      if (!held) {
        await hand.up();
        await pictures(tester, 3);
      }
      final was = scroll.offset;
      change(() {
        lines += 20;
        loads = false;
      });
      await tester.pump(frame);
      final stays = inInclusiveRange(was - strip - 12, was + 1);
      expect(scroll.offset, stays, reason: 'glides $glides, held $held');
      if (held) {
        await hand.rest(8);
        await hand.up();
      }
      await tester.pumpAndSettle();
      expect(scroll.offset, lessThan(was + 1), reason: 'at rest, held $held');
      expect(outOf(scroll.position), 0);
    }
  });

  testWidgets('whatever ends a pull or a bump, the list comes to rest at its '
      'edge with its rows shut', (tester) async {
    recordHaptics(tester);
    const never = NeverScrollableScrollPhysics();
    late StateSetter change;
    ScrollPhysics? own;
    ScrollBehavior? round;
    var view = 600.0;
    var rows = 40;
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    Future<void> show({required bool glides}) async {
      (own, round, view, rows) = (null, null, 600, 40);
      Widget row(int i) =>
          SizedBox(key: ValueKey(i), height: 44.0 + i * 37 % 5 * 12);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme().copyWith(platform: TargetPlatform.android),
          home: StatefulBuilder(
            builder: (context, setState) {
              change = setState;
              return ScrollConfiguration(
                behavior: round ?? const MaterialScrollBehavior(),
                child: CloudyScreen(
                  body: (context, padding) => Align(
                    alignment: Alignment.topLeft,
                    child: SizedBox(
                      height: view,
                      child: CustomScrollView(
                        controller: scroll,
                        physics: own,
                        slivers: [
                          if (glides)
                            CloudyGlideList<int>.sliver(
                              items: [for (var i = 0; i < rows; i++) i],
                              idOf: (i) => i,
                              builder: (context, i) => row(i),
                            )
                          else
                            SliverList.builder(
                              itemCount: rows,
                              itemBuilder: (context, i) => row(i),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      );
      await tester.pump();
    }

    // How long a list of such rows is Flutter guesses until it is through.
    for (final from in [300.0, 500.0, 700.0, 900.0]) {
      await show(glides: false);
      scroll.jumpTo(from);
      await tester.pump();
      await tester.flingFrom(const Offset(196, 300), const Offset(0, 60), 2700);
      await tester.pumpAndSettle(frame);
      expect(scroll.offset, 0, reason: 'flicked from $from');
    }

    // Locked while it loads, as the flick meets the end.
    await show(glides: false);
    scroll.jumpTo(200);
    await tester.pump();
    await tester.flingFrom(const Offset(196, 300), const Offset(0, 60), 4000);
    while (scroll.offset > -5) {
      await tester.pump(frame);
    }
    change(() => own = never);
    await tester.pumpAndSettle(frame);
    expect(scroll.offset, 0);

    // Locked under the finger, by the list itself and by what is round it.
    double gap() =>
        tester.getTopLeft(find.byKey(const ValueKey(1))).dy -
        tester.getBottomLeft(find.byKey(const ValueKey(0))).dy;
    for (final byList in [true, false]) {
      await show(glides: true);
      final shut = gap();
      final hand = await Hand.on(tester, list: scroll.position);
      await hand.move(160);
      expect(gap(), greaterThan(shut + 3));
      change(
        () => byList
            ? own = never
            : round = const MaterialScrollBehavior().copyWith(physics: never),
      );
      await tester.pump(frame);
      await hand.up();
      await tester.pumpAndSettle(frame);
      expect([scroll.offset, gap()], [0, shut], reason: 'by the list: $byList');
    }

    // Sent on past its end by the app while a finger has it.
    await show(glides: true);
    final shut = gap();
    var hand = await Hand.on(tester, list: scroll.position);
    await hand.move(160);
    scroll.animateTo(
      -80,
      duration: const Duration(milliseconds: 200),
      curve: Curves.ease,
    );
    await tester.pumpAndSettle(frame);
    expect([scroll.offset, gap()], [0, shut]);
    await hand.up();

    // Folded shut under the finger, and opened again.
    await show(glides: false);
    hand = await Hand.on(
      tester,
      at: const Offset(200, 20),
      list: scroll.position,
    );
    await hand.move(60);
    change(() => view = 0);
    await tester.pump(frame);
    await hand.move(16);
    await hand.up();
    change(() => view = 600);
    await tester.pumpAndSettle(frame);
    expect(scroll.offset, 0);
    expect(find.byKey(const ValueKey(0)), findsOneWidget);
  });

  testWidgets('a message that comes while the end of the chat is pulled is in '
      'sight once the finger is gone', (tester) async {
    final page = await showEnds(tester, const EndPage(EndList.chat));
    await toEnd(tester, foot: true);
    final hand = await Hand.on(tester);
    await hand.move(-120);
    page.change(() => page.rows.add(41));
    await tester.pump(frame);
    expect(itemsOf(tester)[41]!.bottom, greaterThan(52 + page.view));
    await hand.move(-8);
    await hand.up();
    await tester.pumpAndSettle();
    expect(itemsOf(tester)[41]!.bottom, lessThan(52 + page.view));
  });

  testWidgets('a refresh parts the rows from the top while a finger pulls it, '
      'its first one whole, and shuts them gently', (tester) async {
    final played = recordHaptics(tester);
    for (final platform in touchPlatforms) {
      await tester.pumpWidget(const SizedBox());
      await showEnds(tester, EndPage(EndList.refresh, platform: platform));
      played.clear();
      final stood = itemsOf(tester);
      double gap() {
        final now = itemsOf(tester);
        return now[1]!.top -
            now[0]!.bottom -
            (stood[1]!.top - stood[0]!.bottom);
      }

      // Its window cuts what lies over it.
      void whole() => expect(
        itemsOf(tester)[0]!.top,
        greaterThanOrEqualTo(
          tester.getTopLeft(find.byType(CustomScrollView)).dy,
        ),
      );

      final hand = await Hand.on(tester);
      var was = 0.0;
      for (var i = 0; i < 40; i++) {
        await hand.move(8);
        // A row far in stands where the room has it.
        final room = itemsOf(tester)[6]!.top - stood[6]!.top;
        expect(gap(), _near(gapAt(room), 0.3));
        expect(gap(), greaterThanOrEqualTo(was));
        whole();
        was = gap();
      }
      expect(was, greaterThan(7));
      expect(played, [tick]);
      await hand.up();
      expect(played, [tick, snap]);
      for (var i = 0; i < 100; i++) {
        await tester.pump(frame);
        final now = gap();
        expect(was - now, inInclusiveRange(-1e-9, was * 0.3 + 0.01));
        whole();
        was = now;
      }
      expect(was, _near(0));
      await tester.pump(const Duration(seconds: 3));
      expect(played, [tick, snap]);
    }
  });

  testWidgets('what stands beside the rows in one scroll view goes along, and '
      'nothing lies over another', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = phone;
    addTearDown(tester.view.reset);
    final work = <String>[];
    Widget rows(int from, int to) => SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      sliver: CloudyGlideList<int>.sliver(
        items: [for (var i = from; i < to; i++) i],
        idOf: (i) => i,
        toneOf: (i) => CloudyTone.plain,
        builder: (context, i) => EndItem(i, work: work, child: EndRow(i)),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme().copyWith(platform: TargetPlatform.android),
        home: CloudyScreen(
          body: (context, padding) => CloudyPullToRefresh(
            onRefresh: () async => true,
            child: CustomScrollView(
              slivers: [
                rows(0, 3),
                const SliverToBoxAdapter(
                  child: SizedBox(height: 50, child: Text('Ended')),
                ),
                rows(3, 3),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    double under() =>
        tester.getTopLeft(find.text('Ended')).dy - itemsOf(tester)[2]!.bottom;
    final rests = under();
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
    for (final by in [-184.0, 184.0]) {
      final hand = await Hand.on(
        tester,
        at: const Offset(380, 150),
        list: scroll.position,
      );
      await hand.move(by);
      final now = itemsOf(tester);
      expect(now[1]!.top - now[0]!.bottom, greaterThan(2.9));
      expect(now[2]!.top - now[1]!.bottom, greaterThan(2.9));
      expect(
        under(),
        by < 0 ? _near(rests + gapAt(awayFor(184, 852)), 0.2) : _near(rests),
      );
      await hand.up();
      await tester.pump(const Duration(seconds: 3));
    }
  });

  testWidgets('at the top of its list a finger has the sheet, at its foot the '
      'list gives', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = phone;
    addTearDown(tester.view.reset);
    final played = recordHaptics(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme().copyWith(platform: TargetPlatform.android),
        home: const Material(),
      ),
    );
    unawaited(
      showCloudySheet<void>(
        context: tester.element(find.byType(Material).last),
        builder: (context, scroll) => ListView(
          controller: scroll,
          children: [
            for (var i = 0; i < 40; i++) SizedBox(height: 50, key: ValueKey(i)),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    final list =
        tester.state<ScrollableState>(find.byType(Scrollable).last).position
            as ScrollPositionWithSingleContext;
    double top() =>
        tester.getTopLeft(find.byKey(const ValueKey('cloudySheetPane'))).dy;
    Future<Hand> hand() =>
        Hand.on(tester, at: const Offset(200, 600), list: list);
    final stood = top();
    list.jumpTo(10);
    await tester.pump();
    final down = await hand();
    await down.move(12, step: 12);
    expect([top() - stood, list.pixels], [_near(2), 0]);
    await down.move(48);
    expect([top() - stood, list.pixels], [_near(50), 0]);
    await down.up();
    await tester.pumpAndSettle();
    // A flick's bump at the top goes into the sheet with the finger.
    list
      ..jumpTo(100)
      ..goBallistic(-3000);
    await pictures(tester, 6);
    expect(list.pixels, lessThan(-5));
    await _wait(tester);
    played.clear();
    final again = await hand();
    await again.move(60);
    expect([top() - stood, list.pixels], [_near(60, 20), 0]);
    await again.up();
    await tester.pumpAndSettle();
    expect(played, isEmpty);
    list.jumpTo(list.maxScrollExtent);
    await tester.pump();
    final up = await hand();
    await up.move(-64);
    expect(outOf(list), _near(awayFor(64, list.viewportDimension)));
    await up.up();
    await tester.pumpAndSettle();
  });

  testWidgets('on iOS and macOS an end is the one Apple has', (tester) async {
    for (final platform in [TargetPlatform.iOS, TargetPlatform.macOS]) {
      final ways = <List<double>>[];
      for (final ours in [true, false]) {
        await tester.pumpWidget(const SizedBox());
        final rows = ListView(
          children: [for (var i = 0; i < 60; i++) const SizedBox(height: 40)],
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: buildCloudyTheme().copyWith(platform: platform),
            home: ours ? CloudyScreen(body: (_, _) => rows) : rows,
          ),
        );
        final list =
            tester
                    .state<ScrollableState>(find.byType(Scrollable).first)
                    .position
                as ScrollPositionWithSingleContext;
        final way = <double>[];
        ways.add(way);
        final hand = await Hand.on(tester, list: list);
        void look() => way.add(list.pixels);
        await hand.move(160, each: look);
        await hand.move(-40, each: look);
        await hand.up();
        await pictures(tester, 40, each: look);
        list.goBallistic(6000);
        await pictures(tester, 120, each: look);
      }
      expect(ways.first, ways.last);
      expect(ways.first.first, isNot(0));
    }
  });

  testWidgets('a list that says itself how it ends does so, and a field, code, '
      'a log and what fits in another list end as ever', (tester) async {
    final played = recordHaptics(tester);
    const it = ValueKey('it');
    final words = List.generate(60, (i) => 'Line $i').join('\n');
    final field = TextEditingController(text: words);
    addTearDown(field.dispose);
    List<Widget> cells(int many) => [
      for (var i = 0; i < many; i++) const SizedBox(height: 40, width: 90),
    ];
    // Each with whether its end moves by a rule of its own.
    final lists = <(String, Widget, {bool alone, bool moves})>[
      (
        'clamping',
        ListView(
          key: it,
          physics: const ClampingScrollPhysics(),
          children: cells(40),
        ),
        alone: true,
        moves: false,
      ),
      (
        'bouncing',
        ListView(
          key: it,
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          children: cells(40),
        ),
        alone: true,
        moves: true,
      ),
      (
        'never',
        ListView(
          key: it,
          physics: const NeverScrollableScrollPhysics(),
          children: cells(40),
        ),
        alone: true,
        moves: false,
      ),
      (
        'field',
        CloudyInput(
          key: it,
          controller: field,
          semanticLabel: 'Words',
          variant: CloudyInputVariant.multiline,
          minLines: 4,
          maxLines: 4,
        ),
        alone: false,
        moves: false,
      ),
      ('log', CloudyLogView(key: it, text: words), alone: false, moves: false),
      (
        'code',
        CloudyCodeBlock(key: it, code: 'wide ' * 90, wraps: false),
        alone: false,
        moves: false,
      ),
      (
        'fits',
        SizedBox(
          key: it,
          height: 200,
          child: SingleChildScrollView(child: Column(children: cells(2))),
        ),
        alone: false,
        moves: false,
      ),
      (
        'tabs',
        CloudyTabs(
          key: it,
          tabs: const [CloudyTab('One'), CloudyTab('Two')],
          selectedIndex: 0,
          onSelected: (_) {},
        ),
        alone: false,
        moves: false,
      ),
    ];
    for (final (name, list, :alone, :moves) in lists) {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme().copyWith(platform: TargetPlatform.android),
          home: CloudyScreen(
            body: (context, padding) => alone
                ? list
                : ListView(
                    physics: const NeverScrollableScrollPhysics(),
                    children: [list],
                  ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final at = find.descendant(
        of: find.byKey(it),
        matching: find.byType(Scrollable),
      );
      final scroll = tester.state<ScrollableState>(at.first).position;
      await _wait(tester);
      played.clear();
      final hand = await Hand.on(
        tester,
        at: tester.getCenter(at.first),
        list: scroll,
      );
      await hand.move(120, step: 40);
      expect(scroll.pixels, moves ? lessThan(-30) : 0, reason: name);
      // By the rule that is written down there, not by ours.
      expect(scroll.pixels, isNot(_near(-awayFor(120, 852), 3)), reason: name);
      await hand.up();
      await tester.pumpAndSettle();
      expect(played, isEmpty, reason: name);
    }
  });

  testWidgets('a list the app builds moves as one, sideways too, and one that '
      'goes sideways and fits not at all', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = phone;
    addTearDown(tester.view.reset);
    for (final (axis, many) in [
      (Axis.vertical, 30),
      (Axis.vertical, 2),
      (Axis.horizontal, 30),
      (Axis.horizontal, 2),
    ]) {
      await tester.pumpWidget(const SizedBox());
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme().copyWith(platform: TargetPlatform.android),
          home: CloudyScreen(
            body: (context, padding) => ListView(
              controller: scroll,
              scrollDirection: axis,
              children: [
                for (var i = 0; i < many; i++)
                  SizedBox(
                    width: 100,
                    child: i.isEven
                        ? CloudyBlock(children: [Text('$i'), const Text('b')])
                        : Text('$i'),
                  ),
              ],
            ),
          ),
        ),
      );
      double at(int i) {
        final place = tester.getTopLeft(find.text('$i'));
        return axis == Axis.vertical ? place.dy : place.dx;
      }

      final (first, second) = (at(0), at(1));
      final hand = await Hand.on(
        tester,
        at: const Offset(200, 60),
        list: scroll.position,
      );
      await hand.move(100);
      final fits = axis == Axis.horizontal && many == 2;
      final view = axis == Axis.vertical ? 852.0 : 393.0;
      final away = fits ? 0.0 : awayFor(100, view);
      expect(at(0) - first, _near(away), reason: '${axis.name} $many');
      expect(at(1) - second, _near(away));
      await hand.up();
      await tester.pumpAndSettle();
    }
  });
}
