// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Several notices at once: the worst is the one in sight, none is lost under
// it, and what comes, goes or turns worse on the way never leaves one standing
// that is over.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/gestures.dart' show TapGestureRecognizer;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/table_announce.dart' show Announcements;

const CloudyCallout _missed = CloudyCallout(
  title: 'Some messages may be missing',
  body: 'They are read again in a minute.',
);
const CloudyCallout _dialog = CloudyCallout(
  variant: CloudyCalloutVariant.warning,
  title: 'Waiting on a dialog',
  body: 'Answer it at the computer.',
);

CloudyCallout _refused(VoidCallback onRetry) => CloudyCallout(
  variant: CloudyCalloutVariant.danger,
  title: 'The computer refused the message',
  body: 'This phone may only watch.',
  actions: [
    CloudyPressable(
      onPressed: onRetry,
      semanticLabel: 'Try again',
      child: const SizedBox(width: 80, height: 40),
    ),
  ],
);

Future<void> _show(
  WidgetTester tester,
  List<CloudyCallout> notices, {
  bool shut = false,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme(),
      home: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 377,
          child: CloudyNotices(
            notices: notices,
            shut: shut,
            margin: const EdgeInsets.only(bottom: 8),
          ),
        ),
      ),
    ),
  );
}

/// The texts in sight, top to bottom.
List<String> _texts(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(find.byType(Text)))
    text.data ?? text.textSpan!.toPlainText(),
];

double _height(WidgetTester tester) =>
    tester.getSize(find.byType(CloudyNotices)).height;

void main() {
  testWidgets('the worst leads with how many more there are; a tap shows all, '
      'each opens to its reason, and a tap on the first folds them', (
    tester,
  ) async {
    var retries = 0;
    await _show(tester, [
      _missed,
      _dialog,
      _refused(() => retries++),
    ], shut: true);
    expect(_texts(tester), ['The computer refused the message', '+2']);
    await tester.tap(find.text('The computer refused the message'));
    await tester.pumpAndSettle();
    expect(_texts(tester), [
      'The computer refused the message',
      'This phone may only watch.',
      'Waiting on a dialog',
      'Some messages may be missing',
    ]);
    await tester.tap(find.bySemanticsLabel('Try again'));
    expect(retries, 1);
    await tester.tap(find.text('Some messages may be missing'));
    await tester.pumpAndSettle();
    expect(_texts(tester).last, 'They are read again in a minute.');
    await tester.tap(find.text('The computer refused the message'));
    await tester.pumpAndSettle();
    expect(_texts(tester), ['The computer refused the message', '+2']);
  });

  testWidgets('they come out one after the other: never two rows at once with '
      'less than their room', (tester) async {
    await _show(tester, [_missed, _dialog, _refused(() {})], shut: true);
    double room(String title) {
      final words = find.text(title);
      if (words.evaluate().isEmpty) return 0;
      final fold = find.ancestor(of: words, matching: find.byType(CloudyFold));
      return tester.getSize(fold.last).height;
    }

    for (final opens in [true, false]) {
      await tester.tap(find.text('The computer refused the message'));
      await tester.pump();
      final rooms = <(double, double)>[];
      while (tester.hasRunningAnimations) {
        await tester.pump(const Duration(milliseconds: 16));
        rooms.add((
          room('Waiting on a dialog'),
          room('Some messages may be missing'),
        ));
      }
      final (first, second) = opens ? rooms.last : rooms.first;
      expect([first, second], everyElement(greaterThan(40)));
      expect(rooms.any((now) => now.$1 > 0 && now.$1 < first), isTrue);
      for (final (above, below) in rooms) {
        if (below > 0) expect(above, moreOrLessEquals(first, epsilon: 0.01));
      }
    }
  });

  testWidgets('one alone shows its reason, or with little room opens to it', (
    tester,
  ) async {
    await _show(tester, [_dialog]);
    expect(_texts(tester), [_dialog.title, _dialog.body]);
    await tester.pumpWidget(const SizedBox());
    await _show(tester, [_dialog], shut: true);
    expect(_texts(tester), [_dialog.title]);
    await tester.tap(find.text(_dialog.title!));
    await tester.pumpAndSettle();
    expect(_texts(tester), [_dialog.title, _dialog.body]);
  });

  testWidgets('a reader hears the line as a button that says what is under it '
      'and whether it is open', (tester) async {
    final handle = tester.ensureSemantics();
    await _show(tester, [_missed, _dialog], shut: true);
    // Under the region that reads it out.
    final line = find.bySemanticsLabel(_dialog.title!).last;
    expect(
      tester.getSemantics(line),
      matchesSemantics(
        label: _dialog.title,
        value: '1 more notice',
        isButton: true,
        hasEnabledState: true,
        isEnabled: true,
        isFocusable: true,
        hasTapAction: true,
        hasFocusAction: true,
        hasExpandedState: true,
      ),
    );
    await tester.tap(line);
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(line).flagsCollection.isExpanded.toBoolOrNull(),
      isTrue,
    );
    handle.dispose();
  });

  testWidgets('the one that leads is read out as it comes or takes the lead, '
      'and opening them reads out none', (tester) async {
    final handle = tester.ensureSemantics();
    final refused = _refused(() {});
    for (final shut in [false, true]) {
      String says(CloudyCallout notice) =>
          shut ? notice.title! : '${notice.title}\n${notice.body}';
      await _show(tester, [_missed], shut: shut);
      final said = Announcements(tester, holder: find.byType(MaterialApp));
      Future<void> now(List<CloudyCallout> notices) async {
        await _show(tester, notices, shut: shut);
        await said.pump(frames: 60);
      }

      await now([_missed, _dialog]);
      await now([_missed, _dialog, refused]);
      final heard = [says(_dialog), says(refused)];
      expect(said.ios, heard);
      expect(said.android, heard);
      await tester.tap(find.text(refused.title!));
      await said.pump(frames: 60);
      expect(said.ios, heard, reason: 'opened');
      await tester.tap(find.text(refused.title!));
      await said.pump(frames: 60);
      expect(said.ios, heard, reason: 'folded');
      await now([_missed, _dialog]);
      expect(said.ios, [...heard, says(_dialog)]);
      expect(said.android, [...heard, says(_dialog)]);
      await tester.pumpWidget(const SizedBox());
    }
    handle.dispose();
  });

  testWidgets('whatever comes and goes while it moves, it ends on the notices '
      'there are', (tester) async {
    final refused = _refused(() {});
    // Each step comes a few frames after the one before, in mid-move.
    final steps = <List<CloudyCallout>>[
      [_missed],
      [_missed, _dialog],
      [_missed, _dialog, refused],
      [_missed, _dialog],
      [refused, _missed],
      [],
      [_dialog],
      [],
      [_missed, refused],
      [_missed],
    ];
    final alone = <String, double>{};
    for (final notice in [_missed, _dialog, refused]) {
      await tester.pumpWidget(const SizedBox());
      await _show(tester, [notice], shut: true);
      alone[notice.title!] = _height(tester);
    }
    for (final gap in [0, 1, 3, 7]) {
      for (var last = 1; last <= steps.length; last++) {
        await tester.pumpWidget(const SizedBox());
        double? before;
        for (final notices in steps.take(last)) {
          await _show(tester, notices, shut: true);
          for (var i = 0; i < gap; i++) {
            await tester.pump(const Duration(milliseconds: 16));
            // The spring's fastest frame moves an eighth of its way, and the
            // block is one line high.
            final now = _height(tester);
            expect((now - (before ?? now)).abs(), lessThan(10));
            before = now;
          }
        }
        await tester.pumpAndSettle();
        final now = steps[last - 1];
        final reason = 'after $last steps, $gap frames apart';
        if (now.isEmpty) {
          expect(_height(tester), 0, reason: reason);
          expect(_texts(tester), isEmpty, reason: reason);
          continue;
        }
        final worst = now.contains(refused)
            ? refused
            : now.contains(_dialog)
            ? _dialog
            : _missed;
        expect(_texts(tester), [
          worst.title,
          if (now.length > 1) '+${now.length - 1}',
        ], reason: reason);
        expect(
          _height(tester),
          closeTo(alone[worst.title]!, 5),
          reason: reason,
        );
      }
    }
  });

  testWidgets('a link in a reason keeps its own press where the words round it '
      'fold the notice', (tester) async {
    var opened = 0;
    final link = TapGestureRecognizer()..onTap = () => opened++;
    addTearDown(link.dispose);
    await _show(tester, [
      CloudyCallout(
        title: 'The key is wrong',
        body: 'Read how to make one.',
        bodySpan: TextSpan(
          children: [
            const TextSpan(text: 'Read '),
            TextSpan(text: 'how to make one', recognizer: link),
          ],
        ),
      ),
      _missed,
    ]);
    final reason = tester.getRect(find.textContaining('how to make one'));
    await tester.tapAt(reason.centerLeft + const Offset(60, 0));
    await tester.pumpAndSettle();
    expect(opened, 1);
    expect(find.text('+1'), findsOneWidget);
    await tester.tapAt(reason.centerLeft + const Offset(8, 0));
    await tester.pumpAndSettle();
    expect(opened, 1);
    expect(find.text('+1'), findsNothing);
  });

  testWidgets('nothing overflows and no line is cut with large text on a '
      'narrow phone', (tester) async {
    for (final (width, scale) in [(344.0, 1.3), (377.0, 2.0)]) {
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(scale),
          theme: buildCloudyTheme(),
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: Align(
              child: SizedBox(
                width: width,
                child: CloudyNotices(
                  notices: [_missed, _dialog, _refused(() {})],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('The computer refused the message'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_texts(tester), contains(_missed.title));
    }
  });
}
