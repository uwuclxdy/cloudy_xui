// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Marking words in a chat: what somebody copies is what they read, nothing they
// touch does something else because words can be marked, and a mark never takes
// an answer or a place from them.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/marks_page.dart';

const MarksLook _otherLook = (
  size: Size(360, 760),
  scale: 1.3,
  brightness: Brightness.light,
  direction: TextDirection.rtl,
  platform: TargetPlatform.iOS,
);

const String _longLine =
    "copy('/photos', '/backup/photos', keep: 30, onError: report, log: true);";

TextSpan _text(String words) => TextSpan(text: words);

CloudyProseParagraph _says(String words) => CloudyProseParagraph(_text(words));

Widget _answer({ValueChanged<String>? onOpen}) => CloudyArrivingText(
  arriving: false,
  child: CloudyProse(
    children: [
      const CloudyProseHeading(level: 2, text: 'Why it is slow'),
      CloudyProseParagraph(
        TextSpan(
          children: [
            const TextSpan(text: 'Two jobs read '),
            const TextSpan(
              text: 'one disk',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const TextSpan(text: ', see '),
            CloudyProse.link(
              'the log',
              'https://example.org/log',
              onOpen: onOpen ?? (_) {},
            ),
            const TextSpan(text: ' and run '),
            CloudyProse.code('git push -- a/b'),
            const TextSpan(text: ' on '),
            CloudyProse.address('box.example.net:8443'),
            const TextSpan(text: '.'),
          ],
        ),
      ),
      CloudyProseList(items: [_says('the photo copy'), _says('the backup')]),
      CloudyProseList(
        ordered: true,
        items: [
          _says('stop both'),
          CloudyProse(children: [_says('move one'), _says('to the morning')]),
        ],
      ),
      CloudyProseQuote(child: _says('It was fine in May.')),
      CloudyProseTable(
        head: const ['', 'Reads', 'Speed'],
        rows: [
          [
            _text('Photos'),
            TextSpan(children: [CloudyProse.code('rsync -a')]),
            _text('141 MB/s'),
          ],
          [_text('Backup'), _text(''), _text('23 MB/s')],
        ],
      ),
      CloudyDataTable(
        columns: const [
          CloudyTableColumn(label: 'File'),
          CloudyTableColumn(label: 'Size'),
        ],
        rows: [
          CloudyTableRow(
            key: 1,
            cells: [
              // As an app draws a code word that it finds in a cell.
              Text.rich(CloudyProse.code('sync.conflicts')),
              const Text('4 kB'),
            ],
          ),
        ],
      ),
      const CloudyCodeBlock(code: 'begin();\n  $_longLine\n\nend();\n'),
      // In a language the block knows, a long line goes on below.
      const CloudyCodeBlock(
        code: 'if ready; then\n    $_longLine\nfi',
        fileName: 'copy.sh',
      ),
      const CloudyExactText('rm -rf old\n  new'),
      _says('That is all.'),
    ],
  ),
);

// What a person reads there, line by line.
const String _answerCopy =
    'Why it is slow\n'
    'Two jobs read one disk, see the log and run git push -- a/b on '
    'box.example.net:8443.\n'
    'the photo copy\n'
    'the backup\n'
    'stop both\n'
    'move one\n'
    'to the morning\n'
    'It was fine in May.\n'
    '\tReads\tSpeed\n'
    'Photos\trsync -a\t141 MB/s\n'
    'Backup\t\t23 MB/s\n'
    'File\tSize\n'
    'sync.conflicts\t4 kB\n'
    'begin();\n'
    '  $_longLine\n'
    '\n'
    'end();\n'
    'if ready; then\n'
    '    $_longLine\n'
    'fi\n'
    'rm -rf old\n'
    '  new\n'
    'That is all.';

Widget _message() => CloudyMessage(
  side: CloudyMessageSide.other,
  state: CloudyMessageState.failed,
  text: 'one line\n  and another\nand the last',
  above: const Text('Mira'),
  below: const Text('14:02'),
  reason: 'refused',
  attachments: const [Text('photo.jpg')],
  action: CloudyButton(label: 'Try it', onPressed: () {}),
);

const String _messageCopy = 'one line\n  and another\nand the last';

/// The middle of the first end of the mark, or of its last.
Offset _end(WidgetTester tester, {required bool first}) {
  final ends = tester.renderObjectList<RenderFollowerLayer>(
    find.byType(CompositedTransformFollower),
  );
  final box = ends.elementAt(first ? 0 : 1).child!;
  return box.localToGlobal(box.size.center(Offset.zero));
}

/// Drags an end [to] a place and holds it there until nothing moves any more.
Future<void> _drag(
  WidgetTester tester,
  Offset to, {
  required bool first,
}) async {
  final from = _end(tester, first: first);
  final finger = await tester.startGesture(from);
  for (var i = 1; i <= 8; i++) {
    await finger.moveTo(Offset.lerp(from, to, i / 8)!);
    await tester.pump(const Duration(milliseconds: 16));
  }
  await tester.pumpAndSettle(const Duration(milliseconds: 16));
  await finger.up();
  await tester.pumpAndSettle();
}

Rect _chat(WidgetTester tester) => tester.getRect(find.byType(CloudyChatView));

void main() {
  for (final (name, look) in [
    ('plain', plainLook),
    ('other', _otherLook),
    // An end whose line runs against its page lies elsewhere.
    (
      'turned',
      (
        size: plainLook.size,
        scale: plainLook.scale,
        brightness: plainLook.brightness,
        direction: TextDirection.rtl,
        platform: plainLook.platform,
      ),
    ),
  ]) {
    testWidgets('a copy holds what is read of a message or an answer and '
        'nothing beside it, by its ends or by the bar ($name)', (tester) async {
      final page = await showMarks(
        tester,
        MarksPage(
          look: look,
          rows: {'message': _message(), 'answer': _answer()},
          below: Row(
            children: [
              const Expanded(child: CloudyNowLine(words: 'Thinking')),
              CloudyAnswerTools(onReadAloud: () {}, onCopy: () {}),
            ],
          ),
        ),
      );
      final copied = hearClipboard(tester);
      final all = look.platform == TargetPlatform.iOS
          ? 'Select All'
          : 'Select all';
      for (final (id, word, words) in [
        ('message', 'another', _messageCopy),
        ('answer', 'fine', _answerCopy),
      ]) {
        page.chat.show(id);
        await tester.pumpAndSettle();
        await longPress(tester, placeOf(tester, word));
        final chat = _chat(tester);
        await _drag(tester, Offset(150, chat.bottom - 2), first: false);
        // The chat may have gone along, past the first end.
        page.chat.show(id);
        await tester.pumpAndSettle();
        await _drag(tester, Offset(200, chat.top + 2), first: true);
        await tester.tap(barEntry('Copy'));
        await tester.pumpAndSettle();
        expect(copied, [words], reason: '$id by its ends');
        expect(find.text('Copy'), findsNothing);

        copied.clear();
        page.chat.show(id);
        await tester.pumpAndSettle();
        await longPress(tester, placeOf(tester, word));
        await tester.tap(barEntry(all));
        await tester.pumpAndSettle();
        await tester.tap(barEntry('Copy'));
        await tester.pumpAndSettle();
        expect(copied, [words], reason: '$id by the bar');
        copied.clear();
      }
    }, variant: TargetPlatformVariant.only(look.platform));
  }

  testWidgets(
    'the bar has what it has over code that stands by itself, and each entry '
    'gets what is read, of an answer over its blocks',
    (tester) async {
      final platform = defaultTargetPlatform;
      final android = platform == TargetPlatform.android;
      var back = Completer<void>();
      final heard = hearPhone(tester, back: () => back.future);
      await showMarks(
        tester,
        MarksPage(
          look: (
            size: plainLook.size,
            scale: 1,
            brightness: Brightness.dark,
            direction: TextDirection.ltr,
            platform: platform,
          ),
          rows: {
            'code': const CloudyCodeBlock(code: 'alone();'),
            for (var i = 0; i < 3; i++) i: const CloudyMessage(text: 'between'),
            'message': const CloudyMessage(text: 'some words'),
            'answer': CloudyProse(
              children: [
                const CloudyProseHeading(level: 2, text: 'Why it is slow'),
                CloudyProseList(
                  items: [_says('the photo copy'), _says('the backup')],
                ),
                CloudyProseTable(
                  head: const ['Job', 'Speed'],
                  rows: [
                    [_text('Photos'), _text('141 MB/s')],
                  ],
                ),
              ],
            ),
          },
        ),
      );
      const words = 'slow\nthe photo copy\nthe backup\nJob\tSpeed\nPhotos';
      final all = android ? 'Select all' : 'Select All';

      await longPress(tester, placeOf(tester, 'alone'));
      final entries = barEntries(tester);
      expect(entries, [
        'Copy',
        if (android) 'Share',
        all,
        'Launch',
        'Translate with the other app',
      ]);
      await longPress(tester, placeOf(tester, 'words'));
      expect(barEntries(tester), entries, reason: 'over a message');

      final ends = find.byType(CompositedTransformFollower);
      final bar = find.byType(AdaptiveTextSelectionToolbar);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      for (final entry in entries) {
        await mouse.down(placeOf(tester, 'slow', at: 0) - const Offset(1.5, 0));
        await mouse.moveTo(
          placeOf(tester, 'Photos', at: 5) + const Offset(1.5, 0),
        );
        await tester.pump();
        await mouse.up();
        await tester.pumpAndSettle();
        expect(barEntries(tester), entries, reason: 'over an answer');
        final marked = markedWords(tester);
        await pressEntry(tester, entry);
        final went = switch (entry) {
          'Copy' => 'copy',
          'Share' => 'share',
          'Launch' => 'launch',
          _ => 'long',
        };
        expect(heard, [if (entry != all) (went, words)]);
        heard.clear();
        if (entry == all) {
          expect(markedWords(tester).last, '141 MB/s');
          expect(bar, findsOne);
          await pressEntry(tester, 'Copy');
          expect(heard.single, (
            'copy',
            'Why it is slow\nthe photo copy\nthe backup\n'
                'Job\tSpeed\nPhotos\t141 MB/s',
          ));
          heard.clear();
        } else if (went == 'launch' || went == 'long') {
          expect(markedWords(tester), marked);
          expect(bar, findsOne);
          back.complete();
          back = Completer();
          await tester.pumpAndSettle();
          expect(markedWords(tester), marked);
          expect(bar, findsNothing);
          await tester.tapAt(_chat(tester).bottomLeft + const Offset(4, -4));
          await tester.pumpAndSettle();
        }
        expect(markedWords(tester), isEmpty, reason: 'after $entry');
        expect(ends, findsNothing, reason: 'after $entry');
      }
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
      TargetPlatform.macOS,
    }),
  );

  testWidgets(
    'another app that comes back late touches no other mark, and none '
    'in a chat that has gone',
    (tester) async {
      final back = Completer<void>();
      final heard = hearPhone(tester, back: () => back.future);
      await showMarks(
        tester,
        MarksPage(
          rows: {
            'one': const CloudyMessage(text: 'the first of them'),
            // The bar lies over what stands beside the mark.
            for (var i = 0; i < 9; i++) i: const CloudyMessage(text: 'between'),
            'two': const CloudyMessage(text: 'and a second'),
          },
        ),
      );
      await longPress(tester, placeOf(tester, 'first'));
      await pressEntry(tester, 'Launch');
      await longPress(tester, placeOf(tester, 'second'));
      await pressEntry(tester, 'Launch');
      await longPress(tester, placeOf(tester, 'first'));
      back.complete();
      await tester.pumpAndSettle();
      expect(heard, [('launch', 'first'), ('launch', 'second')]);
      expect(markedWords(tester), ['first']);
      expect(find.byType(AdaptiveTextSelectionToolbar), findsOne);

      final late = Completer<void>();
      hearPhone(tester, back: () => late.future);
      await pressEntry(tester, 'Launch');
      await tester.pumpWidget(const SizedBox());
      late.complete();
      await tester.pumpAndSettle();
    },
  );

  for (final (name, look, keyboard) in [
    ('plain', plainLook, 0.0),
    ('over a keyboard', plainLook, 460.0),
    (
      'other',
      (
        size: _otherLook.size,
        scale: _otherLook.scale,
        brightness: _otherLook.brightness,
        direction: _otherLook.direction,
        platform: TargetPlatform.android,
      ),
      0.0,
    ),
  ]) {
    testWidgets('all behind the dots of the bar is seen and leaves the ends '
        'free, wherever the mark stands, and the dots keep the mark ($name)', (
      tester,
    ) async {
      final heard = hearPhone(tester);
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      final page = await showMarks(
        tester,
        MarksPage(
          look: look,
          around: (chat) => Padding(
            padding: EdgeInsets.only(bottom: keyboard),
            child: chat,
          ),
          rows: {
            for (var i = 0; i < 40; i++) i: CloudyMessage(text: 'some word$i'),
          },
        ),
      );
      page.chat.toEnd();
      await tester.pumpAndSettle();
      final chat = _chat(tester);
      final screen = Rect.fromLTRB(
        0,
        0,
        look.size.width,
        look.size.height - keyboard,
      );
      final seen = [
        for (var i = 0; i < 40; i++)
          if (find.text('some word$i').evaluate().isNotEmpty)
            if (chat.contains(placeOf(tester, 'word$i'))) i,
      ];
      expect(seen.length, greaterThan(4));
      final bar = find.byType(TextSelectionToolbar);
      void whole(int i, {required String when}) {
        final box = tester.getRect(
          find.descendant(of: bar, matching: find.byType(Material)).first,
        );
        expect(
          screen.expandToInclude(box),
          screen,
          reason: 'the bar of word$i $when',
        );
        for (final first in [true, false]) {
          final end = Rect.fromCenter(
            center: _end(tester, first: first),
            width: CloudyControls.hit,
            height: CloudyControls.hit,
          );
          expect(
            box.overlaps(end.deflate(0.5)),
            isFalse,
            reason: 'the bar of word$i $when, $box over the end at $end',
          );
        }
      }

      for (final i in seen) {
        await longPress(tester, placeOf(tester, 'word$i'));
        whole(i, when: 'shut');
        await tester.tap(find.byIcon(Icons.more_vert));
        await tester.pumpAndSettle();
        whole(i, when: 'open');
        // A chat builds with every word that is written in it.
        page.change(() {});
        await tester.pumpAndSettle();
        expect(barEntry('Launch'), findsOne);
        expect(barEntry('Copy'), findsNothing);
        await tester.tap(find.byIcon(Icons.arrow_back));
        await tester.pumpAndSettle();
        expect(markedWords(tester), ['word$i']);
        expect(barEntry('Copy'), findsOne);
      }
      await pressEntry(tester, 'Translate with the other app');
      expect(heard, [('long', 'word${seen.last}')]);
    });
  }

  testWidgets('an end stops at the last word of its message, and held at the '
      'edge of the chat it takes the chat along to the last and the first word '
      'of a long answer', (tester) async {
    String says(int i) =>
        'Part $i goes on for so long that it needs more than the one line it '
        'began on, and closes with stop$i.';
    final page = await showMarks(
      tester,
      MarksPage(
        rows: {
          'before': const CloudyMessage(text: 'asked before'),
          'long': CloudyProse(
            children: [for (var i = 0; i < 36; i++) _says(says(i))],
          ),
          'after': const CloudyMessage(text: 'asked after'),
        },
      ),
    );
    final copied = hearClipboard(tester);
    page.chat.show('before');
    await tester.pumpAndSettle();
    await longPress(tester, placeOf(tester, 'before'));
    await _drag(tester, placeOf(tester, 'stop1'), first: false);
    await tester.tap(barEntry('Copy'));
    await tester.pumpAndSettle();
    expect(copied.single, 'before');
    copied.clear();

    final chat = _chat(tester);
    final (low, high) = (
      Offset(200, chat.bottom - 2),
      Offset(200, chat.top + 2),
    );
    await longPress(tester, placeOf(tester, 'stop2'));
    await _drag(tester, low, first: false);
    expect(chat.contains(placeOf(tester, 'stop35')), isTrue);
    await tester.tap(barEntry('Copy'));
    await tester.pumpAndSettle();
    expect(
      copied.single,
      ['stop2.', for (var i = 3; i < 36; i++) says(i)].join('\n'),
    );
    copied.clear();

    await longPress(tester, placeOf(tester, 'stop34'));
    await _drag(tester, high, first: true);
    expect(chat.contains(placeOf(tester, 'Part 0')), isTrue);
    await tester.tap(barEntry('Copy'));
    await tester.pumpAndSettle();
    expect(
      copied.single,
      [
        for (var i = 0; i < 34; i++) says(i),
        says(34).substring(0, says(34).length - 1),
      ].join('\n'),
    );
  });

  testWidgets('a tap in the chat takes the mark away and does nothing else; '
      'beside the chat everything works and the mark stays', (tester) async {
    final ran = <String>[];
    final page = await showMarks(
      tester,
      MarksPage(
        rows: {
          'one': const CloudyMessage(text: 'some words of mine'),
          'answer': _answer(onOpen: (_) => ran.add('link')),
          'row': CloudyMessage(
            side: CloudyMessageSide.other,
            text: 'and theirs',
            action: CloudyButton(
              label: 'Try it',
              onPressed: () => ran.add('button'),
            ),
          ),
        },
        below: CloudyAnswerTools(onReadAloud: () => ran.add('read aloud')),
      ),
    );
    final copy = barEntry('Copy');
    final readAloud = find.bySemanticsLabel(const CloudyAnswerWords().read);
    for (final (name, place) in [
      ('link', () => placeOf(tester, 'the log')),
      ('button', () => placeOf(tester, 'Try it')),
      ('read aloud', () => tester.getCenter(readAloud)),
      ('nothing', () => _chat(tester).bottomLeft + const Offset(4, -4)),
    ]) {
      page.chat.toEnd();
      await tester.pumpAndSettle();
      if (name == 'link') {
        page.chat.show('answer');
        await tester.pumpAndSettle();
      }
      await longPress(
        tester,
        placeOf(tester, name == 'link' ? 'fine' : 'theirs'),
      );
      expect(copy, findsOne, reason: 'a mark before the tap on $name');
      await tester.tapAt(place());
      await tester.pumpAndSettle();
      expect(copy, findsNothing, reason: 'the mark after a tap on $name');
      expect(ran, isEmpty, reason: 'a tap on $name with a mark');
      await tester.tapAt(place());
      await tester.pumpAndSettle();
      expect(ran, [if (name != 'nothing') name], reason: '$name with no mark');
      ran.clear();
    }

    await longPress(tester, placeOf(tester, 'theirs'));
    await tester.tap(find.text('back'));
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    expect((page.backs, tester.testTextInput.isVisible), (1, true));
    expect(copy, findsOne);
  });

  testWidgets(
    'there is one mark in a chat, that in code which stands by itself '
    'counted',
    (tester) async {
      final copied = hearClipboard(tester);
      await showMarks(
        tester,
        MarksPage(
          rows: {
            'code': const CloudyCodeBlock(code: 'alone();'),
            // The bar lies over what stands beside the mark.
            for (var i = 0; i < 3; i++) i: const CloudyMessage(text: 'between'),
            'one': const CloudyMessage(text: 'the first of them'),
            for (var i = 3; i < 6; i++) i: const CloudyMessage(text: 'between'),
            'two': const CloudyMessage(text: 'and a second'),
          },
        ),
      );
      List<String> marked() => markedWords(tester);
      await longPress(tester, placeOf(tester, 'first'));
      expect(marked(), ['first']);
      await longPress(tester, placeOf(tester, 'second'));
      expect(marked(), ['second']);
      await longPress(tester, placeOf(tester, 'alone'));
      expect(marked(), ['alone']);
      await longPress(tester, placeOf(tester, 'first'));
      expect(marked(), ['first']);
      await tester.tap(barEntry('Copy'));
      await tester.pumpAndSettle();
      expect(copied, ['first']);
    },
  );

  testWidgets(
    'an answer takes no long press until its last letter is written',
    (tester) async {
      Widget answer(
        String first, {
        required bool arriving,
      }) => CloudyArrivingText(
        arriving: arriving,
        child: CloudyProse(
          children: [
            _says('$first of it.'),
            const CloudyCodeBlock(code: 'early();'),
            _says(
              '${List.filled(40, 'and goes on').join(' ')} to its $first end',
            ),
          ],
        ),
      );
      final page = await showMarks(
        tester,
        const MarksPage(
          rows: {'asked': CloudyMessage(text: 'Why?')},
          below: CloudyNowLine(),
        ),
      );
      const frame = Duration(milliseconds: 16);
      Future<void> pumps(int frames) async {
        for (var i = 0; i < frames; i++) {
          await tester.pump(frame);
        }
      }

      Future<int> press(String words) async {
        final finger = await tester.startGesture(placeOf(tester, words));
        await pumps(36);
        final marks = find
            .byType(CompositedTransformFollower)
            .evaluate()
            .length;
        await finger.up();
        await pumps(2);
        return marks;
      }

      page.change(() => page.rows['one'] = answer('Beginning', arriving: true));
      await pumps(100);
      expect((await press('Beginning'), await press('early')), (0, 0));
      page.change(
        () => page.rows['one'] = answer('Beginning', arriving: false),
      );
      await pumps(100);
      // All of it comes at once, and is written after the app has it.
      page.change(() => page.rows['two'] = answer('Start', arriving: true));
      await pumps(2);
      page.change(() => page.rows['two'] = answer('Start', arriving: false));
      await pumps(2);
      expect(await press('Start'), 0, reason: 'its letters still come');
      await pumps(240);
      expect(await press('Start'), isNot(0));
    },
  );

  testWidgets('a mark stands while a long answer is written under it and after '
      'any scroll', (tester) async {
    final page = await showMarks(
      tester,
      MarksPage(
        rows: {
          for (var i = 0; i < 30; i++) i: CloudyMessage(text: 'number $i here'),
        },
        below: const CloudyNowLine(),
      ),
    );
    final copied = hearClipboard(tester);
    await longPress(tester, placeOf(tester, 'here'));
    String written(int parts) =>
        [for (var i = 0; i < parts; i++) 'part $i of the answer'].join('\n');
    for (var parts = 1; parts <= 90; parts += 3) {
      page.change(
        () => page.rows['answer'] = CloudyArrivingText(
          arriving: parts < 88,
          child: Text(written(parts)),
        ),
      );
      await tester.pump(const Duration(milliseconds: 60));
      await tester.pump(const Duration(milliseconds: 60));
    }
    for (var i = 0; i < 300; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final chat = _chat(tester);
    expect(
      chat.contains(placeOf(tester, 'part 87')) && page.chat.atEnd,
      isTrue,
      reason: 'the chat went along',
    );
    expect(barEntry('Copy'), findsNothing);
    page.chat.show(0);
    await tester.pumpAndSettle();
    page.chat.show(29);
    for (var i = 0; i < 100; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.tap(barEntry('Copy'));
    await tester.pump();
    expect(copied, ['here']);
  });

  testWidgets('other words, or none, take the mark away before anything can be '
      'copied; another state of the message keeps it', (tester) async {
    CloudyMessage message(String words, CloudyMessageState state) =>
        CloudyMessage(
          code: true,
          text: words,
          state: state,
          reason: state == CloudyMessageState.failed ? 'refused' : null,
          onSendAgain: () {},
        );
    final page = await showMarks(
      tester,
      MarksPage(
        rows: {'one': message('rm old.txt', CloudyMessageState.sending)},
      ),
    );
    final copied = hearClipboard(tester);
    Future<void> hand(Widget? row) async {
      page.change(
        () => row == null ? page.rows.remove('one') : page.rows['one'] = row,
      );
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    await longPress(tester, placeOf(tester, 'old'));
    await hand(message('rm old.txt', CloudyMessageState.sent));
    await hand(message('rm old.txt', CloudyMessageState.failed));
    await tester.tap(barEntry('Copy'));
    await tester.pumpAndSettle();
    expect(copied, ['old']);
    copied.clear();

    for (final row in [message('rm new.txt', CloudyMessageState.sent), null]) {
      await hand(message('rm old.txt', CloudyMessageState.sent));
      await longPress(tester, placeOf(tester, 'old'));
      final entry = tester.widget<TextSelectionToolbarTextButton>(
        find.byType(TextSelectionToolbarTextButton).first,
      );
      page.change(
        () => row == null ? page.rows.remove('one') : page.rows['one'] = row,
      );
      await tester.pump();
      entry.onPressed!();
      await tester.pumpAndSettle();
      expect(find.byType(CompositedTransformFollower), findsNothing);
      expect(copied, isEmpty);
    }
  });

  // What somebody would copy is no longer what the answer says, and a tap in
  // the chat goes nowhere while a mark stands.
  testWidgets(
    'other words anywhere in the marked answer take the mark away with '
    'the next picture, in sight or far away',
    (tester) async {
      Widget plain(Widget child) => child;
      Widget sized(Widget child) =>
          SizedBox(width: 200, height: 40, child: child);
      Widget apart(Widget child) => RepaintBoundary(child: sized(child));
      Widget hidden(Widget child) => Offstage(child: child);
      const other = Text('gamma');
      for (final (name, away, around, then, pictures) in [
        ('in a picture of its own', false, apart, other, 1),
        ('in one far away', true, apart, other, 1),
        ('in one size far away', true, sized, other, 1),
        ('far away', true, plain, other, 1),
        ('not drawn', false, hidden, other, 1),
        // Flutter hears of the words of a log two pictures after they came.
        ('late', false, plain, const CloudyLogView(text: 'gamma'), 3),
      ]) {
        final part = ValueNotifier<Widget>(Text(name == 'late' ? '' : 'beta'));
        addTearDown(part.dispose);
        await tester.pumpWidget(const SizedBox());
        final page = await showMarks(
          tester,
          MarksPage(
            rows: {
              for (var i = 0; i < 40; i++) i: CloudyMessage(text: 'message $i'),
              'answer': CloudyProse(
                children: [
                  _says('alpha'),
                  around(
                    ValueListenableBuilder(
                      valueListenable: part,
                      builder: (context, part, _) => part,
                    ),
                  ),
                ],
              ),
            },
          ),
        );
        await longPress(tester, placeOf(tester, 'alpha'));
        if (away) {
          page.chat.show(0);
          await tester.pumpAndSettle();
        }
        if (around != plain) {
          // Far away it asks to be drawn once, and not again for other words.
          part.value = const Text('beta', style: TextStyle(color: Colors.red));
          await tester.pump();
        }
        expect(markedWords(tester), ['alpha'], reason: name);
        part.value = then;
        for (var i = 0; i < pictures; i++) {
          tester.binding.scheduleFrame();
          await tester.pump();
        }
        expect(markedWords(tester), isEmpty, reason: name);
        await tester.pumpAndSettle();
      }
    },
  );

  testWidgets('a copy of all misses nothing that is still on its way to the '
      'page, and holds none of it once that says something else', (
    tester,
  ) async {
    String lines(int count) =>
        [for (var i = 0; i < count; i++) 'line $i'].join('\n');
    // The log is there and Flutter does not know all of it yet; of the code
    // each picture brings some more.
    for (final (name, text, part) in [
      ('log', lines(80), CloudyLogView(text: lines(80))),
      ('code', lines(3000), CloudyCodeBlock(code: lines(3000))),
    ]) {
      for (final other in [false, true]) {
        Widget answer(String last) =>
            CloudyProse(children: [_says('first'), part, _says(last)]);
        await tester.pumpWidget(const SizedBox());
        final page = await showMarks(
          tester,
          const MarksPage(rows: {'old': CloudyMessage(text: 'old')}),
        );
        final copied = hearClipboard(tester);
        page.change(() {
          page.rows
            ..clear()
            ..['new'] = answer('last');
        });
        await tester.pump();
        final word = [
          'first',
          'line 1',
          'last',
        ].firstWhere((word) => _chat(tester).contains(placeOf(tester, word)));
        final finger = await tester.startGesture(placeOf(tester, word));
        await tester.pump(const Duration(milliseconds: 520));
        await finger.up();
        final bar = find.byType(AdaptiveTextSelectionToolbar);
        for (var i = 0; i < 40 && bar.evaluate().isEmpty; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        for (final entry in ['Select all', 'Copy']) {
          tester
              .widget<AdaptiveTextSelectionToolbar>(bar)
              .buttonItems![barEntries(tester).indexOf(entry)]
              .onPressed!();
        }
        if (other) page.change(() => page.rows['new'] = answer('other'));
        await tester.pumpAndSettle(const Duration(milliseconds: 16));
        // What was whole as it was pressed is copied, whatever comes then.
        final whole =
            copied.length == 1 && copied.single == 'first\n$text\nlast';
        final sizes = [for (final copy in copied) copy.length];
        expect(
          whole || other && copied.isEmpty,
          isTrue,
          reason: '$name, other words: $other, copies as long as $sizes',
        );
        expect(markedWords(tester), isEmpty);
      }
    }
  });

  testWidgets('a copy loses no line and no blank of code, and holds nothing '
      'that has words of its own or is not to be seen', (tester) async {
    const push = '\u{00A0}git\u{00A0}push\u{2009}\u{00A0}';
    const file = '\u{2009}a.\u{2009}b.\u{00A0}c';
    final change = CloudyDiff.between('old\nsame', 'new\nsame');
    // The sign that stands for a drawing comes with text taken from a page.
    const log = 'cd \u{FFFC}/x\nls\nrm a\u{FFFC}b';
    const command = 'rm -r a\u{FFFC}b';
    for (final (part, words) in [
      (const CloudyLogView(text: log), log),
      (const CloudyCodeBlock(code: command, wraps: true), command),
      (CloudyProseParagraph(CloudyProse.code(push)), push),
      (CloudyProseParagraph(CloudyProse.address(file)), file),
      (CloudyDiffView(change, fileName: 'a.dart'), 'old\nnew\nsame'),
      (const CloudyCard(child: Text('card')), ''),
      (const CloudyCallout(body: 'notice'), ''),
      (CloudyButton(label: 'Press', onPressed: () {}), ''),
      (const Offstage(child: Text('away')), ''),
      (const Opacity(opacity: 0, child: Text('clear')), ''),
      (const IndexedStack(children: [Text('top'), Text('under')]), 'top'),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await showMarks(
        tester,
        MarksPage(
          rows: {
            'answer': CloudyProse(
              children: [_says('first'), part, _says('last')],
            ),
          },
        ),
      );
      final copied = hearClipboard(tester);
      await longPress(tester, placeOf(tester, 'first'));
      await pressEntry(tester, 'Select all');
      await pressEntry(tester, 'Copy');
      expect(copied, [
        ['first', if (words.isNotEmpty) words, 'last'].join('\n'),
      ], reason: '$part');
    }
  });

  testWidgets('what goes out of sight while all is marked is in no copy, and '
      'what comes into sight is', (tester) async {
    for (final (before, after, read) in [
      (1.0, 0.0, 'first\nlast'),
      (0.0, 1.0, 'first\npart\nlast'),
    ]) {
      final opacity = ValueNotifier(before);
      addTearDown(opacity.dispose);
      await tester.pumpWidget(const SizedBox());
      await showMarks(
        tester,
        MarksPage(
          rows: {
            'answer': CloudyProse(
              children: [
                _says('first'),
                ValueListenableBuilder(
                  valueListenable: opacity,
                  builder: (context, opacity, child) =>
                      Opacity(opacity: opacity, child: child),
                  child: const Text('part'),
                ),
                _says('last'),
              ],
            ),
          },
        ),
      );
      final copied = hearClipboard(tester);
      await longPress(tester, placeOf(tester, 'first'));
      await pressEntry(tester, 'Select all');
      opacity.value = after;
      await tester.pumpAndSettle();
      await pressEntry(tester, 'Copy');
      expect(copied, [read]);
    }
  });

  testWidgets('a press beside the words, on a space, in the room round a code '
      'word or on what is no message and no answer marks nothing', (
    tester,
  ) async {
    await showMarks(
      tester,
      MarksPage(
        rows: {
          'message': const CloudyMessage(text: 'mine', above: Text('Mira')),
          'card': CloudyCard(
            child: CloudyProse(children: [_says('in a card')]),
          ),
          'answer': CloudyProse(
            children: [
              CloudyProseParagraph(
                TextSpan(
                  children: [
                    const TextSpan(text: 'Run '),
                    CloudyProse.code('git'),
                    const TextSpan(text: ' twice'),
                  ],
                ),
              ),
              const CloudyCodeBlock(code: 'far.$_longLine', wraps: false),
            ],
          ),
        },
      ),
    );
    final code = placeOf(tester, 'git', at: 0);
    final letter = (placeOf(tester, 'git', at: 1) - code).dx;
    for (final (where, place, marks) in [
      ('beside', placeOf(tester, 'twice') + const Offset(100, 0), 0),
      ('a space', placeOf(tester, 'Run ', at: 3), 0),
      ('the room', code - Offset(letter / 2 + 2, 0), 0),
      ('a name', placeOf(tester, 'Mira'), 0),
      ('a card', placeOf(tester, 'card'), 0),
      ('the code', code, 2),
      // Its scroller has the finger by then.
      ('a long line', placeOf(tester, 'far'), 2),
    ]) {
      final finger = await tester.startGesture(place);
      await tester.pump(const Duration(milliseconds: 520));
      expect(
        find.byType(CompositedTransformFollower),
        findsExactly(marks),
        reason: where,
      );
      await finger.up();
      await tester.pumpAndSettle();
      await tester.tapAt(_chat(tester).bottomLeft + const Offset(4, -4));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('the finger that marks goes on word by word, either way, and a '
      'mouse marks by dragging', (tester) async {
    final copied = hearClipboard(tester);
    await showMarks(
      tester,
      MarksPage(
        rows: {
          'answer': CloudyProse(
            children: [
              _says('one two three'),
              _says('four five six'),
              _says('seven eight nine'),
            ],
          ),
        },
      ),
    );
    for (final (kind, rests, from, over, to, words) in [
      (
        PointerDeviceKind.touch,
        520,
        placeOf(tester, 'five'),
        placeOf(tester, 'eight'),
        placeOf(tester, 'two'),
        'two three\nfour five',
      ),
      (
        PointerDeviceKind.mouse,
        20,
        // Left and right of the middle of a letter.
        placeOf(tester, 'five', at: 0) - const Offset(1.5, 0),
        placeOf(tester, 'two'),
        placeOf(tester, 'eight', at: 4) + const Offset(1.5, 0),
        'five six\nseven eight',
      ),
    ]) {
      final finger = await tester.startGesture(from, kind: kind);
      await tester.pump(Duration(milliseconds: rests));
      for (final place in [over, to]) {
        await finger.moveTo(place);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await finger.up();
      await tester.pumpAndSettle();
      await tester.tap(barEntry('Copy'));
      await tester.pumpAndSettle();
      expect(copied, [words], reason: kind.name);
      copied.clear();
    }
  });

  testWidgets('a long press on a message is for the chat, and with marksWords '
      'off for the app', (tester) async {
    final ran = <String>[];
    for (final marks in [true, false]) {
      await showMarks(
        tester,
        MarksPage(
          key: ValueKey(marks),
          marks: marks,
          rows: {
            'one': GestureDetector(
              onLongPress: () => ran.add('long $marks'),
              onTap: () => ran.add('tap $marks'),
              child: const CloudyMessage(text: 'press these words'),
            ),
            'code': const CloudyCodeBlock(code: 'alone();'),
          },
        ),
      );
      await tester.tap(find.byType(TextField));
      await tester.pump();
      final words = placeOf(tester, 'these');
      await tester.tapAt(words);
      await tester.tapAt(words);
      await tester.pumpAndSettle();
      expect(ran, ['tap $marks', 'tap $marks']);
      expect(tester.testTextInput.isVisible, isTrue);
      expect(find.text('Copy'), findsNothing);
      ran.clear();
      await longPress(tester, words);
      expect(ran, [if (!marks) 'long $marks']);
      ran.clear();
      await tester.tapAt(_chat(tester).bottomLeft + const Offset(4, -4));
      await tester.pumpAndSettle();
      await longPress(tester, placeOf(tester, 'alone'));
      expect(find.text('Copy'), findsOne, reason: 'code marks as ever');
    }
  });

  testWidgets('a finger that moves at once moves everything as far as in a '
      'chat that marks nothing', (tester) async {
    final pages = CloudyTabPagesController();
    final wide = List.filled(9, 'wide').join(' ');
    Future<List<Offset>> way(
      String words,
      Offset by, {
      required bool marks,
      bool paged = false,
    }) async {
      final page = await showMarks(
        tester,
        MarksPage(
          key: UniqueKey(),
          marks: marks,
          around: !paged
              ? null
              : (chat) => Column(
                  children: [
                    Expanded(
                      child: CloudyTabPages(
                        controller: pages,
                        selectedIndex: 0,
                        children: [chat, const Text('other page')],
                      ),
                    ),
                    CloudyTabBar(
                      pages: pages,
                      selectedIndex: 0,
                      onSelected: (_) {},
                      items: const [
                        CloudyTabBarItem(icon: CloudyIcons.home, label: 'A'),
                        CloudyTabBarItem(icon: CloudyIcons.user, label: 'B'),
                      ],
                    ),
                  ],
                ),
          rows: {
            for (var i = 0; i < 20; i++)
              i: CloudyMessage(text: 'line $i to fill the chat'),
            'swiped': CloudySwipeActions(
              end: [
                CloudySwipeAction(
                  icon: CloudyIcons.trash,
                  label: 'Drop',
                  onPressed: () {},
                ),
              ],
              child: const CloudyMessage(
                side: CloudyMessageSide.other,
                text: 'push me aside',
              ),
            ),
            'answer': CloudyArrivingText(
              arriving: false,
              child: CloudyProse(
                children: [
                  _says('plain words'),
                  CloudyProseTable(
                    head: const ['Name', 'First', 'Second', 'Third'],
                    rows: [
                      [for (var i = 0; i < 4; i++) _text('$wide $i')],
                    ],
                  ),
                  const CloudyCodeBlock(
                    code: 'very.$_longLine$_longLine',
                    wraps: false,
                  ),
                ],
              ),
            ),
          },
        ),
      );
      page.chat.toEnd();
      await tester.pumpAndSettle();
      final from = placeOf(tester, words);
      final finger = await tester.startGesture(from);
      final went = <Offset>[];
      for (var i = 0; i < 8; i++) {
        await finger.moveBy(by);
        await tester.pump(const Duration(milliseconds: 16));
        went.add(placeOf(tester, words) - from);
      }
      await finger.up();
      await tester.pumpAndSettle();
      return went..add(placeOf(tester, words) - from);
    }

    for (final (what, words, by, paged) in [
      ('the chat', 'plain', const Offset(0, 7), false),
      ('a row', 'aside', const Offset(-9, 0), false),
      ('a table', 'Second', const Offset(-9, 0), false),
      ('code', 'very', const Offset(-9, 0), false),
      ('a page', 'plain', const Offset(-9, 0), true),
    ]) {
      final plain = await way(words, by, marks: false, paged: paged);
      expect(plain.toSet(), hasLength(greaterThan(5)), reason: '$what moves');
      expect(
        await way(words, by, marks: true, paged: paged),
        plain,
        reason: what,
      );
    }
  });

  testWidgets('a screen reader has the same tree with marks and without, and a '
      'mark that stands asks for no pictures', (tester) async {
    final semantics = tester.ensureSemantics();
    Future<List<String>> tree({required bool marks}) async {
      await showMarks(
        tester,
        MarksPage(
          key: UniqueKey(),
          marks: marks,
          rows: {'message': _message(), 'answer': _answer()},
        ),
      );
      final nodes = <String>[];
      bool look(SemanticsNode node) {
        final data = node.getSemanticsData();
        nodes.add('${node.rect} ${data.label} ${data.value} ${data.actions}');
        node.visitChildren(look);
        return true;
      }

      final page = tester.getSemantics(find.byType(MarksPage));
      look(page.owner!.rootSemanticsNode!);
      return nodes;
    }

    expect(await tree(marks: true), await tree(marks: false));
    semantics.dispose();
    await showMarks(tester, MarksPage(rows: {'message': _message()}));
    await longPress(tester, placeOf(tester, 'another'));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.binding.hasScheduledFrame, isFalse);
    expect(barEntry('Copy'), findsOne);
  });
}
