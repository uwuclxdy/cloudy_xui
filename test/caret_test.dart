// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// Caret: no change of mood jumps, a finger that pulls holds him, he is glad of
// news alone, he costs a frame nothing but his own box and no frame at all
// where nobody sees him or he rests, an app turns him off, and a screen reader
// never hears of him.
//
// ignore_for_file: unnecessary_type_name_in_constructor
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/caret_figure.dart';
import 'package:cloudy_xui/src/caret_pose.dart';
import 'package:cloudy_xui/src/mark_drawing.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/drawn_frames.dart';

/// A mark as `CloudyStateMark` asks for it, with a plain one of its own.
class _Mark extends StatelessWidget {
  const _Mark(this.state, {this.stale = false});

  final CloudyMarkState state;
  final bool stale;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 20,
    child:
        CloudyMarkDrawing.maybeOf(context)?.mark
            ?.call(context, state, 20, stale: stale) ??
        const Text('plain'),
  );
}

Widget _app(Widget child, {bool still = false}) => CloudyThemeBuilder(
  brightness: Brightness.dark,
  builder: (context, theme) => MaterialApp(
    theme: theme,
    builder: (context, app) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: still),
      child: CloudyMascot(marks: true, child: app!),
    ),
    home: Scaffold(body: child),
  ),
);

Future<void> _frames(WidgetTester tester, int count) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

/// What [frames] build, lay out and paint, and how often one of him is
/// painted. The framework reports a paint only of what lies in a layer, never
/// of the layer's own box, so his are read off his layer.
Future<({int builds, int layouts, int paints, int his})> _cost(
  WidgetTester tester,
  int frames,
) async {
  var (builds, layouts, paints, his) = (0, 0, 0, 0);
  final print = debugPrint;
  List<Layer?> pictures() => [
    for (final one in tester.renderObjectList<CloudyRenderCaret>(
      find.byType(CloudyCaretFigure, skipOffstage: false),
    ))
      one.debugLayer?.firstChild,
  ];
  debugOnRebuildDirtyWidget = (_, _) => builds++;
  debugOnProfilePaint = (_) => paints++;
  debugPrintLayouts = true;
  debugPrint = (message, {wrapWidth}) => layouts++;
  try {
    for (var i = 0; i < frames; i++) {
      final before = pictures();
      await tester.pump(const Duration(milliseconds: 16));
      for (final (i, picture) in pictures().indexed) {
        if (!identical(picture, before[i])) his++;
      }
    }
  } finally {
    debugOnRebuildDirtyWidget = null;
    debugOnProfilePaint = null;
    debugPrintLayouts = false;
    debugPrint = print;
  }
  return (builds: builds, layouts: layouts, paints: paints, his: his);
}

// Whether anything asks for a frame while one at work reads a whole line.
Future<bool> _asksForFrames(WidgetTester tester) async =>
    (await drawnIn(tester, 3200)).isNotEmpty;

void main() {
  group('his pose', () {
    // The fastest part, the lid, does its whole way in no less than 25 ms at
    // its steepest: `max(72 / 1000 * x² / 2 * e^-x)` = 0.0195 a millisecond.
    const steepest = 0.0195;

    test('goes on through a change half way into another', () {
      // From one mood into the next, each part's way at most.
      double span(CloudyCaretPart part) => switch (part) {
        CloudyCaretPart.x => 4,
        CloudyCaretPart.y || CloudyCaretPart.lateY => 8,
        CloudyCaretPart.tilt || CloudyCaretPart.lateTilt => 26,
        CloudyCaretPart.leftEar || CloudyCaretPart.rightEar => 90,
        _ => 1.3,
      };
      const moods = CloudyCaretMood.values;
      final jumps = <String>[];
      for (final over in moods) {
        for (final to in moods) {
          final from = moods[(2 * over.index + to.index + 1) % moods.length];
          // Another place in the loops each time.
          final start = 40000.0 + 97 * (over.index * 9 + to.index);
          final story = CloudyCaretStory(from, who: 9 * over.index + to.index)
            ..at(start)
            ..feel(over, start + 1);
          if (to.index.isEven) story.goRound(start + 40);
          var last = story.at(start + 80);
          for (var ms = 81; ms < 400; ms++) {
            if (ms == 90) story.feel(to, start + 90);
            final now = story.at(start + ms);
            for (final part in CloudyCaretPart.values) {
              if ((now[part] - last[part]).abs() > steepest * span(part)) {
                jumps.add('$part, $from to $over to $to, $ms ms in');
              }
            }
            last = now;
          }
        }
      }
      expect(jumps, isEmpty);
    });

    test('comes to rest from going round, whenever the answer comes', () {
      // A whole round is where he began.
      double far(double a, double b) {
        final way = (a - b).abs();
        return way > 0.5 ? 1 - way : way;
      }

      final wrong = <String>[];
      for (var after = 0; after < 2000; after += 31) {
        final came = 1000.0 + after;
        final story = CloudyCaretStory.held(1)..load(1000);
        var last = story.at(came - 1).turn;
        story.feel(
          after.isEven ? CloudyCaretMood.done : CloudyCaretMood.stopped,
          came,
          beams: after.isEven,
        );
        for (var ms = 0; ms < 700; ms++) {
          final turn = story.at(came + ms).turn;
          // A whole round in no less than 200 ms.
          if (far(turn, last) > 0.005) wrong.add('$after: jumps at $ms');
          last = turn;
        }
        if (far(last, 0) > 1e-9) wrong.add('$after: stands at $last');
      }
      expect(wrong, isEmpty);
      // While nothing answers he goes on, once in 850 ms.
      final story = CloudyCaretStory.held(1)..load(0);
      for (var ms = 60000.0; ms < 61000; ms += 85) {
        expect(
          far(story.at(ms + 85).turn, story.at(ms).turn),
          moreOrLessEquals(0.1),
        );
      }
    });

    test('is glad only of what is done before his eyes, and only shortly', () {
      double smile(CloudyCaretStory story, double at) =>
          story.at(at)[CloudyCaretPart.rightSmile];
      Matcher near(double value) => moreOrLessEquals(value, epsilon: 0.001);

      for (final before in [CloudyCaretMood.working, CloudyCaretMood.unread]) {
        final story = CloudyCaretStory(before)..feel(CloudyCaretMood.done, 0);
        expect(smile(story, 900), near(1), reason: '$before');
        expect(smile(story, 1500), near(0), reason: '$before');
      }
      // Done long ago, and done long ago but only now known again.
      expect(smile(CloudyCaretStory(CloudyCaretMood.done), 900), near(0));
      final back = CloudyCaretStory(CloudyCaretMood.done, stale: true)
        ..feel(CloudyCaretMood.done, 0);
      expect(smile(back, 300), near(0));
      expect(smile(back, 900), near(0));
    });

    // The armed pose and the plainest one, by hand.
    const armed = {
      CloudyCaretPart.x: 48.8,
      CloudyCaretPart.y: 58.2,
      CloudyCaretPart.tilt: -10.35,
      CloudyCaretPart.leftEar: -6.16,
      CloudyCaretPart.leftLength: 1.1,
      CloudyCaretPart.chevron: 1.055,
      CloudyCaretPart.cursorWidth: 1.12,
      CloudyCaretPart.cursorHeight: 1.056,
      CloudyCaretPart.lid: 1.0,
      CloudyCaretPart.amber: 0.0,
    };
    const plain = {
      CloudyCaretPart.x: 50.0,
      CloudyCaretPart.y: 57.0,
      CloudyCaretPart.tilt: 0.0,
      CloudyCaretPart.leftEar: 0.0,
      CloudyCaretPart.leftLength: 1.0,
      CloudyCaretPart.chevron: 1.0,
      CloudyCaretPart.cursorWidth: 1.0,
      CloudyCaretPart.cursorHeight: 1.0,
      CloudyCaretPart.lid: 1.0,
      CloudyCaretPart.amber: 0.0,
    };

    void expectPulled(CloudyCaretPose pose, double share, {String? reason}) {
      for (final part in armed.keys) {
        expect(
          pose[part],
          moreOrLessEquals(
            plain[part]! + (armed[part]! - plain[part]!) * share,
            epsilon: 0.001,
          ),
          reason: '$part $reason',
        );
      }
    }

    test('is where the finger puts it in the same frame', () {
      // The finger goes down, stands, goes up and down again. A quintic step
      // is 0.103515625 a quarter of the way, half of it in the middle.
      final story = CloudyCaretStory.held(0);
      var now = 1000.0;
      for (final (pulled, share) in [
        (0.25, 0.103515625),
        (0.5, 0.5),
        (0.5, 0.5),
        (0.75, 0.896484375),
        (0.25, 0.103515625),
        (0.0, 0.0),
        (0.5, 0.5),
        (1.0, 1.0),
        (1.4, 1.0),
      ]) {
        story.hold(pulled, now += 16);
        expectPulled(story.at(now), share, reason: 'at $pulled');
      }
    });

    test('goes on from the finger when it lets go', () {
      final story = CloudyCaretStory.held(0)
        ..hold(1, 1000)
        ..feel(CloudyCaretMood.working, 2000);
      expectPulled(story.at(2000), 1, reason: 'as it lets go');
      // The tilt starts 25 ms later, from rest.
      expect(
        story.at(2026)[CloudyCaretPart.tilt],
        moreOrLessEquals(-10.35, epsilon: 0.01),
      );
    });
  });

  group('a frame', () {
    Widget list({ScrollController? controller, bool stale = false}) => ListView(
      controller: controller,
      scrollCacheExtent: const ScrollCacheExtent.pixels(2000),
      children: [
        for (var i = 0; i < 12; i++)
          SizedBox(
            height: 88,
            child: Row(
              children: [
                _Mark(CloudyMarkState.working, stale: stale),
                Text('Session $i'),
              ],
            ),
          ),
      ],
    );

    testWidgets('of twelve at work paints each in sight and nothing else', (
      tester,
    ) async {
      await tester.pumpWidget(_app(list()));
      await _frames(tester, 2);
      final cost = await _cost(tester, 30);
      expect((cost.builds, cost.layouts, cost.paints), (0, 0, 0));
      // 600 high, 88 a row: seven in sight, in every second frame at most.
      expect(cost.his % 7, 0);
      expect(cost.his, inInclusiveRange(7 * 7, 7 * 15));
    });

    testWidgets('of a fling costs what it costs without him', (tester) async {
      Future<({int builds, int layouts, int paints, int his})> fling({
        required bool small,
      }) async {
        await tester.pumpWidget(
          _app(
            CloudyMascot(
              key: UniqueKey(),
              small: small,
              marks: true,
              child: list(),
            ),
          ),
        );
        await _frames(tester, 2);
        await tester.fling(find.byType(ListView), const Offset(0, -200), 2000);
        return await _cost(tester, 20);
      }

      final without = await fling(small: false);
      final cost = await fling(small: true);
      expect(cost.his, greaterThan(6 * 6));
      expect((cost.builds, cost.layouts), (without.builds, without.layouts));
    });

    testWidgets('is asked for only while someone sees him move', (
      tester,
    ) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      Widget page({bool stale = false}) => ListView(
        controller: controller,
        scrollCacheExtent: const ScrollCacheExtent.pixels(5000),
        children: [
          _Mark(CloudyMarkState.working, stale: stale),
          const SizedBox(height: 3000),
        ],
      );
      await tester.pumpWidget(_app(page()));
      await _frames(tester, 3);
      expect(await _asksForFrames(tester), isTrue);

      // Scrolled away, though still built.
      controller.jumpTo(1000);
      // The move he had planned is the last thing heard of him.
      await drawnIn(tester, 3200);
      expect(find.byType(CloudyCaretFigure, skipOffstage: false), findsOne);
      expect(await _asksForFrames(tester), isFalse);
      controller.jumpTo(0);
      await _frames(tester, 3);
      expect(await _asksForFrames(tester), isTrue);

      // Under another page.
      final navigator = tester.state<NavigatorState>(find.byType(Navigator))
        ..push<void>(
          PageRouteBuilder(
            transitionDuration: Duration.zero,
            pageBuilder: (_, _, _) => const Scaffold(),
          ),
        ).ignore();
      await drawnIn(tester, 3200);
      expect(await _asksForFrames(tester), isFalse);
      navigator.pop();
      await _frames(tester, 3);
      expect(await _asksForFrames(tester), isTrue);

      // Not from now: he settles into his grey and stands.
      await tester.pumpWidget(_app(page(stale: true)));
      await tester.pump(const Duration(seconds: 3));
      await _frames(tester, 2);
      expect(await _asksForFrames(tester), isFalse);

      // Reduced motion: the pictures cross over, then he stands.
      await tester.pumpWidget(_app(page(), still: true));
      await tester.pump(const Duration(seconds: 1));
      await _frames(tester, 2);
      expect(await _asksForFrames(tester), isFalse);
    });

    // How many of the next [seconds] had a frame of his.
    Future<int> lively(WidgetTester tester, int seconds) async {
      // The frame that is asked for already.
      await tester.pump();
      return (await drawnIn(tester, seconds * 1000, hz: 1)).length;
    }

    testWidgets('of an old state comes now and then, and only in sight', (
      tester,
    ) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _app(
          ListView(
            controller: controller,
            scrollCacheExtent: const ScrollCacheExtent.pixels(5000),
            children: const [
              _Mark(CloudyMarkState.done),
              SizedBox(height: 3000),
            ],
          ),
        ),
      );
      expect(await lively(tester, 60), inInclusiveRange(5, 40));

      controller.jumpTo(1000);
      // The move he had planned is the last thing heard of him.
      await drawnIn(tester, 10000);
      expect(await lively(tester, 60), 0);

      controller.jumpTo(0);
      expect(await lively(tester, 60), greaterThan(5));

      tester
          .state<NavigatorState>(find.byType(Navigator))
          .push<void>(
            PageRouteBuilder(
              transitionDuration: Duration.zero,
              pageBuilder: (_, _, _) => const Scaffold(),
            ),
          )
          .ignore();
      await drawnIn(tester, 10000);
      expect(await lively(tester, 60), 0);
    });

    testWidgets('of one that rests comes only with a change', (tester) async {
      Widget account(String name, {bool still = false}) =>
          _app(CloudyCaret(rests: true, turns: name), still: still);
      await tester.pumpWidget(account('one'));
      expect(await lively(tester, 60), 0);

      await tester.pumpWidget(account('two'));
      await tester.pump(const Duration(milliseconds: 350));
      final him = tester.renderObject<CloudyRenderCaret>(
        find.byType(CloudyCaretFigure),
      );
      expect(him.shown!.turn, moreOrLessEquals(0.5, epsilon: 0.05));
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(milliseconds: 16));
      expect(await lively(tester, 60), 0);
    });

    testWidgets('is never asked for under reduced motion', (tester) async {
      final pull = ValueNotifier(const CloudyPull(CloudyPullPhase.running, 1));
      addTearDown(pull.dispose);
      await tester.pumpWidget(
        _app(
          still: true,
          Column(
            children: [
              for (final mood in CloudyCaretMood.values)
                CloudyCaret(mood: mood),
              CloudyCaretFigure.pulled(pull: pull, size: 24),
            ],
          ),
        ),
      );
      expect(await lively(tester, 60), 0);
    });
  });

  testWidgets('a finger that stood still for long lets go without a jump', (
    tester,
  ) async {
    final pull = ValueNotifier(const CloudyPull(CloudyPullPhase.pulling, 0));
    addTearDown(pull.dispose);
    await tester.pumpWidget(
      _app(CloudyCaretFigure.pulled(pull: pull, size: 24)),
    );
    pull.value = const CloudyPull(CloudyPullPhase.armed, 1);
    await _frames(tester, 200);
    expect(await _asksForFrames(tester), isFalse);
    double tilt() => tester
        .renderObject<CloudyRenderCaret>(find.byType(CloudyCaretFigure))
        .shown![CloudyCaretPart.tilt];
    expect(tilt(), moreOrLessEquals(-10.35, epsilon: 0.001));
    await tester.pump(const Duration(seconds: 5));
    pull.value = const CloudyPull(CloudyPullPhase.running, 1);
    await tester.pump(const Duration(milliseconds: 16));
    expect(tilt(), moreOrLessEquals(-10.35, epsilon: 0.001));
    await _frames(tester, 40);
    expect(tilt(), greaterThan(0));
  });

  testWidgets('a row opened while he changes goes on with it in its page', (
    tester,
  ) async {
    final state = ValueNotifier(CloudyMarkState.working);
    addTearDown(state.dispose);
    final mark = CloudyHero(
      tag: 'mark',
      child: ValueListenableBuilder(
        valueListenable: state,
        builder: (_, state, _) => _Mark(state),
      ),
    );
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => CloudyBlockRow.pressable(
            id: 'row',
            semanticLabel: 'row',
            onPressed: () => Navigator.of(context)
                .push(
                  CloudyPageRoute<void>(
                    from: 'row',
                    builder: (_) => Align(child: mark),
                  ),
                )
                .ignore(),
            child: mark,
          ),
        ),
      ),
    );
    await _frames(tester, 30);
    state.value = CloudyMarkState.done;
    await _frames(tester, 3);

    // The newest of him that has been painted: the row's, then the page's.
    double smile() => tester
        .renderObjectList<CloudyRenderCaret>(
          find.byType(CloudyCaretFigure, skipOffstage: false),
        )
        .map((one) => one.shown)
        .nonNulls
        .last[CloudyCaretPart.leftSmile];
    var last = smile();
    expect(last, inExclusiveRange(0.05, 0.6));
    await tester.tap(find.byType(CloudyBlockRow));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      // At its steepest, 32 / e a second: 0.19 in 16 ms.
      expect(smile() - last, inInclusiveRange(0, 0.19), reason: 'frame $i');
      last = smile();
    }
    expect(
      find.byType(CloudyCaretFigure, skipOffstage: false),
      findsNWidgets(2),
    );
    expect(last, moreOrLessEquals(1, epsilon: 0.001));
  });

  testWidgets('an app turns him off while it runs', (tester) async {
    Widget app({required bool small}) => _app(
      CloudyMascot(
        small: small,
        marks: true,
        child: const Column(
          children: [
            _Mark(CloudyMarkState.working),
            CloudyCaret(fallback: Text('own')),
          ],
        ),
      ),
    );
    await tester.pumpWidget(app(small: true));
    expect(find.byType(CloudyCaretFigure), findsNWidgets(2));
    expect(find.text('own'), findsNothing);
    await tester.pumpWidget(app(small: false));
    await _frames(tester, 60);
    expect(find.byType(CloudyCaretFigure), findsNothing);
    expect(find.text('plain'), findsOne);
    expect(find.text('own'), findsOne);
    expect(await _asksForFrames(tester), isFalse);
  });

  testWidgets('a screen reader hears the state and never the cat', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        CloudyMascot(
          big: (_, _, _) => const Text('cat'),
          child: const Column(
            children: [
              CloudyCaret(
                mood: CloudyCaretMood.waiting,
                semanticLabel: 'Needs you',
              ),
              CloudyCaret(mood: CloudyCaretMood.working),
              CloudyBigCaret(size: 40, semanticLabel: 'Nothing here'),
              CloudyBigCaret(size: 40),
            ],
          ),
        ),
      ),
    );
    expect(
      [
        for (final node in tester.semantics.simulatedAccessibilityTraversal())
          if (node.label.isNotEmpty) node.label,
      ],
      ['Needs you', 'Nothing here'],
    );
    handle.dispose();
  });
}
