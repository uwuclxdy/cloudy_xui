// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The parts of a chat that can mislead the person reading it: a change that is
// shown wrong, words that never come, a message whose failure nobody hears of,
// a page left blank.
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/fade.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/contrast.dart';

const _window = Size(393, 600);

Future<void> _show(
  WidgetTester tester,
  Widget child, {
  Brightness brightness = Brightness.dark,
}) async {
  tester.view
    ..physicalSize = _window
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    CloudyThemeBuilder(
      brightness: brightness,
      builder: (context, theme) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme,
        home: Material(child: child),
      ),
    ),
  );
}

Future<Uint8List> _pixels(WidgetTester tester, Key key) async {
  final box = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
  final bytes = await tester.runAsync(() async {
    final image = await box.toImage();
    final data = await image.toByteData();
    image.dispose();
    return data;
  });
  return bytes!.buffer.asUint8List();
}

/// How many of [pixels] show anything: RGBA, on a clear ground.
int _ink(Uint8List pixels) {
  var ink = 0;
  for (var i = 3; i < pixels.length; i += 4) {
    if (pixels[i] > 60) ink++;
  }
  return ink;
}

void main() {
  test('a change says which lines went, which came, and which letters', () {
    const signs = {
      CloudyDiffKind.same: ' ',
      CloudyDiffKind.added: '+',
      CloudyDiffKind.removed: '-',
    };
    String row(CloudyDiffLine line) => [
      signs[line.kind],
      line.text,
      for (final range in line.changed) '[${range.textInside(line.text)}]',
    ].join();
    String written(CloudyDiff change) => change.lines.map(row).join('\n');

    for (final (before, after, expected) in [
      ('a\nb\nc', 'a\nb\nc', ' a\n b\n c'),
      ('', 'a\nb\n', '+a\n+b'),
      ('a\nb\n', '', '-a\n-b'),
      // What went stands over what came for it.
      ('a\nb\nc\nd', 'a\nx\nc\nd\ne', ' a\n-b\n+x\n c\n d\n+e'),
      // A line put in twice: one of the two is the old one.
      ('a\nb', 'a\na\nb', ' a\n+a\n b'),
      // Line ends are no change.
      ('a\r\nb\r\n', 'a\nb\n', ' a\n b'),
      (
        "import { options } from './config';",
        "import { options, path } from './config';",
        "-import { options } from './config';\n"
            "+import { options, path } from './config';[, path]",
      ),
    ]) {
      expect(written(CloudyDiff.between(before, after)), expected);
    }
    final change = CloudyDiff.between('a\nb\nc', 'a\nx\ny\nc');
    expect((change.added, change.removed), (2, 1));
  });

  test('a change between two long texts keeps every line of both', () {
    final before = [for (var i = 0; i < 3000; i++) 'old $i'];
    final after = [for (var i = 0; i < 3000; i++) 'new $i'];
    final lines = CloudyDiff.between(before.join('\n'), after.join('\n')).lines;
    Iterable<String> of(CloudyDiffKind kind) =>
        lines.where((line) => line.kind == kind).map((line) => line.text);
    expect(of(CloudyDiffKind.removed), before);
    expect(of(CloudyDiffKind.added), after);
  });

  testWidgets('new words are hidden at first and all there two seconds later, '
      'the last ones too', (tester) async {
    const key = ValueKey('text');
    var text = 'The first words.';
    var arriving = true;
    late StateSetter change;
    await _show(
      tester,
      Align(
        alignment: Alignment.topCenter,
        child: RepaintBoundary(
          key: key,
          child: StatefulBuilder(
            builder: (context, setState) {
              change = setState;
              return CloudyArrivingText(
                arriving: arriving,
                child: SizedBox(width: 300, height: 400, child: Text(text)),
              );
            },
          ),
        ),
      ),
    );
    Future<Uint8List> plain(String words) async {
      change(() {
        text = words;
        arriving = false;
      });
      await tester.pumpAndSettle();
      final pixels = await _pixels(tester, key);
      change(() => arriving = true);
      await tester.pump();
      return pixels;
    }

    // More than the box shows: the cursor behind them is out of the picture.
    const short = 'The first words.';
    final long = '$short ${List.filled(60, 'and more of them').join(' ')}';
    final whole = await plain(long);
    final before = await plain(short);

    change(() => text = long);
    await tester.pump();
    // Nothing but the cursor.
    expect(_ink(await _pixels(tester, key)), lessThan(_ink(before) + 200));
    for (var i = 0; i < 125; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(await _pixels(tester, key), whole);

    // The last ones come in the moment nothing more will.
    expect(await plain(short), before);
    change(() => text = '$short And');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    change(() {
      text = long;
      arriving = false;
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(_ink(await _pixels(tester, key)), lessThan(_ink(whole) / 2));
    for (var i = 0; i < 125; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(await _pixels(tester, key), whole);
  });

  // Many pictures: a stop between two pieces shows only in those of the whole
  // time.
  testWidgets('an answer that comes in bunches is written without a stop and '
      'without a rush', (tester) async {
    const key = ValueKey('text');
    var text = '';
    var arriving = true;
    late StateSetter change;
    await _show(
      tester,
      Align(
        alignment: Alignment.topCenter,
        child: RepaintBoundary(
          key: key,
          child: SizedBox(
            width: 300,
            height: 560,
            child: StatefulBuilder(
              builder: (context, setState) {
                change = setState;
                return CloudyArrivingText(
                  arriving: arriving,
                  child: Text(text),
                );
              },
            ),
          ),
        ),
      ),
    );
    final written = <int>[];
    // A slow net lets go of what it held every 0.6 s.
    for (var bunch = 0; bunch < 5; bunch++) {
      change(() {
        text += 'and so on ' * 12;
        arriving = bunch < 4;
      });
      for (var i = 0; i < 36; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        if (i % 6 == 5) written.add(_ink(await _pixels(tester, key)));
      }
    }
    // From the second bunch to the last, in steps of a tenth of a second.
    final steps = [
      for (var i = 6; i < written.length; i++) written[i] - written[i - 1],
    ];
    final mean = steps.reduce((a, b) => a + b) / steps.length;
    expect(steps, everyElement(greaterThan(mean / 3)));
    expect(steps, everyElement(lessThan(mean * 2)));
  });

  testWidgets('whoever listens has all the words at once, and the box grows '
      'with those that are written', (tester) async {
    final text = List.filled(12, 'and more of them').join(' ');
    await _show(
      tester,
      Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: 300,
          child: CloudyArrivingText(arriving: true, child: Text(text)),
        ),
      ),
    );
    double high() => tester.getSize(find.byType(CloudyArrivingText)).height;
    final whole = tester.getSize(find.text(text)).height;
    expect(tester.getSemantics(find.text(text)).label, text);
    final heights = [high()];
    expect(heights.single, lessThan(whole / 3));
    for (var i = 0; i < 125; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      heights.add(high());
    }
    expect(heights.last, whole);
    for (var i = 1; i < heights.length; i++) {
      expect(heights[i] - heights[i - 1], inInclusiveRange(0, 30));
    }
  });

  for (final goesOn in [true, false]) {
    testWidgets('words that came while the app was away are there when it is '
        'back, more to come: $goesOn', (tester) async {
      const key = ValueKey('text');
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      final row = 'and more of them ' * 400;
      var text = '';
      var arriving = true;
      late StateSetter change;
      await _show(
        tester,
        RepaintBoundary(
          key: key,
          child: SingleChildScrollView(
            controller: scroll,
            child: StatefulBuilder(
              builder: (context, setState) {
                change = setState;
                return CloudyArrivingText(
                  arriving: arriving,
                  child: Text(text),
                );
              },
            ),
          ),
        ),
      );
      Future<int> atTheEnd() async {
        scroll.jumpTo(scroll.position.maxScrollExtent);
        await tester.pump();
        return _ink(await _pixels(tester, key));
      }

      change(() => text = row);
      for (var i = 0; i < 140; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      final whole = await atTheEnd();
      final long = scroll.offset;
      expect(long, greaterThan(2000));
      expect(whole, greaterThan(10000));

      // Asleep, and awake again.
      final turnTo = tester.binding.handleAppLifecycleStateChanged;
      [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
      ].forEach(turnTo);
      change(() {
        text = '$row$row';
        arriving = goesOn;
      });
      [AppLifecycleState.inactive, AppLifecycleState.resumed].forEach(turnTo);
      await tester.pump(const Duration(milliseconds: 16));
      expect(await atTheEnd(), closeTo(whole, whole / 5));
      expect(scroll.offset, greaterThan(2 * long));
    });
  }

  testWidgets('words that come one by one never hide what was seen', (
    tester,
  ) async {
    const key = ValueKey('text');
    var text = 'One';
    late StateSetter change;
    await _show(
      tester,
      Align(
        alignment: Alignment.topCenter,
        child: RepaintBoundary(
          key: key,
          child: SizedBox(
            width: 300,
            height: 200,
            child: StatefulBuilder(
              builder: (context, setState) {
                change = setState;
                return CloudyArrivingText(arriving: true, child: Text(text));
              },
            ),
          ),
        ),
      ),
    );
    var seen = 0;
    for (var word = 0; word < 24; word++) {
      change(() => text += ' word$word');
      for (var frame = 0; frame < 4; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        // Count the letters alone: the blue cursor can shrink as they come.
        final pixels = await _pixels(tester, key);
        var ink = 0;
        for (var i = 0; i < pixels.length; i += 4) {
          if (pixels[i + 3] > 60 && pixels[i + 2] - pixels[i] < 24) ink++;
        }
        // A letter on the edge may sit a hair to either side of it.
        expect(ink, greaterThanOrEqualTo(seen - 12), reason: 'word $word');
        seen = ink;
      }
    }
    expect(seen, greaterThan(400));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a message that was not taken says so to a screen reader, with '
      'its reason and its way out', (tester) async {
    var back = 0;
    Widget message(CloudyMessageState state) => Align(
      alignment: Alignment.topCenter,
      child: CloudyMessage(
        text: 'Is the shop up?',
        state: state,
        reason: state == CloudyMessageState.failed ? 'Busy.' : null,
        action: state == CloudyMessageState.failed
            ? CloudyButton(label: 'Back', onPressed: () => back++)
            : null,
      ),
    );
    await _show(tester, message(CloudyMessageState.sending));
    expect(tester.getSemantics(find.text('Is the shop up?')).value, 'Sending');
    await _show(tester, message(CloudyMessageState.failed));
    await tester.pumpAndSettle();
    expect(tester.getSemantics(find.text('Is the shop up?')).value, 'Not sent');
    expect(find.text('Busy.'), findsOneWidget);
    await tester.tap(find.text('Back'));
    expect(back, 1);
    await tester.pumpAndSettle();
  });

  testWidgets(
    'no word shows how a message stands, so a screen reader hears it, '
    'of files alone too',
    (tester) async {
      const file = CloudyAttachmentTile(name: 'bill.pdf', note: '48 KB');
      for (final (state, said) in [
        (CloudyMessageState.queued, 'Queued'),
        (CloudyMessageState.sent, ''),
        (CloudyMessageState.delivered, 'Delivered'),
        (CloudyMessageState.seen, 'Seen'),
      ]) {
        await _show(tester, CloudyMessage(text: 'Go on', state: state));
        expect(tester.getSemantics(find.text('Go on')).value, said);
        await _show(
          tester,
          CloudyMessage(state: state, attachments: const [file]),
        );
        final heard = [
          for (final word in ['Queued', 'Delivered', 'Seen'])
            if (find.semantics.byLabel(word).evaluate().isNotEmpty) word,
        ];
        expect(heard.join(), said);
        await _show(tester, const SizedBox());
      }
    },
  );

  testWidgets('a file that cannot go keeps its size in sight, and a screen '
      'reader hears why', (tester) async {
    await _show(
      tester,
      const CloudyAttachmentTile(
        name: 'film.mov',
        note: '48 MB',
        reason: 'Too large',
        state: CloudyAttachmentState.refused,
      ),
    );
    expect(find.text('48 MB'), findsOneWidget);
    expect(
      tester.getSemantics(find.bySemanticsLabel('film.mov')).value,
      '48 MB, Too large',
    );
  });

  testWidgets('one that was not taken is sent again by the button beside it, '
      'however wide it is, and by nothing else', (tester) async {
    final long = 'a line of a message that is wide ' * 4;
    for (final text in ['Short', long]) {
      var sent = 0;
      Widget message(CloudyMessageState state) => Align(
        alignment: Alignment.topCenter,
        child: CloudyMessage(
          text: text,
          state: state,
          reason: state == CloudyMessageState.failed ? 'Busy.' : null,
          onSendAgain: () => sent++,
        ),
      );
      final button = find.semantics.byLabel('Send again');
      await _show(tester, message(CloudyMessageState.sending));
      expect(button, findsNothing);
      await _show(tester, message(CloudyMessageState.failed));
      await tester.pumpAndSettle();
      final place = tester.getCenter(find.bySemanticsLabel('Send again'));
      await tester.tapAt(place);
      expect(sent, 1);
      // On its way out it sends nothing more.
      await _show(tester, message(CloudyMessageState.sending));
      await tester.pump(const Duration(milliseconds: 32));
      await tester.tapAt(place);
      await tester.pumpAndSettle();
      expect(sent, 1);
      expect(button, findsNothing);
      await _show(tester, const SizedBox());
    }
  });

  testWidgets('no state moves the words of a message or the one below it', (
    tester,
  ) async {
    for (final text in ['On my way', 'words that fill a whole line ' * 5]) {
      Widget messages(CloudyMessageState state) => ListView(
        children: [
          CloudyMessage(text: text, state: state),
          const CloudyMessage(text: 'The next one'),
        ],
      );
      Offset at(String text) => tester.getTopLeft(find.text(text));
      await _show(tester, messages(CloudyMessageState.queued));
      final stood = (at(text), at('The next one'));
      for (final state in [
        CloudyMessageState.sending,
        CloudyMessageState.sent,
        CloudyMessageState.seen,
      ]) {
        await _show(tester, messages(state));
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 32));
          expect((at(text), at('The next one')), stood, reason: '$state');
        }
      }
      await _show(tester, const SizedBox());
    }
  });

  for (final brightness in Brightness.values) {
    testWidgets('every word of a message on its way can be read all through '
        'its breath, ${brightness.name}', (tester) async {
      const key = ValueKey('page');
      await _show(
        tester,
        const RepaintBoundary(
          key: key,
          // What a message fades into.
          child: Material(
            child: Align(
              alignment: Alignment.topCenter,
              child: CloudyMessage(
                text: '/review it',
                code: true,
                state: CloudyMessageState.sending,
                attachments: [
                  CloudyAttachmentTile(name: 'bill.pdf', note: '48 KB'),
                ],
              ),
            ),
          ),
        ),
        brightness: brightness,
      );
      final p = CloudyTokens.of(tester.element(find.byKey(key))).palette;
      final wide = tester.getSize(find.byKey(key)).width.round();
      final strengths = <double>{};
      for (var i = 0; i < 24; i++) {
        await tester.pump(const Duration(milliseconds: 250));
        final pixels = await _pixels(tester, key);
        Color drawn(Offset at) {
          final i = 4 * (at.dy.round() * wide + at.dx.round());
          return Color.fromARGB(255, pixels[i], pixels[i + 1], pixels[i + 2]);
        }

        final texts = find.descendant(
          of: find.byKey(key),
          matching: find.byWidgetPredicate((w) => w is RichText),
        );
        expect(texts, findsNWidgets(3));
        for (final element in texts.evaluate()) {
          final paragraph = element.renderObject! as RenderParagraph;
          var strength = 1.0;
          for (RenderObject? at = paragraph; at != null; at = at.parent) {
            if (at is RenderCloudyFade) strength *= at.opacity;
          }
          strengths.add(strength);
          final ground = drawn(
            paragraph.localToGlobal(Offset.zero) - const Offset(4, 0),
          );
          void read(TextStyle? style, InlineSpan span) {
            if (span is! TextSpan) return;
            final own = style?.merge(span.style) ?? span.style;
            if (span.text?.trim().isNotEmpty ?? false) {
              final ink = Color.alphaBlend(
                own!.color!.withValues(alpha: strength),
                p.bg,
              );
              expect(
                contrastRatio(ink, ground),
                greaterThanOrEqualTo(4.5),
                reason: '"${span.text}" at $strength',
              );
            }
            for (final child in span.children ?? const <InlineSpan>[]) {
              read(own, child);
            }
          }

          read(null, paragraph.text);
        }
      }
      // It did breathe.
      expect(strengths.length, greaterThan(8));
      await _show(tester, const SizedBox());
    });
  }

  testWidgets('where nothing may move, a message on its way for long stands '
      'still', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await _show(
      tester,
      const CloudyMessage(text: 'Go on', state: CloudyMessageState.sending),
    );
    final strengths = <double>{};
    for (var i = 0; i < 24; i++) {
      await tester.pump(const Duration(milliseconds: 250));
      strengths.add(
        tester
            .renderObject<RenderCloudyFade>(
              find.ancestor(
                of: find.text('Go on'),
                matching: find.byType(CloudyFade),
              ),
            )
            .opacity,
      );
    }
    expect(strengths, hasLength(1));
  });

  testWidgets('what a message holds lives on when it is taken, read, or gets '
      'a neighbour', (tester) async {
    Widget message(CloudyMessageState state, {bool joined = false}) => Align(
      alignment: Alignment.topCenter,
      child: CloudyMessage(
        state: state,
        joinsAbove: joined,
        above: joined ? null : const Text('Mira'),
        reason: state == CloudyMessageState.queued ? 'Waiting.' : null,
        child: const TextField(),
      ),
    );
    await _show(tester, message(CloudyMessageState.queued));
    await tester.enterText(find.byType(TextField), 'half a sentence');
    for (final next in [
      message(CloudyMessageState.sent),
      message(CloudyMessageState.seen),
      message(CloudyMessageState.seen, joined: true),
    ]) {
      await _show(tester, next);
      await tester.pump(const Duration(milliseconds: 80));
      expect(find.text('half a sentence'), findsOneWidget);
    }
    await tester.pumpAndSettle();
  });

  group('in the chat', () {
    late CloudyChatController chat;
    late List<int> ids;
    late StateSetter change;

    setUp(() => chat = CloudyChatController());
    tearDown(() => chat.dispose());

    const page = ValueKey('page');

    Future<void> show(
      WidgetTester tester,
      Widget Function(int id) row, {
      int count = 30,
      CloudySentPlace place = CloudySentPlace.top,
      Widget? Function()? below,
    }) {
      ids = [for (var i = 0; i < count; i++) i];
      return _show(
        tester,
        StatefulBuilder(
          builder: (context, setState) {
            change = setState;
            return RepaintBoundary(
              key: page,
              child: CloudyChatView(
                controller: chat,
                sentPlace: place,
                itemCount: ids.length,
                idAt: (i) => ids[i],
                itemBuilder: (context, i) => row(ids[i]),
                below: below?.call(),
              ),
            );
          },
        ),
      );
    }

    testWidgets('a screen reader hears once that somebody types; the lines go '
        'up for the bubble and on up for its message, and no line moves for '
        'who reads further up', (tester) async {
      var types = false;
      await show(
        tester,
        (id) => CloudyMessage(
          text: id < 30 ? 'row $id' : 'a message of more than one line ' * 5,
          side: CloudyMessageSide.other,
        ),
        place: CloudySentPlace.end,
        below: () =>
            types ? const CloudyTypingBubble(label: 'Maya is typing') : null,
      );
      await tester.pumpAndSettle();
      double top(int id) => tester.getRect(find.text('row $id')).top;

      // Where a row stands in each picture of a second, or of so many.
      Future<List<double>> goes({int id = 29, int pictures = 62}) async => [
        for (var i = 0; i < pictures; i++)
          await tester
              .pump(const Duration(milliseconds: 16))
              .then((_) => top(id)),
      ];
      void expectUp(List<double> tops, double from) {
        expect(tops.last, lessThan(from - 20));
        for (var i = 1; i < tops.length; i++) {
          expect(tops[i], lessThanOrEqualTo(tops[i - 1] + 0.01));
        }
      }

      final stood = top(29);
      change(() => types = true);
      final typed = await goes();
      expectUp(typed, stood);
      expect(
        tester.getSemantics(find.byType(CloudyTypingBubble)),
        isSemantics(label: 'Maya is typing', isLiveRegion: true),
      );

      // The word that she types no more comes a moment before her message.
      change(() => types = false);
      final waits = await goes(pictures: 6);
      change(() => ids.add(30));
      expectUp([...waits, ...await goes()], typed.last);
      expect(find.byType(CloudyTypingBubble), findsNothing);
      expect(chat.atEnd, isTrue);

      // Taken away alone, the lines come down again.
      final rests = top(29);
      change(() => types = true);
      await goes();
      change(() => types = false);
      expect((await goes()).last, moreOrLessEquals(rests, epsilon: 0.5));

      await tester.drag(find.byType(CloudyChatView), const Offset(0, 900));
      await tester.pumpAndSettle();
      final read = find
          .textContaining('row ')
          .hitTestable()
          .evaluate()
          .map((row) => int.parse((row.widget as Text).data!.substring(4)))
          .first;
      final place = top(read);
      change(() => types = true);
      expect(await goes(id: read), everyElement(place));
      change(() {
        types = false;
        ids.add(31);
      });
      expect(await goes(id: read), everyElement(place));
    });

    testWidgets('only the last message that was read wears the check', (
      tester,
    ) async {
      const states = CloudyMessageState.values;
      final (sent, delivered, seen) = (states[2], states[3], states[4]);
      expect(
        (sent.name, delivered.name, seen.name),
        ('sent', 'delivered', 'seen'),
      );
      final state = <int, CloudyMessageState>{};
      await show(
        tester,
        (id) => CloudyMessage(
          text: 'row $id',
          state: state[id] ?? sent,
          side: id == 3 ? CloudyMessageSide.other : CloudyMessageSide.own,
        ),
        count: 5,
      );
      // Those with something of the accent under them.
      Future<List<int>> checked() async {
        await tester.pumpAndSettle();
        final view = find.byType(CloudyChatView);
        final page = tester.renderObject(
          find.ancestor(of: view, matching: find.byType(RepaintBoundary)).first,
        ) as RenderRepaintBoundary;
        final wide = page.size.width.round();
        final bytes = await tester.runAsync(() async {
          final image = await page.toImage();
          final data = await image.toByteData();
          image.dispose();
          return data!.buffer.asUint8List();
        });
        bool blue(int id) {
          final row = tester.getRect(find.text('row $id'));
          for (var y = row.bottom.ceil() + 9; y < row.bottom + 26; y++) {
            for (var x = wide - 40; x < wide; x++) {
              final i = 4 * (y * wide + x);
              if (bytes![i + 2] - bytes[i] > 80) return true;
            }
          }
          return false;
        }

        return [
          for (final id in ids)
            if (blue(id)) id,
        ];
      }

      expect(await checked(), isEmpty);
      change(() => state.addAll({0: delivered, 1: delivered, 2: delivered}));
      expect(await checked(), isEmpty);
      change(() => state.addAll({0: seen, 1: seen}));
      expect(await checked(), [1]);
      change(() => state.addAll({2: seen, 3: seen, 4: delivered}));
      expect(await checked(), [2]);
      change(() => state[4] = seen);
      expect(await checked(), [4]);
      change(() => ids.remove(4));
      expect(await checked(), [2]);
    });

    testWidgets(
      'what stands under an empty chat shows beside its placeholder',
      (tester) async {
        final handle = tester.ensureSemantics();
        for (final placeholder in [true, false]) {
          var count = 0;
          late StateSetter change;
          const key = ValueKey('chat');
          await _show(
            tester,
            RepaintBoundary(
              key: key,
              child: StatefulBuilder(
                builder: (context, setState) {
                  change = setState;
                  return CloudyChatView(
                    itemCount: count,
                    idAt: (i) => i,
                    itemBuilder: (context, i) => const CloudyMessage(
                      text: 'first message',
                      side: CloudyMessageSide.other,
                    ),
                    empty: placeholder
                        ? const Center(child: Text('Nothing here yet'))
                        : null,
                    below: const CloudyTypingBubble(label: 'Maya is typing'),
                  );
                },
              ),
            ),
          );
          Future<int> bubbleInk() async {
            final rect = tester.getRect(find.byType(CloudyTypingBubble));
            final at = tester.getTopLeft(find.byKey(key));
            final pixels = await _pixels(tester, key);
            final wide = tester.getSize(find.byKey(key)).width.round();
            var ink = 0;
            for (
              var y = (rect.top - at.dy).ceil();
              y < (rect.bottom - at.dy).floor();
              y++
            ) {
              for (
                var x = (rect.left - at.dx).ceil();
                x < (rect.right - at.dx).floor();
                x++
              ) {
                if (pixels[4 * (y * wide + x) + 3] > 60) ink++;
              }
            }
            return ink;
          }

          await tester.pump();
          for (var i = 0; i < 60; i++) {
            await tester.pump(const Duration(milliseconds: 16));
          }
          expect(find.bySemanticsLabel('Maya is typing'), findsOneWidget);
          expect(
            await bubbleInk(),
            greaterThan(100),
            reason: 'placeholder $placeholder',
          );
          // It stays through the first message coming, placeholder or not.
          change(() => count = 1);
          for (var i = 0; i < 40; i++) {
            await tester.pump(const Duration(milliseconds: 16));
            if (i % 4 == 0) {
              expect(
                await bubbleInk(),
                greaterThan(100),
                reason: 'placeholder $placeholder, frame $i',
              );
            }
          }
          await tester.pumpAndSettle();
          expect(await bubbleInk(), greaterThan(100));
        }
        handle.dispose();
      },
    );

    testWidgets(
      'the check under a message is whole whatever the gap under it',
      (tester) async {
        ({int count, int top, int bottom}) blue(List<int> bytes, int wide) {
          var count = 0;
          var top = 1 << 20;
          var bottom = -1;
          final rows = bytes.length ~/ (4 * wide);
          for (var y = 0; y < rows; y++) {
            for (var x = 0; x < wide; x++) {
              final i = 4 * (y * wide + x);
              if (bytes[i + 2] - bytes[i] > 60) {
                count++;
                if (y < top) top = y;
                if (y > bottom) bottom = y;
              }
            }
          }
          return (count: count, top: top, bottom: bottom);
        }

        Future<({List<int> bytes, int wide})> shot(Widget chat) async {
          const key = ValueKey('page');
          await _show(tester, RepaintBoundary(key: key, child: chat));
          await tester.pumpAndSettle();
          final box = tester.renderObject<RenderRepaintBoundary>(
            find.byKey(key),
          );
          return (
            bytes: await _pixels(tester, key),
            wide: box.size.width.round(),
          );
        }

        // A message with nothing under it: the check, whole.
        final alone = await shot(
          CloudyChatView(
            sentPlace: CloudySentPlace.end,
            itemCount: 1,
            idAt: (i) => i,
            itemBuilder: (context, i) => const CloudyMessage(
              text: 'first message',
              state: CloudyMessageState.seen,
            ),
          ),
        );
        final whole = blue(alone.bytes, alone.wide);
        expect(whole.count, greaterThan(0));
        for (final gap in [0.0, 4.0, 12.0, 18.0]) {
          for (final joins in [false, true]) {
            final two = await shot(
              CloudyChatView(
                sentPlace: CloudySentPlace.end,
                gapBefore: (i, over) => gap,
                itemCount: 2,
                idAt: (i) => i,
                itemBuilder: (context, i) => CloudyMessage(
                  text: i == 0 ? 'first message' : 'second',
                  joinsBelow: joins,
                  state: i == 0
                      ? CloudyMessageState.seen
                      : CloudyMessageState.sent,
                ),
              ),
            );
            final reason = 'gap $gap, joinsBelow $joins';
            expect(blue(two.bytes, two.wide), whole, reason: reason);
            expect(
              tester.getRect(find.byType(CloudyMessage).last).top,
              greaterThan(whole.bottom + 0.5),
              reason: reason,
            );
          }
        }
      },
    );

    testWidgets('the check moves on, and nothing under it jumps', (
      tester,
    ) async {
      final state = <int, CloudyMessageState>{};
      await show(
        tester,
        (id) => CloudyMessage(
          text: 'row $id',
          state: state[id] ?? CloudyMessageState.sent,
        ),
        count: 3,
      );
      await tester.pumpAndSettle();
      List<double> tops() => [
        for (var i = 0; i < 3; i++) tester.getRect(find.text('row $i')).top,
      ];
      final rest = tops();
      change(() => state[0] = CloudyMessageState.seen);
      await tester.pumpAndSettle();
      final checked = tops();
      change(() => state[1] = CloudyMessageState.seen);
      var before = checked;
      var moved = 0;
      for (var f = 0; f < 40; f++) {
        await tester.pump(const Duration(milliseconds: 16));
        final now = tops();
        for (var i = 0; i < 3; i++) {
          expect(
            (now[i] - before[i]).abs(),
            lessThan(3),
            reason: 'row $i, frame $f: ${before[i]} -> ${now[i]}',
          );
        }
        expect(
          now[2],
          closeTo(checked[2], 0.01),
          reason: 'frame $f: the row under the check moved',
        );
        if ((now[1] - before[1]).abs() > 0.01) moved++;
        before = now;
      }
      expect(moved, greaterThan(3), reason: 'it glides, it does not jump');
      await tester.pumpAndSettle();
      final settled = tops();
      expect(settled[0], closeTo(rest[0], 0.01));
      expect(settled[1], closeTo(rest[1], 0.01));
      expect(settled[2], closeTo(checked[2], 0.01));
    });

    testWidgets(
      'replacing the row that wore the check moves it to one that was '
      'read',
      (tester) async {
        const sent = CloudyMessageState.sent;
        const seen = CloudyMessageState.seen;
        final state = <int, CloudyMessageState>{0: seen, 1: seen};
        final ids = [0, 1, 2];
        late StateSetter change;
        const key = ValueKey('page');
        await _show(
          tester,
          RepaintBoundary(
            key: key,
            child: StatefulBuilder(
              builder: (context, setState) {
                change = setState;
                return CloudyChatView(
                  itemCount: ids.length,
                  idAt: (i) => ids[i],
                  itemBuilder: (context, i) => CloudyMessage(
                    text: 'row ${ids[i]}',
                    state: state[ids[i]] ?? sent,
                  ),
                );
              },
            ),
          ),
        );
        Future<List<int>> checked() async {
          await tester.pumpAndSettle();
          final pixels = await _pixels(tester, key);
          final box = tester.renderObject<RenderRepaintBoundary>(
            find.byKey(key),
          );
          final wide = box.size.width.round();
          bool blue(int id) {
            final row = tester.getRect(find.text('row $id'));
            for (var y = row.bottom.ceil() + 9; y < row.bottom + 26; y++) {
              for (var x = wide - 40; x < wide; x++) {
                final i = 4 * (y * wide + x);
                if (pixels[i + 2] - pixels[i] > 80) return true;
              }
            }
            return false;
          }

          return [
            for (final id in ids)
              if (blue(id)) id,
          ];
        }

        expect(await checked(), [1]);
        // Same length and order: the checked row now holds another, unread
        // message, and 0 is the last one read.
        change(
          () => ids
            ..[1] = 10
            ..[2] = 11,
        );
        expect(await checked(), [0]);
      },
    );

    testWidgets('a rebuild that changes nothing walks no row for the check', (
      tester,
    ) async {
      Future<int> callsFor(int count) async {
        var calls = 0;
        late StateSetter change;
        await _show(
          tester,
          StatefulBuilder(
            builder: (context, setState) {
              change = setState;
              return CloudyChatView(
                startAt: 0,
                itemCount: count,
                idAt: (i) {
                  calls++;
                  return i;
                },
                itemBuilder: (context, i) => CloudyMessage(
                  text: 'row $i',
                  side: i == 0
                      ? CloudyMessageSide.own
                      : CloudyMessageSide.other,
                  state: i == 0
                      ? CloudyMessageState.seen
                      : CloudyMessageState.sent,
                ),
              );
            },
          ),
        );
        await tester.pumpAndSettle();
        final before = calls;
        change(() {});
        await tester.pump();
        final rebuilt = calls - before;
        await _show(tester, const SizedBox());
        return rebuilt;
      }

      final short = await callsFor(60);
      final long = await callsFor(600);
      expect(long, short, reason: 'the cost does not grow with the chat');
      expect(short, lessThan(200));
    });

    testWidgets('a sent message that is taken back leaves no blank page', (
      tester,
    ) async {
      await show(tester, (id) => SizedBox(height: 60, child: Text('row $id')));
      change(() => ids.add(99));
      chat.sent(99);
      await tester.pumpAndSettle();
      expect(tester.getRect(find.text('row 99')).top, moreOrLessEquals(0));
      change(() => ids.remove(99));
      await tester.pumpAndSettle();
      expect(chat.atEnd, isTrue);
      expect(tester.getRect(find.text('row 29')).top, _window.height - 60);
    });

    for (final (what, place) in [
      ('a card that is answered', CloudySentPlace.top),
      ('a card that is answered', CloudySentPlace.end),
      ('a table that loses rows', CloudySentPlace.top),
    ]) {
      testWidgets('$what takes the chat down with it when it is higher than '
          'the page, sent messages at the ${place.name}', (tester) async {
        var low = false;
        final key = GlobalKey();
        await show(
          tester,
          (id) => id < 29
              ? SizedBox(height: 60, child: Text('row $id'))
              : KeyedSubtree(
                  key: key,
                  child: what == 'a table that loses rows'
                      ? CloudyDataTable(
                          columns: const [CloudyTableColumn(label: 'Name')],
                          rows: [
                            for (var i = 0; i < (low ? 2 : 60); i++)
                              CloudyTableRow(key: i, cells: [Text('name $i')]),
                          ],
                        )
                      : CloudyPermissionCard(
                          id: 'ask',
                          title: 'Run a command',
                          body: const SizedBox(height: 2400),
                          state: low
                              ? CloudyAskState.answered
                              : CloudyAskState.open,
                          onAllow: ({required always}) {},
                          onDeny: () => change(() => low = true),
                        ),
                ),
          place: place,
        );
        await tester.pumpAndSettle();
        expect(tester.getRect(find.byKey(key)).top, lessThan(-1500));
        final deny = find.text('Deny');
        if (deny.evaluate().isEmpty) {
          change(() => low = true);
        } else {
          await tester.tap(deny);
        }
        for (var frame = 0; frame < 40; frame++) {
          // One of them comes late, as on a phone that has more to do.
          await tester.pump(Duration(milliseconds: frame == 12 ? 150 : 16));
          expect(
            tester.getRect(find.byKey(key)).bottom,
            moreOrLessEquals(_window.height, epsilon: 0.1),
            reason: 'frame $frame',
          );
        }
        expect(tester.getRect(find.text('row 28')).top, greaterThan(300));
        expect(chat.atEnd, isTrue);
      });
    }

    testWidgets('no picture is without a line when a message higher than the '
        'page is taken away', (tester) async {
      await show(
        tester,
        (id) => SizedBox(height: id == 29 ? 2400 : 60, child: Text('row $id')),
      );
      await tester.pumpAndSettle();
      change(() => ids.remove(29));
      for (var frame = 0; frame < 30; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        final pixels = await _pixels(tester, page);
        final whole = [
          for (var i = 3; i < pixels.length; i += 4)
            if (pixels[i] == 255) i,
        ];
        expect(whole, isNotEmpty, reason: 'frame $frame');
      }
      await tester.pumpAndSettle();
      expect(tester.getRect(find.text('row 28')).bottom, _window.height);
    });

    testWidgets('something of the app that closes on a clock of its own leaves '
        'no empty page', (tester) async {
      var low = false;
      await show(
        tester,
        (id) => id < 29
            ? SizedBox(height: 60, child: Text('row $id'))
            : ClipRect(
                child: AnimatedAlign(
                  alignment: Alignment.topCenter,
                  heightFactor: low ? 0 : 1,
                  duration: const Duration(milliseconds: 300),
                  child: const SizedBox(height: 2400),
                ),
              ),
      );
      await tester.pumpAndSettle();
      change(() => low = true);
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.text('row 28')).bottom,
        moreOrLessEquals(_window.height, epsilon: 0.1),
      );
    });

    testWidgets('what gets lower at the end leaves no room over the box once '
        'the answer to a sent message has filled its own', (tester) async {
      var (free, full, line) = (true, true, true);
      await show(
        tester,
        (id) => switch (id) {
          100 => CloudyFold(open: free, child: const SizedBox(height: 200)),
          104 => CloudyFold(open: full, child: const SizedBox(height: 200)),
          _ => SizedBox(height: 60, child: Text('row $id')),
        },
        below: () => line ? const SizedBox(height: 40) : null,
      );
      change(() => ids.add(99));
      chat.sent(99);
      await tester.pumpAndSettle();
      change(() => ids.addAll([100, 101]));
      await tester.pumpAndSettle();
      Future<void> look(void Function() at) async {
        for (var frame = 0; frame < 50; frame++) {
          await tester.pump(const Duration(milliseconds: 16));
          at();
        }
      }

      double top(int id) => tester.getRect(find.text('row $id')).top;
      change(() => free = false);
      await look(() => expect(top(99), moreOrLessEquals(0, epsilon: 0.01)));

      for (final id in [102, 103, 105, 106, 107, 104]) {
        change(() => ids.add(id));
        await tester.pumpAndSettle();
      }
      final card = find.byType(CloudyFold).last;
      double foot() => tester.getRect(card).bottom;
      final (over, high, at) = (top(107), tester.getSize(card).height, foot());
      change(() => full = false);
      await look(() {
        expect(foot(), moreOrLessEquals(at, epsilon: 0.1));
        final now = tester.getSize(card).height;
        // The room over a row is never higher than the row.
        final gap = math.max(0, CloudySpace.part - now);
        final lost = high - now + gap;
        expect(top(107) - over, moreOrLessEquals(lost, epsilon: 0.1));
      });
      change(() => line = false);
      await tester.pumpAndSettle();
      expect(foot(), moreOrLessEquals(_window.height, epsilon: 0.1));
    });

    testWidgets('a line that is read stays where it is when something under it '
        'gets lower, also in a message that scrolls by itself', (tester) async {
      var open = true;
      await show(
        tester,
        (id) => switch (id) {
          28 => ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 200),
            child: SingleChildScrollView(
              child: Column(
                children: [
                  const SizedBox(height: 60, child: Text('row 28')),
                  CloudyFold(open: open, child: const SizedBox(height: 900)),
                ],
              ),
            ),
          ),
          29 => SizedBox(height: open ? 388 : 60, child: const Text('row 29')),
          _ => SizedBox(height: 60, child: Text('row $id')),
        },
      );
      await tester.pumpAndSettle();
      await tester.dragFrom(const Offset(200, 500), const Offset(0, 100));
      await tester.pumpAndSettle();
      final top = tester.getRect(find.text('row 28')).top;
      expect(top, greaterThan(10));
      change(() => open = false);
      await tester.pumpAndSettle();
      expect(tester.getRect(find.text('row 28')).top, top);
      expect(tester.getRect(find.text('row 29')).height, 60);
    });

    testWidgets('a finger on the page holds it while a card higher than that '
        'gets low, and the chat comes down once it lifts', (tester) async {
      var height = 2400.0;
      await show(
        tester,
        (id) =>
            SizedBox(height: id == 29 ? height : 60, child: Text('row $id')),
      );
      await tester.pumpAndSettle();
      final last = find.text('row 29');
      final top = tester.getRect(last).top;
      final finger = await tester.startGesture(const Offset(200, 300));
      await tester.pump(const Duration(milliseconds: 600));
      change(() => height = 60);
      await tester.pumpAndSettle();
      expect(tester.getRect(last).top, top);
      await finger.up();
      await tester.pumpAndSettle();
      expect(tester.getRect(last).bottom, _window.height);
    });

    CloudySteps steps(int lines, {bool more = false}) => CloudySteps(
      title: 'Read all of it',
      steps: [
        CloudyStep(
          id: 'step',
          kind: CloudyStepKind.read,
          words: 'Read it',
          details: (context) =>
              SizedBox(height: 20.0 * lines, child: const Text('the details')),
        ),
        if (more)
          const CloudyStep(
            id: 'more',
            kind: CloudyStepKind.read,
            words: 'Read more',
          ),
      ],
    );

    testWidgets('what a tap opens at the lower edge comes into sight and '
        'counts as nothing new', (tester) async {
      await show(
        tester,
        (id) =>
            id == 29 ? steps(9) : SizedBox(height: 60, child: Text('row $id')),
      );
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getCenter(find.text('Read it')));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.text('the details')).bottom,
        greaterThan(tester.getRect(find.text('Read it')).bottom),
      );
      expect(tester.getRect(find.byType(CloudySteps)).bottom, lessThan(601));
      expect(chat.newBelow, isFalse);
    });

    testWidgets('whoever opens something at the end sees all of it, and once '
        'it is shut goes along with the end as before', (tester) async {
      await show(
        tester,
        (id) =>
            id == 28 ? steps(9) : SizedBox(height: 60, child: Text('row $id')),
      );
      await tester.pumpAndSettle();
      final last = find.text('row 29');
      Future<void> tap({required int frames}) async {
        await tester.tapAt(tester.getCenter(find.text('Read it')));
        for (var frame = 0; frame < frames; frame++) {
          await tester.pump(const Duration(milliseconds: 16));
          expect(
            tester.getRect(last).bottom,
            moreOrLessEquals(_window.height, epsilon: 0.1),
            reason: 'frame $frame',
          );
        }
      }

      await tap(frames: 60);
      expect(find.text('the details'), findsOneWidget);
      // The next message comes while it still folds.
      await tap(frames: 12);
      change(() => ids.add(99));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.text('row 99')).bottom, _window.height);
    });

    testWidgets('a step that is opened stays where it is while the answer '
        'under it goes on', (tester) async {
      var lines = 2;
      await show(
        tester,
        (id) => switch (id) {
          29 => steps(3),
          30 => SizedBox(height: 20.0 * lines, child: const Text('answer')),
          _ => SizedBox(height: 60, child: Text('row $id')),
        },
        count: 31,
      );
      await tester.pumpAndSettle();
      Future<void> writes(int more, [void Function()? look]) async {
        for (var line = 0; line < more; line++) {
          change(() => lines++);
          for (var frame = 0; frame < 8; frame++) {
            await tester.pump(const Duration(milliseconds: 16));
            look?.call();
          }
        }
      }

      await writes(3);
      expect(chat.atEnd, isTrue);
      await tester.tapAt(tester.getCenter(find.text('Read it')));
      // Until it has unfolded.
      await writes(10);
      final at = tester.getRect(find.text('the details')).top;
      await writes(
        20,
        () => expect(tester.getRect(find.text('the details')).top, at),
      );
      expect(chat.atEnd, isFalse);
    });

    testWidgets('a screen reader hears of something new below, which only a '
        'dot shows', (tester) async {
      ids = [for (var i = 0; i < 30; i++) i];
      await _show(
        tester,
        StatefulBuilder(
          builder: (context, setState) {
            change = setState;
            return Column(
              children: [
                Expanded(
                  child: CloudyChatView(
                    controller: chat,
                    itemCount: ids.length,
                    idAt: (i) => ids[i],
                    itemBuilder: (context, i) =>
                        SizedBox(height: 60, child: Text('row ${ids[i]}')),
                  ),
                ),
                CloudyJumpRow(controller: chat, child: const Text('the box')),
              ],
            );
          },
        ),
      );
      chat.show(5);
      await tester.pumpAndSettle();
      expect(find.semantics.byLabel('To the end'), findsOneWidget);
      change(() => ids.add(99));
      await tester.pumpAndSettle();
      expect(find.semantics.byLabel('New below'), findsOneWidget);
    });

    testWidgets('steps are still open when they come back into reach', (
      tester,
    ) async {
      await show(
        tester,
        (id) =>
            id == 29 ? steps(3) : SizedBox(height: 60, child: Text('row $id')),
        count: 60,
      );
      ids = [...ids.skip(30), ...ids.take(30)];
      change(() {});
      chat.toEnd();
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getCenter(find.text('Read it')));
      await tester.pumpAndSettle();
      expect(find.text('the details'), findsOneWidget);
      chat.show(45);
      await tester.pumpAndSettle();
      expect(find.byType(CloudySteps), findsNothing);
      chat.toEnd();
      await tester.pumpAndSettle();
      expect(find.text('the details'), findsOneWidget);
    });

    testWidgets('a group opens with every step in it shut, also one that was '
        'open before the group was out of reach', (tester) async {
      var more = false;
      await show(
        tester,
        (id) => id == 29
            ? steps(3, more: more)
            : SizedBox(height: 60, child: Text('row $id')),
        count: 60,
      );
      ids = [...ids.skip(30), ...ids.take(30)];
      change(() {});
      chat.toEnd();
      await tester.pumpAndSettle();
      Future<void> tap(String words) async {
        await tester.tapAt(tester.getCenter(find.text(words)));
        await tester.pumpAndSettle();
      }

      Future<void> away() async {
        chat.show(45);
        await tester.pumpAndSettle();
        expect(find.byType(CloudySteps), findsNothing);
      }

      Future<void> back() async {
        chat.toEnd();
        await tester.pumpAndSettle();
      }

      // Another step joins the open one while nobody sees them.
      await tap('Read it');
      expect(find.text('the details'), findsOneWidget);
      await away();
      more = true;
      await back();
      await tap('Read all of it');
      expect(find.text('Read more'), findsOneWidget);
      expect(find.text('the details'), findsNothing);

      // The group is shut over an open one.
      await tap('Read it');
      expect(find.text('the details'), findsOneWidget);
      await tap('Read all of it');
      await tap('Read all of it');
      expect(find.text('Read more'), findsOneWidget);
      expect(find.text('the details'), findsNothing);

      await tap('Read it');
      await tap('Read all of it');
      await away();
      await back();
      await tap('Read all of it');
      expect(find.text('Read more'), findsOneWidget);
      expect(find.text('the details'), findsNothing);
    });

    testWidgets('a jump the app orders waits for the finger that holds the '
        'page', (tester) async {
      await show(tester, (id) => SizedBox(height: 60, child: Text('row $id')));
      final finger = await tester.startGesture(const Offset(200, 300));
      await finger.moveBy(const Offset(0, 100));
      await tester.pump();
      final at = tester.getRect(find.text('row 25')).top;
      chat.toEnd();
      for (var frame = 0; frame < 6; frame++) {
        await tester.pump(const Duration(milliseconds: 30));
      }
      expect(tester.getRect(find.text('row 25')).top, at);
      await finger.up();
      await tester.pumpAndSettle();
      expect(tester.getRect(find.text('row 29')).bottom, _window.height);
    });
  });
}
