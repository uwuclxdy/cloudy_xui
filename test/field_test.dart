// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyField and CloudyFieldNote: whoever fills something in is told what it
// is, what is wrong with it and what has happened, by eye and by ear, and the
// line that says so comes and goes without cutting or jumping.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/contrast.dart';

Widget _app(
  Widget child, {
  bool reduce = false,
  Brightness brightness = Brightness.dark,
}) => MaterialApp(
  theme: buildCloudyTheme(brightness: brightness),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
    child: child!,
  ),
  home: Scaffold(
    body: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(width: 300, child: child),
    ),
  ),
);

const Duration _frame = Duration(milliseconds: 16);

double _height(WidgetTester tester) =>
    tester.getSize(find.byType(CloudyFieldNote)).height;

void main() {
  testWidgets('the most urgent line shows, and every one reads on the page and '
      'on a block', (tester) async {
    for (final (brightness, p) in [
      (Brightness.dark, cloudyMocha),
      (Brightness.light, cloudyLatte),
    ]) {
      for (final (note, words) in [
        (
          const CloudyFieldNote(error: 'Wrong', done: 'Saved.', hint: 'Help'),
          'Wrong',
        ),
        (const CloudyFieldNote(done: 'Saved.', hint: 'Help'), 'Saved.'),
        (const CloudyFieldNote(hint: 'Help'), 'Help'),
      ]) {
        await tester.pumpWidget(_app(note, brightness: brightness));
        await tester.pumpAndSettle();
        expect(
          [
            for (final text in tester.widgetList<Text>(find.byType(Text)))
              text.data,
          ],
          [words],
        );
        final ink = tester.widget<Text>(find.text(words)).style!.color!;
        for (final ground in [p.bg, p.surface1, p.surface2, p.dangerQuiet]) {
          expect(
            contrastRatio(ink, ground),
            greaterThanOrEqualTo(4.5),
            reason: '$brightness $words',
          );
        }
      }
    }
  });

  testWidgets(
    'a line unfolds, folds away and comes back from where it stands',
    (tester) async {
      await tester.pumpWidget(_app(const CloudyFieldNote()));
      expect(_height(tester), 0);
      await tester.pumpWidget(_app(const CloudyFieldNote(error: 'Wrong')));
      expect(_height(tester), closeTo(0, 0.01));
      final heights = <double>[];
      Future<void> frames(int count) async {
        for (var i = 0; i < count; i++) {
          await tester.pump(_frame);
          heights.add(_height(tester));
        }
      }

      await frames(6);
      await tester.pumpWidget(_app(const CloudyFieldNote()));
      heights.add(_height(tester));
      await frames(4);
      await tester.pumpWidget(_app(const CloudyFieldNote(error: 'Wrong')));
      heights.add(_height(tester));
      await frames(40);
      for (var i = 1; i < heights.length; i++) {
        expect(
          (heights[i] - heights[i - 1]).abs(),
          lessThan(5),
          reason: 'frame $i of $heights',
        );
      }
      expect(heights.last, 24, reason: '6 above an 18 line');
      expect(find.text('Wrong'), findsOneWidget);
      await tester.pumpWidget(_app(const CloudyFieldNote()));
      await tester.pumpAndSettle();
      expect(_height(tester), 0);
      expect(find.text('Wrong'), findsNothing);
    },
  );

  testWidgets('under reduced motion its room stands at once and its words '
      'still fade', (tester) async {
    await tester.pumpWidget(_app(const CloudyFieldNote(), reduce: true));
    await tester.pumpWidget(
      _app(const CloudyFieldNote(error: 'Wrong'), reduce: true),
    );
    expect(_height(tester), 24);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(
      tester.layers.whereType<OpacityLayer>().map((layer) => layer.alpha),
      contains(inExclusiveRange(0, 255)),
    );
    await tester.pumpAndSettle();
  });

  testWidgets('a row under the finger stays there while a line unfolds over it '
      'and folds away', (tester) async {
    String? error;
    late StateSetter set;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: Scaffold(
          body: ListView(
            children: [
              StatefulBuilder(
                builder: (context, setState) {
                  set = setState;
                  return CloudyFieldNote(error: error);
                },
              ),
              for (var i = 0; i < 60; i++)
                SizedBox(height: 40, child: Text('row $i')),
            ],
          ),
        ),
      ),
    );
    final held = find.text('row 6');
    var at = tester.getCenter(held);
    final finger = await tester.startGesture(at);
    Future<void> move() async {
      at += const Offset(0, -1);
      await finger.moveBy(const Offset(0, -1));
      await tester.pump(_frame);
    }

    for (var i = 0; i < 30; i++) {
      await move();
    }
    final grip = tester.getCenter(held).dy - at.dy;
    for (final words in ['Wrong', null, 'Wrong again']) {
      set(() => error = words);
      for (var i = 0; i < 8; i++) {
        await move();
        expect(
          tester.getCenter(held).dy - at.dy,
          closeTo(grip, 0.01),
          reason: '$words, frame $i',
        );
      }
    }
    await finger.up();
    await tester.pumpAndSettle();
  });

  testWidgets('a screen reader hears an error and a done as they come, a hint '
      'only when it gets there', (tester) async {
    final handle = tester.ensureSemantics();
    for (final (note, words, live) in [
      (const CloudyFieldNote(error: 'Wrong'), 'Wrong', true),
      (const CloudyFieldNote(done: 'Saved.'), 'Saved.', true),
      (const CloudyFieldNote(hint: 'Help'), 'Help', false),
    ]) {
      await tester.pumpWidget(_app(const CloudyFieldNote()));
      await tester.pumpAndSettle();
      await tester.pumpWidget(_app(note));
      await tester.pumpAndSettle();
      expect(
        tester
            .getSemantics(find.text(words))
            .getSemanticsData()
            .flagsCollection
            .isLiveRegion,
        live,
        reason: words,
      );
    }
    handle.dispose();
  });

  testWidgets('a finger on the label or on the note lands in the words', (
    tester,
  ) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      _app(
        CloudyField(
          label: 'Address',
          hint: 'The computer shows it.',
          child: CloudyInput(focusNode: focus),
        ),
      ),
    );
    for (final words in ['Address', 'The computer shows it.']) {
      await tester.tapAt(tester.getCenter(find.text(words)));
      await tester.pumpAndSettle();
      expect(focus.hasFocus, isTrue, reason: words);
      focus.unfocus();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('a hint that turns into a shorter mistake, and back, moves '
      'nothing', (tester) async {
    const hint = 'The computer shows it under Settings, in the first line.';
    Widget page(String? error) => _app(
      Column(
        children: [
          CloudyField(
            label: 'Address',
            hint: hint,
            error: error,
            child: const CloudyInput(),
          ),
          const Text('Connect'),
        ],
      ),
    );
    await tester.pumpWidget(page(null));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.text(hint)).height, 36, reason: 'two lines');
    final below = tester.getTopLeft(find.text('Connect')).dy;
    for (final error in ['Too short.', null]) {
      await tester.pumpWidget(page(error));
      for (var i = 0; i < 40; i++) {
        await tester.pump(_frame);
        expect(tester.getTopLeft(find.text('Connect')).dy, below);
      }
    }
  });

  testWidgets('the label and the note are there once, however many boxes the '
      'field holds', (tester) async {
    for (final boxes in [1, 2, 0, 1]) {
      await tester.pumpWidget(
        _app(
          CloudyField(
            label: 'Server',
            error: 'It does not answer.',
            child: Row(
              children: [
                for (var i = 0; i < boxes; i++)
                  Expanded(child: CloudyInput(key: ValueKey(i))),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Server'), findsOneWidget, reason: '$boxes');
      expect(find.text('It does not answer.'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(CloudyInput),
          matching: find.text('Server'),
        ),
        boxes == 1 ? findsOneWidget : findsNothing,
        reason: '$boxes',
      );
    }
  });

  testWidgets("the label names the control and the error is in the control's "
      'own words', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        const CloudyField(
          label: 'Project name',
          error: 'Too short',
          child: CloudyInput(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final data = tester
        .getSemantics(find.byType(CloudyField))
        .getSemanticsData();
    expect(data.label, 'Project name\nToo short');
    expect(data.flagsCollection.isTextField, isTrue);
    handle.dispose();
  });
}
