// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyField and CloudyFieldNote: whoever fills something in is told what it
// is, what is wrong with it and what has happened, by eye and by ear, and the
// line that says so comes and goes without cutting or jumping.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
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

  testWidgets('a finger on what is wrong with a field beside its name, or with '
      'a code, lands in that field and keeps it there', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    for (final field in [
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CloudyInput(
            focusNode: focus,
            place: CloudyInputPlace.inRow,
            semanticLabel: 'Field',
          ),
          CloudyFieldNote(error: 'Too much.', focusNode: focus),
        ],
      ),
      CloudyCodeField(
        focusNode: focus,
        length: 4,
        semanticLabel: 'Code',
        errorText: 'Too much.',
      ),
    ]) {
      await tester.pumpWidget(_app(field));
      await tester.pumpAndSettle();
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.text('Too much.'));
        await tester.pumpAndSettle();
        expect(focus.hasFocus, isTrue, reason: '$field, tap $i');
        expect(tester.testTextInput.isVisible, isTrue, reason: '$field, $i');
        // The phone's back takes the keyboard and leaves the focus.
        tester.testTextInput.hide();
      }
      focus.unfocus();
      await tester.pumpAndSettle();
    }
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

  testWidgets('a field without a label keeps its note clear of the control at '
      'its end, and a tap on it lands in the words', (tester) async {
    for (final direction in TextDirection.values) {
      for (final scale in [1.0, 1.3, 2.0]) {
        for (final kind in ['undo', 'button']) {
          final words = TextEditingController(text: 'changed words');
          addTearDown(words.dispose);
          final focus = FocusNode();
          addTearDown(focus.dispose);
          var pressed = 0;
          final trailing = kind == 'undo'
              ? CloudyUnsaved(
                  controller: words,
                  saved: 'saved words',
                  onUndo: () => pressed++,
                )
              : CloudyButton(label: 'Save', onPressed: () => pressed++);
          await tester.pumpWidget(
            MaterialApp(
              theme: buildCloudyTheme(),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: Directionality(
                textDirection: direction,
                child: Scaffold(
                  body: Align(
                    alignment: Alignment.topLeft,
                    child: SizedBox(
                      width: 300,
                      child: CloudyField(
                        hint: 'The computer shows the address it was given.',
                        error:
                            'This address is refused by the computer it is '
                            'for.',
                        child: CloudyInput(
                          controller: words,
                          focusNode: focus,
                          semanticLabel: 'Address',
                          trailing: trailing,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final error = find.textContaining('This address is refused');
          final paragraph = tester.renderObject<RenderParagraph>(error);
          final text = paragraph.text.toPlainText();
          final origin = paragraph.localToGlobal(Offset.zero);
          final lines = paragraph
              .getBoxesForSelection(
                TextSelection(baseOffset: 0, extentOffset: text.length),
              )
              .map((box) => box.toRect().shift(origin))
              .toList();
          final end = tester.getRect(
            kind == 'undo'
                ? find.byType(CloudyUnsaved)
                : find.byType(CloudyButton),
          );
          final reason = '$direction x$scale $kind';
          for (final line in lines) {
            expect(
              line.intersect(end).isEmpty,
              isTrue,
              reason: '$reason: $line lies under $end',
            );
          }
          // The top of the note's first line, at its end nearest the control.
          final first = lines.first;
          final at = Offset(
            direction == TextDirection.ltr ? first.right - 4 : first.left + 4,
            first.top + 2,
          );
          await tester.tapAt(at);
          await tester.pumpAndSettle();
          expect(pressed, 0, reason: reason);
          expect(focus.hasFocus, isTrue, reason: reason);
          expect(words.text, 'changed words', reason: reason);
          await tester.pumpWidget(const SizedBox());
        }
      }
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

  testWidgets('done with a label stands at the end of its line and moves '
      'nothing, and without room for both it goes under the label', (
    tester,
  ) async {
    Widget page({required String? done, String? label, double width = 300}) =>
        MaterialApp(
          theme: buildCloudyTheme(),
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: width,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CloudyField(
                      label: label,
                      done: done,
                      child: const CloudyInput(semanticLabel: 'Name'),
                    ),
                    CloudyButton(label: 'Save', onPressed: () {}),
                  ],
                ),
              ),
            ),
          ),
        );
    Future<double> saveTop(Widget page) async {
      await tester.pumpWidget(page);
      await tester.pumpAndSettle();
      return tester.getTopLeft(find.byType(CloudyButton)).dy;
    }

    final plain = await saveTop(page(label: 'Your name', done: null));
    final shown = await saveTop(page(label: 'Your name', done: 'Saved.'));
    expect(shown, plain);
    expect(find.text('Saved.'), findsOneWidget);
    expect(
      tester.getRect(find.text('Saved.')).top,
      moreOrLessEquals(tester.getRect(find.text('Your name')).top),
    );
    final bare = await saveTop(page(done: null));
    final bareShown = await saveTop(page(done: 'Saved.'));
    expect(bareShown, greaterThan(bare + 8));
    final short = await saveTop(
      page(label: 'The name of this computer', done: null, width: 120),
    );
    final shortShown = await saveTop(
      page(label: 'The name of this computer', done: 'Saved.', width: 120),
    );
    expect(shortShown, greaterThan(short + 8));
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(page(label: 'Your name', done: 'Saved.'));
    await tester.pumpAndSettle();
    final data = tester
        .getSemantics(find.byType(CloudyField))
        .getSemanticsData();
    expect(data.label, contains('Saved.'));
    expect(find.text('Saved.'), findsOneWidget);
    handle.dispose();
  });
}
