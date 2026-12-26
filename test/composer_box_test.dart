// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The typing box under a thumb: its lower edge stands still whatever comes, it
// follows the keyboard, its list covers the page and gives it back, and
// nothing in it breaks on a small screen with large text.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/composer_page.dart';

CloudyComposerController _box([String text = '']) {
  final box = CloudyComposerController(text: text);
  addTearDown(box.dispose);
  return box;
}

CloudyComposerTool _tool(String label, {VoidCallback? onPressed}) =>
    CloudyComposerTool(
      label: label,
      mark: const CloudyIcon(CloudyIcons.folder),
      atRest: true,
      id: label,
      onPressed: onPressed ?? () {},
    );

Widget _rows(BuildContext context) => Column(
  mainAxisSize: MainAxisSize.min,
  children: [
    for (final name in ['Opus', 'Sonnet'])
      CloudyBlockRow.pressable(
        semanticLabel: name,
        onPressed: () {},
        child: Text(name),
      ),
  ],
);

void main() {
  testWidgets('its lower edge and its arrow stand still while everything comes '
      'and goes', (tester) async {
    final level = ValueNotifier<double>(0);
    addTearDown(level.dispose);
    final box = _box();
    final page = await pumpComposer(tester, box);
    final rest = boxOf(tester);
    final send = tester.getRect(find.bySemanticsLabel('Send'));
    void still(Duration at) {
      expect(boxOf(tester).bottom, moreOrLessEquals(rest.bottom));
      expect(
        tester.getRect(find.bySemanticsLabel('Send').last),
        rectMoreOrLessEquals(send),
      );
    }

    const long = Duration(milliseconds: 700);
    // Each one starts while the last one is still on its way.
    const short = Duration(milliseconds: 80);
    box.expand();
    await frames(tester, short, still);
    page.change(() => page.files = ['a.txt', 'b.txt']);
    await frames(tester, short, still);
    page.change(() => page.line = const CloudyComposerLine('Not sent.'));
    await frames(tester, short, still);
    box.text.text = 'one\ntwo\nthree';
    await frames(tester, long, still);
    expect(rest.height, 52);
    expect(boxOf(tester).height, greaterThan(rest.height + 150));
    box.close();
    await frames(tester, short, still);
    box.expand();
    await frames(tester, short, still);
    page.change(() {
      page
        ..files = []
        ..line = null;
      box.text.clear();
    });
    await frames(tester, short, still);
    box.close();
    await frames(tester, long, still);
    expect(boxOf(tester), rest);
  });

  testWidgets('a keyboard closed by a back takes the focus and the second row '
      'with it', (tester) async {
    final box = _box('draft');
    await pumpComposer(tester, box);
    final rest = boxOf(tester).height;
    await tester.tap(find.byType(EditableText));
    for (final height in [100.0, 200.0, 300.0]) {
      tester.view.viewInsets = FakeViewPadding(bottom: height);
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
    expect(box.open, isTrue);
    expect(boxOf(tester).height, greaterThan(rest));
    // A smaller keyboard is still one.
    tester.view.viewInsets = const FakeViewPadding(bottom: 220);
    await tester.pumpAndSettle();
    expect(box.open, isTrue);
    for (final height in [100.0, 0.0]) {
      tester.view.viewInsets = FakeViewPadding(bottom: height);
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
    expect(box.focus.hasFocus, isFalse);
    expect(boxOf(tester).height, rest);
    expect(box.text.text, 'draft');
  });

  testWidgets('a second tap on the words while it unfolds presses no tool that '
      'is not seen yet', (tester) async {
    final box = _box();
    final page = await pumpComposer(tester, box);
    var pressed = 0;
    page.change(
      () => page.tools = [
        CloudyComposerTool(label: 'Folder', onPressed: () => pressed++),
      ],
    );
    await tester.pumpAndSettle();
    box.focus.requestFocus();
    for (final height in [40.0, 80.0, 120.0]) {
      tester.view.viewInsets = FakeViewPadding(bottom: height);
      await tester.pump(const Duration(milliseconds: 16));
    }
    final folder = tester.getCenter(find.text('Folder'));
    await tester.tapAt(folder);
    await tester.pump(const Duration(milliseconds: 16));
    expect(pressed, 0);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Folder'));
    expect(pressed, 1);
  });

  testWidgets('it unfolds whatever the keyboard does: one that arrives, one '
      'lower than the last, one that never comes', (tester) async {
    final box = _box();
    await pumpComposer(tester, box);
    final rest = boxOf(tester).height;
    Future<void> stands(double height) async {
      tester.view.viewInsets = FakeViewPadding(bottom: height);
      await tester.pump(const Duration(milliseconds: 16));
    }

    Future<void> leaves() async {
      box.focus.unfocus();
      for (final height in [200.0, 100.0, 0.0]) {
        await stands(height);
      }
      await tester.pumpAndSettle();
      expect(boxOf(tester).height, rest);
    }

    box.focus.requestFocus();
    for (final height in [100.0, 200.0, 300.0]) {
      await stands(height);
    }
    await tester.pump(const Duration(milliseconds: 400));
    await leaves();

    box.focus.requestFocus();
    await stands(180);
    await stands(220);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(boxOf(tester).height, greaterThan(rest));
    await leaves();

    // Nobody tells whether one comes here, and the first one of an app can take
    // 1.7 s.
    box.focus.requestFocus();
    await tester.pump(const Duration(milliseconds: 1700));
    await tester.pump();
    expect(boxOf(tester).height, rest);
    await tester.pump(const Duration(milliseconds: 1000));
    await tester.pumpAndSettle();
    expect(boxOf(tester).height, greaterThan(rest));
  });

  testWidgets('with no tool it stays one row while somebody writes, shows all '
      'its lines with the keyboard up or down, and opens for a tool that '
      'comes', (tester) async {
    final box = _box();
    final page = await pumpComposer(tester, box);
    page.change(() => page.tools = []);
    await tester.pumpAndSettle();
    expect(boxOf(tester).height, 52);
    final words = wordsAt(tester) - boxOf(tester).topLeft;
    Rect send() => tester.getRect(find.bySemanticsLabel('Send').last);
    final aside = boxOf(tester).bottomRight - send().bottomRight;

    box.focus.requestFocus();
    for (final height in [120.0, 240.0, 320.0]) {
      tester.view.viewInsets = FakeViewPadding(bottom: height);
      await tester.pump(const Duration(milliseconds: 60));
      expect(boxOf(tester).height, 52);
      expect(wordsAt(tester) - boxOf(tester).topLeft, words);
    }
    box.text.text = 'one\ntwo\nthree';
    await tester.pumpAndSettle();
    final tall = boxOf(tester).height;
    final line = tester
        .state<EditableTextState>(find.byType(EditableText))
        .renderEditable
        .preferredLineHeight;
    expect(tall, moreOrLessEquals(52 + 2 * line, epsilon: 0.01));
    expect(boxOf(tester).bottomRight - send().bottomRight, aside);
    box.close();
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pumpAndSettle();
    expect(boxOf(tester).height, tall);

    var picks = 0;
    box.focus.requestFocus();
    tester.view.viewInsets = const FakeViewPadding(bottom: 320);
    await tester.pumpAndSettle();
    page.change(() => page.tools = [_tool('Model', onPressed: () => picks++)]);
    await tester.pumpAndSettle();
    expect(boxOf(tester).height, greaterThan(tall + 20));
    await tester.tap(find.text('Model'));
    expect(picks, 1);
    await tester.pumpAndSettle();
  });

  testWidgets('with a draft in it a caret that moves opens nothing before the '
      'keyboard comes, a letter does', (tester) async {
    final box = _box('half a message');
    await pumpComposer(tester, box);
    final rest = boxOf(tester).height;
    box.focus.requestFocus();
    await tester.pump();
    box.text.selection = const TextSelection.collapsed(offset: 4);
    await tester.pumpAndSettle();
    expect(boxOf(tester).height, rest);
    box.text.text = 'half a message!';
    await tester.pumpAndSettle();
    expect(boxOf(tester).height, greaterThan(rest));
  });

  group('where Android tells of its keyboards', () {
    const channel = MethodChannel('cloudy_xui/keyboard');

    // What Keyboards.kt sends, in physical pixels.
    Map<String, Object?> says({
      required bool? keys,
      bool shows = false,
      int height = 0,
    }) => {'keys': keys, 'shows': shows, 'height': height};

    Future<double> open(
      WidgetTester tester,
      CloudyComposerController box,
      Map<String, Object?> first,
    ) async {
      final messenger = tester.binding.defaultBinaryMessenger
        ..setMockMethodCallHandler(channel, (call) async => first);
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await pumpComposer(tester, box);
      return boxOf(tester).height;
    }

    Future<void> tell(WidgetTester tester, Map<String, Object?> now) async {
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        channel.name,
        channel.codec.encodeMethodCall(MethodCall('changed', now)),
        (_) {},
      );
      await tester.pump(const Duration(milliseconds: 16));
    }

    Future<void> stands(WidgetTester tester, double height) async {
      tester.view.viewInsets = FakeViewPadding(bottom: height);
      await tester.pump(const Duration(milliseconds: 16));
    }

    testWidgets('it waits for a keyboard however long that takes, and unfolds '
        'with its first step', (tester) async {
      final box = _box();
      final rest = await open(tester, box, says(keys: false));
      box.focus.requestFocus();
      for (var second = 0; second < 20; second++) {
        await tester.pump(const Duration(seconds: 1));
        expect(boxOf(tester).height, rest, reason: '$second s');
      }
      // Told of, it is not there yet.
      await tell(tester, says(keys: false, shows: true, height: 500));
      await tester.pump(const Duration(seconds: 4));
      expect(boxOf(tester).height, rest);
      await stands(tester, 30);
      await tester.pumpAndSettle();
      expect(boxOf(tester).height, greaterThan(rest));
    });

    testWidgets('it unfolds without a wait where no keyboard will take room '
        'over the page', (tester) async {
      final box = _box();
      final rest = await open(tester, box, says(keys: true));
      Future<void> unfolds(String why) async {
        await tester.pump(const Duration(milliseconds: 16));
        await tester.pump(const Duration(milliseconds: 100));
        expect(boxOf(tester).height, greaterThan(rest), reason: why);
        box.focus.unfocus();
        await tester.pumpAndSettle();
        expect(boxOf(tester).height, rest, reason: why);
      }

      box.focus.requestFocus();
      await unfolds('a hardware keyboard');

      await tell(tester, says(keys: false));
      box.focus.requestFocus();
      await tester.pump(const Duration(seconds: 1));
      expect(boxOf(tester).height, rest);
      await tell(tester, says(keys: true));
      await unfolds('one that is plugged in meanwhile');

      await tell(tester, says(keys: false));
      box.focus.requestFocus();
      await tester.pump();
      await tell(tester, says(keys: false, shows: true));
      await tester.pump(const Duration(milliseconds: 300));
      await unfolds('one that floats');

      await tell(tester, says(keys: false));
      box.focus.requestFocus();
      await tester.pump();
      await tell(tester, says(keys: false, shows: true, height: 300));
      tester.view.physicalSize = const Size(393, 552);
      await unfolds('one that makes the window lower');
    });

    testWidgets('a hardware keyboard that takes over keeps the focus', (
      tester,
    ) async {
      final box = _box();
      await open(tester, box, says(keys: false));
      box.focus.requestFocus();
      await tell(tester, says(keys: false, shows: true, height: 300));
      await stands(tester, 200);
      await stands(tester, 300);
      await tester.pumpAndSettle();
      final tall = boxOf(tester).height;
      await tell(tester, says(keys: true));
      for (final height in [200.0, 100.0, 0.0]) {
        await stands(tester, height);
      }
      await tester.pumpAndSettle();
      expect(box.focus.hasFocus, isTrue);
      expect(boxOf(tester).height, tall);
    });
  });

  testWidgets('closed, a hint too long for its place ends before the arrow and '
      'shows that it goes on; open, it is read whole', (tester) async {
    final box = _box();
    await pumpComposer(tester, box, size: const Size(200, 700), scale: 2.4);
    await tester.pumpAndSettle();
    RenderParagraph hint() => tester.renderObject(
      find.descendant(
        of: find.text('Message'),
        matching: find.byType(RichText),
      ),
    );
    final arrow = find.bySemanticsLabel('Send');
    expect(hint().didExceedMaxLines, isTrue);
    expect(
      tester.getRect(find.text('Message')).right,
      lessThanOrEqualTo(tester.getRect(arrow).left),
    );
    box.expand();
    await tester.pumpAndSettle();
    expect(hint().didExceedMaxLines, isFalse);
  });

  testWidgets('a file opens it, and it stays open when that is taken out', (
    tester,
  ) async {
    final box = _box();
    final page = await pumpComposer(tester, box);
    final rest = boxOf(tester).height;
    page.change(() => page.files = ['a.txt']);
    await tester.pumpAndSettle();
    final full = boxOf(tester).height;
    page.change(() => page.files = []);
    await tester.pumpAndSettle();
    expect(box.open, isTrue);
    expect(boxOf(tester).height, inExclusiveRange(rest + 20, full));
    box.close();
    await tester.pumpAndSettle();
    expect(boxOf(tester).height, rest);
  });

  testWidgets('a tap on it takes what is typed while files lie in it', (
    tester,
  ) async {
    final box = _box();
    final page = await pumpComposer(tester, box);
    page.change(() => page.files = ['a.txt', 'b.txt']);
    await tester.pumpAndSettle();
    expect(box.open, isTrue, reason: 'it shows what was added');
    box.close();
    await tester.pumpAndSettle();
    final shut = boxOf(tester);
    for (final at in [
      shut.center,
      shut.centerLeft + const Offset(150, 14),
      shut.centerLeft + const Offset(150, -14),
    ]) {
      await tester.tapAt(at);
      await tester.pump(const Duration(seconds: 1));
      expect(box.focus.hasFocus, isTrue, reason: '$at');
      box.close();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('a tap into it while the keyboard still leaves keeps the focus', (
    tester,
  ) async {
    final box = _box();
    await pumpComposer(tester, box);
    Future<void> stands(double height) async {
      tester.view.viewInsets = FakeViewPadding(bottom: height);
      await tester.pump(const Duration(milliseconds: 16));
    }

    box.focus.requestFocus();
    await stands(200);
    await stands(300);
    await tester.pumpAndSettle();
    box.focus.unfocus();
    for (final height in [220.0, 140.0, 90.0]) {
      await stands(height);
    }
    box.focus.requestFocus();
    for (final height in [40.0, 10.0, 0.0, 120.0, 300.0]) {
      await stands(height);
    }
    await tester.pumpAndSettle();
    expect(box.focus.hasFocus, isTrue);
  });

  group('its list', () {
    testWidgets('covers the page without moving it, leaves the box in use, and '
        'a tap beside it only closes it', (tester) async {
      final box = _box('draft');
      final page = await pumpComposer(tester, box);
      final before = boxOf(tester);
      box.showShelf(_rows, id: 'models');
      await tester.pumpAndSettle();
      expect(boxOf(tester), before);
      final last = tester.getRect(find.text('Sonnet'));
      expect(last.bottom, lessThan(before.top));

      await tester.tap(find.bySemanticsLabel('Send'));
      await tester.pump();
      expect(page.sent, 1);
      expect(box.shelf, isNotNull);

      await tester.tapAt(const Offset(100, 200));
      await tester.pumpAndSettle();
      expect(box.shelf, isNull);
      expect(page.pagePresses, 0);
      expect(find.text('Sonnet'), findsNothing);
      await tester.tapAt(const Offset(100, 200));
      expect(page.pagePresses, 1);
    });

    testWidgets('closes on Escape and on a back that leaves the page', (
      tester,
    ) async {
      final box = _box();
      await pumpComposer(tester, box);
      final close = <String, Future<void> Function()>{
        'Escape': () => tester.sendKeyEvent(LogicalKeyboardKey.escape),
        'back': () => tester.binding.handlePopRoute(),
      };
      for (final MapEntry(key: name, value: run) in close.entries) {
        box.showShelf(_rows, id: name);
        await tester.pumpAndSettle();
        await run();
        await tester.pumpAndSettle();
        expect(box.shelf, isNull, reason: name);
        expect(find.byType(ComposerPage), findsOneWidget, reason: name);
      }
    });

    testWidgets('goes with its chat when the box takes another one', (
      tester,
    ) async {
      final first = _box('first');
      final page = await pumpComposer(tester, first);
      first.showShelf(_rows, id: 'models');
      await tester.pumpAndSettle();
      expect(await pumpComposer(tester, _box('second')), page);
      await tester.pumpAndSettle();
      expect(find.text('Sonnet'), findsNothing);
      expect(find.text('second'), findsOneWidget);
      await tester.tapAt(const Offset(100, 200));
      expect(page.pagePresses, 1);
    });

    testWidgets('closes once a pick has been seen, and a finger that comes '
        'down on it by then picks nothing else', (tester) async {
      final page = await pumpComposer(tester, _box());
      var model = 'Opus';
      final heard = <String>[];
      void show() => page.change(
        () => page.tools = [
          CloudyComposerPick(
            name: 'Model',
            value: model,
            atRest: true,
            onChanged: (next) {
              heard.add(model = next);
              show();
            },
            options: [
              for (final (name, bars) in [
                ('Opus', 3),
                ('Sonnet', 2),
                ('Haiku', 1),
              ])
                CloudySelectOption(
                  value: name,
                  label: name,
                  leading: CloudyStrength(bars),
                ),
            ],
          ),
        ],
      );
      show();
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Model, Opus'));
      await tester.pumpAndSettle();
      final at = tester.getCenter(find.text('Sonnet').last);
      await tester.tapAt(at);
      await tester.pump();
      expect(find.bySemanticsLabel('Model, Sonnet'), findsOneWidget);
      expect(tester.getCenter(find.text('Sonnet').last), at);
      var closes = false;
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        closes = closes || page.widget.box.shelf == null;
        if (closes) await tester.tapAt(at);
      }
      expect(closes, isTrue);
      expect(heard, ['Sonnet']);
      expect(find.text('Haiku'), findsNothing);
    });

    testWidgets('a finger that rests on a row picks the one it slides to and '
        'nothing beside them, and a quick swipe down only closes it', (
      tester,
    ) async {
      final box = _box();
      final page = await pumpComposer(tester, box);
      final heard = <String>[];
      page.change(
        () => page.tools = [
          CloudyComposerPick(
            name: 'Model',
            value: 'Opus',
            atRest: true,
            onChanged: heard.add,
            options: [
              for (final name in ['Opus', 'Sonnet', 'Haiku'])
                CloudySelectOption(
                  value: name,
                  label: name,
                  leading: const CloudyIcon(CloudyIcons.clock),
                ),
            ],
          ),
        ],
      );
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Model, Opus'));
      await tester.pumpAndSettle();
      Offset at(String row) => tester.getCenter(find.text(row).last);
      Future<void> slide(Offset to) async {
        final finger = await tester.startGesture(at('Sonnet'));
        await tester.pump(const Duration(milliseconds: 150));
        await finger.moveTo(Offset.lerp(at('Sonnet'), to, 0.5)!);
        await tester.pump(const Duration(milliseconds: 16));
        await finger.moveTo(to);
        await tester.pump(const Duration(milliseconds: 16));
        await finger.up();
        await tester.pumpAndSettle();
      }

      await slide(const Offset(100, 100));
      expect(heard, isEmpty);
      expect(box.shelf, isNotNull);
      await slide(at('Haiku'));
      expect(heard, ['Haiku']);
      expect(box.shelf, isNotNull);
      await tester.flingFrom(at('Opus'), const Offset(0, 80), 1500);
      await tester.pumpAndSettle();
      expect(heard, ['Haiku']);
      expect(box.shelf, isNull);
    });

    testWidgets('pulled half way goes on with the finger, and closes when it '
        'is let go fast', (tester) async {
      final box = _box();
      await pumpComposer(tester, box);
      box.showShelf(_rows, id: 'models');
      await tester.pumpAndSettle();
      final row = tester.getCenter(find.text('Opus'));
      await tester.timedDragFrom(
        row,
        const Offset(0, 8),
        const Duration(milliseconds: 400),
      );
      await tester.pumpAndSettle();
      expect(box.shelf, isNotNull);
      await tester.flingFrom(row, const Offset(0, 60), 1200);
      await tester.pumpAndSettle();
      expect(box.shelf, isNull);
    });
  });

  testWidgets('it sends what is in it and nothing else', (tester) async {
    final box = _box();
    final page = await pumpComposer(tester, box);
    Future<void> press() async {
      await tester.tap(find.bySemanticsLabel('Send').last);
      await tester.pumpAndSettle();
    }

    // The empty box opens for writing instead.
    await press();
    expect((page.sent, box.focus.hasFocus), (0, true));
    page.change(() => page.files = ['a.txt']);
    await tester.pumpAndSettle();
    await press();
    expect((page.sent, page.messages.single.text), (1, ''));
    box.text.text = ' two  ';
    await tester.pump();
    await press();
    expect((page.sent, page.messages.last.text), (2, 'two'));
    page.change(() => page.sends = false);
    box.text.text = 'three';
    await tester.pump();
    await press();
    expect((page.sent, box.text.text), (2, 'three'));
  });

  testWidgets('Enter sends from a hardware keyboard', (tester) async {
    final box = _box();
    final page = await pumpComposer(tester, box);
    box.focus.requestFocus();
    await tester.pump();
    await tester.enterText(find.byType(EditableText), 'hello');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect((page.sent, box.text.text), (1, ''));
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  for (final (size, scale) in [
    (const Size(360, 740), 1.3),
    (const Size(393, 852), 2.0),
  ]) {
    testWidgets('at $scale on ${size.width} everything in it fits', (
      tester,
    ) async {
      final box = _box('a draft of some length that runs over the line');
      final page = await pumpComposer(tester, box, size: size, scale: scale);
      page.change(() {
        page
          ..tools = [_tool('a-long-folder-name'), _tool('private account')]
          ..files = ['login-trace.txt', 'checkout-flow-of-the-shop.pdf']
          ..line = const CloudyComposerLine(
            'The computer has not answered yet.',
            action: 'Try again',
          )
          ..onStop = () {};
      });
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      box.expand();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final whole = boxOf(tester);
      for (final label in ['a-long-folder-name', 'private account', 'Stop']) {
        final tool = tester.getRect(find.bySemanticsLabel(label));
        expect(whole.contains(tool.topLeft), isTrue, reason: label);
        expect(whole.contains(tool.bottomRight), isTrue, reason: label);
      }
    });
  }
}
