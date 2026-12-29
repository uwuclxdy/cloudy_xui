// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Copying from a code block, a copy chip or an answer: whoever copies is told
// how it went, never that something is on the clipboard which is not, and a
// write runs once per press.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

typedef _Write = FutureOr<void> Function()?;

/// Each affordance: its rest name and how it is built round a write.
final Map<String, (String, Widget Function(_Write write))> _hosts = {
  'code block': (
    'Copy code',
    (write) => CloudyCodeBlock(code: 'cargo build', onCopy: write),
  ),
  'copy chip': (
    'Copy',
    (write) => CloudyCopyChip(value: 'box.example.net', onCopy: write),
  ),
  'answer tools': (
    'Copy the answer',
    (write) => CloudyAnswerTools(onCopy: write),
  ),
};

/// What a screen reader calls the affordance now.
String _name(WidgetTester tester) => [
  for (final node in tester.semantics.simulatedAccessibilityTraversal())
    if (node.flagsCollection.isButton) node.label,
].single;

void main() {
  for (final MapEntry(key: host, value: (rest, build)) in _hosts.entries) {
    group(host, () {
      late StateSetter rebuild;
      late _Write write;

      Future<void> pump(WidgetTester tester) => tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(),
          home: Center(
            child: StatefulBuilder(
              builder: (context, setState) {
                rebuild = setState;
                return build(write);
              },
            ),
          ),
        ),
      );

      Future<void> press(WidgetTester tester) async {
        await tester.tap(find.bySemanticsLabel(RegExp('^(Cop|Could)')));
        await tester.pump();
      }

      testWidgets('says how the write went for as long as "Copied" stands', (
        tester,
      ) async {
        for (final (went, said) in <(_Write, String)>[
          (() {}, 'Copied'),
          (() async {}, 'Copied'),
          (() => throw StateError('refused'), "Couldn't copy"),
          (() async => throw StateError('refused'), "Couldn't copy"),
        ]) {
          write = went;
          await pump(tester);
          expect(_name(tester), rest);
          await press(tester);
          await tester.pump();
          expect(tester.takeException(), isNull);
          expect(_name(tester), said);
          await tester.pump(
            CloudyMotion.copied - const Duration(milliseconds: 1),
          );
          expect(_name(tester), said);
          await tester.pump(const Duration(milliseconds: 1));
          expect(_name(tester), rest);
          await tester.pumpAndSettle();
        }
      });

      testWidgets('a write under way says nothing yet and takes no other '
          'press', (tester) async {
        final under = Completer<void>();
        var writes = 0;
        write = () {
          writes++;
          return under.future;
        };
        await pump(tester);
        await press(tester);
        await press(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect((writes, _name(tester)), (1, rest));
        under.complete();
        await tester.pump();
        await tester.pump();
        expect(_name(tester), 'Copied');
        await tester.pumpAndSettle(CloudyMotion.copied);
      });

      testWidgets(
        'an app that builds anew while it writes still shows how that '
        'write went',
        (tester) async {
          final under = Completer<void>();
          write = () => under.future;
          await pump(tester);
          await press(tester);
          rebuild(() => write = () {});
          await tester.pump();
          under.completeError(StateError('refused'));
          await tester.pump();
          await tester.pump();
          expect(_name(tester), "Couldn't copy");
          await tester.pumpAndSettle(CloudyMotion.copied);
        },
      );

      testWidgets('left in the middle it leaves nothing behind', (
        tester,
      ) async {
        final under = Completer<void>();
        write = () => under.future;
        await pump(tester);
        await press(tester);
        await tester.pumpWidget(const SizedBox());
        under.completeError(StateError('refused'));
        await tester.pump();
        write = () {};
        await pump(tester);
        await press(tester);
        await tester.pumpWidget(const SizedBox());
        expect(tester.takeException(), isNull);
      });
    });
  }
}
