// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// What goes on moving by itself, and how many pictures it costs the phone.
// Every frame draws the whole screen anew, so one small part that asks for all
// of them where nobody sees it drains a battery while nothing seems to happen.
import 'dart:io';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/caret_figure.dart';
import 'package:cloudy_xui/src/caret_pose.dart';
import 'package:cloudy_xui/src/endless.dart';
import 'package:cloudy_xui/src/mark_drawing.dart';
import 'package:cloudy_xui/src/plain_marks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/drawn_frames.dart';

/// How an endless part moves: with every picture of the screen, or with those
/// of the slow clock at the most.
enum _Pace { quick, slow }

/// Every part of the package that goes on moving by itself.
final Map<String, (_Pace, Widget Function())> _parts = {
  'Caret at work': (
    _Pace.slow,
    () => const CloudyCaret(mood: CloudyCaretMood.working),
  ),
  'Caret with nothing to do': (_Pace.slow, () => const CloudyCaret()),
  'Caret while something loads': (
    _Pace.quick,
    () => CloudyCaretFigure.pulled(pull: _runs, size: 24),
  ),
  'the plain mark': (
    _Pace.slow,
    () => const SizedBox.square(
      dimension: 20,
      child: CloudyPlainMark(CloudyMarkState.working),
    ),
  ),
  'the light through words': (
    _Pace.slow,
    () => const CloudyLightSweep(active: true, child: Text('Reads the plan')),
  ),
  'the breath of a message on its way for long': (
    _Pace.slow,
    () => const CloudyMessage(
      text: 'On its way',
      state: CloudyMessageState.sending,
    ),
  ),
  'the dots of somebody who types': (
    _Pace.slow,
    () => const CloudyTypingBubble(label: 'Maya is typing'),
  ),
  'the spinner': (_Pace.slow, () => const CloudySpinner()),
  'the line of work without an end in sight': (
    _Pace.quick,
    () => const CloudyProgress.indeterminate(),
  ),
  'a ring that waits': (
    _Pace.quick,
    () => const CloudyRing(
      value: 0,
      variant: CloudyRingVariant.loading,
      size: CloudyRingSize.sm,
      semanticLabel: 'Used',
    ),
  ),
  'the line of a voice': (
    _Pace.quick,
    () => CloudyDictation(
      state: CloudyDictationState.listening,
      level: _level,
      onKeep: () {},
      onDrop: () {},
    ),
  ),
  // Its caret fades quickly, and stands between two fades.
  'the caret of a code': (
    _Pace.slow,
    () => CloudyCodeField(length: 6, semanticLabel: 'Code', focusNode: _focus),
  ),
};

/// What asks for frames past the clock, by its file, with what ends it.
const Map<String, (int, String)> _ends = {
  'arriving_text.dart': (1, 'the words that have come are written'),
  'chat_scroll.dart': (2, 'a scroll comes to rest, a chat has settled'),
  'composer_way.dart': (1, 'the box is open or shut'),
  'edge_strip.dart': (1, 'listens to frames and asks for none'),
  'endless.dart': (1, 'the clock itself'),
  'flight.dart': (1, 'one frame'),
  'glide_sliver.dart': (1, 'every row has arrived'),
  'marks.dart': (1, 'the finger lifts, or the words or the chat end'),
  'menu.dart': (1, 'one frame'),
  'one_line.dart': (1, 'the line has arrived'),
  'opening.dart': (1, 'the page has arrived'),
  'pointer_trail.dart': (1, 'the tail has caught up with a resting pointer'),
  'reduce_motion.dart': (1, 'one frame'),
  'row_content.dart': (1, 'the row has arrived'),
  'secret.dart': (1, 'the dots that come and go have done so'),
  'seen.dart': (4, 'one frame'),
  'side_menu.dart': (1, 'the menu has arrived'),
  'spoken_words.dart': (1, 'the words stand and the voice is quiet'),
  'springs.dart': (1, 'every spring has settled'),
  'toast_places.dart': (1, 'the toasts have caught up with their block'),
};

final ValueNotifier<double> _level = ValueNotifier(0.4);
final ValueNotifier<CloudyPull> _runs = ValueNotifier(
  const CloudyPull(CloudyPullPhase.running, 1),
);
final FocusNode _focus = FocusNode();

/// How often each file under `lib/src` asks for frames by its own means.
Map<String, int> _asking(Map<String, String> sources) {
  final asks = RegExp(
    r'\.repeat\(|\bcreateTicker\b|\bTimer\.periodic\(|ProgressIndicator\(|'
    r'\bscheduleFrameCallback\(|\bscheduleFrame\(|\bscheduleForcedFrame\(',
  );
  return {
    for (final MapEntry(key: file, value: source) in sources.entries)
      if (asks.allMatches(source).length case final count when count > 0)
        file: count,
  };
}

/// The classes that hang on the clock, those between them and it left out.
Set<String> _endless(Map<String, String> sources) {
  final declared = RegExp(
    // What a class is made for, `<T extends ...>`, is not what it is.
    r'^((?:abstract |interface |final |base )*)class (\w+)(?:<[^{]*?>)?([^{]*)\{',
    multiLine: true,
  );
  final all = [
    for (final source in sources.values) ...declared.allMatches(source),
  ];
  final known = {'CloudyEndless'};
  for (var before = 0; before != known.length;) {
    before = known.length;
    for (final one in all) {
      if (known.any((name) => RegExp('\\b$name\\b').hasMatch(one[3]!))) {
        known.add(one[2]!);
      }
    }
  }
  return {
    for (final one in all)
      if (known.contains(one[2]) && !one[1]!.contains('abstract')) one[2]!,
  };
}

Map<String, String> _sources() => {
  for (final file in Directory('lib/src').listSync(recursive: true))
    if (file is File && file.path.endsWith('.dart'))
      file.uri.pathSegments.last: file.readAsStringSync(),
};

final GlobalKey<NavigatorState> _navigator = GlobalKey();

Widget _app(Widget home, {bool still = false}) => CloudyThemeBuilder(
  brightness: Brightness.dark,
  builder: (context, theme) => MaterialApp(
    navigatorKey: _navigator,
    theme: theme,
    builder: (context, app) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: still),
      child: app!,
    ),
    home: Scaffold(body: home),
  ),
);

Future<void> _show(
  WidgetTester tester,
  Widget home, {
  bool still = false,
}) async {
  tester.view
    ..devicePixelRatio = 2.8125
    ..physicalSize = const Size(1080, 2400);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_app(home, still: still));
}

/// The frames of 8 s, once whatever is there has settled. The slowest of them
/// moves once in 7.2 s, so each part takes more than a second to go through
/// all the places.
Future<int> _settled(WidgetTester tester) async {
  await drawnIn(tester, 8000);
  return (await drawnIn(tester, 8000)).length;
}

void main() {
  group('a part that never ends', () {
    // The clocks that parts have been seen to hang on.
    final seen = <String>{};

    for (final MapEntry(key: name, value: (pace, part)) in _parts.entries) {
      testWidgets('asks for no frame unseen: $name', (tester) async {
        final scroll = ScrollController();
        addTearDown(scroll.dispose);
        Widget page(double before) => CustomScrollView(
          controller: scroll,
          slivers: [
            SliverToBoxAdapter(child: SizedBox(height: before)),
            SliverToBoxAdapter(
              child: SizedBox(height: 160, child: Center(child: part())),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 3000)),
          ],
        );

        Future<void> expectMoves() async {
          await drawnIn(tester, 1000);
          final most = pace == _Pace.quick ? 90 : cloudySlowPictures;
          expect(
            await drawnIn(tester, 8000),
            hasLength(inInclusiveRange(1, 8 * most)),
          );
        }

        await _show(tester, page(100));
        _focus.requestFocus();
        await tester.pump();
        await expectMoves();
        seen.addAll([
          for (final one in CloudyEndlessClock.seen) '${one.runtimeType}',
        ]);

        final frames = <String, int>{};
        scroll.jumpTo(1500);
        frames['scrolled out'] = await _settled(tester);
        scroll.jumpTo(0);
        await expectMoves();

        _navigator.currentState!
            .push<void>(
              PageRouteBuilder(
                transitionDuration: Duration.zero,
                pageBuilder: (_, _, _) => const Scaffold(),
              ),
            )
            .ignore();
        frames['under a page'] = await _settled(tester);
        _navigator.currentState!.pop();
        await tester.pump();

        const away = [
          AppLifecycleState.inactive,
          AppLifecycleState.hidden,
          AppLifecycleState.paused,
        ];
        away.forEach(tester.binding.handleAppLifecycleStateChanged);
        frames['in the background'] = await _settled(tester);
        [
          ...away.reversed.skip(1),
          AppLifecycleState.resumed,
        ].forEach(tester.binding.handleAppLifecycleStateChanged);
        await expectMoves();

        await _show(
          tester,
          IndexedStack(children: [const Text('a tab'), part()]),
        );
        frames['in another tab'] = await _settled(tester);
        await _show(tester, page(1100));
        frames['never seen'] = await _settled(tester);
        expect(frames, {
          'scrolled out': 0,
          'under a page': 0,
          'in the background': 0,
          'in another tab': 0,
          'never seen': 0,
        });

        await _show(tester, page(100), still: true);
        final still = await _settled(tester);
        // These fade where they stand. At rest the arc of a ring would tell a
        // level that is not there, and three dots would be no sign of work.
        if (name == 'a ring that waits' || name == 'the spinner') {
          expect(still, inInclusiveRange(1, 8 * cloudySlowPictures));
        } else {
          expect(still, 0, reason: 'under reduced motion');
        }
      });
    }

    test('hangs on the clock and stands among the parts above', () {
      final sources = _sources();
      expect(
        _asking(sources),
        {for (final MapEntry(:key, :value) in _ends.entries) key: value.$1},
        reason:
            'A file asks for frames by its own means. What goes on moving by '
            'itself implements CloudyEndless (lib/src/endless.dart) and joins '
            '_parts; what comes to an end joins _ends with what ends it.',
      );
      expect(
        _endless(sources),
        seen,
        reason: 'Every class that hangs on the clock is mounted by _parts.',
      );
    });
  });

  testWidgets('a control asks for frames while it is busy and for none before '
      'or after', (tester) async {
    Future<int> frames({required bool busy}) async {
      await _show(
        tester,
        Column(
          children: [
            CloudyButton(label: 'Save', loading: busy, onPressed: () {}),
            CloudyToggle(
              value: true,
              semanticLabel: 'Sync',
              busy: busy,
              onChanged: (_) {},
            ),
            CloudySlider(value: 40, busy: busy, onChanged: (_) {}),
            CloudySegmented(
              segments: const ['Off', 'On'],
              selectedIndex: 0,
              busy: busy,
              onSelected: (_) {},
            ),
          ],
        ),
      );
      await drawnIn(tester, 2000);
      return (await drawnIn(tester, 2000)).length;
    }

    expect(await frames(busy: false), 0);
    // All four together no more than one of them.
    expect(
      await frames(busy: true),
      inInclusiveRange(1, 2 * cloudySlowPictures),
    );
    expect(await frames(busy: false), 0);
  });

  // While a plain mark at work turns, no picture of it is like the one before,
  // so it wants the next.
  Widget marks() => const Center(
    child: SizedBox.square(
      dimension: 20,
      child: CloudyPlainMark(CloudyMarkState.working),
    ),
  );

  testWidgets('something slow moves evenly on every screen', (tester) async {
    addTearDown(() => CloudyEndlessClock.debugPictures = null);
    // Refreshes from one picture to the next: the fewest that keep under the
    // most a second.
    for (final (pictures, hz, refreshes) in [
      (45.0, 60, 2),
      (45.0, 90, 2),
      (45.0, 120, 3),
      (30.0, 60, 2),
      (30.0, 90, 3),
      (30.0, 120, 4),
    ]) {
      CloudyEndlessClock.debugPictures = pictures;
      await tester.pumpWidget(const SizedBox());
      await _show(tester, marks());
      await drawnIn(tester, 1000, hz: hz);
      final times = await drawnIn(tester, 3000, hz: hz);
      // It rests between two turns, for 0.28 of 1,100 ms.
      const rest = Duration(milliseconds: 250);
      expect(
        {
          for (var i = 1; i < times.length; i++)
            if (times[i] - times[i - 1] < rest)
              ((times[i] - times[i - 1]).inMicroseconds * hz / 1e6).round(),
        },
        {refreshes},
        reason: '$pictures a second at $hz Hz',
      );
    }
  });

  testWidgets('a change begins in its own frame and has every picture', (
    tester,
  ) async {
    Widget one(CloudyCaretMood mood) => Center(child: CloudyCaret(mood: mood));
    await _show(tester, one(CloudyCaretMood.ended));
    await drawnIn(tester, 5000);
    await _show(tester, one(CloudyCaretMood.waiting));
    final him = tester.renderObject<CloudyRenderCaret>(
      find.byType(CloudyCaretFigure),
    );
    double amber() => him.shown![CloudyCaretPart.amber];
    var last = amber();
    for (var i = 0; i < 40; i++) {
      await drawnIn(tester, 12);
      expect(amber(), greaterThan(last), reason: 'picture $i');
      last = amber();
    }
  });

  testWidgets('a light that rests between two passes asks for no frame', (
    tester,
  ) async {
    await _show(
      tester,
      const Center(
        child: CloudyLightSweep(active: true, child: Text('Reads the plan')),
      ),
    );
    await drawnIn(tester, 2400);
    final times = await drawnIn(tester, 7200);
    final rests = [
      for (var i = 1; i < times.length; i++)
        if (times[i] - times[i - 1] > const Duration(milliseconds: 300))
          (times[i] - times[i - 1]).inMilliseconds,
    ];
    // 0.6 s from the frame that takes the light away, and a little of the way
    // on which it is too faint to see.
    expect(rests, hasLength(greaterThanOrEqualTo(2)));
    expect(rests, everyElement(inInclusiveRange(560, 800)));
  });

  test('those with nothing to do move in shared moments, one a little after '
      'the other, and as often as ever', () {
    // Each blinks once in 6.2 s: 58 times in 6 minutes.
    const minutes = 6;
    final starts = <int, List<double>>{};
    for (var who = 0; who < 16; who++) {
      final story = CloudyCaretStory(CloudyCaretMood.done, who: who);
      var open = true;
      for (var ms = 60000.0; ms < 60000 * (minutes + 1); ms += 10) {
        final lid = story.at(ms)[CloudyCaretPart.lid];
        if (open && lid < 0.5) (starts[who] ??= []).add(ms);
        open = lid >= 0.5;
      }
    }
    for (final blinks in starts.values) {
      expect(blinks.length, inInclusiveRange(57, 59));
    }
    final all = [for (final blinks in starts.values) ...blinks]..sort();
    final moments = <List<double>>[];
    for (final at in all) {
      if (moments.isEmpty || at - moments.last.last > 1000) moments.add([]);
      moments.last.add(at);
    }
    for (final moment in moments) {
      expect(moment.last - moment.first, lessThanOrEqualTo(510));
    }
    // Those of one moment are spread over it.
    final wide = moments.where((m) => m.last - m.first > 200).length;
    expect(wide, greaterThan(moments.length * 0.9));
  });
}
