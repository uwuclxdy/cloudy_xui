// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySendButton: no press ever does what the finger did not mean. The arrow
// and the square take turns on one tile, so each case is a press that spans
// the turn or comes right after it.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A typing box whose text is sent and whose answer then runs until stopped.
class _Box {
  bool text = true;
  bool running = false;
  bool sending = false;
  final List<String> heard = [];
  late StateSetter set;

  Widget build() => MaterialApp(
    theme: buildCloudyTheme(),
    home: Align(
      alignment: Alignment.bottomRight,
      child: StatefulBuilder(
        builder: (context, setState) {
          set = setState;
          return CloudySendButton(
            sending: sending,
            onEmpty: () => heard.add('empty'),
            onSend: text
                ? () => setState(() {
                    heard.add('send');
                    text = false;
                    running = true;
                  })
                : null,
            onStop: running
                ? () => setState(() {
                    heard.add('stop');
                    running = false;
                  })
                : null,
          );
        },
      ),
    ),
  );
}

void main() {
  final button = find.byType(CloudySendButton);

  testWidgets('a double tap on send does not stop what it started', (
    tester,
  ) async {
    final box = _Box();
    await tester.pumpWidget(box.build());
    final at = tester.getCenter(button);
    await tester.tapAt(at);
    await tester.pump(const Duration(milliseconds: 120));
    await tester.tapAt(at);
    await tester.pump(const Duration(milliseconds: 400));
    expect(box.heard, ['send']);
    await tester.tapAt(at);
    await tester.pumpAndSettle();
    expect(box.heard, ['send', 'stop'], reason: 'a later tap stops it');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tapAt(at);
    await tester.pumpAndSettle();
    expect(box.heard.last, 'empty');
  });

  for (final (from, text) in [('square', false), ('arrow', true)]) {
    testWidgets('a press that began on the $from does nothing once the other '
        'one has taken its place', (tester) async {
      final box = _Box()
        ..text = text
        ..running = !text;
      await tester.pumpWidget(box.build());
      final finger = await tester.startGesture(tester.getCenter(button));
      await tester.pump(const Duration(milliseconds: 50));
      box.set(() {
        box
          ..text = !text
          ..running = text;
      });
      // The turn is built first; then its 0.3 s pass while the one it began on
      // still fades, so what holds the press back is where it began.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 320));
      await finger.up();
      await tester.pumpAndSettle();
      expect(box.heard, isEmpty);
    });
  }

  testWidgets('with words and something running both stand there, each with '
      'its own name and its own press, and the end tile keeps its place', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final box = _Box()..running = true;
    await tester.pumpWidget(box.build());
    final all = tester.getRect(button);
    expect(all.size, const Size(86, 40));
    await tester.tap(find.bySemanticsLabel('Stop'));
    await tester.pumpAndSettle();
    expect(box.heard, ['stop']);
    final alone = tester.getRect(button);
    expect(
      alone,
      Rect.fromLTRB(all.right - 40, all.top, all.right, all.bottom),
    );
    expect(find.bySemanticsLabel('Stop'), findsNothing);
    await tester.tap(find.bySemanticsLabel('Send'));
    await tester.pumpAndSettle();
    expect(box.heard, ['stop', 'send']);
    handle.dispose();
  });

  testWidgets('a press leaves the field its cursor', (tester) async {
    final field = FocusNode();
    addTearDown(field.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: Scaffold(
          body: Row(
            children: [
              Expanded(child: TextField(focusNode: field, autofocus: true)),
              CloudySendButton(onSend: () {}),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    // A mouse outside a field takes its focus on every platform.
    await tester.tapAt(tester.getCenter(button), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(field.hasFocus, isTrue);
  });

  testWidgets('a send that waits for its answer takes no second press', (
    tester,
  ) async {
    final box = _Box()..sending = true;
    await tester.pumpWidget(box.build());
    await tester.tapAt(tester.getCenter(button));
    await tester.pump(const Duration(milliseconds: 400));
    expect(box.heard, isEmpty);
  });
}
