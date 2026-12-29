// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyChatView: what is read stays where it is, and only what is in sight is
// built. Places are read off the screen, never from the view's own numbers.
//
// ignore_for_file: unnecessary_type_name_in_constructor, cascade_invocations
// The constructors keep the package's spelling, and a step of a test stands on
// a line of its own.
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A message: its id, and lines of 20 px each.
class _Message {
  _Message(this.id, this.lines);

  final int id;
  int lines;

  /// The first line that is left of it.
  int first = 0;
}

class _Chat extends StatefulWidget {
  const _Chat({
    required this.messages,
    required this.controller,
    super.key,
    this.startAt,
    this.older = CloudyOlderMessages.none,
    this.onOlder,
  });

  final List<_Message> messages;
  final CloudyChatController controller;
  final Object? startAt;
  final CloudyOlderMessages older;
  final VoidCallback? onOlder;

  @override
  State<_Chat> createState() => _ChatState();
}

class _ChatState extends State<_Chat> {
  double keyboard = 0;
  CloudySentPlace place = CloudySentPlace.top;
  Widget? below;
  int built = 0;
  late CloudyOlderMessages older = widget.older;

  void change(VoidCallback how) => setState(how);

  @override
  Widget build(BuildContext context) {
    final messages = widget.messages;
    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: CloudyChatView(
        controller: widget.controller,
        startAt: widget.startAt,
        sentPlace: place,
        older: older,
        onOlder: widget.onOlder,
        below: below,
        itemCount: messages.length,
        idAt: (i) => messages[i].id,
        itemBuilder: (context, i) {
          built++;
          final message = messages[i];
          return Column(
            children: [
              for (var line = message.first; line < message.lines; line++)
                SizedBox(
                  key: ValueKey((message.id, line)),
                  height: 20,
                  width: double.infinity,
                  child: Text('${message.id} $line'),
                ),
            ],
          );
        },
      ),
    );
  }
}

void main() {
  const window = Size(400, 600);

  late CloudyChatController chat;
  late GlobalKey<_ChatState> key;

  setUp(() {
    chat = CloudyChatController();
    key = GlobalKey();
  });
  tearDown(() => chat.dispose());

  Future<void> show(
    WidgetTester tester,
    List<_Message> messages, {
    Object? startAt,
    CloudyOlderMessages older = CloudyOlderMessages.none,
    VoidCallback? onOlder,
    bool reduce = false,
  }) async {
    tester.view
      ..physicalSize = window
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      CloudyThemeBuilder(
        brightness: Brightness.dark,
        builder: (context, theme) => MaterialApp(
          theme: theme,
          home: MediaQuery(
            data: MediaQueryData(size: window, disableAnimations: reduce),
            child: Material(
              child: _Chat(
                key: key,
                messages: messages,
                controller: chat,
                startAt: startAt,
                older: older,
                onOlder: onOlder,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The top of a line on the screen; null while it is not there.
  double? top(WidgetTester tester, int message, [int line = 0]) {
    final found = find.byKey(ValueKey((message, line)));
    return found.evaluate().isEmpty ? null : tester.getRect(found).top;
  }

  /// The line that lies at [y]; null between two messages.
  (int, int)? lineOver(WidgetTester tester, double y) {
    for (final e in find.byType(SizedBox).evaluate()) {
      if (e.widget.key case ValueKey<(int, int)>(:final value)) {
        final box = e.renderObject! as RenderBox;
        final at = box.localToGlobal(Offset.zero).dy;
        if (at <= y && y < at + 20) return value;
      }
    }
    return null;
  }

  (int, int) lineAt(WidgetTester tester, double y) => lineOver(tester, y)!;

  List<_Message> mixed(int count) => [
    for (var i = 0; i < count; i++) _Message(i, 1 + i * 7 % 11),
  ];

  testWidgets('a chat of thousands opens at its end and builds what is in '
      'sight', (tester) async {
    await show(tester, mixed(5000));
    // 600 px hold at most 600 / 32 rows of one line and its gap, and one row
    // is made ready over the edge.
    expect(key.currentState!.built, lessThanOrEqualTo(20));
    expect(chat.atEnd, isTrue);
    final last = tester.getRect(find.byKey(const ValueKey((4999, 0))));
    expect(last.top, greaterThan(0));
    final (id, line) = lineAt(tester, 599);
    expect((id, line), (4999, mixed(5000).last.lines - 1));
    // Later it makes 250 px ready over the edge, and no more.
    await tester.pumpAndSettle();
    expect(key.currentState!.built, lessThanOrEqualTo(28));
  });

  testWidgets('the line under the finger stays under it while an answer comes, '
      'a row above folds, one leaves and the keyboard goes', (tester) async {
    final messages = mixed(60);
    await show(tester, messages);
    key.currentState!.change(() => key.currentState!.keyboard = 250);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CloudyChatView), const Offset(0, 900));
    await tester.pumpAndSettle();

    final finger = await tester.startGesture(const Offset(200, 150));
    await finger.moveBy(const Offset(0, 30));
    await tester.pump();
    var y = 180.0;
    final held = lineAt(tester, y);
    final grip = y - top(tester, held.$1, held.$2)!;
    final state = key.currentState!;
    final random = math.Random(3);
    for (var piece = 0; piece < 200; piece++) {
      final by = random.nextInt(9) - 4.0;
      await finger.moveBy(Offset(0, by));
      y += by;
      state.change(() {
        messages.last.lines++;
        if (state.keyboard > 0) state.keyboard -= 2;
        final above = messages.indexWhere((m) => m.id == held.$1) - 1;
        if (piece % 40 == 10) messages[above].lines = 1;
        if (piece % 40 == 20) messages[above].lines = 9;
        if (piece % 40 == 30) messages.removeAt(above);
      });
      await tester.pump(const Duration(milliseconds: 8));
      expect(
        y - top(tester, held.$1, held.$2)!,
        moreOrLessEquals(grip, epsilon: 0.01),
        reason: 'after piece $piece',
      );
    }
    await finger.up();
    await tester.pumpAndSettle();
  });

  testWidgets('a line inside a long message stays while lines above it in the '
      'same message go', (tester) async {
    final messages = [_Message(0, 3), _Message(1, 90), _Message(2, 3)];
    await show(tester, messages);
    await tester.drag(find.byType(CloudyChatView), const Offset(0, 500));
    await tester.pumpAndSettle();
    final (id, line) = lineAt(tester, 1);
    expect(id, 1);
    final read = top(tester, 1, line + 1);
    for (final gone in [5, 2, 9]) {
      key.currentState!.change(() => messages[1].first = gone);
      await tester.pump();
      expect(top(tester, 1, line + 1), read, reason: '$gone lines left');
    }
  });

  testWidgets('older messages load near the top and nothing that is read '
      'moves', (tester) async {
    final messages = [
      for (final m in mixed(30)) _Message(m.id + 1000, m.lines),
    ];
    var asked = 0;
    await show(
      tester,
      messages,
      older: CloudyOlderMessages.idle,
      onOlder: () => asked++,
    );
    await tester.pumpAndSettle();
    expect(asked, 0);
    for (var i = 0; i < 12 && asked == 0; i++) {
      await tester.drag(find.byType(CloudyChatView), const Offset(0, 400));
      await tester.pumpAndSettle();
    }
    expect(asked, 1);
    final state = key.currentState!;
    state.change(() => state.older = CloudyOlderMessages.loading);
    await tester.pump();
    final read = lineAt(tester, 300);
    final at = top(tester, read.$1, read.$2);
    state.change(() {
      state.older = CloudyOlderMessages.none;
      messages.insertAll(0, mixed(20));
    });
    for (var frame = 0; frame < 30; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(top(tester, read.$1, read.$2), at, reason: 'frame $frame');
    }
    expect(asked, 1);
  });

  testWidgets('a sent message goes to the top and stands while its answer '
      'fills the page, and from there the chat glides along with the answer to '
      'its last line', (tester) async {
    final messages = mixed(40);
    await show(tester, messages);
    final state = key.currentState!;
    state.change(() => messages.add(_Message(900, 2)));
    chat.sent(900);
    final way = <double>[];
    for (var frame = 0; frame < 90; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      if (top(tester, 900) case final at?) way.add(at);
    }
    // Always up, never past its place.
    for (var i = 1; i < way.length; i++) {
      expect(way[i], lessThanOrEqualTo(way[i - 1] + 0.01));
    }
    expect(way.last, moreOrLessEquals(0, epsilon: 0.01));
    state.change(() => messages.add(_Message(901, 1)));
    // A line every eighth of a second. The two of the message, the gap of 12
    // and 27 lines are 592 px high.
    var read = 0.0;
    for (var line = 1; line < 80; line++) {
      state.change(() => messages.last.lines++);
      for (var frame = 0; frame < 8; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        final at = top(tester, 901, math.max(0, line - 20))!;
        if (line < 27) {
          expect(top(tester, 900), moreOrLessEquals(0, epsilon: 0.01));
        } else if (frame > 0) {
          // It rides a line of 20 px, and only ever up.
          expect(read - at, inInclusiveRange(-0.01, 6), reason: 'line $line');
        }
        read = at;
      }
      read = top(tester, 901, math.max(0, line - 19))!;
      expect(chat.atEnd, isTrue);
    }
    await tester.pumpAndSettle();
    expect(lineAt(tester, 599), (901, 79));
    expect(chat.newBelow, isFalse);
  });

  testWidgets('between people a sent message stands at the end, from wherever '
      'it was sent and however long it is, and what comes next stands under '
      'it', (tester) async {
    final messages = mixed(40);
    await show(tester, messages);
    final state = key.currentState!;
    state.change(() => state.place = CloudySentPlace.end);
    Future<void> sends(int id, int lines) async {
      state.change(() => messages.add(_Message(id, lines)));
      chat.sent(id);
      await tester.pumpAndSettle();
      expect(top(tester, id, lines - 1), 580, reason: '$id');
      expect(chat.atEnd, isTrue);
    }

    final last = top(tester, 39)!;
    await sends(900, 2);
    expect(top(tester, 39), last - 2 * 20 - 12);
    // Longer than the window, and more than one before anything has settled.
    state.change(() => messages.add(_Message(901, 1)));
    chat.sent(901);
    await tester.pump(const Duration(milliseconds: 50));
    await sends(902, 45);
    // A little further up, and far.
    await tester.drag(find.byType(CloudyChatView), const Offset(0, 700));
    await tester.pumpAndSettle();
    expect(chat.atEnd, isFalse);
    await sends(903, 1);
    chat.show(2);
    await tester.pumpAndSettle();
    await sends(904, 1);

    state.change(() => messages.add(_Message(905, 3)));
    await tester.pumpAndSettle();
    expect(top(tester, 905, 2), 580);
    // One that goes again leaves no hole over the box.
    state.change(messages.removeLast);
    await tester.pumpAndSettle();
    expect(top(tester, 904), 580);
  });

  testWidgets('a short chat between people stands at the top until a message '
      'fills the page, and another place for the next one moves none', (
    tester,
  ) async {
    final messages = [_Message(0, 10)];
    await show(tester, messages);
    final state = key.currentState!;
    state.change(() => state.place = CloudySentPlace.end);
    // What the first line goes up by: 10 lines and 11 of each message, with 12
    // between two, are 432 and 664 px of the 600 there are.
    for (final (id, up) in [(900, 0.0), (901, 64.0)]) {
      state.change(() => messages.add(_Message(id, 11)));
      chat.sent(id);
      await tester.pumpAndSettle();
      expect(
        top(tester, 0, 9),
        moreOrLessEquals(180 - up, epsilon: 0.01),
        reason: '$id',
      );
    }
    state.change(() => state.place = CloudySentPlace.top);
    await tester.pumpAndSettle();
    expect(top(tester, 901, 10), 580);
  });

  testWidgets('the first message of an empty chat is seen from its first line, '
      'whether what stands under it stays or goes', (tester) async {
    const line = SizedBox(key: ValueKey('line'), height: 40);
    for (final stays in [true, false]) {
      for (final lines in [2, 45]) {
        final reason = 'stays $stays, $lines lines';
        final messages = <_Message>[];
        await show(tester, messages);
        final state = key.currentState!;
        state.change(() => state.below = line);
        await tester.pumpAndSettle();
        state.change(() {
          messages.add(_Message(0, lines));
          if (!stays) state.below = null;
        });
        await tester.pumpAndSettle();
        expect(top(tester, 0), 0, reason: reason);
        // Of one that is higher than the page there is more to see.
        expect(chat.newBelow, lines == 45, reason: reason);
        if (stays && lines == 2) {
          expect(
            tester.getRect(find.byKey(line.key!)).top,
            40 + CloudySpace.part,
          );
        }
        await tester.pumpWidget(const SizedBox());
      }
    }
  });

  testWidgets('a reader further up keeps their line while all messages go and '
      'come back over what stands under them', (tester) async {
    final messages = mixed(40);
    await show(tester, messages);
    final state = key.currentState!;
    state.change(() => state.below = const SizedBox(height: 40));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CloudyChatView), const Offset(0, 120));
    await tester.pumpAndSettle();
    final (id, line) = lineOver(tester, 300) ?? lineAt(tester, 320);
    final was = top(tester, id, line)!;
    final all = [...messages];
    state.change(messages.clear);
    await tester.pumpAndSettle();
    expect(top(tester, id, line), isNull);
    state.change(() => messages.addAll(all));
    await tester.pumpAndSettle();
    expect(top(tester, id, line), moreOrLessEquals(was, epsilon: 0.01));
  });

  testWidgets('a long message that is sent as the keyboard goes rises to its '
      'place and does not sink back', (tester) async {
    final messages = mixed(40);
    await show(tester, messages);
    final state = key.currentState!;
    state.change(() => state.keyboard = 300);
    await tester.pumpAndSettle();
    state.change(() => messages.add(_Message(900, 20)));
    chat.sent(900);
    var last = double.infinity;
    for (var frame = 0; frame < 90; frame++) {
      state.change(() => state.keyboard = math.max(0, 300 - 20.0 * frame));
      await tester.pump(const Duration(milliseconds: 16));
      if (top(tester, 900) case final at?) {
        expect(at, lessThanOrEqualTo(last + 0.01), reason: 'frame $frame');
        last = at;
      }
    }
    // Half of the 600 px stay free under its 400.
    expect(last, moreOrLessEquals(-100, epsilon: 0.5));
  });

  testWidgets('a reader at the end goes along with an answer however fast it '
      'is written, while what comes whole stops at its first line', (
    tester,
  ) async {
    final messages = mixed(40);
    await show(tester, messages);
    await tester.pumpAndSettle();
    final state = key.currentState!;
    state.change(() => messages.add(_Message(900, 4)));
    await tester.pumpAndSettle();
    for (var line = 0; line < 80; line++) {
      state.change(() => messages.last.lines++);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pumpAndSettle();
    expect(lineAt(tester, 599), (900, 83));
    expect(chat.atEnd, isTrue);

    // At once, and in three pieces that follow right on each other.
    for (final (id, pieces) in [(901, 1), (902, 3)]) {
      state.change(() => messages.add(_Message(id, 90 ~/ pieces)));
      for (var piece = 1; piece < pieces; piece++) {
        await tester.pump(const Duration(milliseconds: 50));
        state.change(() => messages.last.lines += 90 ~/ pieces);
      }
      await tester.pumpAndSettle();
      expect(top(tester, id), moreOrLessEquals(0, epsilon: 0.5));
      expect((chat.atEnd, chat.newBelow), (false, true));
      chat.toEnd();
      await tester.pumpAndSettle();
      expect(lineAt(tester, 599), (id, 89));
    }
  });

  testWidgets('any scroll lets go of an answer until the reader is back at the '
      'end, and a tap does not', (tester) async {
    final messages = mixed(40);
    await show(tester, messages);
    await tester.pumpAndSettle();
    final state = key.currentState!;
    state.change(() => messages.add(_Message(900, 4)));
    final view = find.byType(CloudyChatView);

    Future<void> writes(int frames, [void Function()? look]) async {
      for (var frame = 0; frame < frames; frame++) {
        if (frame % 6 == 0) state.change(() => messages.last.lines++);
        await tester.pump(const Duration(milliseconds: 16));
        look?.call();
      }
    }

    Future<void> drag(Offset by) async {
      final finger = await tester.startGesture(const Offset(200, 300));
      for (var step = 0; step < 10; step++) {
        await finger.moveBy(by / 10);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await finger.up();
    }

    final ways = <String, Future<void> Function()>{
      'a short pull': () => drag(const Offset(0, 24)),
      'a fling': () async {
        await tester.fling(view, const Offset(0, 100), 1500);
        await writes(120);
      },
      'the wheel': () async {
        final mouse = TestPointer(9, PointerDeviceKind.mouse)
          ..hover(const Offset(200, 300));
        await tester.sendEventToBinding(mouse.scroll(const Offset(0, -20)));
        await tester.pump();
      },
      'a screen reader': () async {
        tester.semantics.scrollDown();
        await writes(60);
      },
      'a finger that rests': () async {
        final finger = await tester.startGesture(const Offset(200, 300));
        await writes(60);
        await finger.up(timeStamp: const Duration(seconds: 1));
      },
    };
    for (final MapEntry(key: way, value: scrolls) in ways.entries) {
      chat.toEnd();
      await writes(60);
      expect(chat.atEnd, isTrue, reason: way);
      await tester.tapAt(const Offset(200, 300));
      await writes(60);
      expect(chat.atEnd, isTrue, reason: 'a tap, before $way');

      await scrolls();
      await tester.pump(const Duration(milliseconds: 16));
      final read = lineAt(tester, 100);
      final at = top(tester, read.$1, read.$2);
      await writes(
        90,
        () => expect(top(tester, read.$1, read.$2), at, reason: way),
      );
      expect((chat.atEnd, chat.newBelow), (false, true), reason: way);
    }
    for (var pulls = 0; pulls < 40 && !chat.atEnd; pulls++) {
      await drag(const Offset(0, -500));
      await tester.pumpAndSettle();
    }
    await writes(90);
    await tester.pumpAndSettle();
    expect(lineAt(tester, 599), (900, messages.last.lines - 1));
  });

  testWidgets('the keyboard takes room from the end and gives it back; '
      'further up nothing moves', (tester) async {
    await show(tester, mixed(60));
    await tester.pumpAndSettle();
    final state = key.currentState!;
    Future<void> keyboard(double from, double to) async {
      for (var i = 1; i <= 10; i++) {
        state.change(() => state.keyboard = from + (to - from) * i / 10);
        await tester.pump(const Duration(milliseconds: 16));
        if (chat.atEnd) {
          expect(lineAt(tester, 599 - state.keyboard).$1, 59);
        }
      }
      await tester.pumpAndSettle();
    }

    final last = top(tester, 59);
    await keyboard(0, 300);
    expect(top(tester, 59), last! - 300);
    await keyboard(300, 0);
    expect(top(tester, 59), last);

    await tester.drag(find.byType(CloudyChatView), const Offset(0, 500));
    await tester.pumpAndSettle();
    final read = lineAt(tester, 100);
    final at = top(tester, read.$1, read.$2);
    await keyboard(0, 300);
    expect(top(tester, read.$1, read.$2), at);
    await keyboard(300, 0);
    expect(top(tester, read.$1, read.$2), at);
  });

  testWidgets('a finger that catches the chat on its way to the end holds it '
      'there', (tester) async {
    await show(tester, mixed(200));
    await tester.drag(find.byType(CloudyChatView), const Offset(0, 1200));
    await tester.pumpAndSettle();
    chat.toEnd();
    for (var frame = 0; frame < 6; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final finger = await tester.startGesture(const Offset(200, 300));
    await tester.pump();
    final held = lineAt(tester, 300);
    final at = top(tester, held.$1, held.$2);
    for (var frame = 0; frame < 20; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(top(tester, held.$1, held.$2), at);
    }
    await finger.up();
    await tester.pumpAndSettle();
    expect(chat.atEnd, isFalse);
  });

  testWidgets('a finger that catches a fling holds its line while an answer '
      'comes and the app orders the way to the end', (tester) async {
    final messages = mixed(200);
    await show(tester, messages);
    await tester.fling(find.byType(CloudyChatView), const Offset(0, 300), 5000);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    final finger = await tester.startGesture(const Offset(200, 300));
    await tester.pump();
    final held = lineAt(tester, 300);
    final at = top(tester, held.$1, held.$2);
    chat.toEnd();
    for (var frame = 0; frame < 20; frame++) {
      key.currentState!.change(() {
        messages.last.lines++;
        messages.firstWhere((m) => m.id == held.$1 - 1).lines++;
      });
      await tester.pump(const Duration(milliseconds: 16));
      expect(top(tester, held.$1, held.$2), at, reason: 'frame $frame');
    }
    await finger.up();
    await tester.pumpAndSettle();
    expect(chat.atEnd, isTrue);
  });

  testWidgets('a finger that catches a far jump holds what it landed on, and '
      'the messages round it follow one another', (tester) async {
    await show(tester, mixed(5000));
    // A jump up shows its goal over what it leaves: once caught there, once
    // on what is left.
    for (final (edge, goal) in [(20.0, true), (580.0, false)]) {
      chat.toEnd();
      await tester.pumpAndSettle();
      chat.show(17);
      for (var frame = 0; frame < 6; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      final y = [
        edge,
        300 + (edge - 300) * 0.93,
      ].firstWhere((y) => lineOver(tester, y) != null);
      final held = lineAt(tester, y);
      expect(held.$1 < 100, goal, reason: 'under a finger at $y');
      final finger = await tester.startGesture(Offset(200, y));
      await tester.pump();
      final at = top(tester, held.$1, held.$2);
      for (var frame = 0; frame < 40; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(top(tester, held.$1, held.$2), at);
      }
      final ids = {
        for (final e in find.byType(SizedBox).evaluate())
          if (e.widget.key case ValueKey<(int, int)>(:final value))
            if (window.contains(
              (e.renderObject! as RenderBox).localToGlobal(Offset.zero),
            ))
              value.$1,
      }.toList()..sort();
      expect(ids.last - ids.first, ids.length - 1, reason: '$ids');
      await finger.up();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('messages that come between while it goes to the end do not '
      'stop it', (tester) async {
    final messages = mixed(200);
    await show(tester, messages);
    await tester.drag(find.byType(CloudyChatView), const Offset(0, 1200));
    await tester.pumpAndSettle();
    chat.toEnd();
    for (var frame = 0; frame < 3; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    key.currentState!.change(() {
      messages.insertAll(195, [
        for (var i = 0; i < 40; i++) _Message(1000 + i, 6),
      ]);
    });
    await tester.pumpAndSettle();
    expect(lineAt(tester, 599).$1, 199);
  });

  testWidgets('a message that fades out is not asked for again when the text '
      'size changes meanwhile', (tester) async {
    final texts = [for (var i = 0; i < 8; i++) 'Message $i'];
    var scale = 1.0;
    late StateSetter change;
    await tester.pumpWidget(
      CloudyThemeBuilder(
        brightness: Brightness.dark,
        builder: (context, theme) => MaterialApp(
          theme: theme,
          home: StatefulBuilder(
            builder: (context, setState) {
              change = setState;
              return MediaQuery(
                data: MediaQueryData(textScaler: TextScaler.linear(scale)),
                child: Material(
                  child: CloudyChatView(
                    itemCount: texts.length,
                    idAt: (i) => texts[i],
                    itemBuilder: (context, i) => Text(
                      texts[i],
                      textScaler: MediaQuery.textScalerOf(context),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    change(texts.clear);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.text('Message 7'), findsOneWidget);
    change(() => scale = 1.3);
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(find.text('Message 7'), findsNothing);
  });

  testWidgets('it goes to a message far out of reach, and back to the end', (
    tester,
  ) async {
    await show(tester, mixed(5000));
    chat.show(17);
    await tester.pumpAndSettle();
    expect(top(tester, 17), moreOrLessEquals(0, epsilon: 0.5));
    expect(chat.inSight(17), isTrue);
    chat.toEnd();
    await tester.pumpAndSettle();
    expect(chat.atEnd, isTrue);
    expect(lineAt(tester, 599).$1, 4999);
  });

  testWidgets('a short chat stands at the top and does not scroll', (
    tester,
  ) async {
    await show(tester, [_Message(0, 2), _Message(1, 2)]);
    await tester.pumpAndSettle();
    expect(top(tester, 0), 0);
    await tester.drag(find.byType(CloudyChatView), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(top(tester, 0), 0);
  });

  testWidgets('under reduced motion a sent message is at the top at once, and '
      'between people at the end', (tester) async {
    final messages = mixed(40);
    await show(tester, messages, reduce: true);
    final state = key.currentState!;
    Future<void> sends(_Message message, CloudySentPlace place) async {
      state
        ..change(() => state.place = place)
        ..change(() => messages.add(message));
      chat.sent(message.id);
      await tester.pump();
      await tester.pump();
    }

    // Longer than the window, which stands at its end all the same.
    await sends(_Message(900, 45), CloudySentPlace.end);
    expect(top(tester, 900, 44), moreOrLessEquals(580, epsilon: 0.01));
    await sends(_Message(901, 2), CloudySentPlace.top);
    expect(top(tester, 901), moreOrLessEquals(0, epsilon: 0.01));
    await tester.pumpAndSettle();
  });

  testWidgets('a field being typed in lives on out of reach', (tester) async {
    final messages = mixed(200);
    tester.view
      ..physicalSize = window
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      CloudyThemeBuilder(
        brightness: Brightness.dark,
        builder: (context, theme) => MaterialApp(
          theme: theme,
          home: Material(
            child: CloudyChatView(
              controller: chat,
              itemCount: messages.length,
              idAt: (i) => messages[i].id,
              itemBuilder: (context, i) => i == 199
                  ? const TextField()
                  : SizedBox(height: messages[i].lines * 20),
            ),
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'half a sentence');
    await tester.pumpAndSettle();
    await tester.fling(find.byType(CloudyChatView), const Offset(0, 500), 6000);
    await tester.pumpAndSettle();
    expect(chat.inSight(199), isFalse);
    chat.toEnd();
    await tester.pumpAndSettle();
    expect(find.text('half a sentence'), findsOneWidget);
  });
}
